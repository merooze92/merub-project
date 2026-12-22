"use strict";
// Explicit live check. Only files named on the command line are sent.
const fs = require("node:fs");
const { generate, detect } = require("./style_ai");

async function main() {
  if (
    !process.env.GEMINI_API_KEY?.trim() &&
    !(process.env.ENABLE_GROQ === "true" && process.env.GROQ_API_KEY?.trim())
  ) {
    throw new Error("Add the free provider key to functions/.env first.");
  }
  const answer = await generate("You are LifeSync. Reply briefly.", [
    {
      role: "user",
      parts: [
        {
          text: "Suggest one outfit for a 30°C afternoon walking tour of Lahore. Explain your choice.",
        },
      ],
    },
  ]);
  console.log(answer);
  const files = process.argv.slice(2);
  if (!files.length) return;
  const clothing = [];
  for (const file of files) {
    const image = fs.readFileSync(file).toString("base64");
    const attributes = await detect(image, generate);
    console.log(attributes);
    clothing.push({
      ...attributes,
      id: String(clothing.length),
      referenceImageBase64: image,
    });
  }
  // Reuse production validation without reading or writing a Firebase account.
  const { lifesyncOutfit } = require("./index");
  for (const creative of [false, true]) {
    const result = await lifesyncOutfit.run({
      auth: { uid: "local-check" },
      data: { itemId: "0", creative, occasion: "Lahore walking tour" },
      loadSnapshot: async () => ({ clothing }),
      loadImages: async () => [],
    });
    console.log(creative ? "Creative" : "Owned", result);
  }
}

main().catch((error) => {
  console.error(error.message);
  process.exitCode = 1;
});
