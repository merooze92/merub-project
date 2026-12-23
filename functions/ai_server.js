"use strict";
// Optional standalone Node server. Firebase bearer credentials are used only
// with Google Auth and Firestore, so the same owner rules apply as on mobile.
const http = require("node:http");

const { getAuth } = require("firebase-admin/auth");
const { HttpsError } = require("firebase-functions/v2/https");
const project = process.env.GCLOUD_PROJECT || "lifesync-bc39f";
process.env.GCLOUD_PROJECT = project;
const api = require("./index");
const routes = new Set([
  "lifesyncAssistant",
  "lifesyncOutfit",
  "lifesyncDetect",
]);
const counters = new Map();
function decode(v) {
  if (v.arrayValue) return (v.arrayValue.values || []).map(decode);
  if (v.mapValue) return fields(v.mapValue);
  if (v.integerValue != null) return Number(v.integerValue);
  return v.stringValue ?? v.booleanValue ?? v.doubleValue ?? null;
}
function fields(doc) {
  return Object.fromEntries(
    Object.entries(doc.fields || {}).map(([k, v]) => [k, decode(v)]),
  );
}
function createServer() {
  return http.createServer(async (req, res) => {
    res.setHeader("Cache-Control", "no-store");
    if (req.method === "GET" && req.url === "/health") {
      const ready = Boolean(
        process.env.GEMINI_API_KEY?.trim() ||
        (process.env.ENABLE_GROQ === "true" && process.env.GROQ_API_KEY?.trim()),
      );
      res.writeHead(ready ? 200 : 503, { "Content-Type": "application/json" });
      res.end(JSON.stringify({ ready }));
      return;
    }
    const origin = req.headers.origin;
    if (origin) {
      if (
        !/^http:\/\/(localhost|127\.0\.0\.1)(:\d+)?$/.test(origin) &&
        origin !== process.env.AI_WEB_ORIGIN
      ) {
        res.writeHead(403).end();
        return;
      }
      res.setHeader("Access-Control-Allow-Origin", origin);
      res.setHeader(
        "Access-Control-Allow-Headers",
        "Authorization,Content-Type",
      );
      res.setHeader("Access-Control-Allow-Methods", "POST,OPTIONS");
    }
    if (req.method === "OPTIONS") {
      res.writeHead(204).end();
      return;
    }
    const route = req.url.slice(1);
    if (!routes.has(route) || req.method !== "POST") {
      res.writeHead(404).end();
      return;
    }
    res.setHeader("Content-Type", "application/json");
    try {
      const authorization = req.headers.authorization || "";
      const auth = await getAuth()
        .verifyIdToken(authorization.replace(/^Bearer /, ""))
        .catch(() => null);
      if (!auth) throw new HttpsError("unauthenticated", "Sign in again.");
      const now = Date.now();
      for (const [id, value] of counters)
        if (value.until <= now) counters.delete(id);
      const budget = counters.get(auth.uid) || { until: now + 60000, count: 0 };
      counters.set(auth.uid, budget);
      if (++budget.count > 12)
        throw new HttpsError(
          "resource-exhausted",
          "Please wait a minute before trying again.",
        );
      const chunks = [];
      let size = 0;
      for await (const bytes of req) {
        size += bytes.length;
        if (size > (route === "lifesyncDetect" ? 14100000 : 300000))
          throw new HttpsError("invalid-argument", "Request too large.");
        chunks.push(bytes);
      }
      let data;
      try {
        data = JSON.parse(Buffer.concat(chunks).toString());
      } catch {
        throw new HttpsError("invalid-argument", "Invalid JSON.");
      }
      const root = process.env.FIRESTORE_EMULATOR_HOST
        ? "http://" + process.env.FIRESTORE_EMULATOR_HOST
        : "https://firestore.googleapis.com";
      async function load(suffix, query) {
        const response = await fetch(
          root +
            "/v1/projects/" +
            project +
            "/databases/(default)/documents/users/" +
            encodeURIComponent(auth.uid) +
            "/appData/snapshot" +
            suffix,
          {
            headers: { authorization, "Content-Type": "application/json" },
            signal: AbortSignal.timeout(25000),
            ...(query && { method: "POST", body: JSON.stringify(query) }),
          },
        );
        if (response.status === 404) return {};
        if (!response.ok)
          throw new HttpsError(
            "unavailable",
            "Unable to load your saved wardrobe.",
          );
        return response.json();
      }
      const result = await api[route].run({
        auth,
        data,
        loadSnapshot: async () => fields(await load("")),
        loadImages: async (ids) => {
          const rows = await load(":runQuery", {
            structuredQuery: {
              from: [{ collectionId: "clothingImages" }],
              where: {
                fieldFilter: {
                  field: { fieldPath: "itemId" },
                  op: "IN",
                  value: {
                    arrayValue: {
                      values: ids.map((stringValue) => ({ stringValue })),
                    },
                  },
                },
              },
              limit: 384,
            },
          });
          return rows
            .filter((row) => row.document)
            .map((row) => fields(row.document));
        },
      });
      res.end(JSON.stringify({ result }));
    } catch (e) {
      const err =
        e instanceof HttpsError
          ? e
          : new HttpsError(
              "internal",
              "The AI request could not be completed.",
            );
      res.statusCode = err.httpErrorCode.status;
      res.end(
        JSON.stringify({ error: { code: err.code, message: err.message } }),
      );
    }
  });
}
if (require.main === module)
  createServer().listen(
    Number(process.env.PORT || 8787),
    process.env.AI_HOST || "127.0.0.1",
    () => console.log("LifeSync AI server ready"),
  );
module.exports = { createServer };
