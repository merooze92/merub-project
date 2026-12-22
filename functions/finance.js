"use strict";
const { HttpsError, onCall } = require("firebase-functions/v2/https");
const { onDocumentCreated } = require("firebase-functions/v2/firestore");
const { getFirestore } = require("firebase-admin/firestore");
const { getMessaging } = require("firebase-admin/messaging");
const { createHash, randomUUID } = require("node:crypto");
const db = getFirestore();
const ledger = (uid) => db.doc(`users/${uid}/finance/ledger`);
const hash = (s) => createHash("sha256").update(s).digest("hex");
const money = (n) =>
  "Rs " +
  (n / 100).toLocaleString("en-US", {
    minimumFractionDigits: 2,
    maximumFractionDigits: 2,
  });
const types = ["Income", "Expense", "Transfer"];
const kinds = [
  "Bank Account",
  "EasyPaisa",
  "JazzCash",
  "Cash",
  "Salary",
  "Freelance Income",
  "Other",
];
const categories = [
  "Salary",
  "Freelance Income",
  "Business Income",
  "Shopping",
  "Food",
  "Transportation",
  "Transport",
  "Housing",
  "Bills",
  "Education",
  "Healthcare",
  "Health",
  "Entertainment",
  "Transfers",
  "Cash Withdrawals",
  "Other",
];
function requireValue(ok, msg = "Invalid finance request.") {
  if (!ok) throw new HttpsError("invalid-argument", msg);
}
function uidOf(req) {
  if (!req.auth)
    throw new HttpsError("unauthenticated", "Sign in to manage finances.");
  if (
    req.data?.expectedUid !== undefined &&
    req.data.expectedUid !== req.auth.uid
  )
    throw new HttpsError("permission-denied", "Account changed.");
  return req.auth.uid;
}
function safeId(id) {
  requireValue(typeof id === "string" && /^[a-zA-Z0-9_-]{1,100}$/.test(id));
  return id;
}
function text(value, max = 80) {
  requireValue(
    typeof value === "string" &&
      value.trim().length > 0 &&
      value.length <= max &&
      !/[\x00-\x08]/.test(value),
  );
  return value.trim();
}
function amount(n, zero = false) {
  requireValue(
    Number.isSafeInteger(n) && n >= (zero ? 0 : 1) && n <= 1e13,
    "Enter a valid PKR amount.",
  );
  return n;
}
function day(s) {
  requireValue(
    typeof s === "string" &&
      /^\d{4}-\d\d-\d\d$/.test(s) &&
      Number.isFinite(Date.parse(s)) &&
      new Date(s).toISOString().startsWith(s),
    "Check the transaction date.",
  );
  return s;
}
function wallet(id, name, kind, opening = 0) {
  return {
    id,
    name,
    kind,
    opening,
    balance: opening,
    base: opening,
    income: 0,
    spent: 0,
    inbound: 0,
    outbound: 0,
    thresholds: [50, 40, 20],
    fired: [],
    alerts: true,
    archived: false,
    updated: Date.now(),
    version: 1,
  };
}
function adjust(accounts, row, sign) {
  const account = accounts.find((a) => a.id === row.account);
  const target = accounts.find((a) => a.id === row.target);
  requireValue(account && !account.archived, "Choose an active account.");
  const n = sign * row.minor;
  if (row.type === "Income") {
    account.income += n;
    account.balance += n;
  } else if (row.type === "Expense") {
    account.spent += n;
    account.balance -= n;
  } else {
    requireValue(
      target && !target.archived && target !== account,
      "Choose a different destination.",
    );
    account.outbound += n;
    account.balance -= n;
    target.inbound += n;
    target.balance += n;
  }
  for (const a of [account, target].filter(Boolean)) {
    requireValue(
      [a.balance, a.income, a.spent, a.inbound, a.outbound].every(
        Number.isSafeInteger,
      ),
      "Amount exceeds supported range.",
    );
  }
}
async function initialize(uid) {
  const ref = ledger(uid);
  await db.runTransaction(async (tx) => {
    if ((await tx.get(ref)).exists) return;
    const snapshot =
      (await tx.get(db.doc(`users/${uid}/appData/snapshot`))).data() || {};
    const previous = snapshot.budgetEntries || [];
    requireValue(
      Array.isArray(previous),
      "Review the legacy transaction list.",
    );
    const accounts = previous.length
      ? [wallet("legacy", "Previous records", "Other")]
      : [];
    for (const [i, e] of previous.entries()) {
      requireValue(
        ["Income", "Expense"].includes(e.type) && typeof e.amount === "number",
        "Check legacy records before importing.",
      );
      const row = {
        id: "old-" + hash(i + "-" + e.id),
        title: text(e.title),
        type: e.type,
        minor: amount(Math.round(e.amount * 100)),
        category: e.category || "Other",
        date: day(e.date.slice(0, 10)),
        notes: e.notes || "",
        account: "legacy",
        target: "",
        source: "Legacy",
        status: "posted",
        version: 1,
        updated: Date.now(),
        reference: "",
      };
      adjust(accounts, row, 1);
      tx.create(ref.collection("entries").doc(row.id), row);
    }
    if (accounts.length) accounts[0].base = Math.max(0, accounts[0].balance);
    tx.create(ref, { accounts, auto: false, updated: Date.now(), revision: 1 });
  });
}
function normalize(input, source, id, old) {
  const type = input.type;
  requireValue(
    types.includes(type) && categories.includes(input.category),
    "Check type and category.",
  );
  requireValue(
    type === "Transfer" ||
      !["Transfers", "Cash Withdrawals"].includes(input.category),
    "Record movements between your accounts as transfers.",
  );
  const reference =
    old?.reference ||
    (input.reference ? text(input.reference, 80).toUpperCase() : "");
  requireValue(
    !reference || /^[A-Z0-9-]{4,80}$/.test(reference),
    "Invalid transaction reference.",
  );
  return {
    id,
    account: input.account ? safeId(input.account) : "",
    target: type === "Transfer" && input.target ? safeId(input.target) : "",
    minor: amount(input.minor),
    type,
    category:
      type === "Transfer"
        ? input.category === "Cash Withdrawals"
          ? input.category
          : "Transfers"
        : input.category,
    date: day(input.date),
    title: text(input.title),
    notes: input.notes ? text(input.notes, 300) : "",
    source: old?.source || source,
    reference,
    version: (old?.version || 0) + 1,
    updated: Date.now(),
    status: "posted",
  };
}
async function mutate(uid, input, mailSession = null) {
  const ref = ledger(uid);
  const { op } = input;
  const id = safeId(input.id);
  return db.runTransaction(async (tx) => {
    const state = (await tx.get(ref)).data();
    if (!state)
      throw new HttpsError(
        "failed-precondition",
        "Open Finance to initialize your accounts.",
      );
    const accounts = state.accounts;
    const before = new Map(accounts.map((a) => [a.id, a.balance]));
    const now = Date.now(),
      notices = [];
    const record = ref.collection("entries").doc(id);
    let previous = null,
      next = null;
    const notify = (title, message, kind = "transaction") =>
      notices.push({ title, message, kind, created: now, read: false });
    if (op === "auto") {
      requireValue(typeof input.enabled === "boolean");
      state.auto = input.enabled;
    } else if (op === "account" || op === "archive" || op === "cycle") {
      let a = accounts.find((v) => v.id === id);
      previous = a ? structuredClone(a) : null;
      if (!a) {
        requireValue(
          op === "account" && !input.version && accounts.length < 150,
        );
        a = wallet(
          id,
          text(input.name, 48),
          input.kind,
          amount(input.opening, true),
        );
        accounts.push(a);
      } else {
        requireValue(
          input.version === a.version,
          "Account changed. Reopen the editor.",
        );
        a.version++;
      }
      if (op === "archive") {
        requireValue(
          a.balance === 0,
          "Move or reconcile the remaining balance before removing this account.",
        );
        a.archived = !a.archived;
      } else if (op === "cycle") {
        requireValue(a.balance > 0, "A new cycle needs a positive balance.");
        a.base = a.balance;
        a.fired = [];
        a.fundingId = null;
      } else {
        const name = text(input.name, 48);
        requireValue(
          !accounts.some(
            (b) => b.id !== id && b.name.toLowerCase() === name.toLowerCase(),
          ),
          "Choose a unique account name.",
        );
        requireValue(
          kinds.includes(input.kind) && typeof input.alerts === "boolean",
        );
        requireValue(
          Array.isArray(input.thresholds) &&
            input.thresholds.length > 0 &&
            input.thresholds.length <= 10 &&
            input.thresholds.every(
              (n) => Number.isInteger(n) && n > 0 && n < 100,
            ),
          "Use percentages between 1 and 99.",
        );
        Object.assign(a, {
          name,
          kind: input.kind,
          alerts: input.alerts,
          thresholds: [...new Set(input.thresholds)].sort((a, b) => b - a),
        });
      }
      a.updated = now;
      next = a;
    } else {
      requireValue(["post", "edit", "void", "import", "approve"].includes(op));
      previous = (await tx.get(record)).data() || null;
      if (op === "post" || op === "import") {
        if (previous) return { status: "duplicate" };
      } else {
        requireValue(
          previous &&
            previous.status !== "void" &&
            input.version === previous.version,
          "Record changed. Refresh and try again.",
        );
        requireValue(
          op === "void" ||
            (op === "approve") === (previous.status === "review"),
        );
      }
      if (mailSession) {
        const connection = (await tx.get(db.doc("financeMail/" + uid))).data();
        requireValue(
          connection?.session === mailSession && connection.enabled,
          "Email access is no longer active.",
        );
      }
      if (op === "void")
        next = {
          ...previous,
          status: "void",
          updated: now,
          version: previous.version + 1,
        };
      else
        next = normalize(
          input,
          op === "import" ? (mailSession ? "Gmail" : input.source) : "Manual",
          id,
          previous,
        );
      if (op === "import") {
        requireValue(
          ["SMS", "CSV", "Gmail"].includes(next.source) &&
            (mailSession || next.source !== "Gmail"),
        );
        requireValue(
          input.status === "confirmed",
          "Pending or failed transactions cannot be posted.",
        );
        const institution = text(input.institution, 48);
        const match = accounts.filter(
          (a) =>
            !a.archived &&
            (a.name.toLowerCase() === institution.toLowerCase() ||
              a.kind === institution),
        );
        next.account = match.length === 1 ? match[0].id : "";
        next.institution = institution;
        const mobile = ["EasyPaisa", "JazzCash"].includes(institution);
        const bank = [
          "HBL",
          "UBL",
          "Meezan",
          "Bank Alfalah",
          "MCB",
          "Allied Bank",
        ].includes(institution);
        const incomeCategory = [
          "Salary",
          "Freelance Income",
          "Business Income",
        ].includes(next.category);
        const certain =
          input.certain === true &&
          next.category !== "Other" &&
          (next.type === "Income") === incomeCategory &&
          next.type !== "Transfer";
        if (
          !match.length &&
          (mobile || bank) &&
          !accounts.some(
            (a) =>
              a.kind === institution ||
              a.name.toLowerCase() === institution.toLowerCase(),
          ) &&
          next.reference &&
          certain &&
          state.auto &&
          next.type === "Income" &&
          accounts.length < 150
        ) {
          const created = wallet(
            randomUUID(),
            institution,
            mobile ? institution : "Bank Account",
          );
          accounts.push(created);
          next.account = created.id;
        }
        if (
          !next.account ||
          !state.auto ||
          !next.reference ||
          !certain ||
          (next.type === "Expense" &&
            accounts.find((a) => a.id === next.account).balance < next.minor)
        ) {
          next.status = "review";
        }
      }
      if (next.reference && !previous?.reference) {
        const dedup = ref.collection("references").doc(hash(next.reference));
        if ((await tx.get(dedup)).exists) return { status: "duplicate" };
        tx.create(dedup, { id });
      }
      if (previous?.status === "posted") adjust(accounts, previous, -1);
      if (next.status === "posted") {
        adjust(accounts, next, 1);
        if (next.type === "Expense" && previous?.status !== "posted") {
          const a = accounts.find((v) => v.id === next.account);
          if (a.alerts && a.base > 0 && next.minor * 100 >= a.base * 30)
            notify(
              "Large expense",
              a.name +
                " · " +
                money(next.minor) +
                " used at least 30% of the cycle balance.",
              "large",
            );
        }
      }
      if (next.status === "review")
        notify(
          "Review a transaction",
          next.institution + " · " + money(next.minor) + " needs confirmation.",
          "review",
        );
      else if (next.status === "void")
        notify("Record removed", next.title + " · " + money(next.minor));
      else
        notify(
          next.type + " recorded",
          accounts.find((a) => a.id === next.account).name +
            " · " +
            money(next.minor),
        );
      for (const a of accounts) {
        const was = before.get(a.id) ?? 0;
        if (was === a.balance) continue;
        a.version++;
        a.updated = now;
        if (
          previous?.status === "posted" &&
          previous.type === "Income" &&
          previous.account === a.id &&
          a.fundingId === id
        ) {
          a.base = Math.max(
            0,
            a.base -
              previous.minor +
              (next.status === "posted" &&
              next.type === "Income" &&
              next.account === a.id
                ? next.minor
                : 0),
          );
          if (!a.base) a.fired = [];
        }
        if (
          a.balance > 0 &&
          (a.base <= 0 ||
            was <= 0 ||
            (next.type === "Income" &&
              a.balance > a.base &&
              previous?.status !== "posted"))
        ) {
          a.base = a.balance;
          a.fired = [];
          a.fundingId = next.type === "Income" ? id : null;
        }
        if (a.alerts && a.base > 0 && next.status === "posted") {
          for (const t of a.thresholds) {
            if (
              was * 100 > a.base * t &&
              a.balance * 100 <= a.base * t &&
              !a.fired.includes(t)
            ) {
              a.fired.push(t);
              notify(
                a.name + " · " + t + "% threshold",
                money(a.balance) +
                  " remaining (" +
                  ((100 * a.balance) / a.base).toFixed(1) +
                  "% of " +
                  money(a.base) +
                  ").",
                "threshold",
              );
            }
          }
        }
      }
      tx.set(record, next);
    }
    state.updated = now;
    state.revision++;
    tx.set(ref, state);
    tx.create(ref.collection("audit").doc(), {
      op,
      previous,
      next,
      at: now,
      revision: state.revision,
      changes: accounts
        .filter((a) => before.get(a.id) !== a.balance)
        .map((a) => ({
          account: a.id,
          from: before.get(a.id) ?? 0,
          to: a.balance,
        })),
    });
    for (const notice of notices)
      tx.create(ref.collection("alerts").doc(), notice);
    return { status: next?.status || "saved" };
  });
}
exports.financeCommand = onCall(async (req) => {
  const uid = uidOf(req),
    d = req.data || {};
  if (d.op === "init") {
    await initialize(uid);
    return { status: "ready" };
  }
  if (d.op === "read") {
    await ledger(uid)
      .collection("alerts")
      .doc(safeId(d.id))
      .update({ read: true });
    return { status: "read" };
  }
  return mutate(uid, d);
});
exports.financeNotice = onDocumentCreated(
  "users/{uid}/finance/ledger/alerts/{id}",
  async (event) => {
    const { uid, id } = event.params;
    const data = (await db.doc(`users/${uid}/appData/snapshot`).get()).data();
    if (!data?.notificationSettings?.enabled) return;
    const { quietStart, quietEnd, offset = 0 } = data.notificationSettings;
    const hour = new Date(Date.now() + offset * 60000).getUTCHours();
    if (quietStart !== quietEnd && (quietStart < quietEnd ?
      hour >= quietStart && hour < quietEnd : hour >= quietStart || hour < quietEnd)) return;
    const devices = await db
      .collection("reminderDevices")
      .where("uid", "==", uid)
      .get();
    await Promise.all(
      devices.docs.map(async (d) => {
        const receipt = d.ref.collection("deliveries").doc("finance-" + id);
        try {
          await receipt.create({ createdAt: new Date() });
        } catch (e) {
          if (e.code === 6) return;
          throw e;
        }
        try {
          await getMessaging().send({
            token: d.data().token,
            data: { action: "finance" },
            notification: {
              title: "LifeSync Finance",
              body: "Open your private finance alerts to review an update.",
            },
            android: { ttl: 3600000 },
          });
        } catch (e) {
          if (e.code === "messaging/registration-token-not-registered")
            await d.ref.delete();
          else {
            await receipt.delete();
            throw e;
          }
        }
      }),
    );
  },
);
exports.insights = (options, generate) =>
  onCall(options, async (req) => {
    const uid = uidOf(req),
      ref = ledger(uid);
    const month = day(req.data?.month + "-01");
    const start = new Date(month);
    start.setUTCMonth(start.getUTCMonth() - 5);
    const report = await db.runTransaction(async (tx) => {
      const state = (await tx.get(ref)).data();
      requireValue(state, "Open Finance first.");
      const docs = await tx.get(
        ref
          .collection("entries")
          .where("date", ">=", start.toISOString().slice(0, 10))
          .where("date", "<=", month.slice(0, 7) + "-31"),
      );
      const totals = new Map();
      for (const doc of docs.docs) {
        const r = doc.data();
        if (r.status !== "posted" || r.type === "Transfer") continue;
        const k = [
          r.date.slice(0, 7),
          state.accounts.findIndex((a) => a.id === r.account) + 1,
          r.type,
          categories.includes(r.category) ? r.category : "Other",
        ].join(" / ");
        totals.set(k, (totals.get(k) || 0) + r.minor);
      }
      requireValue(
        totals.size,
        "Record income or expenses before requesting insights.",
      );
      return {
        month: month.slice(0, 7),
        balances: state.accounts.map((a, i) => ({
          account: i + 1,
          kind: a.kind,
          PKR: a.balance / 100,
        })),
        monthlyBudget:
          (await tx.get(db.doc(`users/${uid}/appData/snapshot`))).data()
            ?.budgetSettings?.monthlyBudget || 0,
        groupedPKR: Object.fromEntries(
          [...totals].map(([k, n]) => [k, n / 100]),
        ),
      };
    });
    return generate(
      "Summarize this user's PKR ledger. Keys are month / account number / direction / category. Use only supplied evidence. Give monthly income and expenses, account balances, trends and unusual category changes where comparable records exist, and practical budgeting suggestions. Missing periods are unknown. Never execute actions or fabricate figures. Plain text, under 220 words.",
      [{ role: "user", parts: [{ text: JSON.stringify(report) }] }],
    );
  });
exports.internal = { ledger, mutate, uidOf, requireValue, hash };
