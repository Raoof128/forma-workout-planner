import { memo, useMemo, useRef, useState } from "react";
import {
  ArrowUpRight,
  Play,
  ChevronRight,
  Plus,
  Pencil,
  Trash2,
} from "lucide-react";
import {
  displayDate,
  exerciseById,
  formatTime,
  sessionSets,
  sessionVolume,
} from "../data";
import { loggedText } from "../exerciseLoad.js";
import { tracksLoadReps } from "../exerciseMetrics.js";
import { progressRecords } from "../progressSummary.js";
import { entryKey } from "../routineProgramming.js";
import HistoryEditor, { useConfirmationFocus } from "./HistoryEditor";
import { Button, Modal, PageHeading } from "./UI";
import { studioImage } from "../studio.js";
import SessionPrint from "./SessionPrint.jsx";
import {
  WatchBadge,
  WatchSummaryPanel,
  WatchTotalsPanel,
} from "./WatchSummary";

const day = { day: "numeric", month: "short" };
const fullDate = {
  weekday: "long",
  day: "numeric",
  month: "long",
  year: "numeric",
};
const time = { hour: "numeric", minute: "2-digit" };
const newestFirst = (a, b) => Date.parse(b.date) - Date.parse(a.date);
const countText = (count, noun) => `${count} ${noun}${count === 1 ? "" : "s"}`;
// Keep fractional measurements readable, including positive loads below 0.001.
const measurement = new Intl.NumberFormat("en-AU", {
  maximumSignificantDigits: 15,
});
const number = (value) =>
  value > 0 && value < 0.000001 ? String(value) : measurement.format(value);

function TrainingTotals({ history, journal = false }) {
  const sets = history.reduce((n, session) => n + sessionSets(session), 0);
  const total = journal
    ? Math.round(history.reduce((n, session) => n + session.duration, 0) / 60)
    : history.reduce((n, session) => n + sessionVolume(session), 0);
  const metrics = [
    [history.length, "Workouts completed"],
    [sets, "Sets completed"],
    [number(total), journal ? "Minutes trained" : "Total volume · kg × reps"],
  ];
  return (
    <section
      className="progress-stats"
      aria-label={journal ? "Workout history summary" : "All workouts"}
    >
      {metrics.map(([value, label]) => (
        <div className="progress-stat" key={label}>
          <strong style={{ "--digits": String(value).length }}>{value}</strong>
          <span>{label}</span>
        </div>
      ))}
    </section>
  );
}

// A session can mix lifting, timed work and distance. Never add metres or
// seconds to volume, or confuse time under a timer with elapsed session time.
function sessionFacts(session) {
  let total = 0;
  let seconds = 0;
  let metres = 0;
  let lifting = false;
  for (const entry of session.exercises) {
    total += entry.sets.length;
    const exercise = exerciseById.get(entry.exerciseId);
    if (!exercise) continue;
    for (const set of entry.sets) {
      if (!set.done) continue;
      if (tracksLoadReps(exercise)) lifting = true;
      if (
        exercise.metric === "duration" ||
        exercise.metric === "duration_distance"
      ) {
        seconds += set.durationSeconds || 0;
      }
      if (
        exercise.metric === "duration_distance" ||
        exercise.metric === "load_distance"
      ) {
        metres += set.distanceMeters || 0;
      }
    }
  }
  const done = sessionSets(session);
  const volume = lifting ? sessionVolume(session) : 0;
  const measures = [];
  if (lifting) measures.push([number(volume), "kg × reps", "Lifting volume"]);
  if (seconds) measures.push([number(seconds), "sec", "Timed sets"]);
  if (metres) measures.push([number(metres), "m", "Distance"]);
  return { total, done, measures, volume };
}

function SessionFacts({ session, showMap = false }) {
  const { total, done, measures } = sessionFacts(session);
  return (
    <div className="session-facts">
      <span>
        <strong>{formatTime(session.duration)}</strong>
        Duration
      </span>
      <span>
        <strong>
          {done} of {total}
        </strong>
        Sets completed
      </span>
      {measures.map(([value, unit, label]) => (
        <span key={label}>
          <strong>
            {value} <small>{unit}</small>
          </strong>
          {label}
        </span>
      ))}
      {showMap && total > 0 && (
        <span className="session-map" aria-hidden="true">
          {total <= 40 && session.exercises.length <= 12 ? (
            session.exercises.map((entry) => (
              <span
                key={entryKey(entry)}
                style={{ flexGrow: entry.sets.length }}
              >
                {entry.sets.map((set, index) => (
                  <i key={index} className={set.done ? "filled" : ""} />
                ))}
              </span>
            ))
          ) : (
            <i
              className="filled"
              style={{ width: `${(100 * done) / total}%` }}
            />
          )}
        </span>
      )}
    </div>
  );
}

function JournalRow({ session, latest, onReview }) {
  return (
    <button
      type="button"
      className={`history-row${latest ? " latest-workout" : ""}`}
      onClick={(event) => {
        // A mouse click in Safari doesn't focus the modal opener.
        event.currentTarget.focus({ preventScroll: true });
        onReview(session);
      }}
    >
      <div className="journal-name">
        <time dateTime={session.date}>
          {latest && "Latest workout · "}
          {displayDate(session.date, { weekday: "short", ...day })} ·{" "}
          {displayDate(session.date, time)}
        </time>
        <h3>{session.name}</h3>
        <WatchBadge watch={session.watch} />
      </div>
      <SessionFacts session={session} showMap={latest} />
      <ChevronRight size={22} aria-hidden="true" />
    </button>
  );
}

// The last checked set for an exercise is comparable across routines. Search
// strictly earlier workouts only. Repeated rows keep their own set numbering.
const movement = (entry) =>
  `${entry.perSide ? "side" : "total"}:${entry.exerciseId}`;
function priorSets(session, sorted) {
  const remaining = new Set(session.exercises.map(movement));
  const previous = new Map();
  const cutoff = Date.parse(session.date);
  for (const candidate of sorted) {
    if (!remaining.size) break;
    if (Date.parse(candidate.date) >= cutoff || candidate.id === session.id)
      continue;
    for (let i = candidate.exercises.length - 1; i >= 0; i--) {
      const entry = candidate.exercises[i];
      const key = movement(entry);
      if (!remaining.has(key)) continue;
      const set = entry.sets.findLast((item) => item.done);
      if (!set) continue;
      previous.set(key, { set, date: candidate.date });
      remaining.delete(key);
    }
  }
  return previous;
}

function SessionRecap({ session, sorted }) {
  const prior = priorSets(session, sorted);
  return (
    <>
      <h2>{session.name}</h2>
      <time dateTime={session.date}>
        {displayDate(session.date, fullDate)} ·{" "}
        {displayDate(session.date, time)}
      </time>
      <SessionFacts session={session} showMap />
      <SessionPrint session={session} />
      <WatchSummaryPanel watch={session.watch} />
      <h3>Set log</h3>
      {session.exercises.map((entry) => {
        const exercise = exerciseById.get(entry.exerciseId);
        const previous = prior.get(movement(entry));
        const completed = entry.sets.filter((set) => set.done).length;
        return (
          <section className="history-exercise" key={entryKey(entry)}>
            <h4>
              {exercise.name}
              <small>
                {completed} of {countText(entry.sets.length, "set")}
              </small>
            </h4>
            {completed > 0 && (
              <ul>
                {entry.sets.map(
                  (set, index) =>
                    set.done && (
                      <li key={index}>
                        <span>Set {index + 1}</span>
                        <strong>{loggedText(exercise, set)}</strong>
                        {set.rpe != null && <span>RPE {set.rpe}</span>}
                      </li>
                    ),
                )}
              </ul>
            )}
            {completed > 0 && previous && (
              <p>
                Previous workout ·{" "}
                {displayDate(previous.date, { ...day, year: "numeric" })} at{" "}
                {displayDate(previous.date, time)} · Last set{" "}
                {loggedText(exercise, previous.set)}
              </p>
            )}
          </section>
        );
      })}
      {session.notes && (
        <div className="tip journal-notes">
          <h3>Workout notes</h3>
          <p>{session.notes}</p>
        </div>
      )}
    </>
  );
}

function WorkoutDetails({ session, sorted, onClose, onEdit, onDelete }) {
  const [mode, setMode] = useState("review");
  const confirming = mode !== "review";
  const pending = mode === "pending";
  const locked = useRef(false);
  const [opener, keep] = useConfirmationFocus(confirming && !pending);
  function close() {
    if (locked.current) return;
    if (confirming) setMode("review");
    else onClose();
  }
  async function remove() {
    if (locked.current) return;
    locked.current = true;
    setMode("pending");
    try {
      if (await onDelete(session)) onClose();
      else setMode("error");
    } catch {
      setMode("error");
    } finally {
      locked.current = false;
    }
  }
  return (
    <Modal
      title={confirming ? "Delete this workout?" : "Workout complete"}
      onClose={close}
      wide
    >
      {confirming ? (
        <div className="modal-content journal-confirm" aria-busy={pending}>
          <p>
            Deleting <strong>{session.name}</strong> from{" "}
            {displayDate(session.date, fullDate)} at{" "}
            {displayDate(session.date, time)} will recalculate your progress.
            Your routines stay unchanged.
          </p>
          {mode === "error" && (
            <p className="error" role="alert">
              Could not delete this workout. Review your history before trying
              again.
            </p>
          )}
          <div className="modal-actions">
            <Button
              ref={keep}
              variant="secondary"
              onClick={close}
              disabled={pending}
            >
              Keep workout
            </Button>
            <Button
              variant="danger-solid"
              disabled={pending}
              loading={pending}
              onClick={remove}
            >
              Delete workout
            </Button>
          </div>
        </div>
      ) : (
        <div className="modal-content session-recap">
          <SessionRecap session={session} sorted={sorted} />
          <div className="modal-actions">
            <Button
              ref={opener}
              variant="secondary"
              onClick={() => setMode("confirm")}
            >
              <Trash2 size={16} aria-hidden="true" /> Delete workout
            </Button>
            <Button variant="lime" onClick={onEdit}>
              <Pencil size={16} aria-hidden="true" /> Edit workout
            </Button>
          </div>
        </div>
      )}
    </Modal>
  );
}

// Opening a dialog must not recreate every historical workout row.
const Archive = memo(function Archive({ sorted, onReview }) {
  const months = new Map();
  for (const session of sorted) {
    const month = displayDate(session.date, { month: "long", year: "numeric" });
    if (!months.has(month)) months.set(month, []);
    months.get(month).push(session);
  }
  return (
    <>
      <TrainingTotals history={sorted} journal />
      {[...months].map(([month, sessions]) => (
        <section className="journal-month" key={month} aria-label={month}>
          <header>
            <h2>{month}</h2>
            <span>{countText(sessions.length, "session")}</span>
          </header>
          {sessions.map((session) => (
            <JournalRow
              key={session.id}
              session={session}
              latest={sorted[0].id === session.id}
              onReview={onReview}
            />
          ))}
        </section>
      ))}
    </>
  );
});

function FirstSession({ active, routine, onStart, journal = false }) {
  const plan = active ?? routine;
  const sets = plan?.exercises.reduce(
    (sum, row) => sum + (active ? row.sets.length : row.sets),
    0,
  );
  const action = active
    ? "Resume workout"
    : routine
      ? "Start workout"
      : "Create routine";
  return (
    <section className="first-session">
      <div>
        <h2>{journal ? "No workouts saved yet" : "Your first benchmark"}</h2>
        <p>
          {journal
            ? "Save a workout to revisit each set, edit your log and make a Session Print."
            : "Finish a workout to see your completed sets, lifting volume and personal bests."}
        </p>
        <div className="first-plan">
          {plan ? (
            <>
              <h3>{plan.name}</h3>
              <p>
                {countText(plan.exercises.length, "exercise")} ·{" "}
                {active
                  ? `${sessionSets(active)} of ${sets} sets done`
                  : countText(sets, "set")}
              </p>
            </>
          ) : (
            <h3>Choose your exercises and set targets.</h3>
          )}
          <Button variant="lime" onClick={onStart}>
            {plan ? (
              <Play size={19} aria-hidden="true" fill="currentColor" />
            ) : (
              <Plus size={19} aria-hidden="true" />
            )}
            {action}
          </Button>
        </div>
      </div>
      <img src={studioImage(routine?.image)} alt="" />
    </section>
  );
}

export function WorkoutHistory({
  history,
  active,
  routine,
  onStart,
  onSave,
  onDelete,
}) {
  const [detail, setDetail] = useState(null);
  const [editing, setEditing] = useState(false);
  const sorted = useMemo(() => [...history].sort(newestFirst), [history]);
  return (
    <div className="training-journal">
      <PageHeading title="Workout history">
        <a className="text-button" href="#progress">
          View progress <ArrowUpRight size={18} aria-hidden="true" />
        </a>
      </PageHeading>
      {!history.length ? (
        <FirstSession
          active={active}
          routine={routine}
          onStart={onStart}
          journal
        />
      ) : (
        <Archive sorted={sorted} onReview={setDetail} />
      )}
      {detail && !editing && (
        <WorkoutDetails
          session={detail}
          sorted={sorted}
          onClose={() => setDetail(null)}
          onEdit={() => setEditing(true)}
          onDelete={onDelete}
        />
      )}
      {detail && editing && (
        <HistoryEditor
          session={detail}
          onClose={() => setEditing(false)}
          onSave={async (next, original) => {
            if (await onSave(next, original)) {
              setDetail(next);
              setEditing(false);
              return true;
            }
            return false;
          }}
        />
      )}
    </div>
  );
}

// Shared zero baseline. Keep tick steps integral for counts and allow decimal
// steps for small loads. All-zero sessions still have a readable baseline.
function chartScale(maximum, sets) {
  if (!maximum) return [0];
  const order = 10 ** Math.floor(Math.log10(maximum / 4));
  const step =
    [1, 2, 2.5, 5, 10]
      .map((factor) => factor * order)
      .find(
        (value) => value * 4 >= maximum && (!sets || Number.isInteger(value)),
      ) || maximum;
  return Array.from(
    { length: Math.ceil(maximum / step) + 1 },
    (_, index) => index * step,
  );
}

function TrainingChart({ recent }) {
  const [selectedId, setSelectedId] = useState(null);
  const [metric, setMetric] = useState(null);
  const hasVolume = recent.some((item) => item.volume > 0);
  const sets = (metric ?? (hasVolume ? "volume" : "sets")) === "sets";
  const selected =
    recent.find((item) => item.session.id === selectedId) || recent.at(-1);
  const value = (item) => (sets ? item.done : item.volume);
  const ticks = chartScale(Math.max(...recent.map(value)), sets);
  const ceiling = ticks.at(-1) || 1;
  const unit = sets ? "sets" : "kg × reps";
  const { session, done, total, measures } = selected;
  return (
    <section
      className="progress-chart"
      data-single={recent.length === 1 || undefined}
      aria-labelledby="training-metric"
    >
      <header>
        <div>
          <h2 id="training-metric">
            {sets ? "Completed sets" : "Training volume"}
          </h2>
          <p>
            {recent.length === 1
              ? "First workout"
              : `Last ${recent.length} workouts`}{" "}
            · {unit}
          </p>
        </div>
        <div
          className="metric-choice"
          role="group"
          aria-label="Chart measurement"
        >
          <button
            type="button"
            aria-pressed={!sets}
            onClick={() => setMetric("volume")}
          >
            Volume
          </button>
          <button
            type="button"
            aria-pressed={sets}
            onClick={() => setMetric("sets")}
          >
            Sets
          </button>
        </div>
      </header>
      <div className="training-plot">
        <div className="training-grid" aria-hidden="true">
          {ticks.map((tick) => (
            <span key={tick} style={{ bottom: `${(tick / ceiling) * 100}%` }}>
              {number(tick)}
            </span>
          ))}
        </div>
        <div
          className="volume-chart"
          role="group"
          aria-label="Select a workout"
        >
          {recent.map((item, index) => {
            const { session: workout } = item;
            const exact = sets
              ? countText(item.done, "set")
              : `${number(item.volume)} kg × reps`;
            return (
              <div key={workout.id}>
                <button
                  type="button"
                  aria-pressed={selected === item}
                  style={{ "--amount": `${(value(item) / ceiling) * 100}%` }}
                  onClick={() => setSelectedId(workout.id)}
                >
                  <strong>{number(value(item))}</strong>
                  <span className="volume-bar" />
                  <span className="plot-date">
                    {displayDate(workout.date, day)}
                  </span>
                  <span className="sr-only">
                    {", "}
                    {workout.name}, {index + 1} of {recent.length},{" "}
                    {displayDate(workout.date, fullDate)},{" "}
                    {displayDate(workout.date, time)}, {exact}
                  </span>
                </button>
              </div>
            );
          })}
        </div>
      </div>
      <div className="chart-readout" aria-live="polite" aria-atomic="true">
        <time dateTime={session.date}>
          {displayDate(session.date, { ...day, year: "numeric" })} ·{" "}
          {displayDate(session.date, time)}
        </time>
        <strong>{session.name}</strong>
        <span>
          {done} of {countText(total, "set")} · {formatTime(session.duration)}
        </span>
        {measures.map(([amount, unit, label]) => (
          <span key={label}>
            {amount} {unit}
          </span>
        ))}
      </div>
      {!hasVolume && (
        <p className="chart-note">
          No lifting volume in these workouts. Bodyweight, timed and distance
          sets still count toward completed sets.
        </p>
      )}
    </section>
  );
}

function PersonalBests({ records }) {
  return (
    <section className="records">
      <h2>Personal bests</h2>
      {records.length ? (
        <>
          <table aria-label="Personal bests by exercise">
            <thead>
              <tr className="record-row record-labels">
                <th scope="col">Exercise</th>
                <th scope="col">Max weight</th>
                <th scope="col">Est. 1RM</th>
              </tr>
            </thead>
            <tbody>
              {records.map((record) => (
                <tr className="record-row" key={record.id}>
                  <th scope="row">{record.name}</th>
                  <td>{record.maxWeight} kg</td>
                  <td>
                    {record.oneRM
                      ? `${Math.round(record.oneRM * 10) / 10} kg`
                      : "—"}
                  </td>
                </tr>
              ))}
            </tbody>
          </table>
          <p>
            A single rep uses the recorded load. Estimates of your one-rep max
            use the Epley formula for 2–12 reps.
          </p>
        </>
      ) : (
        <p>
          Complete a set with weight and reps to start tracking your personal
          bests.
        </p>
      )}
    </section>
  );
}

export function Progress({ history, active, routine, onStart }) {
  const recent = [...history]
    .sort(newestFirst)
    .slice(0, 8)
    .reverse()
    .map((session) => ({
      session,
      ...sessionFacts(session),
    }));
  return (
    <div className="training-progress">
      <PageHeading title="Progress">
        <a className="text-button" href="#history">
          Workout history <ArrowUpRight size={18} aria-hidden="true" />
        </a>
      </PageHeading>
      {!history.length ? (
        <FirstSession active={active} routine={routine} onStart={onStart} />
      ) : (
        <>
          <TrainingTotals history={history} />
          <TrainingChart recent={recent} />
          <WatchTotalsPanel history={history} />
          <PersonalBests records={progressRecords(history)} />
        </>
      )}
    </div>
  );
}
