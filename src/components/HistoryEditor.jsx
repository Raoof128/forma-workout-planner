import { useState, useEffect, useLayoutEffect, useRef } from "react";
import { Button, Modal } from "./UI";
import { exerciseById, sessionSets } from "../data";
import { entryKey } from "../routineProgramming.js";
import { applySetValue, readSetValue } from "../exerciseMetrics.js";
import { visibleFields } from "../exerciseLoad.js";
import { spokenField } from "../fieldNames.js";

// The same native dialog remains mounted while its contents change. Keep
// focus on the safe choice, then return it to the action after cancellation.
export function useConfirmationFocus(confirming) {
  const opener = useRef(null);
  const keep = useRef(null);
  const wasConfirming = useRef(false);
  useLayoutEffect(() => {
    if (confirming) keep.current?.focus();
    else if (wasConfirming.current) opener.current?.focus();
    wasConfirming.current = confirming;
  }, [confirming]);
  return [opener, keep];
}

export default function HistoryEditor({ session, onSave, onClose }) {
  const [draft, setDraft] = useState(() => structuredClone(session));
  const [discard, setDiscard] = useState(false);
  const [error, setError] = useState("");
  const [saving, setSaving] = useState(false);
  const [opener, keep] = useConfirmationFocus(discard);
  const dirty = JSON.stringify(draft) !== JSON.stringify(session);
  useEffect(() => {
    if (!dirty) return;
    const warn = (event) => {
      event.preventDefault();
      event.returnValue = "";
    };
    window.addEventListener("beforeunload", warn);
    return () => window.removeEventListener("beforeunload", warn);
  }, [dirty]);
  const close = () => {
    if (!saving) {
      if (dirty) setDiscard(true);
      else onClose();
    }
  };
  function update(ei, si, key, value) {
    setDraft((current) => ({
      ...current,
      exercises: current.exercises.map((entry, index) =>
        index !== ei
          ? entry
          : {
              ...entry,
              sets: entry.sets.map((set, index) =>
                index !== si ? set : applySetValue(set, key, value),
              ),
            },
      ),
    }));
  }
  async function save(event) {
    event.preventDefault();
    if (saving) return;
    if (!sessionSets(draft)) {
      setError(
        "Keep at least one completed set, or delete the workout from its details.",
      );
      return;
    }
    setSaving(true);
    try {
      if (!(await onSave(draft, session)))
        setError(
          "Could not save these changes. Review the message and try again.",
        );
    } catch {
      setError(
        "Could not save these changes. Review the message and try again.",
      );
    } finally {
      setSaving(false);
    }
  }
  return (
    <Modal
      title={discard ? "Discard workout changes?" : "Correct your workout"}
      onClose={discard ? () => setDiscard(false) : close}
      wide
    >
      {discard ? (
        <div className="modal-content">
          <p>Your changes haven’t been saved.</p>
          <div className="modal-actions">
            <Button
              ref={keep}
              variant="secondary"
              onClick={() => setDiscard(false)}
            >
              Keep editing
            </Button>
            <Button variant="danger-solid" onClick={onClose}>
              Discard changes
            </Button>
          </div>
        </div>
      ) : (
        <form className="modal-content workout-corrections" onSubmit={save}>
          {/* A delayed save must not close over newer, unsaved corrections. */}
          <fieldset className="editor-fields" disabled={saving}>
            <label className="field">
              Workout name
              <input
                value={draft.name}
                required
                maxLength={60}
                onChange={(event) =>
                  setDraft((current) => ({
                    ...current,
                    name: event.target.value,
                  }))
                }
              />
            </label>
            <p className="correction-note">
              Uncheck “Keep” to exclude a set from your progress.
            </p>
            {draft.exercises.map((entry, ei) => {
              const exercise = exerciseById.get(entry.exerciseId);
              if (!session.exercises[ei].sets.some((set) => set.done))
                return null;
              const fields = visibleFields(exercise, entry);
              const rowClass = `set-row${
                fields.length > 2
                  ? " set-row-sides"
                  : fields.length === 1
                    ? " set-row-single"
                    : ""
              }`;
              return (
                <section
                  className="history-edit-exercise"
                  key={entryKey(entry)}
                >
                  <h3>{exercise.name}</h3>
                  <div className={`${rowClass} set-labels`} aria-hidden="true">
                    <span>SET</span>
                    {fields.map((field) => (
                      <span key={field.key}>{field.label}</span>
                    ))}
                    <span>RPE</span>
                    <span>KEEP</span>
                  </div>
                  {entry.sets.map(
                    (set, si) =>
                      session.exercises[ei].sets[si].done && (
                        <div className={rowClass} key={si}>
                          <strong>
                            <span>Set </span>
                            {si + 1}
                          </strong>
                          {fields.map((field) => (
                            <label key={field.key}>
                              <span>{field.label}</span>
                              <input
                                aria-label={`Correct ${exercise.name} set ${si + 1} ${spokenField(field)}`}
                                type="number"
                                min={field.min}
                                max={field.max}
                                step={field.step}
                                required={set.done}
                                placeholder={set.legacyDraft?.[field.key]}
                                value={readSetValue(set, field.key)}
                                onChange={(event) =>
                                  update(
                                    ei,
                                    si,
                                    field.key,
                                    event.target.value === ""
                                      ? ""
                                      : Number(event.target.value),
                                  )
                                }
                              />
                            </label>
                          ))}
                          <label>
                            <span>RPE</span>
                            <input
                              aria-label={`Correct ${exercise.name} set ${si + 1} rpe`}
                              type="number"
                              min="1"
                              max="10"
                              step="0.5"
                              value={set.rpe ?? ""}
                              onChange={(event) =>
                                update(
                                  ei,
                                  si,
                                  "rpe",
                                  event.target.value === ""
                                    ? null
                                    : Number(event.target.value),
                                )
                              }
                            />
                          </label>
                          <label className="correction-keep">
                            <span>Keep</span>
                            <input
                              aria-label={`Keep ${exercise.name} set ${si + 1}`}
                              type="checkbox"
                              checked={set.done}
                              onChange={(event) =>
                                update(ei, si, "done", event.target.checked)
                              }
                            />
                          </label>
                        </div>
                      ),
                  )}
                </section>
              );
            })}
            <label className="field">
              Workout notes
              <textarea
                value={draft.notes}
                maxLength={10000}
                onChange={(event) =>
                  setDraft((current) => ({
                    ...current,
                    notes: event.target.value,
                  }))
                }
              />
            </label>
            {error && (
              <p className="error" role="alert">
                {error}
              </p>
            )}
            <div className="modal-actions">
              <Button
                ref={opener}
                variant="secondary"
                disabled={saving}
                onClick={close}
              >
                Cancel
              </Button>
              <Button
                type="submit"
                variant="lime"
                disabled={saving}
                loading={saving}
              >
                Save corrections
              </Button>
            </div>
          </fieldset>
        </form>
      )}
    </Modal>
  );
}
