import { useEffect, useRef, useState } from "react";
import { ArrowUp, ArrowDown, Ellipsis, GripVertical } from "lucide-react";
import {
  Reorder,
  useDragControls,
  useMotionValue,
  useReducedMotion,
} from "motion/react";
import { metricFields, tracksLoadReps } from "../exerciseMetrics.js";
import { entryKey, sideLabel } from "../routineProgramming.js";
import { loadType } from "../exerciseLoad.js";
import { timedVersion } from "../timedHolds.js";

export default function RoutinePrescription({
  item,
  exercise,
  index,
  orderLabel,
  count,
  repInput,
  onRepInput,
  update,
  move,
  join,
  joined,
  onUseTimed,
  defaultRest,
  dragging,
  ordering,
  landed,
  hidden,
  onPress,
  onDragStart,
  onDrag,
  onDragEnd,
}) {
  const key = entryKey(item);
  const controls = useDragControls();
  const pointerAnchor = useRef(null);
  const reduceMotion = useReducedMotion();
  const vertical = useMotionValue(0);
  // Keeps the lifted surface raised until the row has snapped into its slot.
  const [settling, setSettling] = useState(false);
  useEffect(() => {
    if (!settling) return;
    const settle = () => setSettling(false);
    const stop = vertical.on("animationComplete", settle);
    const fallback = setTimeout(settle, 600);
    return () => {
      stop();
      clearTimeout(fallback);
    };
  }, [settling, vertical]);
  const lifted = dragging || settling;
  // Keyboard moves can disable the pressed arrow at either end of the list.
  // A disabled button drops focus, so focus moves to the row's other arrow.
  const upButton = useRef(null);
  const downButton = useRef(null);
  const pendingMove = useRef(0);
  useEffect(() => {
    const direction = pendingMove.current;
    if (!direction) return;
    pendingMove.current = 0;
    const pressed = direction < 0 ? upButton.current : downButton.current;
    const partner = direction < 0 ? downButton.current : upButton.current;
    (pressed?.disabled ? partner : pressed)?.focus({ preventScroll: true });
  });
  // A hold saved in reps can move to its timed identity. The button goes away
  // once it has, so focus moves to the new seconds target.
  const timed = timedVersion(item.exerciseId);
  const secondsInput = useRef(null);
  const switched = useRef(false);
  useEffect(() => {
    if (!switched.current) return;
    switched.current = false;
    secondsInput.current?.focus();
    secondsInput.current?.select();
  }, [item.exerciseId]);
  // No-load exercises keep the column (so rows line up) but show no input,
  // unless an older routine already set a load for them.
  const load = loadType(exercise);
  // Keep an imported weight editable while changing 1 to 0.5 or clearing it.
  const [initialWeight] = useState(item.weight);
  const loadField = (f) =>
    load === "none" && !(Number(item.weight) > 0 || Number(initialWeight) > 0)
      ? { key: "weight", empty: true }
      : { ...f, label: load === "added" ? "Added (kg)" : "Load (kg)" };
  const fields = [
    { key: "sets", label: "Sets", min: 1, max: 12, step: 1 },
    ...(tracksLoadReps(exercise)
      ? [
          { key: "reps", label: "Reps", range: true },
          ...metricFields(exercise)
            .filter((f) => f.key === "weight")
            .map(loadField),
        ]
      : metricFields(exercise).map((f) =>
          f.key === "weight" ? loadField(f) : f,
        )),
    { key: "rpe", label: "RPE", min: 1, max: 10, step: 0.5, optional: true },
    {
      key: "restSeconds",
      label: "Rest (s)",
      min: 10,
      max: 600,
      step: 1,
      optional: true,
    },
  ];
  return (
    <Reorder.Item
      as="div"
      value={key}
      data-entry-key={key}
      className={`prescription${dragging ? " is-dragging" : ""}${
        lifted ? " is-lifted" : ""
      }${landed && !lifted ? " is-landed" : ""}`}
      dragListener={false}
      dragControls={controls}
      dragMomentum={false}
      style={{ y: vertical }}
      layout="position"
      // Hiding the editor collapses every row to an empty box. A spring into
      // that box would still be running when the editor returns, so rows
      // would slide back into place under the pointer.
      transition={{
        layout:
          reduceMotion || hidden
            ? { duration: 0 }
            : { type: "spring", stiffness: 500, damping: 42 },
      }}
      dragTransition={{
        bounceStiffness: 500,
        bounceDamping: 42,
        timeConstant: 180,
      }}
      onDragStart={(event, info) => {
        const anchor = pointerAnchor.current;
        if (!anchor || anchor.time > event.timeStamp) return;
        onDragStart(controls, event, info, anchor.press);
      }}
      onDrag={onDrag}
      onDragEnd={(event) => {
        if (reduceMotion) {
          vertical.stop();
          vertical.set(0);
        } else if (Math.abs(vertical.get()) > 0.5) setSettling(true);
        onDragEnd(event);
      }}
    >
      <div className="prescription-name">
        <span className="prescription-heading">
          <span
            className="exercise-number"
            data-linked={item.groupId ? "" : undefined}
          >
            {orderLabel}
          </span>
          <span>{exercise.name}</span>
        </span>
        <div className="reorder-actions">
          <button
            type="button"
            className="icon-button row-drag-handle"
            aria-label={`Drag ${exercise.name}`}
            disabled={ordering && !dragging}
            onPointerDown={(event) => {
              if (!event.isPrimary || event.button !== 0) return;
              const offset =
                event.clientY -
                event.currentTarget
                  .closest(".prescription")
                  .getBoundingClientRect().top;
              pointerAnchor.current = {
                time: event.timeStamp,
                press: onPress(event, offset),
              };
              event.currentTarget.focus({ preventScroll: true });
              controls.start(event, { distanceThreshold: 6 });
            }}
          >
            <GripVertical size={17} />
          </button>
          <button
            ref={upButton}
            type="button"
            className="icon-button"
            disabled={ordering || index === 0}
            aria-label={`Move ${exercise.name} up`}
            onClick={() => {
              pendingMove.current = -1;
              move(index, -1);
            }}
          >
            <ArrowUp size={17} />
          </button>
          <button
            ref={downButton}
            type="button"
            className="icon-button"
            disabled={ordering || index === count - 1}
            aria-label={`Move ${exercise.name} down`}
            onClick={() => {
              pendingMove.current = 1;
              move(index, 1);
            }}
          >
            <ArrowDown size={17} />
          </button>
        </div>
        {exercise.id === "plank" && <small>1 rep = 10-second hold</small>}
        {timed && (
          <div className="timed-switch">
            <small>Logged in reps. The timed version uses a hold timer.</small>
            <button
              type="button"
              className="text-button"
              disabled={ordering}
              aria-label={`Use the timed version of ${exercise.name}`}
              onClick={() => {
                switched.current = true;
                onUseTimed(key);
              }}
            >
              Use the timed version
            </button>
          </div>
        )}
      </div>
      {fields.map((field) =>
        field.empty ? (
          <span
            className="prescription-field prescription-empty"
            key={field.key}
            aria-hidden="true"
          >
            —
          </span>
        ) : (
          <label className="prescription-field" key={field.key}>
            <span>
              {field.key === "durationSeconds"
                ? "Time (s)"
                : field.key === "distanceMeters"
                  ? "Distance (m)"
                  : field.range && item.perSide
                    ? `Reps / ${sideLabel(exercise)}`
                    : field.label}
            </span>
            <input
              ref={field.key === "durationSeconds" ? secondsInput : undefined}
              aria-label={`${exercise.name}: ${field.label}`}
              type={field.range ? "text" : "number"}
              inputMode={field.range ? "text" : undefined}
              min={field.min}
              max={field.max}
              step={field.step}
              required={!field.optional}
              placeholder={
                field.key === "restSeconds"
                  ? String(defaultRest)
                  : field.range
                    ? "8-10"
                    : field.optional
                      ? "—"
                      : undefined
              }
              value={field.range ? repInput : (item[field.key] ?? "")}
              onChange={(event) =>
                field.range
                  ? onRepInput(key, event.target.value)
                  : update(
                      key,
                      field.key,
                      event.target.value === ""
                        ? field.optional
                          ? null
                          : ""
                        : Number(event.target.value),
                    )
              }
            />
          </label>
        ),
      )}
      <details className="prescription-options">
        <summary aria-label={`Options for ${exercise.name}`}>
          <Ellipsis size={20} aria-hidden="true" />
        </summary>
        <div>
          <label className="field">
            Note / variant cue
            <input
              aria-label={`${exercise.name}: Note / variant cue`}
              maxLength={140}
              value={item.note ?? ""}
              onChange={(event) =>
                update(key, "note", event.target.value || null)
              }
            />
          </label>
          <label className="checkbox-field">
            <input
              type="checkbox"
              aria-label={`${exercise.name}: Reps per ${sideLabel(exercise)} · log left and right separately`}
              checked={item.perSide ?? false}
              onChange={(event) => update(key, "perSide", event.target.checked)}
            />
            Reps per {sideLabel(exercise)} · log left and right separately
          </label>
          <label className="checkbox-field">
            <input
              type="checkbox"
              aria-label={`${exercise.name}: Superset with previous exercise`}
              disabled={ordering || index === 0}
              checked={joined}
              onChange={(event) => join(index, event.target.checked)}
            />
            Superset with previous exercise
          </label>
        </div>
      </details>
    </Reorder.Item>
  );
}
