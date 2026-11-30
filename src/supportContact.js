import { legalDocuments } from "./legal/content.js";

/**
 * The Support page's contact details, read from the Privacy Policy's Contact
 * section so the operator and address live in one place (src/legal/content.js)
 * and the support page can never drift from the policy.
 */
export function supportContact() {
  const blocks = legalDocuments.privacy.blocks;
  const heading = blocks.findIndex((block) => block.id === "contact");
  const paragraph = heading >= 0 ? (blocks[heading + 1]?.p ?? "") : "";
  const email = paragraph.match(/[^\s@]+@[^\s@]+\.[A-Za-z]{2,}/)?.[0] ?? null;
  return { paragraph, email };
}
