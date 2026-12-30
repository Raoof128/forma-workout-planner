import {
  memo,
  useEffect,
  useId,
  useState,
  useEffectEvent,
  useRef,
} from "react";
import {
  Check,
  Plus,
  Timer,
  Pause,
  Play,
  SkipForward,
  Flag,
  ChevronLeft,
  Trash2,
  ChevronDown,
  BookOpen,
  Minus,
  ArrowUp,
  ArrowDown,
  ArrowLeftRight,
} from "lucide-react";
import { Button, PageHeading, Modal } from "./UI";
import ExerciseGuide from "./ExerciseGuide";
import HoldTimer, { HOLD_MAX, HOLD_MIN } from "./HoldTimer";
import SavedField from "./SavedField";
import ActionsMenu from "./ActionsMenu";
import ExercisePicker from "./ExercisePicker";
import { exerciseById, formatTime, sessionSets, sessionVolume } from "../data";
import { watchWorkoutClock } from "../workoutClock";
import {
  logsSides,
  readSetValue,
  setFields,
  tracksLoadReps,
  validMeasurement,
} from "../exerciseMetrics.js";
import { holdUnit, usesHoldTimer, visibleFields } from "../exerciseLoad.js";
import { spokenField } from "../fieldNames.js";
import { timedVersion } from "../timedHolds.js";
import {
  addedEntry,
  moveEntry,
  removeEntry,
  replaceEntry,
  setsLostByReplacing,
  updateSetValue,
} from "../workoutSession.js";
import {
  entryKey,
  repsText,
  groupLabels,
  shouldRest,
  restRemaining,
  adjustRest,
  toggleRest,
} from "../routineProgramming.js";
// Whole units only (the legacy plank's timer moves in 10-second reps), and
// never longer than the set's field can record.
const holdMax = (unit) => Math.min(HOLD_MAX, unit.max);
const NOTES_IDLE_MS = 700;
function holdRemaining(timer, at) {
  if (!timer?.endsAt) return timer?.left ?? null;
  return Math.min(
    timer.left ?? timer.length,
    Math.max(0, Math.ceil((timer.endsAt - at) / 1000)),
  );
}

const clampHold = (seconds, unit) =>
  Math.min(
    holdMax(unit),
    Math.max(
      HOLD_MIN,
      unit.seconds,
      Math.round(seconds / unit.seconds) * unit.seconds,
    ),
  );

const setsDone = (entry) => entry.sets.filter((set) => set.done).length;
const nameOf = (entry) => exerciseById.get(entry.exerciseId).name;
const ordinal = (index) => String(index + 1).padStart(2, "0");

// Wait for disclosures and menus to close before locating the destination.
// Never interpolate imported identifiers into selectors or open a mobile
// keyboard just because someone jumped to a particular set.
function focusExercise(cards, key, target = ".actions-menu-trigger") {
  requestAnimationFrame(() => {
    const card = [
      ...(cards.current?.querySelectorAll(".log-exercise") ?? []),
    ].find((item) => item.dataset.entryKey === key);
    const control = card?.querySelector(target);
    if (!control) return;
    if (target === "h3") card.scrollIntoView({ block: "start" });
    else control.scrollIntoView({ block: "nearest" });
    control.focus({ preventScroll: true });
  });
}

// A ticking rest clock shouldn't rebuild the entire set navigator.
const WorkoutMap = memo(function WorkoutMap({
  entries,
  holdKey,
  cards,
  complete,
  total,
}) {
  const [open, setOpen] = useState(false);
  const toggle = useRef(null);
  const id = useId();
  const groups = groupLabels(entries);
  function jump(key, setIndex) {
    setOpen(false);
    focusExercise(
      cards,
      key,
      setIndex == null ? "h3" : `[data-set-index="${setIndex}"]`,
    );
  }
  function escape(event) {
    if (event.key !== "Escape" || !open) return;
    event.preventDefault();
    setOpen(false);
    toggle.current?.focus();
  }
  return (
    <div className="workout-map">
      <button
        type="button"
        className="workout-map-toggle"
        ref={toggle}
        aria-expanded={open}
        aria-controls={id}
        onClick={() => setOpen(!open)}
        onKeyDown={escape}
      >
        Set Map <ChevronDown size={18} aria-hidden="true" />
        <span className="workout-map-track" aria-hidden="true">
          {total > 48 || entries.length > 12 ? (
            <span className="workout-map-meter">
              <span
                style={{
                  transform: `scaleX(${complete / Math.max(1, total)})`,
                }}
              />
            </span>
          ) : (
            entries.map((entry) => (
              <span
                className="workout-map-group"
                key={entryKey(entry)}
                style={{ flexGrow: entry.sets.length }}
              >
                {entry.sets.map((set, index) => (
                  <span className={set.done ? "is-logged" : ""} key={index} />
                ))}
              </span>
            ))
          )}
        </span>
      </button>
      <div id={id} hidden={!open}>
        {open &&
          entries.map((entry, index) => {
            const key = entryKey(entry);
            const name = nameOf(entry);
            const done = setsDone(entry);
            return (
              <div key={key} className="workout-map-entry">
                <button
                  type="button"
                  className="workout-map-name"
                  onClick={() => jump(key)}
                  onKeyDown={escape}
                >
                  <span>{ordinal(index)}</span>
                  <span>
                    {entry.groupId && `${groups[index]} · `}
                    {name}
                    {holdKey === key && <small>Hold timer</small>}
                  </span>
                  <span>
                    {done}/{entry.sets.length}
                    <span className="sr-only"> sets completed</span>
                  </span>
                </button>
                <div className="workout-map-sets">
                  {entry.sets.map((set, setIndex) => (
                    <button
                      type="button"
                      key={setIndex}
                      className={set.done ? "is-logged" : ""}
                      aria-label={`Jump to ${name} set ${setIndex + 1}, ${set.done ? "completed" : "unfinished"}, exercise ${index + 1}`}
                      onClick={() => jump(key, setIndex)}
                      onKeyDown={escape}
                    >
                      {setIndex + 1}
                      {set.done && <Check size={14} aria-hidden="true" />}
                    </button>
                  ))}
                </div>
              </div>
            );
          })}
      </div>
    </div>
  );
});

export default function Workout({
  session,
  muted = false,
  fillSets = true,
  onFillSets,
  onUpdate,
  workoutHold,
  setWorkoutHold,
  onFinish,
  onCancel,
  onBack,
  notify,
}) {
  const announcedEnd = useRef(null);
  const cards = useRef(null);
  const fieldPrefix = useId();
  const invalidDrafts = useRef(new Set());
  // Removing a last set unmounts its input. A later set at the same index
  // must not inherit that input's unsaved error.
  useEffect(() => {
    if (!invalidDrafts.current.size) return;
    const live = new Map(
      session.exercises.map((entry) => [entryKey(entry), entry]),
    );
    for (const key of invalidDrafts.current) {
      const [row, index, field, exerciseId] = JSON.parse(key);
      const entry = live.get(row);
      if (
        !entry ||
        entry.exerciseId !== exerciseId ||
        !entry.sets[index] ||
        entry.sets[index].done ||
        (field !== "rpe" &&
          !visibleFields(exerciseById.get(exerciseId), entry).some(
            (item) => item.key === field,
          ))
      )
        invalidDrafts.current.delete(key);
    }
  }, [session.exercises]);
  const audio = useRef(null);
  function prepareCue() {
    if (muted) return;
    const Audio = window.AudioContext || window.webkitAudioContext;
    if (!Audio) return;
    try {
      audio.current ??= new Audio();
      void audio.current.resume().catch(() => {});
    } catch {
      /* Sound is optional on unsupported devices. */
    }
  }
  useEffect(
    () => () => {
      void audio.current?.close().catch(() => {});
    },
    [],
  );
  const [now, setNow] = useState(() => Date.now());
  const [confirm, setConfirm] = useState(false);
  const [guide, setGuide] = useState(null);
  const [saving, setSaving] = useState(false);
  const [restOpen, setRestOpen] = useState(false);
  // { mode: "add" } or { mode: "replace", key } while the exercise picker is open.
  const [picker, setPicker] = useState(null);
  const replacement =
    picker?.mode === "replace"
      ? session.exercises.find((item) => entryKey(item) === picker.key)
      : null;
  useEffect(() => {
    if (picker?.mode === "replace" && !replacement) setPicker(null);
  }, [picker, replacement]);
  // A change that would discard completed sets waits here for confirmation.
  const [pending, setPending] = useState(null);
  // The toggle flips at once; the profile save follows and wins if it fails.
  const [fill, setFill] = useState(fillSets);
  useEffect(() => {
    setFill(fillSets);
  }, [fillSets]);
  // AccountWorkspace keeps one stopwatch alive across Back and Resume.
  // A new account, a new workout, or a replaced movement cannot inherit it.
  const hold =
    workoutHold &&
    workoutHold.sessionId === session.id &&
    workoutHold.startedAt === session.startedAt
      ? workoutHold
      : null;
  const [holdLengths, setHoldLengths] = useState({});
  const finishedHold = useRef(null);
  const heldEntry = hold
    ? session.exercises.find(
        (entry) =>
          entryKey(entry) === hold.key && entry.exerciseId === hold.exerciseId,
      )
    : null;
  const holdTargetPresent = Boolean(
    heldEntry?.sets[hold.index] &&
    usesHoldTimer(exerciseById.get(heldEntry.exerciseId), heldEntry),
  );
  useEffect(() => {
    // Local removal and incoming workspace changes cancel the same stopwatch.
    // The entry key alone is insufficient when a remote replacement reuses it.
    if (!workoutHold) return;
    // A pending cloud operation can succeed via the account Retry action.
    // Never apply that same effort to the following unfinished set.
    const recovered =
      hold?.retry &&
      heldEntry?.sets[hold.index]?.done &&
      heldEntry.sets[hold.index][hold.retry.field] === hold.retry.count;
    if (!holdTargetPresent || recovered)
      setWorkoutHold((current) => (current === workoutHold ? null : current));
  }, [hold, heldEntry, holdTargetPresent, workoutHold, setWorkoutHold]);
  useEffect(() => {
    if (!hold?.endsAt || !holdTargetPresent) return;
    let active = true;
    let requesting = false;
    let lock = null;
    // A grant can arrive after pause or navigation. Each running hold owns
    // its request so late grants cannot keep the screen awake or replace it.
    async function keepAwake() {
      if (!active || requesting || lock || !navigator.wakeLock) return;
      requesting = true;
      try {
        const granted = await navigator.wakeLock.request("screen");
        if (!active) {
          void granted.release().catch(() => {});
          return;
        }
        lock = granted;
        granted.addEventListener("release", () => {
          if (lock === granted) lock = null;
        });
      } catch {
        /* Battery saver or an unsupported browser: the timer still runs. */
      } finally {
        requesting = false;
      }
    }
    void keepAwake();
    const again = () => {
      if (document.visibilityState === "visible") void keepAwake();
    };
    document.addEventListener("visibilitychange", again);
    return () => {
      active = false;
      document.removeEventListener("visibilitychange", again);
      void lock?.release().catch(() => {});
    };
  }, [hold?.endsAt, holdTargetPresent]);
  useEffect(
    () =>
      watchWorkoutClock(
        {
          startedAt: session.startedAt,
          restEnd: session.restEnd,
          holdEnd: hold?.endsAt,
        },
        setNow,
      ),
    [session.startedAt, session.restEnd, hold?.endsAt],
  );
  const remaining = restRemaining(session, now);
  function playCue() {
    try {
      navigator.vibrate?.([150, 80, 150]);
    } catch {
      /* Optional device capability. */
    }
    if (!muted && audio.current?.state === "running") {
      const oscillator = audio.current.createOscillator();
      const gain = audio.current.createGain();
      oscillator.frequency.value = 880;
      gain.gain.setValueAtTime(0.15, audio.current.currentTime);
      gain.gain.exponentialRampToValueAtTime(
        0.001,
        audio.current.currentTime + 0.3,
      );
      oscillator.connect(gain);
      gain.connect(audio.current.destination);
      oscillator.start();
      oscillator.stop(audio.current.currentTime + 0.3);
    }
  }
  const endRest = useEffectEvent(() => {
    const expected = session.restEnd;
    if (announcedEnd.current === expected) return;
    announcedEnd.current = expected;
    playCue();
    void onUpdate((current) =>
      current.restEnd === expected
        ? { ...current, restEnd: null, restPaused: null }
        : current,
    );
    notify("Rest complete. Ready for your next set.");
  });
  useEffect(() => {
    if (session.restEnd && remaining === 0) endRest();
  }, [session.restEnd, remaining]);
  const elapsedAt = (at) =>
    Math.max(0, Math.floor((at - session.startedAt) / 1000));
  const elapsed = elapsedAt(now);
  const complete = sessionSets(session);
  const total = session.exercises.reduce(
    (sum, item) => sum + item.sets.length,
    0,
  );
  function hasInvalidDraft(rowKey, index, exerciseId) {
    return [...invalidDrafts.current].some((key) => {
      const [row, si, , movement] = JSON.parse(key);
      return row === rowKey && si === index && movement === exerciseId;
    });
  }
  function updateSet(rowKey, index, key, input) {
    const entry = session.exercises.find((item) => entryKey(item) === rowKey);
    if (!entry?.sets[index] || entry.sets[index].done) return;
    // Browsers also report an empty value while entering a partial number.
    // A bad input must never clear this set or propagate to later sets.
    const value =
      input.value === "" ? (key === "rpe" ? null : "") : input.valueAsNumber;
    const field =
      key === "rpe"
        ? { min: 1, max: 10, step: 0.5 }
        : setFields(exerciseById.get(entry.exerciseId), entry).find(
            (field) => field.key === key,
          );
    const draftKey = JSON.stringify([rowKey, index, key, entry.exerciseId]);
    const valid =
      value === "" ||
      value === null ||
      (typeof value === "number" &&
        Number.isFinite(value) &&
        value >= field.min &&
        value <= field.max &&
        (field.step === "any" || Number.isInteger(value / Number(field.step))));
    if (!valid || !input.validity.valid) {
      invalidDrafts.current.add(draftKey);
      return;
    }
    invalidDrafts.current.delete(draftKey);
    // Measurements can flow on to the remaining sets; RPE is always per set.
    const follow = fill && key !== "rpe";
    return onUpdate((current) => ({
      ...current,
      exercises: current.exercises.map((item) =>
        entryKey(item) !== rowKey ||
        item.exerciseId !== entry.exerciseId ||
        !item.sets[index] ||
        item.sets[index].done
          ? item
          : updateSetValue(item, index, key, value, { fill: follow }),
      ),
    }));
  }
  async function changeSets(entry, change, removedButton) {
    const rowKey = entryKey(entry);
    const result = await onUpdate((current) => ({
      ...current,
      exercises: current.exercises.map((item) =>
        entryKey(item) !== rowKey || item.exerciseId !== entry.exerciseId
          ? item
          : { ...item, sets: change(item.sets) },
      ),
    }));
    if (result && removedButton) {
      requestAnimationFrame(() => {
        if (
          !removedButton.isConnected &&
          document.activeElement === document.body
        )
          focusExercise(cards, rowKey, ".add-set");
      });
    }
  }
  // The rest that a completed set starts, timed from the action itself.
  function restAfter(current, rowKey, clickedAt) {
    const position = current.exercises.findIndex(
      (item) => entryKey(item) === rowKey,
    );
    if (!shouldRest(current.exercises, position)) return {};
    return {
      restEnd:
        clickedAt +
        (current.exercises[position].restSeconds ?? current.restSeconds ?? 90) *
          1000,
      restPaused: null,
    };
  }
  function check(rowKey, index) {
    const entry = session.exercises.find((item) => entryKey(item) === rowKey);
    if (!entry?.sets[index]) return;
    const exerciseId = entry.exerciseId;
    const set = entry.sets[index];
    prepareCue();
    const clickedAt = Date.now();
    if (
      !set.done &&
      invalidDrafts.current.has(
        JSON.stringify([rowKey, index, "rpe", exerciseId]),
      )
    ) {
      notify("Enter RPE from 1–10 in half steps, or clear it.");
      return;
    }
    const invalid = hasInvalidDraft(rowKey, index, exerciseId);
    const exercise = exerciseById.get(exerciseId);
    const weightHint = visibleFields(exercise, entry).some(
      (field) => field.key === "weight",
    )
      ? " and a weight from 0–1,000 kg"
      : "";
    const measurementMessage = logsSides(exercise, entry)
      ? `Enter 1–50 reps for the left and the right side${weightHint}.`
      : !exercise?.metric || exercise.metric === "load_reps"
        ? `Enter 1–100 reps${weightHint}.`
        : "Enter valid measurements in the units shown before completing the set.";
    if (!set.done && (invalid || !validMeasurement(exercise, set))) {
      notify(measurementMessage);
      return;
    }
    const expected = set.done;
    void onUpdate((current) => {
      const latest = current.exercises.find(
        (item) => entryKey(item) === rowKey && item.exerciseId === exerciseId,
      )?.sets[index];
      if (!latest || latest.done !== expected)
        throw new Error(
          "This set changed in another tab. Check its latest state before changing it.",
        );
      // A value typed an instant ago may only land here; keep the same advice.
      if (!expected && !validMeasurement(exercise, latest))
        throw new Error(measurementMessage);
      return {
        ...current,
        ...(!expected ? restAfter(current, rowKey, clickedAt) : {}),
        exercises: current.exercises.map((item) =>
          entryKey(item) !== rowKey
            ? item
            : {
                ...item,
                sets: item.sets.map((value, si) =>
                  si !== index ? value : { ...value, done: !expected },
                ),
              },
        ),
      };
    });
  }
  const holdLeft = holdRemaining(hold, now);
  function holdLength(entry) {
    const unit = holdUnit(exerciseById.get(entry.exerciseId));
    const planned =
      Number(entry.sets.find((set) => !set.done)?.[unit.key]) * unit.seconds;
    return clampHold(
      holdLengths[entryKey(entry)] ?? (planned > 0 ? planned : 60),
      unit,
    );
  }
  function adjustHold(entry, delta) {
    const key = entryKey(entry);
    const unit = holdUnit(exerciseById.get(entry.exerciseId));
    setHoldLengths((lengths) => ({
      ...lengths,
      [key]: clampHold(holdLength(entry) + delta, unit),
    }));
  }
  function startHold(entry) {
    const index = entry.sets.findIndex((set) => !set.done);
    if (index < 0) return;
    if (hold) {
      // Replacing a running hold would silently drop its set.
      notify("Finish or cancel the running hold before starting another.");
      return;
    }
    prepareCue();
    const length = holdLength(entry);
    finishedHold.current = null;
    setWorkoutHold({
      sessionId: session.id,
      startedAt: session.startedAt,
      key: entryKey(entry),
      exerciseId: entry.exerciseId,
      index,
      length,
      endsAt: Date.now() + length * 1000,
    });
  }
  // Log the timed set (the first unfinished one if it was ticked meanwhile)
  // and start the programmed rest, exactly as ticking it would.
  async function logHold(timer, seconds, endedAt = Date.now()) {
    if (
      !holdTargetPresent ||
      timer !== hold ||
      timer.saving ||
      finishedHold.current === timer
    )
      return;
    const exercise = exerciseById.get(timer.exerciseId);
    const unit = holdUnit(exercise);
    const count = Math.floor(seconds / unit.seconds);
    if (count < 1) return;
    finishedHold.current = timer;
    // Freeze while the workspace save is outstanding, even across Back and
    // Resume. Keep an unacknowledged attempt tied to its exact set on retry.
    const attempt = {
      ...timer,
      endsAt: null,
      left: Math.max(0, timer.length - seconds),
      saving: true,
    };
    setWorkoutHold(attempt);
    if (!timer.retry) playCue();
    // A hold that ran out in a background tab is processed late; its rest
    // starts when the hold actually ended, not when the tab woke up.
    const clickedAt = endedAt;
    let logged = null;
    let target =
      !timer.retry && heldEntry.sets[timer.index].done
        ? heldEntry.sets.findIndex((set) => !set.done)
        : timer.index;
    const result = await onUpdate((current) => {
      const entry = current.exercises.find(
        (item) =>
          entryKey(item) === timer.key && item.exerciseId === timer.exerciseId,
      );
      if (
        current.startedAt !== timer.startedAt ||
        !entry?.sets[timer.index] ||
        !usesHoldTimer(exerciseById.get(entry.exerciseId), entry)
      )
        return current;
      const index =
        !timer.retry && entry.sets[timer.index].done
          ? entry.sets.findIndex((set) => !set.done)
          : timer.index;
      if (index < 0) return current;
      target = index;
      if (entry.sets[index].done) {
        if (entry.sets[index][unit.key] === count) return current;
        throw new Error(
          "That set has already been logged. Check it before retrying the hold.",
        );
      }
      if (hasInvalidDraft(timer.key, index, timer.exerciseId))
        throw new Error(
          "Correct the highlighted fields before retrying the hold.",
        );
      const set = { ...entry.sets[index], [unit.key]: count, done: true };
      if (!validMeasurement(exercise, set))
        throw new Error(
          "Enter valid measurements in the units shown before completing the set.",
        );
      logged = {
        name: exercise.name,
        index,
        text:
          unit.seconds === 1
            ? `${count} seconds`
            : `${count} ${count === 1 ? "rep" : "reps"} (${count * unit.seconds} seconds)`,
      };
      return {
        ...current,
        ...restAfter(current, timer.key, clickedAt),
        exercises: current.exercises.map((item) =>
          entryKey(item) !== timer.key
            ? item
            : {
                ...item,
                sets: item.sets.map((value, si) =>
                  si === index ? set : value,
                ),
              },
        ),
      };
    });
    setWorkoutHold((current) => {
      if (current !== attempt) return current;
      return result
        ? null
        : {
            ...attempt,
            index: target < 0 ? timer.index : target,
            saving: false,
            retry: { seconds, endedAt, field: unit.key, count },
          };
    });
    if (result && logged)
      notify(`${logged.name} set ${logged.index + 1} logged: ${logged.text}.`);
    return Boolean(result && logged);
  }
  function stopHold(timer, pause) {
    if (!timer || timer !== hold || timer.saving || timer.retry) return;
    // After waking, the last displayed tick can be minutes behind the tap.
    // A completed hold owns its original deadline, including for rest.
    const at = Date.now();
    const left = holdRemaining(timer, at);
    if (pause && left > 0) {
      setWorkoutHold((current) =>
        current === timer ? { ...timer, endsAt: null, left } : current,
      );
      return;
    }
    void logHold(
      timer,
      timer.length - left,
      timer.endsAt && left === 0 ? timer.endsAt : at,
    );
  }
  const finishHold = useEffectEvent(() => {
    if (!hold?.endsAt || !holdTargetPresent) return;
    void logHold(hold, hold.length, Math.min(hold.endsAt, Date.now()));
  });
  useEffect(() => {
    if (hold?.endsAt && holdLeft === 0) finishHold();
  }, [hold?.endsAt, holdLeft, holdTargetPresent]);
  // Menus and dialogs close on use; put focus back on a card's ⋯ button once
  // the change has rendered, so keyboard users keep their place.
  function focusCard(key) {
    focusExercise(cards, key);
  }
  async function move(entry, direction) {
    const key = entryKey(entry);
    const to = session.exercises.indexOf(entry) + direction;
    const result = await onUpdate((current) => ({
      ...current,
      exercises: moveEntry(current.exercises, key, direction),
    }));
    if (!result) return;
    notify(
      `Moved ${nameOf(entry)} to position ${to + 1} of ${session.exercises.length}.`,
    );
    focusCard(key);
  }
  async function remove(entry) {
    const key = entryKey(entry);
    const keys = session.exercises.map(entryKey);
    const index = keys.indexOf(key);
    const neighbour = keys[index + 1] ?? keys[index - 1];
    setPending(null);
    const result = await onUpdate((current) => ({
      ...current,
      exercises: removeEntry(current.exercises, key),
    }));
    if (!result) return;
    notify(`${nameOf(entry)} removed from this workout.`);
    focusCard(neighbour);
  }
  async function add(exercise) {
    setPicker(null);
    if (session.exercises.length >= 100) {
      notify("A workout can hold at most 100 exercises.");
      return;
    }
    const entry = addedEntry(exercise);
    const result = await onUpdate((current) =>
      current.exercises.length >= 100
        ? current
        : { ...current, exercises: [...current.exercises, entry] },
    );
    if (!result) return;
    notify(`${exercise.name} added to this workout.`);
    focusCard(entryKey(entry));
  }
  async function replace(entry, exercise) {
    const index = session.exercises.indexOf(entry);
    setPicker(null);
    setPending(null);
    const result = await onUpdate((current) => ({
      ...current,
      exercises: replaceEntry(current.exercises, entryKey(entry), exercise),
    }));
    if (!result) return;
    notify(
      timedVersion(entry.exerciseId)?.id === exercise.id
        ? `${exercise.name} now logs seconds with the hold timer.`
        : `Replaced ${nameOf(entry)} with ${exercise.name}.`,
    );
    const next = result.data?.active?.exercises[index];
    if (next) focusCard(entryKey(next));
  }
  // A hold still logged in reps moves to its timed identity on request,
  // through the same confirmation as any replacement that drops logged sets.
  function switchToTimed(entry) {
    const exercise = timedVersion(entry.exerciseId);
    const lost = setsLostByReplacing(entry, exercise);
    if (lost)
      setPending({ kind: "replace", key: entryKey(entry), exercise, lost });
    else void replace(entry, exercise);
  }
  function finish(event) {
    if (hold?.saving || hold?.retry) {
      notify(
        hold.saving
          ? "Wait for the timed set to save."
          : "Retry or cancel the unsaved hold before finishing.",
      );
      focusExercise(cards, hold.key, ".hold-timer");
    } else if (!complete)
      notify("Complete at least one set to save your workout.");
    else {
      // Safari does not mouse-focus buttons; keep the dialog's opener explicit.
      event.currentTarget.focus({ preventScroll: true });
      setConfirm(true);
    }
  }
  return (
    <>
      <button className="text-button back-link workout-back" onClick={onBack}>
        <ChevronLeft size={16} />
        Back to overview · workout stays active
      </button>
      <PageHeading title={session.name}>
        <Button variant="lime" onClick={finish}>
          <Flag size={17} />
          Finish workout
        </Button>
      </PageHeading>
      <div className="workout-summary panel">
        <div className="session-stats">
          <div>
            <span>ELAPSED TIME</span>
            <strong>{formatTime(elapsed)}</strong>
          </div>
          <div>
            <span>SETS COMPLETED</span>
            <strong>
              {complete}
              <small> / {total}</small>
            </strong>
          </div>
          <div>
            <span>VOLUME LIFTED</span>
            <strong>
              {sessionVolume(session).toLocaleString()}
              <small className="load-unit"> kg × reps</small>
            </strong>
          </div>
        </div>
        <WorkoutMap
          entries={session.exercises}
          complete={complete}
          total={total}
          holdKey={hold?.key}
          cards={cards}
        />
      </div>
      <div className="mobile-rest-bar">
        <button className="text-button" onClick={() => setRestOpen(true)}>
          <Timer size={18} aria-hidden="true" />
          <span>
            Rest <strong>{formatTime(remaining)}</strong>
          </span>
          {/* Visible "Rest mm:ss" starts the name (WCAG 2.5.3). */}
          <span className="sr-only">: open rest timer</span>
        </button>
        <Button
          variant="secondary"
          onClick={() =>
            void onUpdate((current) => ({
              ...current,
              restEnd: null,
              restPaused: null,
            }))
          }
        >
          <SkipForward size={16} />
          Skip rest
        </Button>
      </div>
      <div className="workout-layout">
        <div className="workout-exercises" ref={cards}>
          {session.exercises.map((entry, entryIndex) => {
            const exercise = exerciseById.get(entry.exerciseId);
            const labels = `${fieldPrefix}-${entryIndex}`;
            const fields = visibleFields(exercise, entry);
            const rowClass = `set-row${
              fields.length > 2
                ? " set-row-sides"
                : fields.length === 1
                  ? " set-row-single"
                  : ""
            }`;
            const activeHold =
              holdTargetPresent && entry === heldEntry ? hold : null;
            const unit = holdUnit(exercise);
            const openSet = entry.sets.findIndex((set) => !set.done);
            const lastSet = entry.sets.at(-1);
            return (
              <section
                className="panel log-exercise"
                key={JSON.stringify([entryKey(entry), entry.exerciseId])}
                data-entry-key={entryKey(entry)}
              >
                <header>
                  <div className="workout-ordinal" aria-hidden="true">
                    {ordinal(entryIndex)}
                  </div>
                  <div>
                    <h3 id={labels} tabIndex={-1}>
                      {entry.groupId && (
                        <span className="superset-label">
                          {groupLabels(session.exercises)[entryIndex]}{" "}
                        </span>
                      )}
                      {exercise.name}
                    </h3>
                    {entry.note && <p className="program-note">{entry.note}</p>}
                    <p className="program-target">
                      {entry.targetReps && tracksLoadReps(exercise) && (
                        <>
                          Target:{" "}
                          {repsText(
                            { ...entry, reps: entry.targetReps },
                            exercise,
                          )}{" "}
                          ·{" "}
                        </>
                      )}
                      {entry.rpe != null && <>RPE {entry.rpe} · </>}
                      {entry.restSeconds ?? session.restSeconds} s rest
                    </p>
                    <p>
                      {exercise.muscle} · {exercise.equipment}
                    </p>
                  </div>
                  <button
                    className="icon-button"
                    aria-label={`Instructions for ${exercise.name}`}
                    onClick={() => setGuide(exercise)}
                  >
                    <BookOpen size={19} />
                  </button>
                  <span className="count-label">
                    {setsDone(entry)}/{entry.sets.length}
                  </span>
                  <ActionsMenu
                    label={`Options for ${exercise.name}`}
                    items={[
                      {
                        label: "Move up",
                        icon: <ArrowUp size={16} />,
                        disabled: entryIndex === 0,
                        onSelect: () => void move(entry, -1),
                      },
                      {
                        label: "Move down",
                        icon: <ArrowDown size={16} />,
                        disabled: entryIndex === session.exercises.length - 1,
                        onSelect: () => void move(entry, 1),
                      },
                      ...(timedVersion(entry.exerciseId)
                        ? [
                            {
                              label: "Use the timed version",
                              icon: <Timer size={16} />,
                              onSelect: () => switchToTimed(entry),
                            },
                          ]
                        : []),
                      {
                        label: "Replace exercise",
                        icon: <ArrowLeftRight size={16} />,
                        onSelect: () =>
                          setPicker({ mode: "replace", key: entryKey(entry) }),
                      },
                      {
                        label: "Remove exercise",
                        icon: <Trash2 size={16} />,
                        danger: true,
                        disabled: session.exercises.length <= 1,
                        onSelect: () =>
                          setsDone(entry)
                            ? setPending({
                                kind: "remove",
                                key: entryKey(entry),
                              })
                            : void remove(entry),
                      },
                    ]}
                  />
                </header>
                {usesHoldTimer(exercise, entry) && (
                  <HoldTimer
                    name={exercise.name}
                    setNumber={
                      activeHold
                        ? activeHold.index + 1
                        : openSet < 0
                          ? null
                          : openSet + 1
                    }
                    length={activeHold ? activeHold.length : holdLength(entry)}
                    remaining={activeHold ? holdLeft : null}
                    running={Boolean(activeHold?.endsAt)}
                    saving={Boolean(activeHold?.saving)}
                    retry={Boolean(activeHold?.retry)}
                    onRetry={() =>
                      activeHold?.retry &&
                      void logHold(
                        activeHold,
                        activeHold.retry.seconds,
                        activeHold.retry.endedAt,
                      )
                    }
                    unitSeconds={unit.seconds}
                    max={holdMax(unit)}
                    onAdjust={(delta) => adjustHold(entry, delta)}
                    onStart={() => startHold(entry)}
                    onPause={() => stopHold(activeHold, true)}
                    onResume={() => {
                      const at = Date.now();
                      setWorkoutHold((timer) =>
                        timer &&
                        timer === activeHold &&
                        !timer.endsAt &&
                        !timer.saving &&
                        !timer.retry
                          ? {
                              ...timer,
                              endsAt: at + timer.left * 1000,
                            }
                          : timer,
                      );
                    }}
                    onEnd={() => stopHold(activeHold, false)}
                    onCancel={() =>
                      setWorkoutHold((timer) =>
                        timer === activeHold && !timer?.saving ? null : timer,
                      )
                    }
                  />
                )}
                {exercise.id === "plank" && (
                  <p className="movement-note">
                    One rep = a 10-second hold. For a 30-second plank, enter 3
                    reps, or run the timer for 30 seconds.
                  </p>
                )}
                <div className={`${rowClass} set-labels`}>
                  <span>SET</span>
                  {fields.map((field) => (
                    <span key={field.key} id={`${labels}-${field.key}`}>
                      {field.label}
                      <span className="sr-only">
                        , {field.min} to {field.max}
                      </span>
                    </span>
                  ))}
                  <span className="set-effort" id={`${labels}-rpe`}>
                    RPE
                    <span className="sr-only">
                      , optional, 1 to 10 in half steps
                    </span>
                  </span>
                  <span>DONE</span>
                </div>
                {entry.sets.map((set, index) => (
                  <div
                    className={`${rowClass} ${set.done ? "set-done" : ""}`}
                    key={index}
                    data-set-index={index}
                    role="group"
                    tabIndex={-1}
                    aria-label={`${exercise.name} set ${index + 1}, ${set.done ? "completed" : "unfinished"}`}
                  >
                    <span>{index + 1}</span>
                    {fields.map((field) => (
                      <SavedField
                        key={field.key}
                        type="number"
                        disabled={set.done}
                        aria-label={`${exercise.name} set ${index + 1} ${spokenField(field)}`}
                        aria-describedby={`${labels}-${field.key}`}
                        inputMode={field.step === 1 ? "numeric" : "decimal"}
                        min={field.min}
                        max={field.max}
                        step={field.step}
                        placeholder={
                          field.side
                            ? set.sides
                              ? undefined
                              : String(set.reps || "")
                            : set.legacyDraft?.[field.key]
                        }
                        value={readSetValue(set, field.key)}
                        onChange={(event) =>
                          updateSet(
                            entryKey(entry),
                            index,
                            field.key,
                            event.target,
                          )
                        }
                      />
                    ))}
                    <SavedField
                      type="number"
                      disabled={set.done}
                      aria-label={`${exercise.name} set ${index + 1} rpe`}
                      aria-describedby={`${labels}-rpe`}
                      inputMode="decimal"
                      min="1"
                      max="10"
                      step="0.5"
                      placeholder="—"
                      value={set.rpe ?? ""}
                      onChange={(event) =>
                        updateSet(entryKey(entry), index, "rpe", event.target)
                      }
                    />
                    <button
                      aria-label={`${set.done ? "Uncomplete" : "Complete"} ${exercise.name} set ${index + 1}`}
                      aria-pressed={set.done}
                      className="check-set"
                      onClick={() => check(entryKey(entry), index)}
                    >
                      <Check size={21} aria-hidden="true" />
                      <span aria-hidden="true" className="unchecked-set" />
                    </button>
                  </div>
                ))}
                <div className="set-actions">
                  <button
                    className="add-set"
                    aria-describedby={labels}
                    disabled={entry.sets.length >= 100}
                    onClick={() =>
                      void changeSets(entry, (sets) =>
                        sets.length >= 100
                          ? sets
                          : [
                              ...sets,
                              { ...sets.at(-1), rpe: null, done: false },
                            ],
                      )
                    }
                  >
                    <Plus size={16} />
                    Add set
                  </button>
                  {entry.sets.length > 1 && !lastSet.done && (
                    <button
                      className="add-set remove-set"
                      aria-label={`Remove ${exercise.name} set ${entry.sets.length}`}
                      onClick={(event) =>
                        void changeSets(
                          entry,
                          (sets) =>
                            sets.length > 1 && !sets.at(-1).done
                              ? sets.slice(0, -1)
                              : sets,
                          event.currentTarget,
                        )
                      }
                    >
                      <Minus size={16} />
                      Remove set
                    </button>
                  )}
                </div>
              </section>
            );
          })}
          <button
            type="button"
            className="add-set add-exercise"
            disabled={session.exercises.length >= 100}
            onClick={() => setPicker({ mode: "add" })}
          >
            <Plus size={16} />
            Add exercise
          </button>
          <Button variant="lime" className="finish-bottom" onClick={finish}>
            <Flag size={17} />
            Finish workout
          </Button>
        </div>
        <aside className="workout-aside">
          <div className="panel desktop-rest">
            <RestControls
              session={session}
              remaining={remaining}
              onUpdate={onUpdate}
            />
          </div>
          <section className="panel notes-panel">
            <label className="checkbox-field fill-toggle">
              <input
                type="checkbox"
                checked={fill}
                onChange={async (event) => {
                  const next = event.target.checked;
                  setFill(next);
                  if ((await onFillSets?.(next)) === null) setFill(!next);
                }}
              />
              Fill the remaining sets with what I type
            </label>
            <h3>Session notes</h3>
            <SessionNotes
              value={session.notes}
              onSave={(notes) =>
                void onUpdate((current) => ({ ...current, notes }))
              }
            />
          </section>
          <button className="text-button danger discard" onClick={onCancel}>
            <Trash2 size={16} />
            Discard workout
          </button>
        </aside>
      </div>
      {restOpen && (
        <Modal title="Rest timer" onClose={() => setRestOpen(false)}>
          <RestControls
            session={session}
            remaining={remaining}
            onUpdate={onUpdate}
          />
        </Modal>
      )}
      {guide && (
        <ExerciseGuide exercise={guide} onClose={() => setGuide(null)} />
      )}
      {picker && (picker.mode === "add" || replacement) && (
        <ExercisePicker
          title={
            picker.mode === "add"
              ? "Add an exercise"
              : `Replace ${nameOf(replacement)}`
          }
          actionLabel={picker.mode === "add" ? "Add" : "Replace with"}
          onClose={() => {
            const key = picker.key;
            setPicker(null);
            if (key) focusCard(key);
          }}
          onPick={(exercise) => {
            if (picker.mode === "add") {
              void add(exercise);
              return;
            }
            const entry = session.exercises.find(
              (item) => entryKey(item) === picker.key,
            );
            if (!entry) {
              setPicker(null);
              return;
            }
            const lost = setsLostByReplacing(entry, exercise);
            if (lost) {
              setPicker(null);
              setPending({ kind: "replace", key: picker.key, exercise, lost });
            } else void replace(entry, exercise);
          }}
        />
      )}
      {pending &&
        session.exercises.find((item) => entryKey(item) === pending.key) && (
          <ConfirmChange
            pending={pending}
            entry={session.exercises.find(
              (item) => entryKey(item) === pending.key,
            )}
            done={setsDone(
              session.exercises.find((item) => entryKey(item) === pending.key),
            )}
            onCancel={() => {
              const key = pending.key;
              setPending(null);
              focusCard(key);
            }}
            onConfirm={(entry) =>
              void (pending.kind === "remove"
                ? remove(entry)
                : replace(entry, pending.exercise))
            }
          />
        )}
      {confirm && (
        <Modal
          title="Finish strong."
          onClose={() => !saving && setConfirm(false)}
        >
          <div className="modal-content">
            <p>
              You completed{" "}
              <strong>
                {complete} {complete === 1 ? "set" : "sets"}
              </strong>{" "}
              and lifted{" "}
              <strong>{sessionVolume(session).toLocaleString()} kg</strong>.{" "}
              {complete < total
                ? `${total - complete} unfinished sets will not count toward your progress.`
                : "Every planned set, done."}
            </p>
            {hold && (
              <p>
                {hold.retry
                  ? "Retry or cancel the unsaved hold before finishing."
                  : hold.saving
                    ? "Saving your timed set…"
                    : "Finishing will stop the current hold without logging it."}
              </p>
            )}
            <div className="modal-actions">
              <Button
                variant="secondary"
                disabled={saving}
                onClick={() => setConfirm(false)}
              >
                Keep training
              </Button>
              <Button
                variant="lime"
                disabled={saving || Boolean(hold?.saving || hold?.retry)}
                loading={saving}
                onClick={async () => {
                  const at = Date.now();
                  setSaving(true);
                  try {
                    if (
                      hold?.endsAt &&
                      hold.endsAt <= at &&
                      holdTargetPresent
                    ) {
                      // The automatic completion may still be queued. Finish
                      // only once the expired set is safely in the session.
                      if (!(await logHold(hold, hold.length, hold.endsAt)))
                        return;
                    }
                    await onFinish(elapsedAt(at));
                  } finally {
                    setSaving(false);
                  }
                }}
              >
                <Check size={17} />
                Save workout
              </Button>
            </div>
          </div>
        </Modal>
      )}
    </>
  );
}

// Notes save after a short pause in typing and on blur, not per keystroke:
// each save rewrites the whole workspace (one cloud PUT in account mode).
function SessionNotes({ value, onSave }) {
  const [draft, setDraft] = useState(value);
  // A ref, not state: blurring must not re-sync the draft to a value that the
  // save has not updated yet (the cloud round trip), which would show old text.
  const editing = useRef(false);
  const pending = useRef(null);
  const timer = useRef(null);
  const save = useRef(onSave);
  useEffect(() => {
    save.current = onSave;
  }, [onSave]);
  const flush = useRef(() => {
    clearTimeout(timer.current);
    if (pending.current === null) return;
    const notes = pending.current;
    pending.current = null;
    save.current(notes);
  });
  // Leaving the screen mid-sentence still saves what was typed.
  useEffect(() => {
    const flushNow = flush.current;
    return () => flushNow();
  }, []);
  useEffect(() => {
    if (!editing.current && pending.current === null) setDraft(value);
  }, [value]);
  return (
    <textarea
      aria-label="Session notes"
      maxLength={10000}
      placeholder="How are you feeling today?"
      value={draft}
      onFocus={() => {
        editing.current = true;
      }}
      onBlur={() => {
        editing.current = false;
        flush.current();
      }}
      onChange={(event) => {
        setDraft(event.target.value);
        pending.current = event.target.value;
        clearTimeout(timer.current);
        timer.current = setTimeout(() => flush.current(), NOTES_IDLE_MS);
      }}
    />
  );
}

function RestControls({ session, remaining, onUpdate }) {
  function startRest(seconds) {
    // Start at the action, not when an asynchronous save queue processes it.
    const deadline = Date.now() + seconds * 1000;
    void onUpdate((current) => ({
      ...current,
      restSeconds: seconds,
      restEnd: deadline,
      restPaused: null,
    }));
  }
  return (
    <section className="rest-panel">
      <div className="section-title">
        <h3>Rest timer</h3>
        <Timer size={19} />
      </div>
      <div
        className="timer-value"
        role="timer"
        aria-label={`${remaining} seconds remaining`}
      >
        {formatTime(remaining)}
      </div>
      <p className="rest-preference">
        {session.restPaused ? "Paused · " : ""}Default rest:{" "}
        {session.restSeconds || 90} seconds
      </p>
      <div className="timer-options" role="group" aria-label="Rest duration">
        {[60, 90, 120].map((seconds) => (
          <button
            key={seconds}
            aria-pressed={(session.restSeconds || 90) === seconds}
            onClick={() => startRest(seconds)}
          >
            {seconds}s
          </button>
        ))}
      </div>
      <div className="timer-adjustments">
        <Button
          variant="secondary"
          aria-label="−15 s: subtract 15 seconds"
          disabled={!remaining}
          onClick={() => {
            const clickedAt = Date.now();
            void onUpdate((current) => adjustRest(current, -15, clickedAt));
          }}
        >
          −15 s
        </Button>
        <Button
          className="rest-toggle"
          aria-label={session.restEnd ? "Pause rest timer" : "Start rest timer"}
          onClick={() => {
            const clickedAt = Date.now();
            void onUpdate((current) => toggleRest(current, clickedAt));
          }}
        >
          {session.restEnd ? <Pause size={16} /> : <Play size={16} />}
          {session.restEnd ? "Pause" : "Start"}
        </Button>
        <Button
          variant="secondary"
          aria-label="+15 s: add 15 seconds"
          disabled={!remaining}
          onClick={() => {
            const clickedAt = Date.now();
            void onUpdate((current) => adjustRest(current, 15, clickedAt));
          }}
        >
          +15 s
        </Button>
      </div>
      <div className="timer-actions">
        <Button
          variant="secondary"
          onClick={() =>
            void onUpdate((current) => ({
              ...current,
              restEnd: null,
              restPaused: null,
            }))
          }
        >
          <SkipForward size={16} />
          Skip
        </Button>
      </div>
    </section>
  );
}

function ConfirmChange({ pending, entry, done, onCancel, onConfirm }) {
  const name = exerciseById.get(entry.exerciseId).name;
  const sets = `${done} completed ${done === 1 ? "set" : "sets"}`;
  const replacing = pending.kind === "replace";
  // The timed version of the same hold, which often has the same name.
  const timing =
    replacing && timedVersion(entry.exerciseId)?.id === pending.exercise.id;
  return (
    <Modal
      title={
        timing
          ? `Log ${name} in seconds?`
          : replacing
            ? `Replace ${name} with ${pending.exercise.name}?`
            : `Remove ${name}?`
      }
      onClose={onCancel}
    >
      <div className="modal-content">
        <p>
          {timing
            ? `The timed version records seconds, so the ${sets} of ${name} in reps will not be saved.`
            : replacing
              ? `${pending.exercise.name} records different measurements, so the ${sets} of ${name} will not be saved.`
              : `Its ${sets} will not be saved with this workout.`}
        </p>
        <div className="modal-actions">
          <Button variant="secondary" data-autofocus onClick={onCancel}>
            {timing ? "Keep reps" : `Keep ${name}`}
          </Button>
          <Button variant="danger-solid" onClick={() => onConfirm(entry)}>
            {timing
              ? "Use the timed version"
              : replacing
                ? "Replace exercise"
                : "Remove exercise"}
          </Button>
        </div>
      </div>
    </Modal>
  );
}
