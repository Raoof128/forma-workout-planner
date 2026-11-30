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

/** Words for a refused confirmation, keyed by what the account sent. */
export function deletionFailureMessage(error) {
  const code = error?.code;
  if (error?.status === 401)
    return "Your session ended before the deletion finished. Sign in again, then open the link from the email again.";
  if (code === "account_changed")
    return "This browser is now signed in to a different account. Sign in to the account you asked to delete, then open the link again.";
  if (code === "INVALID_TOKEN" || error?.status === 404)
    return "This link has expired, was already used, or belongs to a different account. Request a new confirmation email from Account, Privacy, then use its link within an hour.";
  if (error?.status === 429)
    return "Too many requests. Wait a minute and try again.";
  return "Your account could not be deleted. Check your connection and try again.";
}
