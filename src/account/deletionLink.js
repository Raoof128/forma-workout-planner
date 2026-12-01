// The account deletion email links to `/#delete-account?token=…` (see
// server/email-template.ts). The token rides in the fragment, which browsers
// never send to a server or in a Referer. It is single-use, expires after an
// hour and only works with the requesting member's own session.

const DELETION_ROUTE = "delete-account";
const TOKEN = /^[A-Za-z0-9_-]{1,256}$/;

/** The confirmation token in a `#delete-account?token=…` hash, or null. */
export function deletionTokenFromHash(hash) {
  const value = String(hash ?? "").replace(/^#/, "");
  const prefix = `${DELETION_ROUTE}?`;
  if (!value.startsWith(prefix)) return null;
  const token = new URLSearchParams(value.slice(prefix.length)).get("token");
  return token && TOKEN.test(token) ? token : null;
}

/**
 * True when a failed confirmation may still have deleted the account: no
 * reply arrived (a dropped connection, so the request may have reached FORMA)
 * or FORMA failed part-way (5xx). Only a 4xx is a definite refusal. The page
 * must then not say the account still exists or that nothing was deleted.
 */
export function deletionOutcomeUnknown(error) {
  const status = error?.status;
  return !(typeof status === "number" && status >= 400 && status < 500);
}

/**
 * Words for a refused confirmation, keyed by what the account sent.
 * `unconfirmed`: an earlier attempt from this page had an unknown outcome, so
 * a session that has now ended may be the deletion itself.
 */
export function deletionFailureMessage(error, { unconfirmed = false } = {}) {
  const code = error?.code;
  if (error?.status === 401)
    return unconfirmed
      ? "This browser is no longer signed in, so this page can’t tell whether your account was deleted. Sign in to check: if your account still exists, open the link from the email again."
      : "Your session ended before the deletion finished. Sign in again, then open the link from the email again.";
  if (code === "account_changed")
    return "This browser is now signed in to a different account. Sign in to the account you asked to delete, then open the link again.";
  if (code === "INVALID_TOKEN" || error?.status === 404)
    return "This link has expired, was already used, or belongs to a different account. Request a new confirmation email from Account, Privacy, then use its link within an hour.";
  if (error?.status === 429)
    return "Too many requests. Wait a minute and try again.";
  if (deletionOutcomeUnknown(error))
    return typeof error?.status === "number" && error.status >= 500
      ? "FORMA ran into a problem before it confirmed the deletion, so this page can’t tell whether your account was deleted. Try again in a moment. If you are then asked to sign in, sign in to check."
      : "The connection dropped before FORMA answered, so this page can’t tell whether your account was deleted. Check your connection, then try again. If you are then asked to sign in, sign in to check.";
  return "Your account could not be deleted. Try again.";
}

/**
 * What a refused confirmation leaves the page able to do:
 * - "spent": the token is expired, used or someone else's; it can never work.
 * - "sign-in": this browser's session ended or changed; the member signs in
 *   and comes back (the signed-out page's Back-button step keeps the link).
 * - "retry": a connection or server problem; the same token may still work.
 */
export function deletionFailureOutcome(error) {
  if (error?.status === 401 || error?.code === "account_changed")
    return "sign-in";
  if (error?.code === "INVALID_TOKEN" || error?.status === 404) return "spent";
  return "retry";
}

/**
 * Takes the confirmation token out of the address and this history entry, so
 * it is not left in (possibly synced) browser history. The page calls it as
 * soon as a signed-in member sees the confirmation, keeping the token in
 * memory only, so no way off the page (app navigation, Back, closing the tab)
 * leaves it behind. Replaces the entry: no navigation, no hashchange event.
 * True when there was a token to remove.
 */
export function forgetDeletionToken(
  location = window.location,
  history = window.history,
) {
  if (!deletionTokenFromHash(location.hash)) return false;
  history.replaceState(
    history.state,
    "",
    `${location.pathname}${location.search}#${DELETION_ROUTE}`,
  );
  return true;
}

/**
 * Puts the token back in this history entry after the session ended, the one
 * case where the link must outlive the page: the member signs in and comes
 * back with Back, as from the signed-out page, which keeps the link too. Acts
 * only while the address is still this page, so a member who navigated away
 * meanwhile never gets the token written into another page's entry.
 */
export function restoreDeletionToken(
  token,
  location = window.location,
  history = window.history,
) {
  const value = String(location.hash ?? "").replace(/^#/, "");
  const onPage =
    value === DELETION_ROUTE || value.startsWith(`${DELETION_ROUTE}?`);
  // nosemgrep: ajinabraham.njsscan.dos.regex_dos.regex_dos -- anchored single character class, at most 256 chars
  if (!onPage || !TOKEN.test(String(token ?? ""))) return false;
  history.replaceState(
    history.state,
    "",
    `${location.pathname}${location.search}#${DELETION_ROUTE}?token=${token}`,
  );
  return true;
}
