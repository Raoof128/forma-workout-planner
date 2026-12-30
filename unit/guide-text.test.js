import assert from "node:assert/strict";
import { test } from "node:test";
import { guideExercise, selectableExercises } from "../src/data.js";
import instructions from "../src/catalog/instructions.json" with { type: "json" };
import { guideRuns } from "../src/catalog/guideText.js";

const display = (input) =>
  guideRuns(input)
    .map(({ text }) => text)
    .join("");

test("inline steps, sub-bullets and headings remain readable without Markdown", () => {
  const source =
    "### **Execution** 1. **Setup:** * Light load * Feet flat 2. **Repeat:** * Repeat step 1. Pause 2.5 seconds.";
  assert.equal(
    display(source),
    "Execution\n1. Setup:\n• Light load\n• Feet flat\n2. Repeat:\n• Repeat step 1. Pause 2.5 seconds.",
  );
  assert.equal(
    display("### * **Execution** * **Start:**"),
    "Execution\n• Start:",
  );
  assert.equal(
    display("* Codo arriba * Controla el giro"),
    "• Codo arriba\n• Controla el giro",
  );
  assert.equal(
    display("**Grip**\r\n\r\n- Hold *lightly*."),
    "Grip\n\n• Hold lightly.",
  );
  assert.deepEqual(guideRuns("*Slow* and **steady**"), [
    { style: "em", text: "Slow" },
    { text: " and " },
    { style: "strong", text: "steady" },
  ]);
});

test("plain text, arithmetic and untrusted references stay text", () => {
  for (const value of [
    "2 * 3 is 6. See step 1. Keep control.",
    "This * marker is not a list.",
    "A **single marker",
    '<img src="/images/training-hero.webp" onload="alert(0)"> [Guide](javascript:alert(0))',
  ]) {
    assert.deepEqual(guideRuns(value), [{ text: value }]);
  }
});

test("formatting preserves all words, units, numbers and paragraphs in selectable guides", () => {
  // Inline markup can surround part of a word. Compare all non-formatting
  // characters including decimal points and punctuation across languages.
  const content = (value) =>
    value
      .replace(/^[ \t]*#{1,6} /gm, "")
      .replace(/^[ \t]*[-+] /gm, "")
      .replace(/[\s*•]/gu, "");
  for (const item of selectableExercises) {
    const guide = guideExercise(item.id);
    const input = guide.source
      ? (instructions[guide.instructionId ?? guide.id] ?? guide.description)
      : guide.description;
    const result = display(input);
    assert.equal(content(result), content(input), item.id);
    assert.ok(!result.includes("**") && !/^#{1,6} /m.test(result), item.id);
    if (input.includes("\n\n")) assert.ok(result.includes("\n\n"), item.id);
  }
});
