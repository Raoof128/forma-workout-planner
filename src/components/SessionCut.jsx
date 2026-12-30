import { useId, useMemo, useRef, useState } from "react";
import { ArrowRight, CircleAlert, Minus, Pin, Play, Plus } from "lucide-react";
import { exerciseById } from "../data.js";
import { measurementText, tracksLoadReps } from "../exerciseMetrics.js";
import { repsText } from "../routineProgramming.js";
import { equipmentParts, makeSessionCut } from "../sessionCut.js";
import { Button, Modal } from "./UI";

const presets = [10, 20, 30, 45];
const noGear = new Set(["bodyweight", "none (bodyweight exercise)", "none"]);
const startError =
  "Couldn’t start this workout. Close Session Cut and reopen your routine to try again.";

function describeRows(routine) {
  const rows = routine?.exercises;
  // Don't expand malformed counts into marks if a source becomes unavailable.
  if (
    !Array.isArray(rows) ||
    rows.length > 100 ||
    rows.some(
      (row) => !Number.isInteger(row?.sets) || row.sets < 1 || row.sets > 12,
    )
  )
    return [];
  const groups = [...new Set(rows.map((row) => row.groupId).filter(Boolean))];
  const occurrences = new Map();
  for (const { exerciseId } of rows)
    occurrences.set(exerciseId, (occurrences.get(exerciseId) ?? 0) + 1);
  return rows.map((row, index) => {
    const exercise = exerciseById.get(row.exerciseId);
    // Two prescriptions can have the same display name and set count.
    // Show their targets so the person can pin the intended one.
    let target = null;
    if (exercise && occurrences.get(row.exerciseId) > 1)
      target = tracksLoadReps(exercise)
        ? `${row.weight > 0 ? `${row.weight} kg × ` : ""}${repsText(row, exercise)}`
        : measurementText(exercise, row);
    return {
      sets: row.sets,
      name: exercise?.name ?? `Exercise ${index + 1}`,
      target,
      group: row.groupId ? groups.indexOf(row.groupId) + 1 : null,
      equipment: equipmentParts(exercise?.equipment).filter(
        (part) => !noGear.has(part.toLowerCase()),
      ),
    };
  });
}

function CutSummary({ name, rows, cut }) {
  const total = rows.reduce((sum, row) => sum + row.sets, 0);
  const kept = cut.counts.reduce((sum, count) => sum + count, 0);
  return (
    <div className="cut-summary">
      <div className="cut-summary-title">
        <h3>{name}</h3>
        {cut.result && <strong>About {cut.result.minutes} min</strong>}
      </div>
      {cut.result ? (
        <>
          {total <= 48 ? (
            <div className="cut-map" aria-hidden="true">
              {rows.map((row, index) => (
                <span key={index} style={{ "--sets": row.sets }}>
                  {Array.from({ length: row.sets }, (_, set) => (
                    <i key={set} data-kept={set < cut.counts[index]} />
                  ))}
                </span>
              ))}
            </div>
          ) : (
            <progress max={total} value={kept} aria-label="Sets kept" />
          )}
          <p>
            {kept} of {total} {total === 1 ? "set" : "sets"}
          </p>
        </>
      ) : (
        <p>Adjust your selection</p>
      )}
      <span className="sr-only" role="status" aria-atomic="true">
        {cut.result &&
          `About ${cut.result.minutes} minutes. ${kept} of ${total} sets kept.`}
      </span>
    </div>
  );
}

function TimePicker({ value, onChange }) {
  const minutes = Number(value);
  const invalid = !Number.isInteger(minutes) || minutes < 5 || minutes > 180;
  const step = (delta) => {
    const current = Number.isFinite(minutes) ? Math.round(minutes) : 20;
    onChange(String(Math.max(5, Math.min(180, current + delta))));
  };
  return (
    <section className="cut-time">
      <h3>Time available</h3>
      <div className="cut-stepper">
        <button
          type="button"
          aria-label="Decrease time by 5 minutes"
          disabled={minutes === 5}
          onClick={() => step(-5)}
        >
          <Minus size={22} aria-hidden="true" />
        </button>
        <label>
          <input
            type="number"
            inputMode="numeric"
            min="5"
            max="180"
            step="1"
            aria-label="Time available in minutes"
            aria-invalid={invalid || undefined}
            value={value}
            onChange={(event) => onChange(event.target.value)}
            onFocus={(event) => event.target.select()}
          />
          <span aria-hidden="true">min</span>
        </label>
        <button
          type="button"
          aria-label="Increase time by 5 minutes"
          disabled={minutes === 180}
          onClick={() => step(5)}
        >
          <Plus size={22} aria-hidden="true" />
        </button>
      </div>
      <div className="cut-presets" role="group" aria-label="Time presets">
        {presets.map((choice) => (
          <button
            type="button"
            key={choice}
            aria-pressed={minutes === choice}
            onClick={() => onChange(String(choice))}
          >
            {choice} min
          </button>
        ))}
      </div>
    </section>
  );
}

function MovementPicker({ rows, pinned, onPin, excludedEquipment, cut }) {
  const [open, setOpen] = useState(false);
  const details = useId();
  const missing = rows.map((row) =>
    row.equipment.find((part) => excludedEquipment.has(part)),
  );
  const unavailableGroups = new Set(
    rows.filter((row, i) => row.group && missing[i]).map((row) => row.group),
  );
  return (
    <section className="cut-movements">
      <div className="cut-heading">
        <h3>Keep exercises</h3>
        <button
          type="button"
          className="cut-details-toggle"
          aria-expanded={open}
          aria-controls={details}
          onClick={() => setOpen(!open)}
        >
          Estimate details <ArrowRight size={17} aria-hidden="true" />
        </button>
      </div>
      <div className="cut-details" id={details} hidden={!open}>
        {cut.originalSeconds > 0 && (
          <strong>
            Full routine estimate · {Math.ceil(cut.originalSeconds / 60)} min
          </strong>
        )}
        <p>
          FORMA keeps as many exercises as fit, then adds rounds in order.
          Unavailable equipment removes the whole exercise or superset.
        </p>
        <p>
          Estimates include rests between sets and both sides. They use 3
          seconds per rep at the top of your range, the full time target for
          timed sets, 10 seconds per legacy plank rep and 1 second per metre for
          loaded carries.
        </p>
        <p>
          Your saved minutes are a planning note. Allow extra time for setup and
          transitions.
        </p>
      </div>
      <p className="cut-help">
        Pin to keep every set. Supersets stay together.
      </p>
      <div className="cut-pins">
        {rows.map((row, index) => {
          const kept = cut.result ? cut.counts[index] : null;
          const reason = missing[index]
            ? `Unavailable · ${missing[index]}`
            : unavailableGroups.has(row.group)
              ? "Partner unavailable"
              : kept === 0
                ? "Left out for time"
                : null;
          const note = [
            row.target,
            row.group && `Superset ${row.group}`,
            reason,
          ]
            .filter(Boolean)
            .join(" · ");
          const selected = pinned.has(index);
          return (
            <button
              type="button"
              key={index}
              aria-pressed={selected}
              onClick={() => onPin(index)}
            >
              <Pin
                size={19}
                aria-hidden="true"
                fill={selected ? "currentColor" : "none"}
              />
              <span className="cut-movement-name">
                <span className="sr-only">Pin </span>
                {row.name}
                {row.target && (
                  <span className="sr-only">, exercise {index + 1}</span>
                )}
                {note && <small>{note}</small>}
              </span>
              <span className="cut-count">
                {row.sets}
                <span className="sr-only">
                  {" "}
                  {row.sets === 1 ? "set" : "sets"} planned,{" "}
                </span>
                <ArrowRight size={17} aria-hidden="true" />
                {kept ?? "–"}
                <span className="sr-only">
                  {kept === null ? " no estimate" : " kept"}
                </span>
              </span>
            </button>
          );
        })}
      </div>
    </section>
  );
}

export default function SessionCut({
  routine,
  restSeconds = 90,
  onStart,
  onClose,
  busy,
}) {
  const [time, setTime] = useState("20");
  const [pinned, setPinned] = useState(() => new Set());
  const [excludedEquipment, setExcluded] = useState(() => new Set());
  const [failure, setFailure] = useState(null);
  const [starting, setStarting] = useState(false);
  const submitting = useRef(false);
  const minutes = Number(time);
  const rows = useMemo(() => describeRows(routine), [routine]);
  const gear = [...new Set(rows.flatMap((row) => row.equipment))];
  const cut = useMemo(
    () =>
      makeSessionCut({
        routine,
        restSeconds,
        minutes,
        pinned,
        excludedEquipment,
      }),
    [routine, restSeconds, minutes, pinned, excludedEquipment],
  );
  const issue = cut.issue ?? failure;
  const locked = starting || busy;
  function togglePin(index) {
    setFailure(null);
    const next = new Set(pinned);
    const group = rows[index].group;
    rows.forEach((row, i) => {
      if (i !== index && (!group || row.group !== group)) return;
      if (pinned.has(index)) next.delete(i);
      else next.add(i);
    });
    setPinned(next);
  }
  function toggleEquipment(label) {
    setFailure(null);
    const next = new Set(excludedEquipment);
    if (!next.delete(label)) next.add(label);
    setExcluded(next);
  }
  async function start() {
    if (!cut.result || locked || submitting.current) return;
    // Also guard Escape, backdrop presses and a second activation before React
    // has painted the pending state. The parent closes only after committing.
    submitting.current = true;
    setStarting(true);
    setFailure(null);
    try {
      const started = await onStart({
        minutes,
        pinned,
        excludedEquipment,
        result: cut.result,
      });
      if (!started) setFailure(startError);
    } catch {
      setFailure(startError);
    } finally {
      submitting.current = false;
      setStarting(false);
    }
  }
  function close() {
    if (!submitting.current && !locked) onClose();
  }
  return (
    <Modal title="Session Cut" onClose={close} wide>
      <div className="session-cut">
        <div className="cut-scroll">
          <CutSummary name={routine?.name ?? "Routine"} rows={rows} cut={cut} />
          <fieldset className="cut-options" disabled={locked}>
            <legend className="sr-only">Adjust this workout</legend>
            <div className="cut-constraints">
              <TimePicker
                value={time}
                onChange={(value) => {
                  setFailure(null);
                  setTime(value);
                }}
              />
              {gear.length > 0 && (
                <section
                  className="cut-gear"
                  aria-label="Unavailable equipment"
                >
                  <h3>Unavailable equipment</h3>
                  <div>
                    {gear.map((label) => (
                      <button
                        type="button"
                        key={label}
                        role="switch"
                        aria-label={`${label} unavailable`}
                        aria-checked={excludedEquipment.has(label)}
                        onClick={() => toggleEquipment(label)}
                      >
                        {label}
                        <span aria-hidden="true" />
                      </button>
                    ))}
                  </div>
                </section>
              )}
            </div>
            <MovementPicker
              rows={rows}
              pinned={pinned}
              onPin={togglePin}
              excludedEquipment={excludedEquipment}
              cut={cut}
            />
          </fieldset>
        </div>
        <div className="cut-footer">
          {issue ? (
            <p role="alert" className="cut-issue">
              <CircleAlert size={19} aria-hidden="true" />
              {issue}
            </p>
          ) : (
            <p>Only this workout changes.</p>
          )}
          <Button
            variant="lime"
            onClick={start}
            loading={starting}
            disabled={!cut.result || locked}
          >
            {!starting && (
              <Play size={19} fill="currentColor" aria-hidden="true" />
            )}
            {starting ? "Starting…" : "Start workout"}
          </Button>
        </div>
      </div>
    </Modal>
  );
}
