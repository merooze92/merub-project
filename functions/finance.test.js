const { test, after } = require("node:test");
const assert = require("node:assert/strict");
if (
  !process.env.FIRESTORE_EMULATOR_HOST ||
  process.env.GCLOUD_PROJECT !== "demo-lifesync"
)
  throw new Error("Only run in demo-lifesync emulator");
process.env.GEMINI_API_KEY = "fixture";
process.env.FINANCE_GOOGLE_ID = "fixture";
process.env.FINANCE_REDIRECT = "https://example.test/financeOAuth";
process.env.FINANCE_GOOGLE_SECRET = "fixture";
process.env.FINANCE_TOKEN_KEY = Buffer.alloc(32, 3).toString("base64");
const api = require("./index");
const { parse } = require("./finance_mail");
const db = require("firebase-admin/firestore").getFirestore();
const ledger = (uid) => db.doc("users/" + uid + "/finance/ledger");
const act = (uid, data) => api.financeCommand.run({ auth: { uid }, data });
const init = (uid) => act(uid, { op: "init" });
const wallets = async (uid) => (await ledger(uid).get()).data().accounts;
const account = (uid, id, opening = 1000000, kind = "Cash") =>
  act(uid, {
    op: "account",
    id,
    name: id,
    kind,
    opening,
    alerts: true,
    thresholds: [50, 40, 20],
  });
const row = (id, account, minor, type = "Expense") => ({
  id,
  account,
  minor,
  type,
  op: "post",
  title: "Private test memo",
  notes: "Secret note",
  date: "2026-12-15",
  category: type === "Income" ? "Salary" : "Food",
});
const post = (uid, ...args) => act(uid, row(...args));
after(() => db.terminate());
test("authentication and finance data isolation", async () => {
  for (const f of [api.financeCommand, api.financeInsights, api.financeMailbox])
    await assert.rejects(f.run({ data: {} }), { code: "unauthenticated" });
  await init("one");
  await init("two");
  await account("one", "bank");
  await assert.rejects(post("two", "foreign", "bank", 20));
  assert.deepEqual(await wallets("two"), []);
  const url =
    "http://" +
    process.env.FIRESTORE_EMULATOR_HOST +
    "/v1/projects/demo-lifesync/databases/(default)/documents/";
  for (const path of [
    "users/one/finance/ledger",
    "financeMail/one",
    "users/one/finance/ledger/entries/entry",
  ]) {
    assert.equal((await fetch(url + path)).status, 403);
    assert.equal(
      (
        await fetch(url + path, {
          method: "PATCH",
          headers: { "Content-Type": "application/json" },
          body: '{"fields":{}}',
        })
      ).status,
      403,
    );
  }
});
test("legacy snapshot imported exactly once, original preserved", async () => {
  const original = db.doc("users/legacyUser/appData/snapshot");
  const budgetEntries = [
    {
      id: "a",
      date: "2026-01-01T00:00:00",
      title: "Old income",
      amount: 1000.25,
      category: "Salary",
      type: "Income",
    },
  ];
  await original.set({ budgetEntries });
  await init("legacyUser");
  await init("legacyUser");
  assert.equal((await wallets("legacyUser"))[0].balance, 100025);
  assert.deepEqual((await original.get()).data().budgetEntries, budgetEntries);
});
test("income, expense, withdrawal to cash, corrections and audit", async () => {
  const uid = "manual";
  await init(uid);
  await account(uid, "bank", 0, "Bank Account");
  await account(uid, "cash", 0);
  await post(uid, "income", "bank", 500000, "Income");
  await post(uid, "lunch", "bank", 5000);
  await act(uid, {
    ...row("atm", "bank", 100000, "Transfer"),
    target: "cash",
    category: "Cash Withdrawals",
  });
  let [a, b] = await wallets(uid);
  assert.deepEqual(
    [a.balance, a.income, a.spent, b.balance, b.income, b.inbound],
    [395000, 500000, 5000, 100000, 0, 100000],
  );
  await act(uid, { ...row("lunch", "cash", 7000), op: "edit", version: 1 });
  await assert.rejects(act(uid, { op: "void", id: "lunch", version: 1 }));
  [a, b] = await wallets(uid);
  assert.deepEqual([a.balance, b.balance], [400000, 93000]);
  await act(uid, { op: "void", id: "lunch", version: 2 });
  assert.equal((await wallets(uid))[1].balance, 100000);
  assert.equal((await ledger(uid).collection("audit").get()).size, 7);
  await assert.rejects(post(uid, "bad", "bank", 0.5));
  await assert.rejects(
    act(uid, { ...row("bad", "bank", 1000, "Transfer"), target: "bank" }),
  );
});
test("threshold crossings once, per wallet, reset and disabled alerts", async () => {
  const uid = "levels";
  await init(uid);
  await account(uid, "first");
  await account(uid, "second");
  for (const [id, n] of [
    ["a", 500000],
    ["b", 100000],
    ["c", 200000],
    ["d", 1],
  ])
    await post(uid, id, "first", n);
  const count = async () =>
    (
      await ledger(uid)
        .collection("alerts")
        .where("kind", "==", "threshold")
        .get()
    ).size;
  assert.equal(await count(), 3);
  let [a, b] = await wallets(uid);
  assert.deepEqual(a.fired, [50, 40, 20]);
  assert.deepEqual(b.fired, []);
  await act(uid, { op: "cycle", id: "first", version: a.version });
  await post(uid, "e", "first", 100000);
  assert.equal(await count(), 4);
  await act(uid, {
    op: "account",
    id: "second",
    name: "second",
    version: b.version,
    kind: "Cash",
    alerts: false,
    thresholds: [70],
  });
  await post(uid, "f", "second", 400000);
  assert.equal(await count(), 4);
});
test("simultaneous channels, repeated references and retries post once", async () => {
  const uid = "automated";
  await init(uid);
  await act(uid, { id: "pref", op: "auto", enabled: true });
  const credit = {
    ...row("credit", "", 1000000, "Income"),
    op: "import",
    institution: "EasyPaisa",
    status: "confirmed",
    certain: true,
    source: "SMS",
    reference: "TRX-0001",
  };
  const outcomes = await Promise.all([
    act(uid, credit),
    act(uid, { ...credit, source: "CSV", id: "csv" }),
  ]);
  assert.deepEqual(outcomes.map((d) => d.status).sort(), [
    "duplicate",
    "posted",
  ]);
  const [a] = await wallets(uid);
  assert.equal(a.balance, 1000000);
  await Promise.all([
    post(uid, "a", a.id, 50000),
    post(uid, "b", a.id, 60000),
    post(uid, "b", a.id, 60000),
  ]);
  assert.equal((await wallets(uid))[0].balance, 890000);
  await assert.rejects(act(uid, { ...credit, id: "failed", status: "failed" }));
  const debit = {
    ...credit,
    id: "debit",
    minor: 200000,
    type: "Expense",
    category: "Bills",
    reference: "TRX-0002",
  };
  await act(uid, debit);
  const alert = { ...debit, id: "unsure", certain: false, reference: "" };
  assert.equal((await act(uid, alert)).status, "review");
  assert.equal((await wallets(uid))[0].balance, 690000);
  await act(uid, { ...alert, op: "approve", version: 1, account: a.id });
  assert.equal((await wallets(uid))[0].balance, 490000);
  assert.equal((await act(uid, alert)).status, "duplicate");
});
test("Gmail parser only accepts relevant alerts", () => {
  const date = "2026-11-13";
  const out = parse(
    "JazzCash paid PKR 1,000.25 for electricity bill. TID: J12345",
    date,
  );
  assert.deepEqual(
    [out.type, out.minor, out.institution, out.certain],
    ["Expense", 100025, "JazzCash", true],
  );
  assert.equal(parse("HBL withdrew cash OTP 998877 PKR 500", date), null);
  assert.equal(parse("HBL payment pending PKR 500", date), null);
  assert.equal(parse("HBL withdrawal PKR 500", date).type, "Transfer");
});
test("OAuth state, encrypted token, sender filters, confirmation and revocation", async (t) => {
  const uid = "mailuser";
  await init(uid);
  const mailbox = (op) =>
    api.financeMailbox.run({
      auth: { uid },
      data: { op, sender: "alerts@example.test" },
    });
  const state = new URL((await mailbox("connect")).url).searchParams.get(
    "state",
  );
  let reads = 0,
    revoked = false;
  const original = global.fetch;
  t.mock.method(global, "fetch", async (url, opts) => {
    if (!String(url).startsWith("https://")) return original(url, opts);
    if (url.includes("/token"))
      return Response.json({
        refresh_token: "fixture-refresh",
        access_token: "fixture-access",
        scope: "https://www.googleapis.com/auth/gmail.readonly",
      });
    if (url.includes("/revoke")) {
      revoked = true;
      return Response.json({});
    }
    if (url.endsWith("/profile"))
      return Response.json({ emailAddress: "person@example.test" });
    if (url.includes("messages?")) {
      assert.match(
        new URL(url).searchParams.get("q"),
        /label:LifeSyncFinance from:alerts@example.test/,
      );
      return Response.json({ messages: [{ id: "x" }, { id: "y" }] });
    }
    if (url.includes("metadata"))
      return Response.json({
        internalDate: Date.now(),
        payload: {
          headers: [
            {
              name: "From",
              value: url.includes("/x?")
                ? "alerts@example.test"
                : "unrelated@example.test",
            },
            { name: "Subject", value: "Transaction alert" },
          ],
        },
      });
    reads++;
    return Response.json({
      payload: {
        mimeType: "text/plain",
        body: {
          size: 50,
          data: Buffer.from(
            "HBL credited salary PKR 5000 Ref: HW12345",
          ).toString("base64url"),
        },
      },
    });
  });
  const res = {
    set() {},
    send(value) {
      this.message = value;
    },
    status(code) {
      this.code = code;
      return this;
    },
  };
  await api.financeOAuth(
    { method: "GET", query: { state, code: "fixture" }, headers: {} },
    res,
  );
  assert.match(res.message, /confirm/);
  const doc = db.doc("financeMail/" + uid);
  assert.equal(
    (await doc.get()).data().secret.includes("fixture-refresh"),
    false,
  );
  await assert.rejects(mailbox("sync"));
  await mailbox("enable");
  assert.equal((await mailbox("sync")).count, 1);
  assert.equal(reads, 1);
  assert.equal((await mailbox("sync")).count, 0);
  await mailbox("disconnect");
  assert.equal(revoked, true);
  assert.equal((await doc.get()).exists, false);
});
test("AI sends grouped records only and excludes transfers", async (t) => {
  const uid = "manual";
  let prompt;
  t.mock.method(global, "fetch", async (url, opts) => {
    prompt = JSON.parse(opts.body).contents[0].parts[0].text;
    return Response.json({
      candidates: [
        {
          finishReason: "STOP",
          content: { parts: [{ text: "sample summary" }] },
        },
      ],
    });
  });
  assert.equal(
    await api.financeInsights.run({
      auth: { uid },
      data: { month: "2026-12" },
    }),
    "sample summary",
  );
  assert.match(prompt, /Salary/);
  assert.doesNotMatch(
    prompt,
    /Secret note|Private test memo|Cash Withdrawals|Transfer/,
  );
});
test("recognized bank creation, manual review, archives and stale session protection", async () => {
  const uid = "routing";
  await init(uid);
  await assert.rejects(act(uid, { op: "init", expectedUid: "another" }), {
    code: "permission-denied",
  });
  await act(uid, { op: "auto", enabled: true, id: "pref" });
  const incoming = {
    ...row("salary", "", 3000000, "Income"),
    op: "import",
    institution: "HBL",
    status: "confirmed",
    certain: true,
    reference: "ABC123",
    source: "SMS",
  };
  assert.equal((await act(uid, incoming)).status, "posted");
  const [bank] = await wallets(uid);
  assert.deepEqual(
    [bank.name, bank.kind, bank.balance],
    ["HBL", "Bank Account", 3000000],
  );
  await assert.rejects(
    act(uid, { op: "archive", id: bank.id, version: bank.version }),
  );
  await account(uid, "travel", 0, "JazzCash");
  await account(uid, "work", 0, "JazzCash");
  const unknown = {
    ...incoming,
    id: "ambiguous",
    institution: "JazzCash",
    reference: "OTHER456",
  };
  assert.equal((await act(uid, unknown)).status, "review");
  assert.equal((await wallets(uid))[1].balance, 0);
  await act(uid, { op: "archive", id: "travel", version: 1 });
  assert.equal((await wallets(uid))[1].archived, true);
  await assert.rejects(
    act(uid, {
      ...incoming,
      op: "post",
      id: "bad",
      category: "Transfers",
      account: bank.id,
    }),
  );
});
test("correcting income updates baseline and customized alerts follow the new amount", async () => {
  const uid = "correction";
  await init(uid);
  await account(uid, "wallet", 0);
  await post(uid, "income", "wallet", 500000, "Income");
  await act(uid, {
    ...row("income", "wallet", 1000000, "Income"),
    op: "edit",
    version: 1,
  });
  const [w] = await wallets(uid);
  assert.equal(w.base, 1000000);
  await act(uid, {
    op: "account",
    id: w.id,
    version: w.version,
    kind: "Cash",
    name: "Daily",
    thresholds: [65],
    alerts: true,
  });
  await post(uid, "bill", "wallet", 350000);
  const alerts = await ledger(uid)
    .collection("alerts")
    .where("kind", "==", "threshold")
    .get();
  assert.equal(alerts.size, 1);
  assert.match(alerts.docs[0].data().message, /6,500.00 remaining \(65.0%/);
  assert.equal(
    (await ledger(uid).collection("alerts").where("kind", "==", "large").get())
      .size,
    1,
  );
});

test("emulated owner can read but cannot directly overwrite their ledger", async t => {
  const host = process.env.FIREBASE_AUTH_EMULATOR_HOST;
  if (!host) return t.skip("Start the Auth emulator alongside Firestore");
  assert.match(host, /^(localhost|127\.0\.0\.1):\d+$/);
  const result = await fetch("http://" + host + "/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo", {
    method: "POST",
    headers: {"Content-Type":"application/json"},
    body: JSON.stringify({returnSecureToken:true}),
  });
  const {localId,idToken}=await result.json();
  assert.ok(idToken && localId);
  await init(localId);
  const base="http://"+process.env.FIRESTORE_EMULATOR_HOST+"/v1/projects/demo-lifesync/databases/(default)/documents/";
  const headers={Authorization:"Bearer "+idToken,"Content-Type":"application/json"};
  const path="users/"+localId+"/finance/ledger";
  assert.equal((await fetch(base+path,{headers})).status,200);
  assert.equal((await fetch(base+path,{method:"PATCH",headers,body:'{"fields":{}}'})).status,403);
  assert.equal((await fetch(base+"users/one/finance/ledger",{headers})).status,403);
  assert.equal((await fetch(base+"financeMail/"+localId,{headers})).status,403);
});
