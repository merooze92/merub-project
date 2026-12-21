const { onCall, HttpsError } = require("firebase-functions/v2/https");
const { defineSecret } = require("firebase-functions/params");
const { initializeApp, applicationDefault } = require("firebase-admin/app");
const { getFirestore } = require("firebase-admin/firestore");
const { GoogleGenerativeAI } = require("@google/generative-ai");

initializeApp({ credential: applicationDefault() });
const geminiKey = defineSecret("GEMINI_API_KEY");

exports.lifesyncAssistant = onCall(
  { secrets: [geminiKey], region: "us-central1" },
  async (request) => {
    if (!request.auth) {
      throw new HttpsError("unauthenticated", "Sign in to use LifeSync AI.");
    }

    const message =
      typeof request.data?.message === "string"
        ? request.data.message.trim()
        : "";
    if (!message) {
      throw new HttpsError("invalid-argument", "Enter a message.");
    }
    if (message.length > 2000) {
      throw new HttpsError(
        "invalid-argument",
        "Keep the message under 2000 characters.",
      );
    }

    const db = getFirestore();
    const snapshot = await db
      .collection("users")
      .doc(request.auth.uid)
      .collection("appData")
      .doc("snapshot")
      .get();
    const data = snapshot.exists ? snapshot.data() : {};

    const model = new GoogleGenerativeAI(
      geminiKey.value(),
    ).getGenerativeModel({ model: "gemini-1.5-flash" });

    const prompt =
      "You are LifeSync's personal assistant. Use only the user's data in " +
      "the JSON context below. Do not invent tasks, purchases, wardrobe " +
      "items, belongings, trips, or events. Give concise, useful guidance.\n\n" +
      "USER_DATA=" +
      JSON.stringify(data) +
      "\n\nUSER_REQUEST=" +
      message;

    try {
      const result = await model.generateContent(prompt);
      const text = result.response.text().trim();
      if (!text) {
        throw new HttpsError(
          "internal",
          "Gemini returned an empty response.",
        );
      }
      return text;
    } catch (error) {
      if (error instanceof HttpsError) throw error;
      throw new HttpsError(
        "internal",
        "The AI assistant could not complete the request.",
      );
    }
  },
);
