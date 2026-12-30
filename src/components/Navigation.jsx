import { useEffect, useRef, useState } from "react";
import BrandMark from "./BrandMark";
import TrainingGlyph from "./TrainingGlyph";
import {
  Settings,
  UserRound,
  ChevronRight,
  ChevronUp,
  LogOut,
  Menu,
  X,
  Play,
  Orbit,
  ArrowUpRight,
} from "lucide-react";
import { confirmUnsyncedSignOut } from "../account/signOutGuard.js";
export const navigationItems = [
  ["overview", "Overview"],
  ["routines", "My routines"],
  ["library", "Exercise library"],
  ["history", "Workout history"],
  ["progress", "Progress"],
];
const quickNames = ["Home", "Routines", "Library", "History", "Progress"];
export default function Navigation({
  page,
  navigate,
  data,
  account,
  notify,
  unsynced = false,
}) {
  const [mobile, setMobile] = useState(
    () => matchMedia("(max-width:700px)").matches,
  );
  const [open, setOpen] = useState(false);
  const sidebar = useRef(null);
  const toggle = useRef(null);
  useEffect(() => {
    const query = matchMedia("(max-width:700px)");
    const update = () => {
      setMobile(query.matches);
      setOpen(false);
    };
    query.addEventListener("change", update);
    return () => query.removeEventListener("change", update);
  }, []);
  useEffect(() => {
    if (!mobile || !open) return;
    const main = document.querySelector("main");
    const previousOverflow = document.body.style.overflow;
    main.inert = true;
    document.body.style.overflow = "hidden";
    sidebar.current.querySelector("button")?.focus();
    const key = (event) => {
      if (event.defaultPrevented) return;
      if (event.key === "Escape") {
        event.preventDefault();
        setOpen(false);
        toggle.current?.focus();
      }
      if (event.key === "Tab") {
        const controls = [
          toggle.current,
          ...sidebar.current.querySelectorAll("button,a[href]"),
        ].filter(
          (node) =>
            node &&
            !node.matches(":disabled") &&
            node.tabIndex >= 0 &&
            node.getClientRects().length &&
            getComputedStyle(node).visibility === "visible",
        );
        if (!controls.length) return;
        // Native Tab may skip links on macOS, including our wrap endpoint.
        // Step only this open drawer's controls so focus cannot escape to body.
        const index = controls.indexOf(document.activeElement);
        const next =
          index < 0
            ? event.shiftKey
              ? controls.at(-1)
              : controls[0]
            : controls[
                (index + (event.shiftKey ? -1 : 1) + controls.length) %
                  controls.length
              ];
        event.preventDefault();
        next.focus();
      }
    };
    document.addEventListener("keydown", key);
    return () => {
      main.inert = false;
      document.body.style.overflow = previousOverflow;
      document.removeEventListener("keydown", key);
    };
  }, [mobile, open]);
  function go(next) {
    if (mobile && open && page === next) toggle.current?.focus();
    setOpen(false);
    navigate(next);
  }
  const displayName = account?.user?.name || data?.profile?.name || "Guest";
  const initials = displayName
    .split(/\s+/)
    .map((part) => part[0])
    .slice(0, 2)
    .join("");
  return (
    <>
      <div className="mobile-top">
        <a
          className="brand"
          href="#overview"
          onClick={(e) => {
            e.preventDefault();
            go("overview");
          }}
        >
          <BrandMark />
        </a>
        <button
          ref={toggle}
          className="icon-button"
          aria-label="Toggle navigation"
          aria-expanded={open}
          aria-controls="main-sidebar"
          onClick={() => setOpen((value) => !value)}
        >
          {open ? <X /> : <Menu />}
        </button>
      </div>
      {mobile && open && (
        <button
          className="sidebar-shade"
          aria-label="Close navigation"
          tabIndex={-1}
          onClick={() => {
            setOpen(false);
            toggle.current?.focus();
          }}
        />
      )}
      <aside
        id="main-sidebar"
        ref={sidebar}
        className={`sidebar ${open ? "open" : ""}`}
        inert={mobile && !open}
        aria-label="Workspace navigation"
      >
        <a
          className="brand"
          href="#overview"
          onClick={(e) => {
            e.preventDefault();
            go("overview");
          }}
        >
          <BrandMark />
        </a>
        <nav aria-label="Main navigation">
          {navigationItems.map(([key, label]) => (
            <button
              key={key}
              className={`nav-item ${page === key ? "active" : ""}`}
              onClick={() => go(key)}
              aria-current={page === key ? "page" : undefined}
            >
              <TrainingGlyph route={key} size={23} />
              <span>{label}</span>
            </button>
          ))}
        </nav>
        {data?.active && (
          <button className="resume-sidebar" onClick={() => go("workout")}>
            <span className="pulse-dot" />
            <span className="button-copy">
              Workout in progress<small>{data.active.name}</small>
            </span>
            <Play size={16} />
          </button>
        )}
        <div className="sidebar-bottom">
          <a
            className="nav-item tour-link"
            href="/tour/"
            target="_blank"
            rel="noopener noreferrer"
            aria-label="Explore FORMA (opens in a new tab)"
          >
            <Orbit size={20} aria-hidden="true" />
            Explore FORMA
            <ArrowUpRight size={16} aria-hidden="true" />
          </a>
          {account?.user && unsynced && (
            <p className="navigation-save-state">Changes pending</p>
          )}
          <button
            className={`nav-item ${page === "account" ? "active" : ""}`}
            onClick={() => go("account")}
            aria-current={page === "account" ? "page" : undefined}
          >
            <UserRound size={20} />
            Account
          </button>
          <button
            className={`nav-item ${page === "settings" ? "active" : ""}`}
            onClick={() => go("settings")}
            aria-current={page === "settings" ? "page" : undefined}
          >
            <Settings size={20} />
            Settings
          </button>
          {account?.user ? (
            <ProfileMenu
              name={displayName}
              email={account.user.email}
              initials={initials}
              onManage={() => go("account")}
              onSignOut={async () => {
                if (!confirmUnsyncedSignOut(unsynced)) return;
                await account.signOut();
                notify?.("You’ve signed out.");
                go("account");
              }}
              onError={() =>
                notify?.(
                  "Could not sign out. Check your connection and try again.",
                )
              }
            />
          ) : (
            <button className="profile-button" onClick={() => go("account")}>
              <span className="avatar">{initials}</span>
              <span className="button-copy">
                <strong>{displayName}</strong>
                <small>Guest workspace</small>
              </span>
              <ChevronRight size={16} />
            </button>
          )}
          <nav className="legal-links" aria-label="Legal">
            <a
              href="#privacy"
              aria-current={page === "privacy" ? "page" : undefined}
              onClick={(event) => {
                event.preventDefault();
                go("privacy");
              }}
            >
              Privacy
            </a>
            <a
              href="#terms"
              aria-current={page === "terms" ? "page" : undefined}
              onClick={(event) => {
                event.preventDefault();
                go("terms");
              }}
            >
              Terms
            </a>
          </nav>
        </div>
      </aside>
      {mobile && navigationItems.some(([route]) => route === page) && (
        <nav
          className="quick-training"
          inert={open}
          hidden={open}
          aria-label="Quick navigation"
          style={{
            "--current": navigationItems.findIndex(([key]) => key === page),
          }}
        >
          {navigationItems.map(([key], index) => (
            <a
              key={key}
              href={`#${key}`}
              // These are primary controls. Keep them in Safari's regular
              // Tab sequence even when Tab skips ordinary page links.
              tabIndex={0}
              aria-current={page === key ? "page" : undefined}
              onClick={(event) => {
                if (
                  event.metaKey ||
                  event.ctrlKey ||
                  event.shiftKey ||
                  event.altKey
                )
                  return;
                event.preventDefault();
                go(key);
              }}
            >
              <TrainingGlyph route={key} size={22} />
              <span>{quickNames[index]}</span>
            </a>
          ))}
        </nav>
      )}
    </>
  );
}

// Signed-in profile row: opens a small menu above it, following the WAI-ARIA
// menu button pattern (arrow keys, Home/End, Escape returns focus).
function ProfileMenu({ name, email, initials, onManage, onSignOut, onError }) {
  const [open, setOpen] = useState(false);
  const [busy, setBusy] = useState(false);
  const wrapper = useRef(null);
  const trigger = useRef(null);
  const menu = useRef(null);
  useEffect(() => {
    if (!open) return;
    menu.current?.querySelector('[role="menuitem"]')?.focus();
    const outside = (event) => {
      if (!wrapper.current?.contains(event.target)) setOpen(false);
    };
    document.addEventListener("pointerdown", outside);
    return () => document.removeEventListener("pointerdown", outside);
  }, [open]);
  function close() {
    setOpen(false);
    trigger.current?.focus();
  }
  function onKeyDown(event) {
    const items = [...menu.current.querySelectorAll('[role="menuitem"]')];
    const index = items.indexOf(document.activeElement);
    const move = {
      ArrowDown: (index + 1) % items.length,
      ArrowUp: (index - 1 + items.length) % items.length,
      Home: 0,
      End: items.length - 1,
    }[event.key];
    if (move !== undefined) {
      event.preventDefault();
      items[move].focus();
    } else if (event.key === "Escape") {
      // Keep the phone drawer open; only the menu closes.
      event.preventDefault();
      event.stopPropagation();
      close();
    } else if (event.key === "Tab") close();
  }
  return (
    <div className="profile-menu-wrap" ref={wrapper}>
      {open && (
        <div
          ref={menu}
          id="profile-menu"
          role="menu"
          tabIndex={-1}
          aria-label="Account menu"
          className="profile-menu"
          onKeyDown={onKeyDown}
        >
          <button
            type="button"
            role="menuitem"
            tabIndex={-1}
            onClick={() => {
              setOpen(false);
              onManage();
            }}
          >
            <UserRound size={17} />
            Manage account
          </button>
          <button
            type="button"
            role="menuitem"
            tabIndex={-1}
            className="profile-menu-signout"
            aria-disabled={busy || undefined}
            onClick={async () => {
              if (busy) return;
              setBusy(true);
              try {
                await onSignOut();
                setOpen(false);
              } catch {
                onError();
              } finally {
                setBusy(false);
              }
            }}
          >
            <LogOut size={17} />
            {busy ? "Signing out…" : "Sign out"}
          </button>
        </div>
      )}
      <button
        ref={trigger}
        type="button"
        className="profile-button"
        aria-label={`Account menu: ${name}, ${email}`}
        aria-haspopup="menu"
        aria-expanded={open}
        aria-controls={open ? "profile-menu" : undefined}
        onClick={() => setOpen((value) => !value)}
        onKeyDown={(event) => {
          if (event.key === "ArrowUp" || event.key === "ArrowDown") {
            event.preventDefault();
            setOpen(true);
          }
        }}
      >
        <span className="avatar">{initials}</span>
        <span className="button-copy">
          <strong>{name}</strong>
          <small>{email}</small>
        </span>
        <ChevronUp size={16} className="profile-chevron" />
      </button>
    </div>
  );
}
