import { expect } from "@playwright/test";
import { createRequire } from "node:module";
import { settlePage } from "./helpers.js";

const require = createRequire(import.meta.url);

export async function audit(page) {
  await settlePage(page);
  await page.addScriptTag({ path: require.resolve("axe-core/axe.min.js") });
  const problems = await page.evaluate(async () => {
    const { violations } = await window.axe.run(document, {
      runOnly: {
        type: "tag",
        values: ["wcag2a", "wcag2aa", "wcag21a", "wcag21aa", "wcag22aa"],
      },
    });
    return violations.map(({ id, nodes }) => [
      id,
      nodes.map((node) => [node.target, node.failureSummary]),
    ]);
  });
  expect(problems).toEqual([]);
}
