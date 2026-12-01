import { useEffect, useMemo, useRef, useState } from "react";
import {
  Activity,
  ArrowDownToLine,
  ArrowLeft,
  ArrowRight,
  BadgeCheck,
  Bot,
  CalendarDays,
  Check,
  ChevronRight,
  CircleHelp,
  Cloud,
  Download,
  Dumbbell,
  KeyRound,
  LockKeyhole,
  Mail,
  RefreshCw,
  Shield,
  ShieldCheck,
  Smartphone,
  UserRound,
  Users,
  X,
} from "lucide-react";
import { dateKey, exerciseById, TIME_ZONE, weekDates } from "../data";
import { readBackupFile } from "../storage";
import { BrandSymbol } from "./BrandMark";
import Loading, { LoadingGlyph } from "./Loading";
import { Button, Modal } from "./UI";
import "../account.css";
import {
  confirmUnsyncedSignOut,
  UNSYNCED_SIGN_OUT,
} from "../account/signOutGuard.js";

function BusyButton({ loading = false, children, ...props }) {
  return (
    <button {...props} aria-busy={loading || undefined}>
      {loading && <LoadingGlyph />}
      {children}
    </button>
  );
}

const sections = [
  ["overview", "Overview", Activity],
  ["profile", "Profile", UserRound],
  ["security", "Security", Shield],
  ["training", "Training data", Dumbbell],
  ["privacy", "Privacy", LockKeyhole],
];

const initials = (name = "") =>
  name
    .trim()
    .split(/\s+/)
    .filter(Boolean)
    .slice(0, 2)
    .map((word) => word[0].toUpperCase())
    .join("") || "F";
const dateLabel = (value) =>
  value
    ? new Intl.DateTimeFormat(undefined, {
        timeZone: TIME_ZONE,
        month: "long",
        day: "numeric",
        year: "numeric",
      }).format(new Date(value))
    : "Not available";
const getMetric = (workspace, key) => workspace?.data?.[key] ?? [];
// Show library messages only when short and human-readable; schema errors can
// be megabytes of JSON and reveal nothing useful to the member.
const safeError = (error, fallback) => {
  const message = error?.message;
  if (!message || error?.name === "ZodError" || message.length > 200)
    return fallback;
  return message;
};

function AuthView({ account, notify, onNavigate }) {
  const [token] = useState(() =>
    new URLSearchParams(window.location.search).get("token"),
  );
  useEffect(() => {
    // Keep the single-use reset token out of history, reloads and Referer.
    if (!token) return;
    const url = new URL(window.location.href);
    url.searchParams.delete("token");
    window.history.replaceState(window.history.state, "", url.href);
  }, [token]);
  const [mode, setMode] = useState(token ? "reset" : "signin");
  const authTitle = useRef(null);
  const previousMode = useRef(mode);
  useEffect(() => {
    if (previousMode.current === mode) return;
    previousMode.current = mode;
    // The route stays the same when its form changes; move focus into that form.
    authTitle.current?.focus({ preventScroll: true });
    authTitle.current?.scrollIntoView({ behavior: "instant", block: "center" });
  }, [mode]);
  const [name, setName] = useState("");
  const [email, setEmail] = useState("");
  const [password, setPassword] = useState("");
  const [newPassword, setNewPassword] = useState("");
  const [mfaLoginCode, setMfaLoginCode] = useState("");
  const [useRecoveryCode, setUseRecoveryCode] = useState(false);
  const [busy, setBusy] = useState(false);
  const [busyAction, setBusyAction] = useState(null);
  const [message, setMessage] = useState("");
  const [error, setError] = useState("");

  async function submit(event) {
    event.preventDefault();
    if (busy) return;
    setError("");
    setMessage("");
    setBusy(true);
    setBusyAction("submit");
    try {
      if (mode === "signup") {
        await account.signUp({
          name: name.trim(),
          email: email.trim(),
          password,
        });
        setMessage(
          "Your account is ready. Check your inbox for the verification link before signing in.",
        );
        setMode("signin");
      } else if (mode === "signin") {
        const result = await account.signIn({ email: email.trim(), password });
        if (result?.twoFactorRedirect) setMode("mfa");
        else notify?.("You’re signed in. Your training space is ready.");
      } else if (mode === "mfa") {
        if (useRecoveryCode) {
          await account.verifySignInBackupCode({ code: mfaLoginCode });
        } else {
          await account.verifySignInMFA({ code: mfaLoginCode });
        }
        notify?.("You’re signed in. Your training space is ready.");
      } else if (mode === "forgot") {
        await account.requestPasswordReset(email.trim());
        setMessage(
          "If an account uses this address, a reset link is on its way.",
        );
      } else if (mode === "reset") {
        await account.resetPassword({ token, newPassword });
        setMessage("Password updated. You can sign in with your new password.");
        setPassword("");
        setNewPassword("");
        setMode("signin");
      }
    } catch (cause) {
      setError(safeError(cause, "That request didn’t go through. Try again."));
    } finally {
      setBusy(false);
      setBusyAction(null);
    }
  }

  const titles = {
    signin: "Welcome back",
    signup: "Create your account",
    forgot: "Reset your password",
    reset: "Choose a new password",
    mfa: "One more step",
  };
  const subtitles = {
    signin: "Pick up where your training left off.",
    signup: "One account for your routines, sessions and progress.",
    forgot: "Get a secure reset link if this address is registered.",
    reset: "Use a fresh passphrase you have not used here before.",
    mfa: "Enter a code from your authenticator app, or use a recovery code.",
  };

  return (
    <div className="account-auth-layout">
      <aside className="account-auth-aside">
        <span className="account-kicker">
          <span className="account-dot" /> YOUR TRAINING, IN ONE PLACE
        </span>
        <h2>
          Show up.
          <br />
          <em>Build on it.</em>
        </h2>
        <p>
          Your routines and training history stay with your account, ready
          wherever you train.
        </p>
        <div className="account-auth-emblem" aria-hidden="true">
          <BrandSymbol />
        </div>
      </aside>
      <section className="account-auth-card" aria-labelledby="auth-title">
        <div className="account-kicker">FORMA MEMBER ACCESS</div>
        <h1 id="auth-title" ref={authTitle} tabIndex={-1}>
          {titles[mode]}
        </h1>
        <p className="account-lede">{subtitles[mode]}</p>
        {account.status === "error" && (
          <p className="account-alert" role="alert">
            {typeof account.error === "string"
              ? account.error
              : safeError(
                  account.error,
                  "Account service is temporarily unavailable.",
                )}
          </p>
        )}
        {error && (
          <p className="account-alert" role="alert">
            {error}
          </p>
        )}
        {message && (
          <p className="account-success" role="status">
            {message}
          </p>
        )}
        {mode === "signin" &&
          (!account.user || account.user.emailVerified === false) && (
            <div className="account-verify-note">
              <span>Need a verification link?</span>
              <BusyButton
                type="button"
                className="account-text-button"
                disabled={busy || !email.trim()}
                loading={busy && busyAction === "verification"}
                onClick={async () => {
                  if (!email.trim()) return;
                  setBusy(true);
                  setBusyAction("verification");
                  setError("");
                  try {
                    await account.sendVerificationEmail({
                      email: email.trim(),
                    });
                    setMessage(
                      "If this address needs verification, a link is on its way.",
                    );
                  } catch (cause) {
                    setError(
                      safeError(cause, "The verification email wasn’t sent."),
                    );
                  } finally {
                    setBusy(false);
                    setBusyAction(null);
                  }
                }}
              >
                Resend verification
              </BusyButton>
            </div>
          )}
        <form className="account-form" onSubmit={submit}>
          {mode === "signup" && (
            <label>
              Display name
              <input
                autoComplete="name"
                required
                maxLength={50}
                value={name}
                onChange={(event) => setName(event.target.value)}
              />
            </label>
          )}
          {mode !== "reset" && mode !== "mfa" && (
            <label>
              Email address
              <input
                type="email"
                autoComplete="email"
                required
                value={email}
                onChange={(event) => setEmail(event.target.value)}
              />
            </label>
          )}
          {(mode === "signin" || mode === "signup") && (
            <label>
              Password
              <input
                type="password"
                autoComplete={
                  mode === "signin" ? "current-password" : "new-password"
                }
                required
                minLength={mode === "signup" ? 15 : undefined}
                value={password}
                onChange={(event) => setPassword(event.target.value)}
              />
              <small>
                {mode === "signup"
                  ? "Use at least 15 characters. Long passphrases work well."
                  : ""}
              </small>
            </label>
          )}
          {mode === "reset" && (
            <label>
              New password
              <input
                type="password"
                autoComplete="new-password"
                required
                minLength={15}
                value={newPassword}
                onChange={(event) => setNewPassword(event.target.value)}
              />
              <small>Use at least 15 characters.</small>
            </label>
          )}
          {mode === "mfa" && (
            <>
              <label>
                {useRecoveryCode ? "Recovery code" : "Authenticator code"}
                <input
                  autoComplete={useRecoveryCode ? "off" : "one-time-code"}
                  inputMode={useRecoveryCode ? "text" : "numeric"}
                  required
                  value={mfaLoginCode}
                  onChange={(event) => setMfaLoginCode(event.target.value)}
                />
              </label>
              <button
                type="button"
                className="account-text-button"
                onClick={() => {
                  setUseRecoveryCode((value) => !value);
                  setMfaLoginCode("");
                }}
              >
                Use {useRecoveryCode ? "authenticator code" : "recovery code"}
              </button>
            </>
          )}
          {mode === "signup" && (
            <label className="account-consent">
              <input type="checkbox" required />
              <span>
                I am 16 or older (or 13 to 15 with a parent or guardian’s
                permission), I agree to the{" "}
                <a href="/#terms" target="_blank" rel="noopener">
                  Terms of Use
                </a>
                , and I have read the{" "}
                <a href="/#privacy" target="_blank" rel="noopener">
                  Privacy Policy
                </a>
                .
              </span>
            </label>
          )}
          {mode === "signup" && (
            <label className="account-consent">
              <input type="checkbox" required />
              <span>
                I consent to FORMA storing my workout records, which may include
                health-related information, to provide my account.
              </span>
            </label>
          )}
          {mode === "signup" && (
            <p className="account-collection-notice">
              We collect your name, email address and workout data to run your
              account and send essential account emails; without them we cannot
              create an account. Our providers Cloudflare and DigitalOcean
              process it, including outside Australia (mainly the United
              States). The{" "}
              <a href="/#privacy" target="_blank" rel="noopener">
                Privacy Policy
              </a>{" "}
              explains how to access or correct your information and how to
              complain.
            </p>
          )}
          <BusyButton
            className="account-primary"
            type="submit"
            disabled={busy || account.status === "loading"}
            loading={
              (busy && busyAction === "submit") || account.status === "loading"
            }
          >
            {mode === "signup"
              ? "Create account"
              : mode === "signin"
                ? "Sign in"
                : mode === "forgot"
                  ? "Send reset link"
                  : mode === "mfa"
                    ? "Verify and sign in"
                    : "Update password"}
            <ArrowRight size={17} />
          </BusyButton>
        </form>
        <div className="account-auth-links">
          {mode === "signin" && (
            <>
              <button
                type="button"
                className="account-text-button"
                onClick={() => {
                  setMode("forgot");
                  setError("");
                  setMessage("");
                }}
              >
                Forgot password?
              </button>
              <button
                type="button"
                className="account-link-wide"
                onClick={() => {
                  setMode("signup");
                  setError("");
                  setMessage("");
                }}
              >
                New to FORMA? <strong>Create account</strong>
              </button>
            </>
          )}
          {mode === "signup" && (
            <button
              type="button"
              className="account-link-wide"
              onClick={() => {
                setMode("signin");
                setError("");
              }}
            >
              Already have an account? <strong>Sign in</strong>
            </button>
          )}
          {(mode === "forgot" || mode === "reset" || mode === "mfa") && (
            <button
              type="button"
              className="account-link-wide"
              onClick={() => {
                setMode("signin");
                setError("");
                setMessage("");
              }}
            >
              <ArrowLeft size={15} /> Back to sign in
            </button>
          )}
        </div>
        <div className="account-guest-note">
          <CircleHelp size={15} />{" "}
          <span>You can continue exploring as a guest.</span>
          <button
            type="button"
            className="account-text-button"
            onClick={() => onNavigate?.("overview")}
          >
            Continue as guest <ArrowRight size={14} />
          </button>
        </div>
      </section>
    </div>
  );
}

function SummaryCard({ icon: Icon, label, value, detail }) {
  return (
    <article className="account-summary-card">
      <span className="account-summary-icon">
        <Icon size={19} />
      </span>
      <span className="account-summary-label">{label}</span>
      <strong>{value}</strong>
      <small>{detail}</small>
    </article>
  );
}

export default function Account({
  account,
  workspace,
  legacy,
  onNavigate,
  notify,
}) {
  const [section, setSection] = useState("overview");
  const [name, setName] = useState("");
  const [goal, setGoal] = useState(3);
  const [email, setEmail] = useState("");
  const [profileBusy, setProfileBusy] = useState(false);
  const [profileAction, setProfileAction] = useState(null);
  const [profileMessage, setProfileMessage] = useState("");
  const [profileError, setProfileError] = useState("");
  const savedProfile = useRef(null);
  const profileEditGeneration = useRef(0);
  const [passwordFields, setPasswordFields] = useState({
    current: "",
    next: "",
    confirm: "",
  });
  const [passwordMessage, setPasswordMessage] = useState("");
  const [passwordError, setPasswordError] = useState("");
  const [passwordBusy, setPasswordBusy] = useState(false);
  const [sessions, setSessions] = useState([]);
  const [sessionsBusy, setSessionsBusy] = useState(false);
  const [sessionError, setSessionError] = useState("");
  const [sessionAction, setSessionAction] = useState(null);
  // Step-up for removing other sessions, or minting a coach token, after an
  // older sign-in. `action` is "others", "coach" or one session reference.
  const [stepUp, setStepUp] = useState(null);
  const [stepUpPassword, setStepUpPassword] = useState("");
  const [stepUpCode, setStepUpCode] = useState("");
  const [stepUpError, setStepUpError] = useState("");
  const [stepUpBusy, setStepUpBusy] = useState(false);
  const stepUpField = useRef(null);
  const [signOutBusy, setSignOutBusy] = useState(false);
  const [coachTokens, setCoachTokens] = useState([]);
  const [coachBusy, setCoachBusy] = useState(false);
  const [coachError, setCoachError] = useState("");
  const [coachLabel, setCoachLabel] = useState("");
  const [coachScope, setCoachScope] = useState("read");
  const [coachAction, setCoachAction] = useState(null);
  // Every coach token, read-only or full, is created only after the member
  // confirms in a dialog what it shares with a third-party tool (App Review
  // 5.1.2(i); the iPhone app asks the same question). Holds the
  // { label, scope } frozen at submit while the dialog is open.
  const [confirmCoach, setConfirmCoach] = useState(null);
  // The name and access fields stay as submitted while that request is
  // being confirmed, so the form always shows what will be created.
  const coachRequestOpen = !!confirmCoach || stepUp?.action === "coach";
  // The plaintext token exists only here, until the member dismisses it.
  const [issuedCoachToken, setIssuedCoachToken] = useState(null);
  const [coachCopied, setCoachCopied] = useState(false);
  const issuedTokenPanel = useRef(null);
  // "It will not be shown again" must hold: leaving Security drops the secret.
  useEffect(() => {
    if (section !== "security") {
      setIssuedCoachToken(null);
      setCoachCopied(false);
    }
  }, [section]);
  useEffect(() => {
    if (issuedCoachToken?.token) issuedTokenPanel.current?.focus();
  }, [issuedCoachToken]);
  const [mfaPassword, setMfaPassword] = useState("");
  const [mfaCode, setMfaCode] = useState("");
  const [mfaEnrollment, setMfaEnrollment] = useState(null);
  const [recoveryCodes, setRecoveryCodes] = useState([]);
  const [recoveryPassword, setRecoveryPassword] = useState("");
  const [recoveryFormOpen, setRecoveryFormOpen] = useState(false);
  const [mfaDisablePassword, setMfaDisablePassword] = useState("");
  const [mfaDisableFormOpen, setMfaDisableFormOpen] = useState(false);
  const [mfaBusy, setMfaBusy] = useState(false);
  const [mfaMessage, setMfaMessage] = useState("");
  const [mfaError, setMfaError] = useState("");
  const [reauthPassword, setReauthPassword] = useState("");
  const [deletePhrase, setDeletePhrase] = useState("");
  const [deleteOpen, setDeleteOpen] = useState(false);
  const [deleteBusy, setDeleteBusy] = useState(false);
  const [dataMessage, setDataMessage] = useState("");
  const [dataError, setDataError] = useState("");
  const [syncError, setSyncError] = useState("");
  const [syncBusy, setSyncBusy] = useState(false);
  const [conflictAck, setConflictAck] = useState(false);
  const [importDraft, setImportDraft] = useState(null);
  const importSequence = useRef(0);
  const [importAck, setImportAck] = useState(false);
  const [importBusy, setImportBusy] = useState(false);
  const [cloudBackupReady, setCloudBackupReady] = useState(false);
  // The cloud revision captured by the safety export; import is pinned to it.
  const [exportedRevision, setExportedRevision] = useState(null);
  const [legacyImported, setLegacyImported] = useState(false);

  useEffect(() => {
    if (stepUp) stepUpField.current?.focus();
  }, [stepUp]);

  function sessionErrorText(cause, fallback) {
    if (cause?.code === "invalid_password") return "That password isn’t right.";
    if (cause?.code === "invalid_code")
      return "That code didn’t work. Enter the current 6-digit code from your authenticator app.";
    if (cause?.code === "session_not_found")
      return "That device was already signed out.";
    return safeError(cause, fallback);
  }

  // `action` is "others" or the reference of one session to revoke.
  async function endSessions(action, confirmation) {
    if (action === "others") {
      await account.signOutOthers(confirmation);
      setSessions((items) => items.filter((item) => item.current));
      notify?.("Other devices were signed out.");
    } else {
      await account.revokeSession({ id: action, ...confirmation });
      setSessions((items) => items.filter((item) => item.id !== action));
      notify?.("That device was signed out.");
    }
  }

  async function startSessionAction(action, fallback) {
    if (sessionAction) return;
    setSessionAction(action);
    setSessionError("");
    try {
      await endSessions(action);
    } catch (cause) {
      if (cause?.code === "reauthentication_required") {
        setStepUpPassword("");
        setStepUpCode("");
        setStepUpError("");
        setStepUp({ action, twoFactor: cause.twoFactor });
      } else setSessionError(sessionErrorText(cause, fallback));
    } finally {
      setSessionAction(null);
    }
  }

  function closeStepUp() {
    setStepUp(null);
    setStepUpPassword("");
    setStepUpCode("");
    setStepUpError("");
  }

  async function confirmStepUp(event) {
    event.preventDefault();
    if (!stepUp || stepUpBusy) return;
    setStepUpBusy(true);
    setStepUpError("");
    const confirmation = {
      password: stepUpPassword,
      ...(stepUp.twoFactor ? { code: stepUpCode.trim() } : {}),
    };
    try {
      // The request frozen at submit: changing the form meanwhile cannot
      // turn a confirmed (or read-only) request into another one.
      if (stepUp.action === "coach")
        await issueCoachToken(stepUp.request, confirmation);
      else await endSessions(stepUp.action, confirmation);
      closeStepUp();
    } catch (cause) {
      setStepUpError(
        stepUp.action === "coach"
          ? coachErrorText(cause)
          : sessionErrorText(cause, "Those sessions could not be signed out."),
      );
    } finally {
      setStepUpBusy(false);
    }
  }

  const userId = account.user?.id;
  const userName = account.user?.name;
  const userEmail = account.user?.email;
  const workspaceName = workspace?.data?.profile?.name;
  const profileGoal = workspace?.data?.profile?.goal;
  const listSessions = account.listSessions;
  async function refreshSessions() {
    if (!listSessions) return;
    setSessionsBusy(true);
    setSessionError("");
    try {
      setSessions((await listSessions()) || []);
    } catch (cause) {
      setSessionError(safeError(cause, "Active sessions could not be loaded."));
    } finally {
      setSessionsBusy(false);
    }
  }
  useEffect(() => {
    if (!userId) return;
    const storedGoal = Number(profileGoal);
    const next = {
      owner: userId,
      name: workspaceName || userName || "",
      email: userEmail || "",
      goal: storedGoal >= 1 && storedGoal <= 7 ? storedGoal : 3,
    };
    const previous = savedProfile.current;
    const changedOwner = previous?.owner !== userId;
    // Acknowledgements and background reads advance saved values without
    // replacing text the member has edited since that saved version.
    setName((draft) =>
      changedOwner || draft === previous.name ? next.name : draft,
    );
    setEmail((draft) =>
      changedOwner || draft === previous.email ? next.email : draft,
    );
    setGoal((draft) =>
      changedOwner || draft === previous.goal ? next.goal : draft,
    );
    savedProfile.current = next;
  }, [userId, userName, userEmail, workspaceName, profileGoal]);
  useEffect(() => {
    if (section !== "security" || !userId || !listSessions) return;
    let current = true;
    setSessionsBusy(true);
    listSessions()
      .then((items) => {
        if (current) setSessions(items || []);
      })
      .catch((cause) => {
        if (current)
          setSessionError(
            safeError(cause, "Active sessions could not be loaded."),
          );
      })
      .finally(() => {
        if (current) setSessionsBusy(false);
      });
    return () => {
      current = false;
    };
  }, [section, userId, listSessions]);
  const listCoachTokens = account.listCoachTokens;
  useEffect(() => {
    if (section !== "security" || !userId || !listCoachTokens) return;
    let current = true;
    setCoachBusy(true);
    listCoachTokens()
      .then((items) => {
        if (current) setCoachTokens(Array.isArray(items) ? items : []);
      })
      .catch((cause) => {
        if (current)
          setCoachError(safeError(cause, "Coach access could not be loaded."));
      })
      .finally(() => {
        if (current) setCoachBusy(false);
      });
    return () => {
      current = false;
    };
  }, [section, userId, listCoachTokens]);

  function coachErrorText(cause) {
    if (cause?.code === "token_limit")
      return "You already have the maximum number of coach tokens. Revoke one first.";
    if (cause?.code === "invalid_label")
      return "Use a short plain-text name of up to 60 characters.";
    return sessionErrorText(cause, "The coach token could not be created.");
  }

  // Throws on failure. `request` is the { label, scope } taken at submit;
  // `confirmation` is the step-up { password, code }.
  async function issueCoachToken(request, confirmation = {}) {
    const issued = await account.createCoachToken({
      label: request.label,
      scope: request.scope,
      ...confirmation,
    });
    setIssuedCoachToken(issued);
    setCoachLabel("");
    setCoachScope("read");
    if (issued?.record) setCoachTokens((items) => [issued.record, ...items]);
  }

  function createCoachToken(event) {
    event.preventDefault();
    if (coachAction || stepUp || confirmCoach) return;
    // Freeze what was chosen: the dialog and any step-up act on this request,
    // never on the live form. Nothing is minted until the dialog's confirm.
    setConfirmCoach({ label: coachLabel, scope: coachScope });
  }

  async function mintCoachToken(request) {
    if (coachAction || stepUp) return;
    setCoachAction("create");
    setCoachError("");
    setCoachCopied(false);
    try {
      await issueCoachToken(request);
    } catch (cause) {
      // An older sign-in confirms the password here instead of signing out.
      if (cause?.code === "reauthentication_required") {
        setStepUpPassword("");
        setStepUpCode("");
        setStepUpError("");
        setStepUp({ action: "coach", twoFactor: cause.twoFactor, request });
      } else setCoachError(coachErrorText(cause));
    } finally {
      setCoachAction(null);
    }
  }

  async function revokeCoachToken(id) {
    if (coachAction) return;
    setCoachAction(id);
    setCoachError("");
    try {
      await account.revokeCoachToken({ id });
      setCoachTokens((items) => items.filter((item) => item.id !== id));
      if (issuedCoachToken?.record?.id === id) setIssuedCoachToken(null);
    } catch (cause) {
      setCoachError(safeError(cause, "The coach token could not be revoked."));
    } finally {
      setCoachAction(null);
    }
  }

  async function copyCoachToken() {
    if (!issuedCoachToken?.token) return;
    try {
      await navigator.clipboard.writeText(issuedCoachToken.token);
      setCoachCopied(true);
    } catch {
      setCoachError("Copy failed. Select the token and copy it manually.");
    }
  }

  const data = workspace?.data || {};
  const storedGoal = Number(data.profile?.goal);
  const workspaceGoal = storedGoal >= 1 && storedGoal <= 7 ? storedGoal : 3;
  const routines = getMetric(workspace, "routines");
  const history = getMetric(workspace, "history");
  const recent = history
    .slice()
    .sort(
      (a, b) =>
        new Date(b.date || b.startedAt || 0) -
        new Date(a.date || a.startedAt || 0),
    )
    .slice(0, 3);
  const monday = dateKey(weekDates()[0]);
  const now = Date.now();
  const weeklySessions = history.filter((session) => {
    const date = new Date(session.date || session.startedAt || 0);
    return dateKey(date) >= monday && date.getTime() <= now;
  }).length;
  const records = useMemo(() => {
    const best = new Map();
    history.forEach((session) =>
      (session.exercises || []).forEach((exercise) =>
        (exercise.sets || []).forEach((set) => {
          if (
            !set.done ||
            set.durationSeconds !== undefined ||
            set.distanceMeters !== undefined
          )
            return;
          const weight = Number(set.weight) || 0;
          const key = exercise.exerciseId || exercise.name || "Exercise";
          if (weight > (best.get(key)?.weight || 0))
            best.set(key, {
              weight,
              name:
                exercise.name ||
                exerciseById.get(exercise.exerciseId)?.name ||
                key,
            });
        }),
      ),
    );
    return [...best.values()].sort((a, b) => b.weight - a.weight).slice(0, 3);
  }, [history]);
  const syncLabel =
    {
      loading: "Connecting",
      ready: "Synced",
      saving: "Saving",
      offline: "Offline",
      conflict: "Needs review",
      error: "Unavailable",
    }[workspace?.status] || "Checking";
  const memberName =
    data.profile?.name?.trim() || account.user?.name || "FORMA member";

  async function saveProfile(event) {
    event.preventDefault();
    if (profileBusy) return;
    const submittedGeneration = profileEditGeneration.current;
    const nextName = name.trim();
    const nextGoal = Number(goal);
    setProfileBusy(true);
    setProfileAction("profile");
    setProfileError("");
    setProfileMessage("");
    try {
      const currentWorkspaceName = data.profile?.name || account.user.name;
      const workspaceNameChanged = nextName !== currentWorkspaceName;
      const accountNameChanged = nextName !== account.user.name;
      const goalChanged = nextGoal !== Number(data.profile?.goal);
      if (workspaceNameChanged || goalChanged) {
        await workspace.commit(
          (current) => ({
            ...current,
            profile: {
              ...current.profile,
              name: nextName,
              goal: nextGoal,
            },
          }),
          { operationId: `account-goal-${Date.now()}` },
        );
      }
      if (accountNameChanged) {
        try {
          await account.updateProfile({ name: nextName });
        } catch (cause) {
          setProfileError(
            `Your training profile was saved, but your account name could not be synced: ${safeError(cause, "Please try again.")}`,
          );
          return;
        }
      }
      const newerEdits = profileEditGeneration.current !== submittedGeneration;
      setProfileMessage(
        newerEdits
          ? "Submitted profile changes saved. Your newer edits are still in the form."
          : "Profile and training goal saved.",
      );
      notify?.(
        newerEdits ? "Submitted profile changes saved." : "Profile updated.",
      );
    } catch (cause) {
      setProfileError(safeError(cause, "Your profile could not be saved."));
    } finally {
      setProfileBusy(false);
      setProfileAction(null);
    }
  }

  async function retryConnection() {
    if (syncBusy) return;
    setSyncBusy(true);
    setSyncError("");
    try {
      await workspace.retry?.();
    } catch (cause) {
      setSyncError(
        safeError(cause, "The cloud connection could not be restored."),
      );
    } finally {
      setSyncBusy(false);
    }
  }

  function cancelProfileChanges() {
    setName(data.profile?.name || account.user?.name || "");
    const savedGoal = Number(data.profile?.goal);
    setGoal(savedGoal >= 1 && savedGoal <= 7 ? savedGoal : 3);
    setProfileError("");
    setProfileMessage("");
  }

  async function changeEmail(event) {
    event.preventDefault();
    setProfileBusy(true);
    setProfileAction("email");
    setProfileError("");
    setProfileMessage("");
    try {
      await account.changeEmail({
        newEmail: email.trim(),
      });
      setProfileMessage(
        "Approve this request from your current inbox, then verify the new address. Your current email stays in use until both steps are complete.",
      );
    } catch (cause) {
      setProfileError(
        safeError(cause, "The email change couldn’t be started."),
      );
    } finally {
      setProfileBusy(false);
      setProfileAction(null);
    }
  }

  async function changePassword(event) {
    event.preventDefault();
    if (passwordBusy) return;
    setPasswordError("");
    setPasswordMessage("");
    if (passwordFields.next.length < 15) {
      setPasswordError("Use at least 15 characters for your new password.");
      return;
    }
    if (passwordFields.next !== passwordFields.confirm) {
      setPasswordError("The new passwords do not match.");
      return;
    }
    setPasswordBusy(true);
    try {
      await account.changePassword({
        currentPassword: passwordFields.current,
        newPassword: passwordFields.next,
      });
      setPasswordFields({ current: "", next: "", confirm: "" });
      setPasswordMessage("Password updated. Other sessions were signed out.");
    } catch (cause) {
      setPasswordError(safeError(cause, "Password could not be updated."));
    } finally {
      setPasswordBusy(false);
    }
  }

  async function startMFA(event) {
    event.preventDefault();
    setMfaBusy(true);
    setMfaError("");
    setMfaMessage("");
    try {
      const setup = await account.enableMFA({ password: mfaPassword });
      setMfaEnrollment(setup);
      setMfaPassword("");
      setRecoveryCodes(setup?.backupCodes || setup?.recoveryCodes || []);
    } catch (cause) {
      setMfaError(
        safeError(cause, "Two-step verification could not be enabled."),
      );
    } finally {
      setMfaBusy(false);
    }
  }

  async function verifyMFA(event) {
    event.preventDefault();
    setMfaBusy(true);
    setMfaError("");
    try {
      await account.verifyMFA({ code: mfaCode });
      setMfaEnrollment(null);
      setMfaCode("");
      setMfaMessage("Two-step verification is now on.");
    } catch (cause) {
      setMfaError(
        safeError(
          cause,
          "That code could not be verified. Try the latest code from your authenticator.",
        ),
      );
    } finally {
      setMfaBusy(false);
    }
  }

  async function showRecoveryCodes(event) {
    event.preventDefault();
    setMfaBusy(true);
    setMfaError("");
    try {
      setRecoveryCodes(
        await account.recoveryCodes({ password: recoveryPassword }),
      );
      setRecoveryPassword("");
      setRecoveryFormOpen(false);
    } catch (cause) {
      setMfaError(safeError(cause, "Recovery codes could not be loaded."));
    } finally {
      setMfaBusy(false);
    }
  }

  async function disableMFA(event) {
    event.preventDefault();
    setMfaBusy(true);
    setMfaError("");
    try {
      await account.disableMFA({ password: mfaDisablePassword });
      setMfaMessage("Two-step verification is off.");
      // Codes for a disabled factor are void; never leave them downloadable.
      setRecoveryCodes([]);
      setMfaDisablePassword("");
      setMfaDisableFormOpen(false);
    } catch (cause) {
      setMfaError(
        safeError(cause, "Two-step verification could not be disabled."),
      );
    } finally {
      setMfaBusy(false);
    }
  }

  async function handleExport() {
    setDataError("");
    setDataMessage("");
    if (importDraft) setCloudBackupReady(false);
    try {
      const exported = await workspace.exportData();
      setExportedRevision(
        Number.isInteger(exported?.revision) ? exported.revision : null,
      );
      if (importDraft) setCloudBackupReady(true);
      setDataMessage("Your account data export is ready.");
    } catch (cause) {
      setDataError(safeError(cause, "The export could not be created."));
    }
  }

  function exportAttemptedChanges() {
    const attempted = workspace?.conflict?.attempted;
    if (!attempted) {
      setSyncError("The attempted changes are no longer available to export.");
      return;
    }
    const blob = new Blob([JSON.stringify(attempted)], {
      type: "application/json",
    });
    const url = URL.createObjectURL(blob);
    const anchor = document.createElement("a");
    anchor.href = url;
    anchor.download = "forma-unsynced-changes.json";
    anchor.click();
    window.setTimeout(() => URL.revokeObjectURL(url), 1000);
    setSyncError("");
  }

  async function handleImport(event) {
    const input = event.currentTarget;
    const file = input.files?.[0];
    if (!file) return;
    const sequence = ++importSequence.current;
    setImportDraft(null);
    setImportAck(false);
    setCloudBackupReady(false);
    setDataError("");
    setDataMessage("");
    try {
      const backup = await readBackupFile(file);
      if (sequence !== importSequence.current) return;
      setImportDraft({
        backup,
        source: file.name,
        summary: {
          routines: backup.routines?.length || 0,
          workouts: backup.history?.length || 0,
        },
      });
      setImportAck(false);
      setCloudBackupReady(false);
    } catch (cause) {
      if (sequence !== importSequence.current) return;
      setDataError(
        safeError(
          cause,
          "This backup could not be imported. No data was changed.",
        ),
      );
    } finally {
      if (sequence === importSequence.current) input.value = "";
    }
  }

  async function confirmImport() {
    if (!importDraft || !importAck || !cloudBackupReady) return;
    setImportBusy(true);
    setDataError("");
    try {
      await workspace.importLegacy(importDraft.backup, {
        expectedRevision: exportedRevision ?? workspace.revision,
      });
      if (importDraft.legacyFingerprint && account.user?.id) {
        legacy?.markMigrated?.(account.user.id);
        setLegacyImported(true);
      }
      // A later import needs a fresh safety export of the new cloud state.
      setExportedRevision(null);
      setDataMessage("Workout backup imported into your account.");
      setImportDraft(null);
      setImportAck(false);
      setCloudBackupReady(false);
    } catch (cause) {
      setDataError(safeError(cause, "The backup could not be imported."));
    } finally {
      setImportBusy(false);
    }
  }

  async function deleteAccount(event) {
    event.preventDefault();
    if (deletePhrase !== "DELETE") return;
    setDeleteBusy(true);
    setDataError("");
    try {
      await account.deleteAccount({ password: reauthPassword });
      setDeleteOpen(false);
      notify?.(
        "Confirmation email sent. Your account remains active until you confirm.",
      );
    } catch (cause) {
      setDataError(safeError(cause, "Your account could not be deleted."));
    } finally {
      setDeleteBusy(false);
    }
  }

  if (account.status === "loading")
    return (
      <div className="forma-account-loading">
        <Loading label="Loading your account…" />
      </div>
    );
  if (import.meta.env.VITE_ACCOUNT_MODE === "guest")
    return (
      <div className="account-workspace-state">
        <ShieldCheck size={36} />
        <span className="account-eyebrow">YOUR DATA, ON THIS DEVICE</span>
        <h1>Your local workspace</h1>
        <p>
          Plan routines, log workouts and review progress without signing in.
          Your training records are saved in this browser.
        </p>
        <p>
          Export a backup before clearing browser data or moving to another
          device. You can restore that backup in Settings.
        </p>
        <div className="account-auth-actions">
          <button
            type="button"
            className="account-primary"
            onClick={() => onNavigate("settings")}
          >
            <Download size={18} />
            Profile and backups
          </button>
          <button
            type="button"
            className="account-secondary"
            onClick={() => onNavigate("history")}
          >
            View workout history
          </button>
        </div>
      </div>
    );
  if (account.status !== "authenticated" || !account.user)
    return (
      <AuthView account={account} notify={notify} onNavigate={onNavigate} />
    );
  if (
    !workspace?.data &&
    workspace?.status !== "error" &&
    workspace?.status !== "offline"
  )
    return (
      <div className="forma-account-loading">
        <Loading
          label="Loading your training data"
          detail="Your routines and workout history are being loaded from your account."
        />
      </div>
    );
  if (!workspace?.data)
    return (
      <div
        className="account-workspace-state"
        role={
          workspace?.status === "error" || workspace?.status === "offline"
            ? "alert"
            : "status"
        }
      >
        <span className="account-kicker">ACCOUNT TRAINING DATA</span>
        <h1>
          {workspace?.status === "error" || workspace?.status === "offline"
            ? "Cloud data is unavailable"
            : "Loading your training data"}
        </h1>
        <p>
          {syncError ||
            (workspace?.status === "error" || workspace?.status === "offline"
              ? "Your account is still signed in. Retry the secure connection to load your routines and history."
              : "Your routines and workout history are being loaded from your account.")}
        </p>
        {(workspace?.status === "error" || workspace?.status === "offline") && (
          <BusyButton
            type="button"
            className="account-secondary"
            disabled={syncBusy}
            loading={syncBusy}
            onClick={retryConnection}
          >
            <RefreshCw size={16} /> Retry connection
          </BusyButton>
        )}
      </div>
    );

  const stepUpForm = stepUp && (
    <form
      className="account-inline-form account-step-up"
      onSubmit={confirmStepUp}
    >
      <p className="account-form-intro">
        For your security, confirm it’s you. You signed in more than 5 minutes
        ago.
      </p>
      <label>
        Confirm your password
        <input
          ref={stepUpField}
          type="password"
          autoComplete="current-password"
          required
          value={stepUpPassword}
          onChange={(event) => setStepUpPassword(event.target.value)}
        />
      </label>
      {stepUp.twoFactor && (
        <label>
          Authenticator code
          <input
            inputMode="numeric"
            autoComplete="one-time-code"
            pattern="[0-9]{6}"
            maxLength={6}
            required
            value={stepUpCode}
            onChange={(event) => setStepUpCode(event.target.value)}
          />
        </label>
      )}
      {stepUpError && (
        <p className="account-alert" role="alert">
          {stepUpError}
        </p>
      )}
      <div className="account-form-foot">
        <button
          type="button"
          className="account-text-button"
          onClick={closeStepUp}
        >
          Cancel
        </button>
        <BusyButton
          type="submit"
          className={
            stepUp.action === "coach"
              ? "account-secondary"
              : "account-danger-button"
          }
          disabled={stepUpBusy}
          loading={stepUpBusy}
        >
          {stepUp.action === "coach"
            ? "Confirm and create token"
            : stepUp.action === "others"
              ? "Confirm and sign out"
              : "Confirm and sign out device"}
        </BusyButton>
      </div>
    </form>
  );

  return (
    <div className="account-page">
      <header className="account-page-head">
        <div>
          <span className="account-kicker">YOUR FORMA</span>
          <h1>Account</h1>
          <p>Keep your training and account details in good shape.</p>
        </div>
        <div className="account-sync" data-state={workspace?.status}>
          {workspace?.status === "saving" || workspace?.status === "loading" ? (
            <LoadingGlyph />
          ) : (
            <Cloud size={17} />
          )}
          <span>
            <strong>{syncLabel}</strong>
            <small>Workout data</small>
          </span>
        </div>
      </header>
      <div className="account-layout">
        <nav className="account-nav" aria-label="Account sections">
          <div className="account-nav-member">
            <span className="account-avatar">{initials(memberName)}</span>
            <span>
              <strong>{memberName}</strong>
              <small>{account.user.email}</small>
            </span>
          </div>
          <div className="account-nav-items">
            {sections.map(([id, label, Icon]) => (
              <button
                key={id}
                type="button"
                aria-current={section === id ? "page" : undefined}
                className={section === id ? "is-current" : ""}
                onClick={() => setSection(id)}
              >
                <Icon size={17} />
                <span>{label}</span>
                <ChevronRight size={15} />
              </button>
            ))}
          </div>
          <button
            type="button"
            className="account-back-workspace"
            onClick={() => onNavigate?.("overview")}
          >
            <ArrowLeft size={16} /> Back to training
          </button>
        </nav>
        <div className="account-content">
          {["offline", "error", "conflict"].includes(workspace?.status) && (
            <div className="account-callout account-sync-alert" role="alert">
              <RefreshCw size={17} />
              <span>
                {syncError ||
                  (workspace.status === "conflict"
                    ? "Training data changed on another device. Reloading will replace your unsynced edits with the cloud copy."
                    : "Your account is available, but training data is not synced right now.")}
              </span>
              {workspace.status === "conflict" && (
                <>
                  <button type="button" onClick={exportAttemptedChanges}>
                    Export my unsynced changes
                  </button>
                  <label className="account-conflict-confirm">
                    <input
                      type="checkbox"
                      checked={conflictAck}
                      onChange={(event) => setConflictAck(event.target.checked)}
                    />
                    I understand reloading replaces my unsynced edits.
                  </label>
                </>
              )}
              <BusyButton
                type="button"
                onClick={async () => {
                  if (syncBusy) return;
                  setSyncBusy(true);
                  setSyncError("");
                  try {
                    if (workspace.status === "conflict" && conflictAck) {
                      const reviewedName = name;
                      const reviewedGoal = goal;
                      const reloaded = await workspace.reloadConflict?.();
                      if (reloaded?.status === "ready" && reloaded.data) {
                        // Discard the training fields the member reviewed,
                        // while retaining edits made after the reload began.
                        setName((draft) =>
                          draft === reviewedName
                            ? reloaded.data.profile.name
                            : draft,
                        );
                        setGoal((draft) =>
                          draft === reviewedGoal
                            ? reloaded.data.profile.goal
                            : draft,
                        );
                        setProfileError("");
                        setProfileMessage("");
                      }
                      setConflictAck(false);
                    } else if (workspace.status !== "conflict") {
                      await workspace.retry?.();
                    }
                  } catch (cause) {
                    setSyncError(
                      safeError(cause, "Training data could not be refreshed."),
                    );
                  } finally {
                    setSyncBusy(false);
                  }
                }}
                disabled={
                  syncBusy || (workspace.status === "conflict" && !conflictAck)
                }
                loading={syncBusy}
              >
                {workspace.status === "conflict"
                  ? "Reload cloud data"
                  : "Retry sync"}
              </BusyButton>
            </div>
          )}
          {section === "overview" && (
            <>
              <section className="account-welcome">
                <div className="account-welcome-copy">
                  <span className="account-kicker">
                    MEMBER SINCE{" "}
                    {account.user.createdAt
                      ? dateLabel(account.user.createdAt).toUpperCase()
                      : ""}
                  </span>
                  <h2>
                    Good work,
                    <br />
                    <em>{memberName.split(/\s+/)[0]}.</em>
                  </h2>
                  <p>
                    Your next session starts with what you’ve already built.
                  </p>
                </div>
                <div className="account-welcome-profile">
                  <span className="account-avatar account-avatar-large">
                    {initials(memberName)}
                  </span>
                  <div>
                    <strong>{memberName}</strong>
                    <span>{account.user.email}</span>
                    <span
                      className={
                        account.user.emailVerified
                          ? "account-verified"
                          : "account-unverified"
                      }
                    >
                      {account.user.emailVerified ? (
                        <>
                          <BadgeCheck size={15} /> Email verified
                        </>
                      ) : (
                        <>
                          <Mail size={15} /> Email not verified
                        </>
                      )}
                    </span>
                  </div>
                </div>
              </section>
              {!account.user.emailVerified && (
                <div className="account-callout">
                  <Mail size={18} />
                  <span>
                    Verify your email to keep account recovery available.
                  </span>
                  <button
                    type="button"
                    onClick={async () => {
                      try {
                        await account.sendVerificationEmail();
                        notify?.("Verification email sent.");
                      } catch (cause) {
                        setProfileError(
                          safeError(
                            cause,
                            "Verification email could not be sent.",
                          ),
                        );
                      }
                    }}
                  >
                    Resend email
                  </button>
                </div>
              )}
              <div className="account-summary-grid">
                <SummaryCard
                  icon={Activity}
                  label="Workouts completed"
                  value={history.length}
                  detail="Saved to your account"
                />
                <SummaryCard
                  icon={CalendarDays}
                  label="This week"
                  value={`${weeklySessions} / ${workspaceGoal}`}
                  detail="Sessions toward your goal"
                />
                <SummaryCard
                  icon={Dumbbell}
                  label="Saved routines"
                  value={routines.length}
                  detail="Ready when you are"
                />
              </div>
              <div className="account-overview-columns">
                <section className="account-panel">
                  <div className="account-panel-heading">
                    <div>
                      <span className="account-kicker">RECENT WORK</span>
                      <h3>Latest sessions</h3>
                    </div>
                    <button
                      type="button"
                      className="account-text-button"
                      onClick={() => setSection("training")}
                    >
                      All training <ArrowRight size={15} />
                    </button>
                  </div>
                  {recent.length ? (
                    <div className="account-session-list">
                      {recent.map((item) => (
                        <div
                          className="account-session-row"
                          key={item.id || item.date}
                        >
                          <span className="account-session-icon">
                            <Dumbbell size={16} />
                          </span>
                          <span>
                            <strong>{item.name || "Workout"}</strong>
                            <small>
                              {dateLabel(item.date || item.startedAt)}
                            </small>
                          </span>
                          <span className="account-session-duration">
                            {item.duration
                              ? `${Math.round(item.duration / 60)} min`
                              : "Saved"}
                          </span>
                        </div>
                      ))}
                    </div>
                  ) : (
                    <div className="account-empty">
                      <Activity size={22} />
                      <span>Your completed workouts will show here.</span>
                      <button
                        type="button"
                        onClick={() => onNavigate?.("routines")}
                      >
                        Browse routines
                      </button>
                    </div>
                  )}
                </section>
                <section className="account-panel account-record-panel">
                  <div className="account-panel-heading">
                    <div>
                      <span className="account-kicker">PERSONAL RECORDS</span>
                      <h3>Strongest sets</h3>
                    </div>
                    <KeyRound size={19} />
                  </div>
                  {records.length ? (
                    <ul className="account-record-list">
                      {records.map((record) => (
                        <li key={record.name}>
                          <span>{record.name}</span>
                          <strong>
                            {record.weight} <small>kg</small>
                          </strong>
                        </li>
                      ))}
                    </ul>
                  ) : (
                    <p className="account-empty-copy">
                      Records appear after you save a workout with a completed
                      set.
                    </p>
                  )}
                </section>
              </div>
              <section className="account-goal-strip">
                <div>
                  <span className="account-kicker">WEEKLY RHYTHM</span>
                  <strong>
                    {weeklySessions} of {workspaceGoal} sessions
                  </strong>
                </div>
                <div
                  className="account-goal-track"
                  role="progressbar"
                  aria-label="Weekly workout goal progress"
                  aria-valuemin="0"
                  aria-valuemax={workspaceGoal}
                  aria-valuenow={Math.min(weeklySessions, workspaceGoal)}
                >
                  <span
                    style={{
                      width: `${Math.min(100, (weeklySessions / Math.max(workspaceGoal, 1)) * 100)}%`,
                    }}
                  />
                </div>
                <button
                  type="button"
                  className="account-text-button"
                  onClick={() => setSection("profile")}
                >
                  Edit goal <ArrowRight size={15} />
                </button>
              </section>
            </>
          )}

          {section === "profile" && (
            <section className="account-section">
              <div className="account-section-heading">
                <span className="account-kicker">PERSONAL DETAILS</span>
                <h2>Your profile</h2>
                <p>
                  Use the name and goal that make your training space feel like
                  yours.
                </p>
              </div>
              <form className="account-settings-form" onSubmit={saveProfile}>
                <div className="account-settings-title">
                  <UserRound size={18} />
                  <h3>Profile details</h3>
                </div>
                <label>
                  Display name
                  <input
                    required
                    maxLength={50}
                    value={name}
                    onChange={(event) => {
                      profileEditGeneration.current += 1;
                      setName(event.target.value);
                    }}
                  />
                </label>
                <label>
                  Weekly workout goal
                  <select
                    value={goal}
                    onChange={(event) => {
                      profileEditGeneration.current += 1;
                      setGoal(Number(event.target.value));
                    }}
                  >
                    {Array.from({ length: 7 }, (_, i) => (
                      <option key={i + 1} value={i + 1}>
                        {i + 1} {i === 0 ? "workout" : "workouts"} per week
                      </option>
                    ))}
                  </select>
                </label>
                <div className="account-form-foot">
                  <span>Weights use kg. Dates use Sydney time.</span>
                  <button
                    type="button"
                    className="account-secondary"
                    disabled={profileBusy}
                    onClick={cancelProfileChanges}
                  >
                    Cancel changes
                  </button>
                  <BusyButton
                    type="submit"
                    className="account-primary"
                    disabled={profileBusy}
                    loading={profileBusy && profileAction === "profile"}
                  >
                    Save changes
                    <Check size={16} />
                  </BusyButton>
                </div>
              </form>
              {profileMessage && (
                <p className="account-success" role="status">
                  {profileMessage}
                </p>
              )}
              {profileError && (
                <p className="account-alert" role="alert">
                  {profileError}
                </p>
              )}
              <form className="account-settings-form" onSubmit={changeEmail}>
                <div className="account-settings-title">
                  <Mail size={18} />
                  <h3>Change email address</h3>
                </div>
                <p className="account-form-intro">
                  Approve the request from your current inbox, then verify the
                  new address. Your current email stays in use until both steps
                  are complete.
                </p>
                <label>
                  New email address
                  <input
                    type="email"
                    autoComplete="email"
                    required
                    value={email}
                    onChange={(event) => setEmail(event.target.value)}
                  />
                </label>
                <div className="account-form-foot">
                  <span>Current: {account.user.email}</span>
                  <BusyButton
                    type="submit"
                    className="account-secondary"
                    disabled={profileBusy}
                    loading={profileBusy && profileAction === "email"}
                  >
                    Send verification <ArrowRight size={16} />
                  </BusyButton>
                </div>
              </form>
            </section>
          )}

          {section === "security" && (
            <section className="account-section">
              <div className="account-section-heading">
                <span className="account-kicker">KEEP YOUR ACCOUNT SAFE</span>
                <h2>Security</h2>
                <p>
                  Review sign-in protection and manage the devices using your
                  account.
                </p>
              </div>
              <form className="account-settings-form" onSubmit={changePassword}>
                <div className="account-settings-title">
                  <KeyRound size={18} />
                  <h3>Change password</h3>
                </div>
                <label>
                  Current password
                  <input
                    type="password"
                    autoComplete="current-password"
                    required
                    value={passwordFields.current}
                    onChange={(event) =>
                      setPasswordFields({
                        ...passwordFields,
                        current: event.target.value,
                      })
                    }
                  />
                </label>
                <label>
                  New password
                  <input
                    type="password"
                    autoComplete="new-password"
                    required
                    minLength={15}
                    value={passwordFields.next}
                    onChange={(event) =>
                      setPasswordFields({
                        ...passwordFields,
                        next: event.target.value,
                      })
                    }
                  />
                  <small>
                    At least 15 characters. Passphrases are welcome.
                  </small>
                </label>
                <label>
                  Confirm new password
                  <input
                    type="password"
                    autoComplete="new-password"
                    required
                    value={passwordFields.confirm}
                    onChange={(event) =>
                      setPasswordFields({
                        ...passwordFields,
                        confirm: event.target.value,
                      })
                    }
                  />
                </label>
                <div className="account-form-foot">
                  <span>Changing your password signs out other sessions.</span>
                  <BusyButton
                    type="submit"
                    className="account-secondary"
                    loading={passwordBusy}
                    disabled={passwordBusy}
                  >
                    Update password <ArrowRight size={16} />
                  </BusyButton>
                </div>
                {passwordMessage && (
                  <p className="account-success" role="status">
                    {passwordMessage}
                  </p>
                )}
                {passwordError && (
                  <p className="account-alert" role="alert">
                    {passwordError}
                  </p>
                )}
              </form>
              <section className="account-settings-form">
                <div className="account-settings-title">
                  <Smartphone size={18} />
                  <div>
                    <h3>Two-step verification</h3>
                    <small>Add an authenticator app as a second layer.</small>
                  </div>
                  <span
                    className={`account-status-pill ${account.user.twoFactorEnabled ? "is-on" : ""}`}
                  >
                    {account.user.twoFactorEnabled ? "ON" : "OFF"}
                  </span>
                </div>
                {mfaMessage && (
                  <p className="account-success" role="status">
                    {mfaMessage}
                  </p>
                )}
                {mfaError && (
                  <p className="account-alert" role="alert">
                    {mfaError}
                  </p>
                )}
                {!account.user.twoFactorEnabled && !mfaEnrollment && (
                  <form className="account-inline-form" onSubmit={startMFA}>
                    <label>
                      Confirm your password
                      <input
                        type="password"
                        autoComplete="current-password"
                        required
                        value={mfaPassword}
                        onChange={(event) => setMfaPassword(event.target.value)}
                      />
                    </label>
                    <BusyButton
                      type="submit"
                      className="account-secondary"
                      disabled={mfaBusy}
                      loading={mfaBusy}
                    >
                      Set up authenticator
                      <ArrowRight size={16} />
                    </BusyButton>
                  </form>
                )}
                {mfaEnrollment && (
                  <div className="account-mfa-setup">
                    <ol>
                      <li>Open an authenticator app and add a new account.</li>
                      <li>
                        In the app, choose to enter a setup key and type this
                        key:{" "}
                        <code>
                          {mfaEnrollment.secret ||
                            (() => {
                              try {
                                return (
                                  new URL(
                                    mfaEnrollment.totpURI,
                                  ).searchParams.get("secret") ||
                                  mfaEnrollment.totpURI
                                );
                              } catch {
                                return mfaEnrollment.totpURI;
                              }
                            })()}
                        </code>
                      </li>
                      <li>
                        Enter the current six-digit code to confirm setup.
                      </li>
                    </ol>
                    <form className="account-inline-form" onSubmit={verifyMFA}>
                      <label>
                        Authenticator code
                        <input
                          inputMode="numeric"
                          autoComplete="one-time-code"
                          pattern="[0-9]{6}"
                          minLength={6}
                          maxLength={6}
                          required
                          value={mfaCode}
                          onChange={(event) =>
                            setMfaCode(event.target.value.replace(/\D/g, ""))
                          }
                        />
                      </label>
                      <BusyButton
                        type="submit"
                        className="account-secondary"
                        disabled={mfaBusy}
                        loading={mfaBusy}
                      >
                        Verify and enable <Check size={16} />
                      </BusyButton>
                    </form>
                    {recoveryCodes.length > 0 && (
                      <div className="account-codes">
                        <strong>Save these recovery codes now</strong>
                        <p>
                          Each code can be used once if you lose access to your
                          authenticator.
                        </p>
                        <pre>{recoveryCodes.join("\n")}</pre>
                      </div>
                    )}
                  </div>
                )}
                {account.user.twoFactorEnabled && (
                  <div className="account-mfa-actions">
                    <button
                      type="button"
                      className="account-text-button"
                      disabled={mfaBusy}
                      onClick={() => setRecoveryFormOpen(true)}
                    >
                      Generate new recovery codes
                    </button>
                    {!mfaDisableFormOpen && (
                      <button
                        type="button"
                        className="account-danger-link"
                        disabled={mfaBusy}
                        onClick={() => setMfaDisableFormOpen(true)}
                      >
                        Turn off
                      </button>
                    )}
                  </div>
                )}
                {account.user.twoFactorEnabled && mfaDisableFormOpen && (
                  <form className="account-inline-form" onSubmit={disableMFA}>
                    <label>
                      Confirm your password
                      <input
                        type="password"
                        autoComplete="current-password"
                        required
                        value={mfaDisablePassword}
                        onChange={(event) =>
                          setMfaDisablePassword(event.target.value)
                        }
                      />
                    </label>
                    <div className="account-form-foot">
                      <button
                        type="button"
                        className="account-text-button"
                        onClick={() => {
                          setMfaDisableFormOpen(false);
                          setMfaDisablePassword("");
                        }}
                      >
                        Cancel
                      </button>
                      <BusyButton
                        type="submit"
                        className="account-danger-button"
                        disabled={mfaBusy}
                        loading={mfaBusy}
                      >
                        Turn off two-step verification
                      </BusyButton>
                    </div>
                  </form>
                )}
                {account.user.twoFactorEnabled && recoveryFormOpen && (
                  <form
                    className="account-inline-form"
                    onSubmit={showRecoveryCodes}
                  >
                    <p className="account-form-intro">
                      Generating new codes replaces every existing recovery
                      code. Save the new set before closing this page.
                    </p>
                    <label>
                      Confirm your password
                      <input
                        type="password"
                        autoComplete="current-password"
                        required
                        value={recoveryPassword}
                        onChange={(event) =>
                          setRecoveryPassword(event.target.value)
                        }
                      />
                    </label>
                    <div className="account-form-foot">
                      <button
                        type="button"
                        className="account-text-button"
                        onClick={() => {
                          setRecoveryFormOpen(false);
                          setRecoveryPassword("");
                        }}
                      >
                        Cancel
                      </button>
                      <BusyButton
                        type="submit"
                        className="account-secondary"
                        disabled={mfaBusy}
                        loading={mfaBusy}
                      >
                        Generate new codes
                      </BusyButton>
                    </div>
                  </form>
                )}
                {recoveryCodes.length > 0 && !mfaEnrollment && (
                  <div className="account-codes">
                    <strong>Recovery codes</strong>
                    <pre>{recoveryCodes.join("\n")}</pre>
                    <button
                      className="account-text-button"
                      type="button"
                      onClick={() => {
                        const blob = new Blob([recoveryCodes.join("\n")], {
                          type: "text/plain",
                        });
                        const url = URL.createObjectURL(blob);
                        const anchor = document.createElement("a");
                        anchor.href = url;
                        anchor.download = "forma-recovery-codes.txt";
                        anchor.click();
                        URL.revokeObjectURL(url);
                      }}
                    >
                      Download codes <Download size={15} />
                    </button>
                  </div>
                )}
              </section>
              <section className="account-settings-form">
                <div className="account-settings-title">
                  <Users size={18} />
                  <div>
                    <h3>Active sessions</h3>
                    <small>
                      Signed-in browsers and devices for your account.
                    </small>
                  </div>
                  <BusyButton
                    type="button"
                    className="account-icon-action"
                    aria-label="Refresh sessions"
                    disabled={sessionsBusy}
                    loading={sessionsBusy}
                    onClick={() => {
                      void refreshSessions();
                    }}
                  >
                    <RefreshCw size={16} />
                  </BusyButton>
                </div>
                {sessionError && (
                  <p className="account-alert" role="alert">
                    {sessionError}
                  </p>
                )}
                {sessionsBusy ? (
                  <Loading
                    inline
                    className="account-muted-row"
                    label="Loading sessions…"
                  />
                ) : sessions.length ? (
                  <div className="account-session-list">
                    {sessions.map((session, index) => (
                      <div
                        className="account-device-row"
                        key={session.id || index}
                      >
                        <span className="account-device-icon">
                          <Smartphone size={16} />
                        </span>
                        <span>
                          <strong>
                            {session.userAgent || "Signed-in device"}
                          </strong>
                          <small>
                            {session.current ? "This device · " : ""}
                            {dateLabel(session.updatedAt || session.createdAt)}
                            {session.ipAddress ? ` · ${session.ipAddress}` : ""}
                          </small>
                        </span>
                        {session.current ? (
                          <span className="account-current-pill">Current</span>
                        ) : (
                          <BusyButton
                            type="button"
                            className="account-text-button"
                            disabled={!!sessionAction || !!stepUp}
                            loading={sessionAction === session.id}
                            onClick={() =>
                              startSessionAction(
                                session.id,
                                "That device could not be signed out.",
                              )
                            }
                          >
                            Revoke
                          </BusyButton>
                        )}
                      </div>
                    ))}
                  </div>
                ) : (
                  <p className="account-muted-row">
                    No session details are available.
                  </p>
                )}
                {stepUp && stepUp.action !== "coach" && stepUpForm}
                <BusyButton
                  type="button"
                  className="account-danger-link account-signout-others"
                  disabled={!!sessionAction || !!stepUp}
                  loading={sessionAction === "others"}
                  onClick={() => {
                    if (sessionAction) return;
                    if (!window.confirm("Sign out all other devices?")) return;
                    void startSessionAction(
                      "others",
                      "Other devices could not be signed out.",
                    );
                  }}
                >
                  Sign out other devices <ArrowRight size={15} />
                </BusyButton>
                <BusyButton
                  type="button"
                  className="account-danger-link account-signout-others"
                  disabled={!!sessionAction || !!stepUp}
                  loading={sessionAction === "everywhere"}
                  onClick={async () => {
                    if (sessionAction) return;
                    if (
                      !window.confirm(
                        workspace?.unsynced
                          ? `${UNSYNCED_SIGN_OUT} Sign out of FORMA on every device anyway? This also revokes your coach tokens and trusted devices.`
                          : "Sign out of FORMA on every device? This also revokes your coach tokens and trusted devices.",
                      )
                    )
                      return;
                    setSessionAction("everywhere");
                    try {
                      await account.signOutEverywhere();
                      notify?.("You’ve been signed out on all devices.");
                    } catch (cause) {
                      setSessionError(
                        safeError(cause, "Sessions could not be ended."),
                      );
                    } finally {
                      setSessionAction(null);
                    }
                  }}
                >
                  Sign out everywhere <ArrowRight size={15} />
                </BusyButton>
              </section>
              <section
                className="account-settings-form"
                aria-labelledby="coach-access-title"
              >
                <div className="account-settings-title">
                  <Bot size={18} />
                  <div>
                    <h3 id="coach-access-title">Coach access</h3>
                    <small>
                      Give a coaching tool or AI assistant its own token. A
                      read-only token reads a summary of your training: your
                      display name, weekly goal and training days, your
                      routines, any workout in progress, the workouts from a
                      period the tool asks for (up to one year) including their
                      notes, your personal bests, weekly totals and how many
                      workouts you have logged in total. A full-access token can
                      also read and change your workout plans, any workout in
                      progress, workout history and notes, profile and schedule.
                      Apple Watch health measurements are never shared through
                      coach tokens. The tool’s provider handles what it receives
                      under its own terms, possibly outside Australia. No token
                      can see your email or change your password, sign-ins,
                      2-step verification or account. See “Coach access” in the{" "}
                      <a href="/#privacy" target="_blank" rel="noopener">
                        Privacy Policy
                      </a>
                      .
                    </small>
                  </div>
                </div>
                {coachError && (
                  <p className="account-alert" role="alert">
                    {coachError}
                  </p>
                )}
                {issuedCoachToken?.token && (
                  <div
                    className="account-codes"
                    role="group"
                    ref={issuedTokenPanel}
                    tabIndex={-1}
                    aria-labelledby="issued-coach-token-title"
                  >
                    <strong id="issued-coach-token-title">
                      Copy this token now. It will not be shown again.
                    </strong>
                    <p>
                      {issuedCoachToken.record?.scope === "full"
                        ? "This token can read and change your routines, workouts, history and notes, profile and schedule, but never Apple Watch health measurements. "
                        : "This token can only read a summary of your training, including workout notes, but never Apple Watch health measurements. "}
                      Store it like a password, for example in your coaching
                      tool’s secret settings. Never paste it into a chat. It
                      expires on {dateLabel(issuedCoachToken.record?.expiresAt)}
                      .
                    </p>
                    <pre>{issuedCoachToken.token}</pre>
                    <div className="account-mfa-actions">
                      <button
                        type="button"
                        className="account-text-button"
                        onClick={copyCoachToken}
                      >
                        {coachCopied ? "Copied" : "Copy token"}
                      </button>
                      <button
                        type="button"
                        className="account-text-button"
                        onClick={() => {
                          setIssuedCoachToken(null);
                          setCoachCopied(false);
                        }}
                      >
                        I’ve saved it
                      </button>
                    </div>
                  </div>
                )}
                <form
                  className="account-inline-form account-coach-form"
                  onSubmit={createCoachToken}
                >
                  <label>
                    Token name
                    <input
                      type="text"
                      autoComplete="off"
                      maxLength={60}
                      required
                      disabled={coachRequestOpen}
                      placeholder="e.g. Claude coach"
                      value={coachLabel}
                      onChange={(event) => setCoachLabel(event.target.value)}
                    />
                  </label>
                  <fieldset
                    className="account-coach-scope"
                    disabled={coachRequestOpen}
                  >
                    <legend>Access</legend>
                    <label>
                      <input
                        type="radio"
                        name="coach-scope"
                        value="read"
                        checked={coachScope === "read"}
                        onChange={() => setCoachScope("read")}
                      />
                      Read only
                    </label>
                    <label>
                      <input
                        type="radio"
                        name="coach-scope"
                        value="full"
                        checked={coachScope === "full"}
                        onChange={() => setCoachScope("full")}
                      />
                      Full access: read and edit
                    </label>
                  </fieldset>
                  <BusyButton
                    type="submit"
                    className="account-secondary"
                    disabled={!!coachAction || coachBusy || !!stepUp}
                    loading={coachAction === "create"}
                  >
                    {coachScope === "full"
                      ? "Create full-access token"
                      : "Create read-only token"}{" "}
                    <ArrowRight size={16} />
                  </BusyButton>
                </form>
                {confirmCoach && (
                  <Modal
                    title={
                      confirmCoach.scope === "full"
                        ? "Create a full-access token?"
                        : "Create a read-only token?"
                    }
                    onClose={() => setConfirmCoach(null)}
                  >
                    <div className="modal-content">
                      {confirmCoach.scope === "full" ? (
                        <p>
                          Anyone holding this token can read and change your
                          workout plans, any workout in progress, workout
                          history and notes, profile and schedule until it
                          expires or you revoke it. The token is shown once.
                        </p>
                      ) : (
                        <p>
                          Until it expires or you revoke it, anyone holding this
                          token can read a summary of your training: your
                          display name, weekly goal and training days, your
                          routines, any workout in progress, the workouts from a
                          period the tool asks for (up to one year) including
                          their notes, your personal bests, weekly totals and
                          how many workouts you have logged in total. It cannot
                          change anything. The token is shown once.
                        </p>
                      )}
                      <p>
                        Apple Watch health measurements (heart rate and active
                        energy) are never shared with a coach token.
                      </p>
                      <p>
                        The tool’s provider handles what it receives under its
                        own terms, possibly outside Australia.
                      </p>
                      <div className="modal-actions">
                        <Button
                          variant="secondary"
                          data-autofocus
                          onClick={() => setConfirmCoach(null)}
                        >
                          Cancel
                        </Button>
                        <Button
                          variant="lime"
                          onClick={() => {
                            const request = confirmCoach;
                            setConfirmCoach(null);
                            void mintCoachToken(request);
                          }}
                        >
                          {confirmCoach.scope === "full"
                            ? "Create full-access token"
                            : "Create read-only token"}
                        </Button>
                      </div>
                    </div>
                  </Modal>
                )}
                {stepUp?.action === "coach" && stepUpForm}
                {coachBusy ? (
                  <Loading
                    inline
                    className="account-muted-row"
                    label="Loading coach access…"
                  />
                ) : coachTokens.length ? (
                  <div className="account-session-list">
                    {coachTokens.map((item) => (
                      <div className="account-device-row" key={item.id}>
                        <span className="account-device-icon">
                          <KeyRound size={16} />
                        </span>
                        <span>
                          <strong>{item.label}</strong>
                          <small>
                            {item.scope === "full"
                              ? "Full access · "
                              : "Read only · "}
                            {item.lastUsedAt
                              ? `Last used ${dateLabel(item.lastUsedAt)}`
                              : "Never used"}
                            {" · "}Expires {dateLabel(item.expiresAt)}
                          </small>
                        </span>
                        <BusyButton
                          type="button"
                          className="account-text-button"
                          disabled={!!coachAction}
                          loading={coachAction === item.id}
                          onClick={() => {
                            if (
                              window.confirm(
                                `Revoke the "${item.label}" token? Tools using it will lose access immediately.`,
                              )
                            )
                              void revokeCoachToken(item.id);
                          }}
                        >
                          Revoke
                        </BusyButton>
                      </div>
                    ))}
                  </div>
                ) : (
                  <p className="account-muted-row">
                    No coach tokens yet. Tokens expire after 90 days and you can
                    hold up to five at a time.
                  </p>
                )}
              </section>
              <div className="account-security-foot">
                <ShieldCheck size={18} />
                <span>
                  Password and account changes require a verified sign-in.
                  Session expiry and revocation are enforced by the account
                  service.
                </span>
              </div>
            </section>
          )}

          {section === "training" && (
            <section className="account-section">
              <div className="account-section-heading">
                <span className="account-kicker">YOUR WORK, KEPT</span>
                <h2>Training data</h2>
                <p>
                  Routines and completed sessions saved to your member account.
                </p>
              </div>
              <div className="account-data-toolbar">
                <div className="account-data-status">
                  {workspace?.status === "saving" ||
                  workspace?.status === "loading" ? (
                    <LoadingGlyph />
                  ) : (
                    <Cloud size={17} />
                  )}
                  <span>
                    <strong>{syncLabel}</strong>
                    <small>
                      {workspace?.updatedAt
                        ? `Last updated ${dateLabel(workspace.updatedAt)}`
                        : "Account sync status"}
                    </small>
                  </span>
                </div>
                <button
                  type="button"
                  className="account-secondary"
                  onClick={handleExport}
                >
                  <Download size={16} /> Export my data
                </button>
                <label className="account-secondary account-import-label">
                  <ArrowDownToLine size={16} /> Import workout backup
                  <input
                    type="file"
                    accept="application/json,.json"
                    onChange={handleImport}
                  />
                </label>
              </div>
              {dataMessage && (
                <p className="account-success" role="status">
                  {dataMessage}
                </p>
              )}
              {dataError && !deleteOpen && (
                <p className="account-alert" role="alert">
                  {dataError}
                </p>
              )}
              {legacy?.status === "migrated" && !legacyImported && (
                <p className="account-alert">
                  {legacy.migratedBy === account.user?.id
                    ? "This browser's local training has already been imported into this account."
                    : "This browser's local training was already imported into another account, so it is not offered again."}
                </p>
              )}
              {legacy?.status === "available" && !legacyImported && (
                <section className="account-migration-card">
                  <div>
                    <span className="account-kicker">LOCAL TRAINING FOUND</span>
                    <h3>Bring your existing workouts with you</h3>
                    <p>
                      Your browser has local training data. Review the counts
                      before importing it to this account. Existing browser data
                      will stay in place.
                    </p>
                  </div>
                  <span className="account-migration-count">
                    {legacy.data?.routines?.length || 0} routines ·{" "}
                    {legacy.data?.history?.length || 0} workouts
                  </span>
                  <button
                    type="button"
                    className="account-secondary"
                    onClick={() => {
                      importSequence.current += 1;
                      setImportDraft({
                        backup: legacy.data,
                        source: "This browser",
                        legacyFingerprint: legacy.fingerprint,
                        summary: {
                          routines: legacy.data?.routines?.length || 0,
                          workouts: legacy.data?.history?.length || 0,
                        },
                      });
                      setImportAck(false);
                      setCloudBackupReady(false);
                    }}
                  >
                    Review local data
                  </button>
                </section>
              )}
              {legacy?.status === "invalid" && (
                <div className="account-alert" role="alert">
                  We found local training data that cannot be read as a valid
                  backup. Your original browser data remains untouched.
                </div>
              )}
              {importDraft && (
                <section className="account-import-review">
                  <div>
                    <span className="account-kicker">
                      IMPORT REVIEW · {importDraft.source}
                    </span>
                    <h3>Confirm training data</h3>
                    <p>
                      This replaces the current cloud training copy with the
                      selected data. The source stays unchanged.
                    </p>
                  </div>
                  <div className="account-import-totals">
                    <span>
                      <strong>{importDraft.summary.routines}</strong> routines
                    </span>
                    <span>
                      <strong>{importDraft.summary.workouts}</strong> workouts
                    </span>
                  </div>
                  <button
                    type="button"
                    className="account-text-button"
                    onClick={handleExport}
                  >
                    {cloudBackupReady
                      ? "Cloud copy downloaded"
                      : "Download current cloud copy before replacing"}
                    <Download size={15} />
                  </button>
                  <label className="account-import-confirm">
                    <input
                      type="checkbox"
                      checked={importAck}
                      onChange={(event) => setImportAck(event.target.checked)}
                    />{" "}
                    I reviewed the counts and saved a copy of my current cloud
                    training data.
                  </label>
                  <div className="account-delete-actions">
                    <button
                      type="button"
                      className="account-secondary"
                      onClick={() => {
                        importSequence.current += 1;
                        setImportDraft(null);
                        setImportAck(false);
                      }}
                    >
                      Cancel
                    </button>
                    <BusyButton
                      type="button"
                      className="account-primary"
                      disabled={!importAck || !cloudBackupReady || importBusy}
                      loading={importBusy}
                      onClick={confirmImport}
                    >
                      Import to account
                      <ArrowRight size={16} />
                    </BusyButton>
                  </div>
                </section>
              )}
              <div className="account-training-counts">
                <div>
                  <strong>{routines.length}</strong>
                  <span>Routines</span>
                </div>
                <div>
                  <strong>{history.length}</strong>
                  <span>Workouts</span>
                </div>
                <div>
                  <strong>
                    {Array.isArray(data.schedule) ? data.schedule.length : 0}
                  </strong>
                  <span>Training days</span>
                </div>
              </div>
              <section className="account-settings-form">
                <div className="account-panel-heading">
                  <div>
                    <span className="account-kicker">SAVED ROUTINES</span>
                    <h3>Your plan</h3>
                  </div>
                  <button
                    type="button"
                    className="account-text-button"
                    onClick={() => onNavigate?.("routines")}
                  >
                    Open routines <ArrowRight size={15} />
                  </button>
                </div>
                {routines.length ? (
                  <div className="account-routine-list">
                    {routines.map((routine) => (
                      <button
                        type="button"
                        key={routine.id}
                        onClick={() => onNavigate?.("routines")}
                      >
                        <span className="account-routine-icon">
                          <Dumbbell size={16} />
                        </span>
                        <span>
                          <strong>{routine.name}</strong>
                          <small>
                            {routine.exercises?.length || 0} exercises ·{" "}
                            {routine.minutes || "—"} min
                          </small>
                        </span>
                        <ChevronRight size={16} />
                      </button>
                    ))}
                  </div>
                ) : (
                  <p className="account-muted-row">
                    No routines have been saved yet.
                  </p>
                )}
              </section>
              <section className="account-settings-form">
                <div className="account-panel-heading">
                  <div>
                    <span className="account-kicker">TRAINING HISTORY</span>
                    <h3>Recent sessions</h3>
                  </div>
                  <button
                    type="button"
                    className="account-text-button"
                    onClick={() => onNavigate?.("history")}
                  >
                    Open history <ArrowRight size={15} />
                  </button>
                </div>
                {history.length ? (
                  <div className="account-session-list">
                    {recent.map((item) => (
                      <div
                        className="account-session-row"
                        key={item.id || item.date}
                      >
                        <span className="account-session-icon">
                          <Dumbbell size={16} />
                        </span>
                        <span>
                          <strong>{item.name || "Workout"}</strong>
                          <small>
                            {dateLabel(item.date || item.startedAt)}
                          </small>
                        </span>
                        <span className="account-session-duration">
                          {item.duration
                            ? `${Math.round(item.duration / 60)} min`
                            : "Saved"}
                        </span>
                      </div>
                    ))}
                  </div>
                ) : (
                  <p className="account-muted-row">
                    Completed workouts will appear here.
                  </p>
                )}
              </section>
            </section>
          )}

          {section === "privacy" && (
            <section className="account-section">
              <div className="account-section-heading">
                <span className="account-kicker">YOUR DATA, YOUR CALL</span>
                <h2>Privacy &amp; account</h2>
                <p>
                  Export a copy, sign out of this device or request account
                  deletion.
                </p>
              </div>
              {dataMessage && (
                <p className="account-success" role="status">
                  {dataMessage}
                </p>
              )}
              {dataError && !deleteOpen && (
                <p className="account-alert" role="alert">
                  {dataError}
                </p>
              )}
              <section className="account-settings-form account-privacy-card">
                <div className="account-settings-title">
                  <Cloud size={18} />
                  <div>
                    <h3>Cloud workout storage</h3>
                    <small>
                      Your account is the home for your saved routines, settings
                      and workout history.
                    </small>
                  </div>
                  <span className="account-status-pill is-on">
                    {syncLabel.toUpperCase()}
                  </span>
                </div>
                <p>
                  Workout data is attached to your signed-in account. Signing
                  out does not delete it. Account deletion removes active
                  account data; operational backups follow the service retention
                  schedule.
                </p>
                <button
                  type="button"
                  className="account-secondary"
                  onClick={handleExport}
                >
                  <Download size={16} /> Export my data
                </button>
              </section>
              <section className="account-settings-form account-signout-card">
                <div className="account-settings-title">
                  <ArrowLeft size={18} />
                  <div>
                    <h3>Sign out</h3>
                    <small>End this session on this device.</small>
                  </div>
                </div>
                <BusyButton
                  type="button"
                  className="account-secondary"
                  disabled={signOutBusy}
                  loading={signOutBusy}
                  onClick={async () => {
                    if (signOutBusy) return;
                    if (!confirmUnsyncedSignOut(workspace?.unsynced)) return;
                    setSignOutBusy(true);
                    setDataError("");
                    setDataMessage("");
                    try {
                      await account.signOut();
                      notify?.("You’ve signed out.");
                    } catch (cause) {
                      setDataError(safeError(cause, "Could not sign out."));
                    } finally {
                      setSignOutBusy(false);
                    }
                  }}
                >
                  Sign out <ArrowRight size={16} />
                </BusyButton>
              </section>
              <section className="account-settings-form account-delete-card">
                <div className="account-settings-title">
                  <X size={18} />
                  <div>
                    <h3>Delete account</h3>
                    <small>
                      Request removal of your account and active workout data.
                    </small>
                  </div>
                </div>
                <p>
                  You’ll need to confirm your password and type DELETE. A
                  confirmation link then goes to your email; your account
                  remains active until you use it.
                </p>
                {!deleteOpen ? (
                  <button
                    type="button"
                    className="account-danger-button"
                    onClick={() => {
                      setDeleteOpen(true);
                      setDeletePhrase("");
                      setReauthPassword("");
                    }}
                  >
                    Review account deletion
                  </button>
                ) : (
                  <form
                    className="account-delete-confirm"
                    onSubmit={deleteAccount}
                  >
                    <label>
                      Confirm your password
                      <input
                        type="password"
                        autoComplete="current-password"
                        required
                        value={reauthPassword}
                        onChange={(event) =>
                          setReauthPassword(event.target.value)
                        }
                      />
                    </label>
                    <label>
                      Type DELETE to confirm
                      <input
                        required
                        value={deletePhrase}
                        onChange={(event) =>
                          setDeletePhrase(event.target.value)
                        }
                      />
                    </label>
                    {dataError && (
                      <p className="account-alert" role="alert">
                        {dataError}
                      </p>
                    )}
                    <div className="account-delete-actions">
                      <button
                        type="button"
                        className="account-secondary"
                        onClick={() => setDeleteOpen(false)}
                      >
                        Cancel
                      </button>
                      <BusyButton
                        type="submit"
                        className="account-danger-button"
                        disabled={deleteBusy || deletePhrase !== "DELETE"}
                        loading={deleteBusy}
                      >
                        Send confirmation email
                      </BusyButton>
                    </div>
                  </form>
                )}
              </section>
            </section>
          )}
        </div>
      </div>
    </div>
  );
}
