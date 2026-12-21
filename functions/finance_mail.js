"use strict";
const {
  onCall,
  onRequest,
  HttpsError,
} = require("firebase-functions/v2/https");
const { onSchedule } = require("firebase-functions/v2/scheduler");
const { defineSecret } = require("firebase-functions/params");
const { getFirestore } = require("firebase-admin/firestore");
const {
  randomBytes,
  createCipheriv,
  createDecipheriv,
} = require("node:crypto");
const { ledger, mutate, uidOf, requireValue, hash } =
  require("./finance").internal;
const db = getFirestore(),
  mail = (uid) => db.doc("financeMail/" + uid);
const clientSecret = defineSecret("FINANCE_GOOGLE_SECRET"),
  tokenKey = defineSecret("FINANCE_TOKEN_KEY");
const options = { secrets: [clientSecret, tokenKey], timeoutSeconds: 120 };
const scope = "https://www.googleapis.com/auth/gmail.readonly";
const random = () => randomBytes(32).toString("hex");
function config() {
  const client_id = process.env.FINANCE_GOOGLE_ID,
    redirect_uri = process.env.FINANCE_REDIRECT;
  if (!client_id || !redirect_uri?.startsWith("https://"))
    throw new HttpsError(
      "failed-precondition",
      "Gmail OAuth is not configured.",
    );
  return { client_id, redirect_uri };
}
function seal(uid, value) {
  const iv = randomBytes(12),
    cipher = createCipheriv(
      "aes-256-gcm",
      Buffer.from(tokenKey.value(), "base64"),
      iv,
    );
  cipher.setAAD(Buffer.from(uid));
  return Buffer.concat([
    iv,
    cipher.update(value, "utf8"),
    cipher.final(),
    cipher.getAuthTag(),
  ]).toString("base64");
}
function unseal(uid, data) {
  const b = Buffer.from(data, "base64"),
    cipher = createDecipheriv(
      "aes-256-gcm",
      Buffer.from(tokenKey.value(), "base64"),
      b.subarray(0, 12),
    );
  cipher.setAAD(Buffer.from(uid));
  cipher.setAuthTag(b.subarray(-16));
  return Buffer.concat([
    cipher.update(b.subarray(12, -16)),
    cipher.final(),
  ]).toString();
}
async function tokens(fields) {
  const r = await fetch("https://oauth2.googleapis.com/token", {
    method: "POST",
    signal: AbortSignal.timeout(12000),
    body: new URLSearchParams({
      ...config(),
      client_secret: clientSecret.value(),
      ...fields,
    }),
  });
  if (!r.ok)
    throw new HttpsError("failed-precondition", "Reconnect Gmail to continue.");
  return r.json();
}
async function gmail(token, path) {
  const r = await fetch(
    "https://gmail.googleapis.com/gmail/v1/users/me/" + path,
    {
      headers: { Authorization: "Bearer " + token },
      signal: AbortSignal.timeout(12000),
    },
  );
  if (!r.ok)
    throw new HttpsError(
      "unavailable",
      "Gmail is unavailable. Check read-only consent.",
    );
  return r.json();
}
function parse(text, date) {
  if (
    !text ||
    text.length > 12000 ||
    /\b(otp|pin|password|code|failed|pending|reversed|unsuccessful|declined|cancelled|canceled|requested|processing|scheduled|verification|expired|denied|initiated|passcode|authentication)\b|one.time|not (?:been )?(?:credited|debited|received|paid|sent|completed)/i.test(
      text,
    )
  )
    return null;
  const amounts = [
    ...text.matchAll(
      /\b(?:PKR|Rs\.?)\s*((?:\d{1,3}(?:,\d{3})+|\d+)(?:\.\d{1,2})?)(?![\d,]|\.\d)/gi,
    ),
  ];
  if (!amounts.length) return null;
  const incoming = /\b(received|credited|deposited)\b/i.test(text);
  const outgoing =
    /\b(sent|paid|debited|withdrawn|transferred|purchased|withdrawal)\b/i.test(
      text,
    );
  const cash = /withdraw/i.test(text),
    transfer = /transfer|\bsent\b|own account/i.test(text);
  if (!incoming && !outgoing) return null;
  const found = [
    "EasyPaisa",
    "JazzCash",
    "HBL",
    "UBL",
    "Meezan",
    "Bank Alfalah",
    "MCB",
    "Allied Bank",
  ].filter((s) => new RegExp("\\b" + s + "\\b", "i").test(text));
  const institution = found.length === 1 ? found[0] : "Unknown bank";
  const reference =
    text.match(
      /\b(?:txn|tid|trx|ref(?:erence)?|transaction)(?:\s*(?:id|no\.?))?\s*[:#-]?\s*((?=[a-z0-9-]*\d)[a-z0-9-]{4,64})\b/i,
    )?.[1] || "";
  const categories = Object.entries({
    Salary: /salary|payroll/i,
    "Freelance Income": /freelance/i,
    "Business Income": /business income/i,
    Food: /restaurant|food|grocery/i,
    Shopping: /shopping|retail/i,
    Bills: /bill|electricity|utility/i,
    Transportation: /fuel|transport|taxi/i,
    Education: /tuition|school/i,
    Healthcare: /hospital|pharmacy/i,
    Entertainment: /cinema|movie/i,
  }).filter(([, re]) => re.test(text));
  const category = cash
    ? "Cash Withdrawals"
    : transfer
      ? "Transfers"
      : categories.length === 1
        ? categories[0][0]
        : "Other";
  const type = cash || transfer ? "Transfer" : incoming ? "Income" : "Expense";
  const minor = Math.round(Number(amounts[0][1].replaceAll(",", "")) * 100);
  if (!Number.isSafeInteger(minor) || minor <= 0 || minor > 1e13) return null;
  const local = text.match(/\b(\d\d)[/-](\d\d)[/-](\d{4})\b/);
  const explicit =
    text.match(/\b\d{4}-\d\d-\d\d\b/)?.[0] ||
    (local && [local[3], local[2], local[1]].join("-"));
  if (
    explicit &&
    (!Number.isFinite(Date.parse(explicit)) ||
      !new Date(explicit).toISOString().startsWith(explicit))
  )
    return null;
  return {
    institution,
    reference,
    minor,
    category,
    type,
    status: "confirmed",
    date: explicit || date,
    title: institution + " · " + category,
    certain:
      found.length === 1 &&
      incoming !== outgoing &&
      amounts.length === 1 &&
      /\d/.test(reference) &&
      category !== "Other" &&
      !cash &&
      !transfer &&
      !/refund|reversal|balance only/i.test(text),
  };
}
function plain(part) {
  if (part?.filename) return "";
  if (
    part?.mimeType === "text/plain" &&
    part.body?.data &&
    part.body.size <= 12000
  )
    return Buffer.from(part.body.data, "base64url").toString();
  return (part?.parts || []).map(plain).find(Boolean) || "";
}
async function sync(uid) {
  const doc = mail(uid),
    c = (await doc.get()).data();
  requireValue(c?.enabled, "Confirm the connected email first.");
  const { access_token: token } = await tokens({
    grant_type: "refresh_token",
    refresh_token: unseal(uid, c.secret),
  });
  const until = c.until || Math.floor(Date.now() / 1000) + 1;
  const q = `label:LifeSyncFinance from:${c.sender} after:${c.since} before:${until} -subject:OTP -subject:code -subject:password -subject:verification`;
  const list = await gmail(
    token,
    "messages?" +
      new URLSearchParams({
        q,
        maxResults: "20",
        ...(c.page ? { pageToken: c.page } : {}),
      }),
  );
  let count = 0;
  for (const { id } of list.messages || []) {
    const current = (await doc.get()).data();
    if (!current?.enabled || current.session !== c.session) break;
    const header = await gmail(
      token,
      "messages/" +
        id +
        "?format=metadata&metadataHeaders=From&metadataHeaders=Subject&metadataHeaders=Authentication-Results",
    );
    const get = (name) =>
      header.payload?.headers?.find((h) => h.name.toLowerCase() === name)
        ?.value || "";
    const from = get("from"),
      subject = get("subject");
    if (
      (from.match(/<([^>]+)>/)?.[1] || from).trim().toLowerCase() !==
        c.sender ||
      !/transaction|payment|credit|debit|paid|deposit|withdraw|received|transferred|purchase|salary/i.test(
        subject,
      ) ||
      /password|otp|code|pin|verification|one.time|pending|failed/i.test(
        subject,
      )
    )
      continue;
    const body = plain(
      (await gmail(token, "messages/" + id + "?format=full")).payload,
    );
    if (!body) continue;
    const date = new Date(Number(header.internalDate) + 5 * 3600000)
      .toISOString()
      .slice(0, 10);
    const parsed = parse(body, date);
    if (!parsed) continue;
    const auth = get("authentication-results");
    parsed.certain =
      parsed.certain &&
      /^mx\.google\.com;/i.test(auth) &&
      /\bdmarc=pass\b/i.test(auth);
    const outcome = await mutate(
      uid,
      { ...parsed, op: "import", id: "mail-" + hash(c.email + "-" + id) },
      c.session,
    );
    if (outcome.status !== "duplicate") count++;
  }
  await db.runTransaction(async (tx) => {
    const current = (await tx.get(doc)).data();
    if (
      current?.session !== c.session ||
      current.since !== c.since ||
      current.page !== c.page ||
      !current.enabled
    )
      return;
    tx.update(
      doc,
      list.nextPageToken
        ? { page: list.nextPageToken, until }
        : { since: until - 2, page: "", until: 0 },
    );
    tx.update(ledger(uid), { "mail.last": Date.now(), "mail.error": false });
  });
  return { count };
}
exports.financeMailbox = onCall(options, async (req) => {
  const uid = uidOf(req),
    op = req.data?.op,
    doc = mail(uid);
  const existing = (await doc.get()).data();
  if (op === "connect") {
    requireValue(!existing, "Disconnect the current email first.");
    const sender = textSender(req.data.sender),
      state = random();
    await db
      .doc("financeConsent/" + hash(state))
      .create({ uid, sender, expires: Date.now() + 600000 });
    return {
      url:
        "https://accounts.google.com/o/oauth2/v2/auth?" +
        new URLSearchParams({
          ...config(),
          scope,
          state,
          response_type: "code",
          access_type: "offline",
          prompt: "consent select_account",
        }),
    };
  }
  if (op === "sync") return sync(uid);
  requireValue(existing && ["disconnect", "enable", "pause"].includes(op));
  if (op === "disconnect") {
    const r = await fetch("https://oauth2.googleapis.com/revoke", {
      method: "POST",
      body: new URLSearchParams({ token: unseal(uid, existing.secret) }),
      signal: AbortSignal.timeout(10000),
    });
    if (
      !r.ok &&
      !(r.status === 400 && (await r.json()).error === "invalid_token")
    )
      throw new HttpsError(
        "unavailable",
        "Could not revoke access. Retry or revoke in Google Account settings.",
      );
  }
  await db.runTransaction(async (tx) => {
    requireValue((await tx.get(doc)).data()?.session === existing.session);
    if (op === "disconnect") {
      tx.delete(doc);
      tx.update(ledger(uid), { mail: null });
    } else {
      tx.update(doc, { enabled: op === "enable" });
      tx.update(ledger(uid), { "mail.enabled": op === "enable" });
    }
  });
  return { status: op };
});
function textSender(sender) {
  requireValue(
    typeof sender === "string" &&
      /^[\w.+-]+@[a-z0-9.-]+\.[a-z]{2,}$/i.test(sender) &&
      sender.length <= 150,
    "Enter the exact financial alert sender address.",
  );
  return sender.toLowerCase();
}
exports.financeOAuth = onRequest(options, async (req, res) => {
  res.set("Cache-Control", "no-store");
  res.set("Referrer-Policy", "no-referrer");
  try {
    requireValue(
      req.method === "GET" &&
        typeof req.query.code === "string" &&
        typeof req.query.state === "string",
    );
    const ref = db.doc("financeConsent/" + hash(req.query.state));
    const { uid, sender } = await db.runTransaction(async (tx) => {
      const d = (await tx.get(ref)).data();
      requireValue(d && d.expires > Date.now());
      tx.delete(ref);
      return d;
    });
    const result = await tokens({
      grant_type: "authorization_code",
      code: req.query.code,
    });
    requireValue(
      result.refresh_token && result.scope?.split(" ").includes(scope),
    );
    const email = (await gmail(result.access_token, "profile")).emailAddress;
    const batch = db.batch();
    batch.create(mail(uid), {
      email,
      sender,
      enabled: false,
      session: random(),
      secret: seal(uid, result.refresh_token),
      since: Math.floor(Date.now() / 1000) - 1,
      page: "",
    });
    batch.update(ledger(uid), { mail: { email, sender, enabled: false } });
    await batch.commit();
    res.send(
      "Return to LifeSync and confirm this email address to start importing.",
    );
  } catch {
    res
      .status(400)
      .send("Connection failed or expired. Start again in LifeSync.");
  }
});
exports.financeMailSync = onSchedule(
  { ...options, schedule: "every 15 minutes", timeoutSeconds: 540 },
  async () => {
    for await (const d of mailCollection()) {
      try {
        await sync(d.id);
      } catch {
        await ledger(d.id)
          .update({ "mail.error": true })
          .catch(() => {});
      }
    }
  },
);
async function* mailCollection() {
  yield* db.collection("financeMail").where("enabled", "==", true).stream();
}
exports.parse = parse;
