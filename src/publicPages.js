// Pages that must render for anyone, whatever the account session says: the
// App Store Privacy Policy and Support URLs, and the account deletion pages an
// emailed link opens. They never show workspace data, so they need neither a
// signed-in session nor a successful session check.
export const PUBLIC_PAGES = new Set([
  "privacy",
  "terms",
  "support",
  "delete-account",
  "account-deleted",
]);

export const isPublicPage = (page) => PUBLIC_PAGES.has(page);

/** The route name in a location hash; a `?query` after it is ignored. */
export function pageFromHash(hash) {
  return String(hash ?? "")
    .replace(/^#/, "")
    .split("?", 1)[0];
}
