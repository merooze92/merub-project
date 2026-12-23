const { test } = require("node:test");
const assert = require("node:assert/strict");
const { validateDetection, photo, generate } = require("./style_ai");
if (
  process.env.GCLOUD_PROJECT !== "demo-lifesync" ||
  !process.env.FIREBASE_AUTH_EMULATOR_HOST ||
  !process.env.FIRESTORE_EMULATOR_HOST
)
  throw Error("Use demo emulators only");
delete process.env.GEMINI_API_KEY;
delete process.env.GROQ_API_KEY;
test("Rejects unreadable photos and incomplete fields", async () => {
  await assert.rejects(photo("aaaa"), { code: "invalid-argument" });
  assert.throws(() => validateDetection({}), { code: "data-loss" });
});
test("Preserves traditional garment types and flags unknown season", () => {
  for (const itemType of [
    "Shalwar Kameez",
    "Kurti",
    "Gharara",
    "Sharara",
    "Dupatta",
    "Anarkali",
    "Sherwani",
  ]) {
    const result = validateDetection({
      name: itemType,
      itemType,
      category: "Tops",
      colorName: "Blue",
      colorHex: "invalid",
      secondaryColor: "",
      pattern: "",
      style: "",
      material: "",
      season: "?",
      occasions: "",
      description: "",
      uncertain: "",
    });
    assert.equal(result.category, "Traditional Wear");
    assert.equal(result.colorHex, "");
    assert.ok(result.uncertain);
  }
});
test("Authenticated standalone server enforces wardrobe ownership", async (t) => {
  const server = require("./ai_server").createServer();
  await new Promise((resolve) => server.listen(0, "127.0.0.1", resolve));
  const db = require("firebase-admin/firestore").getFirestore();
  t.after(async () => {
    server.close();
    await db.terminate();
  });
  const base = "http://127.0.0.1:" + server.address().port;
  assert.equal((await fetch(base + "/health")).status, 503);
  process.env.GEMINI_API_KEY = "test";
  assert.deepEqual(await (await fetch(base + "/health")).json(), { ready: true });
  delete process.env.GEMINI_API_KEY;
  const denied = await fetch(base + "/lifesyncAssistant", {
    method: "OPTIONS",
    headers: { Origin: "https://untrusted.example" },
  });
  assert.equal(denied.status, 403);
  const signup = await fetch(
    "http://" +
      process.env.FIREBASE_AUTH_EMULATOR_HOST +
      "/identitytoolkit.googleapis.com/v1/accounts:signUp?key=demo",
    {
      method: "POST",
      headers: { "Content-Type": "application/json" },
      body: '{"returnSecureToken":true}',
    },
  );
  const { idToken, localId } = await signup.json();
  assert.ok(idToken);
  const call = async (token, itemId) =>
    fetch("http://127.0.0.1:" + server.address().port + "/lifesyncOutfit", {
      method: "POST",
      headers: { Authorization: "Bearer " + token },
      body: JSON.stringify({ itemId, creative: true }),
    });
  assert.equal((await call("invalid", "mine")).status, 401);
  await db
    .doc("users/" + localId + "/appData/snapshot")
    .set({ clothing: [{ id: "mine" }] });
  await db
    .doc("users/another-user/appData/snapshot")
    .set({ clothing: [{ id: "private" }] });
  assert.match(
    (await (await call(idToken, "private")).json()).error.message,
    /no longer/,
  );
  assert.match(
    (await (await call(idToken, "mine")).json()).error.message,
    /readable/,
  );
  const png = await require("sharp")({
    create: { width: 8, height: 8, channels: 3, background: "blue" },
  })
    .png()
    .toBuffer();
  await db
    .doc("users/" + localId + "/appData/snapshot/clothingImages/first")
    .set({
      itemId: "mine",
      chunkIndex: 0,
      chunk: png.toString("base64"),
    });
  assert.match(
    (await (await call(idToken, "mine")).json()).error.message,
    /not configured/,
  );
});
test("A quota error retries only configured providers and excludes finance", async (t) => {
  const original = global.fetch;
  t.after(() => {
    global.fetch = original;
    delete process.env.GEMINI_API_KEY;
    delete process.env.GROQ_API_KEY;
  });
  process.env.ENABLE_GROQ = "true";
  process.env.GEMINI_API_KEY = "test";
  process.env.GROQ_API_KEY = "test";
  const domains = [];
  global.fetch = async (url) => {
    domains.push(new URL(url).hostname);
    return new Response(null, { status: 429 });
  };
  await assert.rejects(generate("test", []), { code: "resource-exhausted" });
  await assert.rejects(generate("test", [], null, false), {
    code: "resource-exhausted",
  });
  assert.deepEqual(domains, [
    "generativelanguage.googleapis.com",
    "api.groq.com",
    "generativelanguage.googleapis.com",
  ]);
});
