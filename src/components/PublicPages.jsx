import {
  useCallback,
  useEffect,
  useLayoutEffect,
  useState,
  useSyncExternalStore,
} from "react";
import { Mail } from "lucide-react";
import { Button } from "./UI";
import Loading from "./Loading.jsx";
import {
  deletionFailureMessage,
  deletionFailureOutcome,
  deletionOutcomeUnknown,
  deletionTokenFromHash,
  forgetDeletionToken,
} from "../account/deletionLink.js";
import { pageFromHash } from "../publicPages.js";
import { supportContact } from "../supportContact.js";
import "../public-pages.css";

const GUEST_BUILD = import.meta.env.VITE_ACCOUNT_MODE === "guest";

const deletedItems = [
  "Your account: name, email address and password",
  "Every signed-in browser and device, and two-step verification",
  "Your cloud routines, workouts, history and weekly goal",
  "Your coach tokens",
];

// What deleting the account leaves alone (App Review 5.1.1(v): say plainly
// what stays). Same list in the Privacy Policy and the iPhone app.
const keptItems = [
  "Backup files you already exported or downloaded",
  "Workouts your Apple Watch already saved to Apple Health: delete them in the Health app on your iPhone if you want them gone",
  "Training kept in this browser without an account",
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
          <a
            className="support-email"
            href={`mailto:${email}?subject=FORMA%20support`}
          >
            <Mail size={19} aria-hidden="true" /> Email FORMA support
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
      <p className="support-privacy-note">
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
      <h2 className="deletion-scope">What was removed</h2>
      <ul>
        {deletedItems.map((item) => (
          <li key={item}>{item}</li>
        ))}
      </ul>
      <p>
        Copies inside encrypted backups are deleted when those backups expire,
        within 35 days.
      </p>
      <h2 className="deletion-retained">What was not deleted</h2>
      <ul>
        {keptItems.map((item) => (
          <li key={item}>{item}</li>
        ))}
      </ul>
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

// Held token and outcome can survive a sign-out on this route, because App
// remounts the workspace. They belong to the member who took in the link.
// A pending reply belongs to its specific mounted confirmation.
// `seen` is the last link token this page took in, so a remount (or a newer
// link) is told apart from the same link coming back.
const deletionMemory = {
  memberId: null,
  token: null,
  unconfirmed: false,
  seen: null,
  attempt: null,
};
function forgetDeletionMemory() {
  deletionMemory.memberId = null;
  deletionMemory.token = null;
  deletionMemory.unconfirmed = false;
  deletionMemory.seen = null;
  deletionMemory.attempt = null;
}

function forgetSupersededAttempt(token) {
  const attempt = deletionMemory.attempt;
  if (!attempt || !token || attempt.token === token) return false;
  deletionMemory.attempt = null;
  return true;
}

function ownsDeletionAttempt(attempt) {
  const { hash } = window.location;
  const link = deletionTokenFromHash(hash);
  return (
    deletionMemory.attempt === attempt &&
    deletionMemory.memberId === attempt.memberId &&
    pageFromHash(hash) === "delete-account" &&
    (!link || link === attempt.token)
  );
}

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
  const memberId = account.status === "authenticated" ? account.user?.id : null;
  const canReadHeldLink = !memberId || memberId === deletionMemory.memberId;
  const [visit] = useState(() => Symbol());
  // Once a signed-in member sees the confirmation, the token leaves the
  // address (and history) and is kept here, in memory only, so "try again"
  // still works and no way off the page leaves it behind.
  const [heldToken, setHeldTokenState] = useState(() =>
    canReadHeldLink ? deletionMemory.token : null,
  );
  const [spent, setSpent] = useState(false);
  const [working, setWorking] = useState(false);
  const [error, setError] = useState("");
  // An attempt from this page got no definite answer: the account may have
  // been deleted, so no screen may say it was not.
  const [heldUnconfirmed, setUnconfirmedState] = useState(
    () => canReadHeldLink && deletionMemory.unconfirmed,
  );
  const setHeldToken = useCallback((value) => {
    deletionMemory.token = value;
    setHeldTokenState(value);
  }, []);
  const setUnconfirmed = useCallback((value) => {
    deletionMemory.unconfirmed = value;
    setUnconfirmedState(value);
  }, []);
  const token = linkToken ?? (canReadHeldLink ? heldToken : null);
  const unconfirmed = canReadHeldLink && heldUnconfirmed;
  const title = "Finish deleting your account";
  const signedOut =
    account.status !== "authenticated" &&
    account.status !== "loading" &&
    account.status !== "error";

  useLayoutEffect(() => {
    if (
      memberId &&
      deletionMemory.memberId &&
      deletionMemory.memberId !== memberId
    )
      forgetDeletionMemory();
    // Cleanup runs during the account remount, before an old reply can act on
    // the replacement confirmation at the same scrubbed address.
    return () => {
      if (deletionMemory.attempt?.visit === visit)
        deletionMemory.attempt = null;
    };
  }, [memberId, visit]);

  useEffect(() => {
    if (!linkToken) return;
    if (linkToken !== deletionMemory.seen) {
      // A newer emailed link opened in this tab: drop the last link's message.
      // An unknown outcome stays: if an earlier attempt may have deleted the
      // account, no later link can show that it did not (RA3-01).
      deletionMemory.seen = linkToken;
      setError("");
      setSpent(false);
    }
    if (forgetSupersededAttempt(linkToken)) setWorking(false);
    // Signed out, the link stays so the member can sign in and come back
    // with Back. Signed in, it moves to memory now, before any way off.
    if (GUEST_BUILD || !memberId) return;
    deletionMemory.memberId = memberId;
    setHeldToken(linkToken);
    forgetDeletionToken();
  }, [linkToken, memberId, setHeldToken]);

  // Leaving the page (app navigation, Back) drops what it held. This acts
  // on the address change itself, not on React unmounting the page: React
  // renders a hashchange in a later task, so a quick return (Back right after
  // leaving) can land before that render, and the page would never unmount
  // and would still hold the token.
  useEffect(() => {
    const followLocation = (event) => {
      // Use the event's destination so a quick Back cannot hide a departure
      // or a newer link from an attempt whose response is still pending.
      const hash = event?.newURL
        ? new URL(event.newURL).hash
        : window.location.hash;
      if (pageFromHash(hash) === "delete-account") {
        if (forgetSupersededAttempt(deletionTokenFromHash(hash)))
          setWorking(false);
        return;
      }
      forgetDeletionMemory();
      setHeldTokenState(null);
      setUnconfirmedState(false);
      setSpent(false);
      setError("");
      setWorking(false);
    };
    window.addEventListener("hashchange", followLocation);
    window.addEventListener("popstate", followLocation);
    return () => {
      window.removeEventListener("hashchange", followLocation);
      window.removeEventListener("popstate", followLocation);
      followLocation();
    };
  }, []);

  if (spent && !linkToken)
    return (
      <Page eyebrow="FORMA · ACCOUNT" title="This link can no longer be used">
        <p role="alert">{error}</p>
        {/* An earlier attempt from this page may still have deleted the
            account (lost reply), so only a known outcome may say this (R4-01). */}
        {!unconfirmed && <p>Nothing has been deleted.</p>}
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
  if (unconfirmed && signedOut)
    return (
      <Page
        eyebrow="FORMA · ACCOUNT"
        title="FORMA couldn’t confirm the deletion"
        summary="Your account may have been deleted, but FORMA didn’t confirm it, and this browser is no longer signed in."
      >
        <p>
          Sign in to check. If your account still exists, open the link from
          your most recent deletion email again to finish, or request a new
          email from Account, then Privacy.
        </p>
        <div className="public-page-actions">
          <Button variant="lime" onClick={() => onNavigate("account")}>
            Sign in
          </Button>
        </div>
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
          {unconfirmed
            ? "FORMA could not check whether this browser is signed in, so this page can’t tell yet whether your account was deleted. Check your connection and try again."
            : "FORMA could not check whether this browser is signed in. Check your connection and try again."}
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
        summary="For your security, this link works only in a browser that is signed in to the account it was sent to."
      >
        <ol>
          <li>Sign in to FORMA in this browser.</li>
          <li>
            {linkToken
              ? "Come back to this page with your browser’s Back button, or open the link in the email again."
              : "Open the link in the email again after signing in."}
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
    if (working || !memberId || !token) return;
    const attempt = { token, memberId, visit };
    deletionMemory.memberId = memberId;
    deletionMemory.attempt = attempt;
    setWorking(true);
    setError("");
    try {
      await account.confirmAccountDeletion(token);
    } catch (failure) {
      if (!ownsDeletionAttempt(attempt)) return;
      deletionMemory.attempt = null;
      const outcome = deletionFailureOutcome(failure);
      const unknown = outcome === "retry" && deletionOutcomeUnknown(failure);
      forgetDeletionToken();
      setHeldToken(outcome === "spent" ? null : token);
      setSpent(outcome === "spent");
      if (unknown) setUnconfirmed(true);
      setError(deletionFailureMessage(failure, { unconfirmed }));
      setWorking(false);
      return;
    }
    if (ownsDeletionAttempt(attempt)) {
      deletionMemory.attempt = null;
      // Replace only the history entry that owned this confirmation.
      window.location.replace("#account-deleted");
    }
    // The server can delete the account even after the member leaves this page.
    await account.refresh();
  }

  function keepAccount() {
    forgetDeletionMemory();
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
      <h2 className="deletion-scope">What will be deleted</h2>
      <ul>
        {deletedItems.map((item) => (
          <li key={item}>{item}</li>
        ))}
      </ul>
      <p>Copies inside encrypted backups are deleted within 35 days.</p>
      <h2 className="deletion-retained">What will not be deleted</h2>
      <ul>
        {keptItems.map((item) => (
          <li key={item}>{item}</li>
        ))}
      </ul>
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
