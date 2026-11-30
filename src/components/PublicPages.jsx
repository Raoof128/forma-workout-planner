import { useState, useSyncExternalStore } from "react";
import { Button } from "./UI";
import Loading from "./Loading.jsx";
import {
  deletionFailureMessage,
  deletionFailureOutcome,
  deletionTokenFromHash,
  forgetDeletionToken,
} from "../account/deletionLink.js";
import { supportContact } from "../supportContact.js";
import "../public-pages.css";

const GUEST_BUILD = import.meta.env.VITE_ACCOUNT_MODE === "guest";

const deletedItems = [
  "Your account: name, email address and password",
  "Every signed-in browser and device, and two-step verification",
  "Your cloud routines, workouts, history and weekly goal",
  "Your coach tokens",
];

/** Privacy, Terms and Support, shown under each of those pages. */
export function PublicPageLinks({ page, onNavigate }) {
  const link = (target, label) => (
    <a
      href={`#${target}`}
      aria-current={page === target ? "page" : undefined}
      onClick={(event) => {
        event.preventDefault();
        onNavigate(target);
      }}
    >
      {label}
    </a>
  );
  return (
    <nav
      className="legal-links public-page-links"
      aria-label="Support and policies"
    >
      {link("privacy", "Privacy")}
      {link("terms", "Terms")}
      {link("support", "Support")}
    </nav>
  );
}

function Page({ eyebrow, title, summary, children }) {
  return (
    <article className="legal-page public-page" aria-labelledby="public-title">
      <header className="legal-header">
        <span className="eyebrow">{eyebrow}</span>
        <h1 id="public-title">{title}</h1>
        {summary && <p className="legal-summary">{summary}</p>}
      </header>
      <div className="legal-body">{children}</div>
    </article>
  );
}

export function Support({ onNavigate }) {
  const { paragraph, email } = supportContact();
  return (
    <Page
      eyebrow="FORMA · SUPPORT"
      title="Support"
      summary="Questions, problems or requests about FORMA, your account or your data. For privacy questions and complaints, the Privacy Policy sets out how quickly we respond."
    >
      <h2>Contact</h2>
      <p>{paragraph}</p>
      {email && (
        <p>
          <a href={`mailto:${email}?subject=FORMA%20support`}>
            Email FORMA support
          </a>
        </p>
      )}
      <h2>What to include</h2>
      <ul>
        <li>Whether you use the website, the iPhone app or Apple Watch.</li>
        <li>What you were doing, what you expected and what happened.</li>
        <li>
          The email address of your account, if your question is about one.
        </li>
      </ul>
      <p>
        Never send your password, a two-step verification code, a recovery code,
        a coach token or a link from a FORMA email. We will never ask for them.
      </p>
      <h2>Delete your account</h2>
      <p>
        On the website, open Account, then Privacy, and choose Review account
        deletion. In the iPhone app, open You, then Account, then Privacy &amp;
        account. Either way FORMA emails a confirmation link; your account stays
        active until you use it. In the app, choose Finish deletion from email
        and paste the link or code.
      </p>
      <h2>Privacy</h2>
      <p>
        How FORMA handles your information is set out in the{" "}
        <a
          href="#privacy"
          onClick={(event) => {
            event.preventDefault();
            onNavigate("privacy");
          }}
        >
          Privacy Policy
        </a>
        .
      </p>
    </Page>
  );
}

export function AccountDeleted({ onNavigate }) {
  return (
    <Page
      eyebrow="FORMA · ACCOUNT"
      title="Your account has been deleted"
      summary="Your FORMA account and its cloud training were deleted. This browser is no longer signed in."
    >
      <h2>What was removed</h2>
      <ul>
        {deletedItems.map((item) => (
          <li key={item}>{item}</li>
        ))}
      </ul>
      <p>
        Copies inside encrypted backups are deleted when those backups expire,
        within 35 days. Training kept in this browser without an account, and
        any backup file you exported, are not affected.
      </p>
      <div className="public-page-actions">
        <Button variant="lime" onClick={() => onNavigate("overview")}>
          Continue to FORMA
        </Button>
      </div>
    </Page>
  );
}

const subscribeToHash = (update) => {
  window.addEventListener("hashchange", update);
  return () => window.removeEventListener("hashchange", update);
};
const currentHash = () => window.location.hash;

/**
 * Opened from the deletion email. Deletion needs the requesting member's own
 * session, so a signed-out browser is told to sign in first instead of
 * meeting the API's bare error, and a signed-in member confirms once more.
 */
export function AccountDeletion({ account, onNavigate }) {
  // Another link can open while this page is showing: follow the address.
  const linkToken = deletionTokenFromHash(
    useSyncExternalStore(subscribeToHash, currentHash),
  );
  // After a failed attempt the token leaves the address (and history) but is
  // kept here, in memory only, so "try again" still works.
  const [heldToken, setHeldToken] = useState(null);
  const [spent, setSpent] = useState(false);
  const [working, setWorking] = useState(false);
  const [error, setError] = useState("");
  const token = linkToken ?? heldToken;
  const title = "Finish deleting your account";

  if (spent && !linkToken)
    return (
      <Page eyebrow="FORMA · ACCOUNT" title="This link can no longer be used">
        <p role="alert">{error}</p>
        <p>Nothing has been deleted.</p>
        <div className="public-page-actions">
          <Button variant="lime" onClick={() => onNavigate("account")}>
            Go to Account
          </Button>
        </div>
      </Page>
    );

  if (GUEST_BUILD)
    return (
      <Page eyebrow="FORMA · ACCOUNT" title={title}>
        <p>
          Accounts are not available in this version of FORMA. Open the link on
          the FORMA website instead.
        </p>
      </Page>
    );
  if (!token)
    return (
      <Page eyebrow="FORMA · ACCOUNT" title="This deletion link is incomplete">
        <p>
          Open the link from your most recent deletion email again, or copy the
          whole address into your browser. To start over, request a new email
          from Account, then Privacy.
        </p>
        <div className="public-page-actions">
          <Button variant="lime" onClick={() => onNavigate("account")}>
            Go to Account
          </Button>
        </div>
      </Page>
    );
  if (account.status === "loading")
    return <Loading label="Checking your account session…" />;
  if (account.status === "error")
    return (
      <Page eyebrow="FORMA · ACCOUNT" title={title}>
        <p role="alert">
          FORMA could not check whether this browser is signed in. Nothing has
          been deleted. Check your connection and try again.
        </p>
        <div className="public-page-actions">
          <Button variant="lime" onClick={() => account.refresh()}>
            Try again
          </Button>
        </div>
      </Page>
    );
  if (account.status !== "authenticated")
    return (
      <Page
        eyebrow="FORMA · ACCOUNT"
        title="Sign in to finish deleting your account"
        summary="Nothing has been deleted yet. For your security, this link works only in a browser that is signed in to the account it was sent to."
      >
        <ol>
          <li>Sign in to FORMA in this browser.</li>
          <li>
            Come back to this page with your browser’s Back button, or open the
            link in the email again.
          </li>
          <li>Confirm the deletion.</li>
        </ol>
        <p>
          The link stops working one hour after the email was sent. Using the
          FORMA iPhone app? You can finish there instead: open You, then
          Account, then Privacy &amp; account, choose Finish deletion from email
          and paste the link.
        </p>
        <div className="public-page-actions">
          <Button variant="lime" onClick={() => onNavigate("account")}>
            Sign in
          </Button>
        </div>
      </Page>
    );

  async function confirm() {
    if (working) return;
    setWorking(true);
    setError("");
    try {
      await account.confirmAccountDeletion(token);
      // Replace the history entry so Back cannot reopen the spent link, then
      // let the session check notice the account has gone.
      window.location.replace("#account-deleted");
      await account.refresh();
    } catch (failure) {
      const outcome = deletionFailureOutcome(failure);
      // A member who must sign in again comes back with Back, so the link
      // stays for that one case; otherwise it leaves history now.
      if (outcome !== "sign-in") forgetDeletionToken();
      setHeldToken(outcome === "retry" ? token : null);
      setSpent(outcome === "spent");
      setError(deletionFailureMessage(failure));
      setWorking(false);
    }
  }

  function keepAccount() {
    forgetDeletionToken();
    setHeldToken(null);
    onNavigate("account");
  }

  return (
    <Page
      eyebrow="FORMA · ACCOUNT"
      title="Delete your FORMA account?"
      summary={`Signed in as ${account.user?.email || "this account"}. This is permanent and cannot be undone.`}
    >
      <h2>What will be deleted</h2>
      <ul>
        {deletedItems.map((item) => (
          <li key={item}>{item}</li>
        ))}
      </ul>
      <p>
        Copies inside encrypted backups are deleted within 35 days. Training
        kept in this browser without an account is not affected.
      </p>
      {error && (
        <p className="public-page-error" role="alert">
          {error}
        </p>
      )}
      <div className="public-page-actions">
        <Button
          variant="danger-solid"
          loading={working}
          disabled={working}
          onClick={confirm}
        >
          Permanently delete account
        </Button>
        <Button disabled={working} onClick={keepAccount}>
          Keep my account
        </Button>
      </div>
    </Page>
  );
}
