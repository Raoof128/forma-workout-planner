import { useMemo, useState } from "react";
import {
  ArrowRight,
  CalendarDays,
  ChevronLeft,
  ChevronRight,
  Play,
  Plus,
  SlidersHorizontal,
} from "lucide-react";
import { Button, RoutineCard } from "./UI";
import { weekDates, dateKey, displayDate, sessionSets } from "../data";
import { sessionBanner, studioImage } from "../studio";

const counter = (n) => String(n).padStart(2, "0");

const compactBanner = "(max-width: 700px)";

function SessionArtwork({ image }) {
  const compact = studioImage(image);
  const wide = sessionBanner(image);
  // WebKit can fetch the detached img before React attaches it to picture.
  // Match that first request to the viewport. Native sources handle rotation.
  const [fallback] = useState(() =>
    window.matchMedia(compactBanner).matches ? compact : wide,
  );
  return (
    <picture>
      <source media={compactBanner} srcSet={compact} />
      <source srcSet={wide} />
      <img src={fallback} alt="" fetchPriority="high" />
    </picture>
  );
}

function TodayHeader({ onSchedule }) {
  const now = new Date();
  return (
    <header className="today-header">
      <h1>Today</h1>
      <time dateTime={dateKey(now)}>
        <CalendarDays size={22} aria-hidden="true" />
        <span className="wide-date">
          {displayDate(now, { weekday: "long", day: "numeric", month: "long" })}
        </span>
        <span className="compact-date">
          {displayDate(now, {
            weekday: "short",
            day: "numeric",
            month: "short",
          })}
        </span>
      </time>
      <button className="schedule-link" onClick={onSchedule}>
        Edit schedule
      </button>
    </header>
  );
}

function RoutineChoice({ routines, index, select }) {
  const size = routines.length;
  const step = (by) => select(routines[(index + by + size) % size].id);
  return (
    <div className="routine-switch" role="group" aria-label="Next session">
      <button onClick={() => step(-1)} aria-label="Previous routine">
        <ChevronLeft aria-hidden="true" />
      </button>
      <label className="session-index">
        <span aria-hidden="true">
          {counter(index + 1)} / {counter(size)}
        </span>
        <select
          aria-label="Choose next session"
          value={routines[index].id}
          onChange={(event) => select(event.target.value)}
        >
          {routines.map((item) => (
            <option key={item.id} value={item.id}>
              {item.name}
            </option>
          ))}
        </select>
      </label>
      <button onClick={() => step(1)} aria-label="Next routine">
        <ChevronRight aria-hidden="true" />
      </button>
    </div>
  );
}

function SessionHero({ data, onStart, onCut, busy }) {
  const { active, history, routines } = data;
  const [preferred, setPreferred] = useState("");
  // History may be imported out of order. A change in archived routines
  // must not leave the carousel pointing at a removed prescription.
  const latest = history.reduce(
    (recent, session) =>
      !recent || Date.parse(session.date) > Date.parse(recent.date)
        ? session
        : recent,
    null,
  );
  const last = routines.findIndex((item) => item.id === latest?.routineId);
  const chosen = routines.findIndex((item) => item.id === preferred);
  const index =
    chosen >= 0 ? chosen : (last + 1) % Math.max(1, routines.length);
  const routine = active
    ? routines.find((item) => item.id === active.routineId)
    : routines[index];
  const image = routine?.image ?? 0;
  const name = active?.name ?? routine?.name ?? "Create a routine";
  const entries = active?.exercises ?? routine?.exercises ?? [];
  const sets = entries.reduce(
    (sum, row) => sum + (active ? row.sets.length : row.sets),
    0,
  );
  const action = active
    ? "Resume workout"
    : routine
      ? "Start workout"
      : "Create routine";

  return (
    <section
      className="hero"
      aria-label={active ? "Active workout" : "Next workout"}
    >
      <div className="studio-photo" data-cover={image} aria-hidden="true">
        <SessionArtwork key={image} image={image} />
      </div>
      <div className="session-copy">
        <div aria-live="polite" aria-atomic="true">
          <h2 className={name.length > 30 ? "long-session" : undefined}>
            {name}
          </h2>
          {entries.length ? (
            <p className="session-description">
              <span>
                {entries.length}{" "}
                {entries.length === 1 ? "exercise" : "exercises"}
              </span>
              <span>
                {active ? sessionSets(active) + " of " : ""}
                {sets} {sets === 1 ? "set" : "sets"}
                {active ? " done" : ""}
              </span>
              {!active && routine?.minutes > 0 && (
                <span>{routine.minutes} min</span>
              )}
            </p>
          ) : (
            <p className="session-description">
              Choose exercises and set your targets.
            </p>
          )}
        </div>
        <div className="session-actions">
          <Button
            className="start-session"
            variant="lime"
            onClick={() => onStart(routine)}
            disabled={busy}
          >
            {!routine && !active ? (
              <Plus size={22} />
            ) : (
              <Play size={22} fill="currentColor" />
            )}
            {action}
          </Button>
          {!active && routine && (
            <button
              className="open-session-cut"
              onClick={(event) => {
                // Safari does not focus a tapped button. Restore the same
                // place on Today when a keyboard user closes the preview.
                event.currentTarget.focus({ preventScroll: true });
                onCut(routine);
              }}
              disabled={busy}
              aria-haspopup="dialog"
            >
              <SlidersHorizontal size={22} aria-hidden="true" />
              Session Cut
            </button>
          )}
        </div>
      </div>
      {!active && routines.length > 1 && (
        <RoutineChoice
          routines={routines}
          index={index}
          select={setPreferred}
        />
      )}
    </section>
  );
}

function WeekGoal({ count, goal }) {
  const ratio = goal > 0 ? Math.min(1, count / goal) : 0;
  return (
    <div className="weekly-target">
      <svg viewBox="0 0 64 64" aria-hidden="true" fill="none" strokeWidth="7">
        <circle cx="32" cy="32" r="27" stroke="var(--line)" />
        {ratio > 0 && (
          <circle
            className="weekly-target-fill"
            cx="32"
            cy="32"
            r="27"
            stroke="var(--accent)"
            strokeLinecap="round"
            pathLength="100"
            strokeDasharray="100"
            strokeDashoffset={100 * (1 - ratio)}
            transform="rotate(-90 32 32)"
          />
        )}
      </svg>
      <div>
        <strong>
          {count} / {goal}
        </strong>
        <span>weekly goal</span>
      </div>
    </div>
  );
}

function TrainingWeek({ data }) {
  const [offset, setOffset] = useState(0);
  const [selected, setSelected] = useState(null);
  const dates = weekDates(offset);
  const today = dateKey();
  const logged = useMemo(() => {
    const totals = new Map();
    for (const session of data.history) {
      const day = dateKey(session.date);
      totals.set(day, (totals.get(day) ?? 0) + 1);
    }
    return totals;
  }, [data.history]);
  const counts = dates.map((day) => logged.get(dateKey(day)) ?? 0);
  const maximum = Math.max(1, ...counts);
  const total = counts.reduce((sum, n) => sum + n, 0);
  const chosen =
    dates.find((day) => dateKey(day) === (selected ?? today)) ??
    dates.find((day) => dateKey(day) === today) ??
    dates[0];
  const label =
    displayDate(dates[0], { day: "numeric", month: "short" }) +
    " – " +
    displayDate(dates[6], { day: "numeric", month: "short", year: "numeric" });

  function moveWeek(by) {
    const next = offset + by;
    setOffset(next);
    setSelected(next === 0 ? null : dateKey(weekDates(next)[0]));
  }
  return (
    <section className="studio-week" aria-label="Training calendar">
      <div className="week-rail">
        <div className="calendar-heading">
          <span
            className={offset ? "date-range" : undefined}
            aria-live="polite"
          >
            {offset === 0 ? "This week" : label}
          </span>
          <div className="calendar-arrows">
            <button aria-label="Previous week" onClick={() => moveWeek(-1)}>
              <ChevronLeft size={19} />
            </button>
            <button aria-label="Next week" onClick={() => moveWeek(1)}>
              <ChevronRight size={19} />
            </button>
          </div>
        </div>
        <div className="week-chart">
          {dates.map((day, index) => {
            const key = dateKey(day);
            const planned = data.schedule.includes(index);
            const done = counts[index];
            const current = key === dateKey(chosen);
            return (
              <button
                key={key}
                className="day"
                aria-pressed={current}
                aria-current={key === today ? "date" : undefined}
                onClick={() => setSelected(key)}
                title={planned ? "Training planned" : "Recovery day"}
              >
                <span>{displayDate(day, { weekday: "short" })}</span>{" "}
                <strong>{day.getUTCDate()}</strong>
                <span className="sr-only">
                  {", " +
                    displayDate(day, {
                      weekday: "long",
                      day: "numeric",
                      month: "long",
                    }) +
                    ", " +
                    done +
                    (done === 1 ? " workout" : " workouts") +
                    " logged, " +
                    (planned ? "training planned" : "recovery day")}
                </span>
                <i
                  aria-hidden="true"
                  className={done ? "logged" : planned ? "planned" : "recovery"}
                >
                  <span
                    className="bar"
                    style={{ height: (done / maximum) * 100 + "%" }}
                  />
                  {done > 0 && <b>{done}</b>}
                </i>
              </button>
            );
          })}
        </div>
        <WeekGoal count={total} goal={data.profile.goal} />
      </div>
      {(dateKey(chosen) !== today || selected) && (
        <div className="calendar-detail">
          <span role="status">
            {displayDate(chosen, {
              weekday: "long",
              day: "numeric",
              month: "long",
            })}
            {" · "}
            {logged.get(dateKey(chosen)) ?? 0}{" "}
            {(logged.get(dateKey(chosen)) ?? 0) === 1 ? "workout" : "workouts"}{" "}
            logged
            {" · "}
            {data.schedule.includes((chosen.getUTCDay() + 6) % 7)
              ? "Training planned"
              : "Recovery day"}
          </span>
          {offset !== 0 && (
            <button className="text-button" onClick={() => moveWeek(-offset)}>
              This week
            </button>
          )}
        </div>
      )}
    </section>
  );
}

export default function Overview({
  data,
  saved,
  memberMode = false,
  changesPending = false,
  workspaceStatus,
  onStart,
  onCut,
  busy,
  onRoutine,
  onNavigate,
  onSchedule,
}) {
  return (
    <div className="studio-today">
      <TodayHeader onSchedule={onSchedule} />
      <SessionHero data={data} onStart={onStart} onCut={onCut} busy={busy} />
      <TrainingWeek data={data} />
      {data.routines.length > 0 && (
        <section className="routines-section">
          <div className="section-title">
            <h2>My routines</h2>
            <button
              className="text-button"
              onClick={() => onNavigate("routines")}
            >
              View all <ArrowRight size={20} />
            </button>
          </div>
          <div className="routine-grid">
            {data.routines.slice(0, 3).map((item) => (
              <RoutineCard key={item.id} routine={item} onClick={onRoutine} />
            ))}
          </div>
        </section>
      )}
      <p className="dashboard-footnote">
        <span
          className="small-status"
          data-pending={changesPending || !saved}
        />
        {memberMode
          ? accountSaveLabel(workspaceStatus, changesPending, busy)
          : saved
            ? "Guest workouts are saved in this browser."
            : "Changes are temporary. Export your data in Settings."}
      </p>
    </div>
  );
}

function accountSaveLabel(status, pending, busy) {
  if (busy) return "Saving to your account…";
  if (pending) return "Changes pending. Open Account to review them.";
  if (status === "ready") return "Saved to your account.";
  if (status === "refreshing") return "Checking for changes…";
  return "Couldn’t confirm account sync. Open Account to retry.";
}
