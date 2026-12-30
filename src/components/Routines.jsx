import { lazy, Suspense, useState, useEffect, useRef } from "react";
import {
  Plus,
  Search,
  Check,
  Dumbbell,
  Trash2,
  Play,
  Pencil,
  Clock,
  BookOpen,
  ArrowLeft,
  Eye,
  SlidersHorizontal,
} from "lucide-react";
import { Button, Empty, Modal, PageHeading } from "./UI";
import { cardImage } from "../studio.js";
import { createId, exerciseById, selectableExercises } from "../data";
import {
  defaultPrescription,
  validMeasurement,
  tracksLoadReps,
} from "../exerciseMetrics.js";
import { workoutTemplates } from "../workoutTemplates.js";
import { toTimedVersion } from "../timedHolds.js";
import { matchesExercise } from "../catalog/search.js";
import { canonicalId } from "../catalog/curation.js";
import curation from "../catalog/curation.json" with { type: "json" };
import Library from "./Library.jsx";
import RoutineCardOrder from "./RoutineCardOrder.jsx";
import RoutinePreview, {
  PreviewSlide,
  prescriptionText,
  programmingText,
} from "./RoutinePreview.jsx";
const RoutinePrescriptions = lazy(() => import("./RoutinePrescriptions.jsx"));
import {
  entryKey,
  parseRepRange,
  perSideTargetError,
  repRangeText,
  groupLabels,
  normalizeGroups,
  isArchived,
  shouldRest,
} from "../routineProgramming.js";
export function Routines({
  routines,
  onOpen,
  onCreate,
  onUseTemplate,
  onDuplicate,
  onArchive,
  onReorder,
  onPreview,
}) {
  const [showArchived, setShowArchived] = useState(false);
  const visibleRoutines = routines.filter(
    (routine) => isArchived(routine) === showArchived,
  );
  const activeCount = showArchived
    ? routines.length - visibleRoutines.length
    : visibleRoutines.length;
  return (
    <>
      <PageHeading title="My routines">
        <Button variant="lime" onClick={onCreate}>
          <Plus size={18} />
          Create routine
        </Button>
      </PageHeading>
      <div
        className="routine-visibility"
        role="group"
        aria-label="Routine visibility"
      >
        <button
          type="button"
          aria-pressed={!showArchived}
          onClick={() => setShowArchived(false)}
        >
          Active <span>{activeCount}</span>
        </button>
        <button
          type="button"
          aria-pressed={showArchived}
          onClick={() => setShowArchived(true)}
        >
          Archived <span>{routines.length - activeCount}</span>
        </button>
      </div>
      <span className="sr-only" aria-live="polite">
        {visibleRoutines.length} {showArchived ? "archived" : "active"}{" "}
        {visibleRoutines.length === 1 ? "routine" : "routines"}
      </span>
      {showArchived && !visibleRoutines.length ? (
        <Empty
          title="No archived routines"
          description="Archive a routine from its actions menu to set it aside. You can restore it here."
        />
      ) : (
        <RoutineCardOrder
          routines={visibleRoutines}
          archived={showArchived}
          onOpen={onOpen}
          onDuplicate={onDuplicate}
          onArchive={onArchive}
          onReorder={onReorder}
          onPreview={onPreview}
        >
          {!visibleRoutines.length && (
            <button className="create-card" type="button" onClick={onCreate}>
              <span className="empty-icon">
                <Plus size={24} />
              </span>
              <strong>Build a routine</strong>
              <span>
                Choose your exercises and set targets, or add a template below.
              </span>
            </button>
          )}
        </RoutineCardOrder>
      )}
      <TemplateGallery onUseTemplate={onUseTemplate} onPreview={onPreview} />
    </>
  );
}

const durationOptions = [
  { label: "All", matches: () => true },
  { label: "Up to 20 min", matches: (minutes) => minutes <= 20 },
  { label: "21–40 min", matches: (minutes) => minutes > 20 && minutes <= 40 },
  { label: "Over 40 min", matches: (minutes) => minutes > 40 },
];

function TemplateGallery({ onUseTemplate, onPreview }) {
  const [duration, setDuration] = useState(durationOptions[0]);
  const templates = workoutTemplates.filter((template) =>
    duration.matches(template.minutes),
  );
  return (
    <section className="template-gallery" aria-labelledby="workout-templates">
      <div className="section-title">
        <h2 id="workout-templates">Workout templates</h2>
        <div
          className="template-duration"
          role="group"
          aria-label="Filter templates by duration"
        >
          {durationOptions.map((option) => (
            <button
              type="button"
              key={option.label}
              aria-pressed={duration === option}
              onClick={() => setDuration(option)}
            >
              {option.label}
            </button>
          ))}
        </div>
      </div>
      <span className="sr-only" aria-live="polite">
        {templates.length} {templates.length === 1 ? "template" : "templates"}
      </span>
      <div className="template-grid">
        {templates.map((template) => (
          <article key={template.id} className="panel workout-template-wrap">
            <h3>{template.name}</h3>
            <span className="template-stats">
              {template.exercises.length} exercise
              {template.exercises.length === 1 ? "" : "s"} · {template.minutes}{" "}
              min
            </span>
            <p>{template.description}</p>
            <div className="template-actions">
              <Button
                variant="secondary"
                className="workout-template-preview"
                aria-label={`Preview ${template.name}`}
                onClick={(event) => {
                  // Safari doesn't focus pointer-activated buttons before the dialog opens.
                  event.currentTarget.focus({ preventScroll: true });
                  onPreview(template, { template: true });
                }}
              >
                <Eye size={16} />
                Preview
              </Button>
              <button
                type="button"
                className="workout-template"
                aria-label={`Add to routines — ${template.name}`}
                onClick={(event) => {
                  event.currentTarget.focus({ preventScroll: true });
                  onUseTemplate(template);
                }}
              >
                <Plus size={17} /> Add to routines
              </button>
            </div>
          </article>
        ))}
      </div>
    </section>
  );
}
export function RoutineDetail({
  routine,
  onClose,
  onStart,
  onCut,
  onEdit,
  onDelete,
  onArchive,
  defaultRest = 90,
  initialPreview = null,
}) {
  const labels = groupLabels(routine.exercises);
  const [preview, setPreview] = useState(initialPreview);
  // An exercise name opens only that exercise's card, not the whole workout.
  const [single, setSingle] = useState(null);
  const overview = useRef(null);
  const opener = useRef(null);
  const back = useRef(null);
  const wasPreviewing = useRef(initialPreview != null);
  const previewing = preview != null || single != null;
  useEffect(() => {
    if (previewing && !wasPreviewing.current)
      back.current?.focus({ preventScroll: true });
    else if (!previewing && wasPreviewing.current && overview.current) {
      // The overview remounts after a preview. A repeated exercise needs its
      // own entry key, not a lookup by the exercise's display name.
      const origin = opener.current;
      const button = origin?.key
        ? [...overview.current.querySelectorAll("[data-routine-entry]")].find(
            (node) => node.dataset.routineEntry === origin.key,
          )
        : overview.current.querySelector(".routine-preview-opener");
      if (origin) overview.current.closest("dialog").scrollTop = origin.top;
      button?.focus({ preventScroll: !!origin });
    }
    if (previewing) back.current?.closest("dialog")?.scrollTo?.(0, 0);
    wasPreviewing.current = previewing;
  }, [previewing]);
  function openPreview(event, index = null) {
    const button = event.currentTarget;
    opener.current = {
      key: button.dataset.routineEntry,
      top: button.closest("dialog").scrollTop,
    };
    if (index == null) setPreview(0);
    else setSingle(index);
  }
  function closePreview() {
    setPreview(null);
    setSingle(null);
  }
  const startButton = isArchived(routine) ? (
    <Button variant="lime" onClick={() => onArchive(routine)}>
      Restore routine
    </Button>
  ) : (
    <Button variant="lime" onClick={() => onStart(routine)}>
      <Play size={17} />
      Start workout
    </Button>
  );
  if (single != null) {
    const item = routine.exercises[single];
    return (
      <Modal
        title={exerciseById.get(item.exerciseId).name}
        onClose={closePreview}
        wide
      >
        <section className="modal-content routine-preview">
          <p className="small muted routine-preview-from">
            Exercise {labels[single]} in {routine.name}
          </p>
          <PreviewSlide
            item={item}
            label={labels[single]}
            defaultRest={defaultRest}
            restAfter={shouldRest(routine.exercises, single)}
            retryHint="Go back and reopen this exercise to retry."
          />
          <div className="modal-actions">
            <Button
              ref={back}
              data-autofocus
              variant="secondary"
              onClick={closePreview}
            >
              <ArrowLeft size={17} /> Back to overview
            </Button>
          </div>
        </section>
      </Modal>
    );
  }
  if (preview != null)
    return (
      <Modal title="Workout preview" onClose={closePreview} wide>
        <RoutinePreview
          routine={routine}
          index={preview}
          onIndex={setPreview}
          defaultRest={defaultRest}
        >
          <Button
            ref={back}
            data-autofocus
            variant="secondary"
            onClick={closePreview}
          >
            <ArrowLeft size={17} /> Back to overview
          </Button>
          {startButton}
        </RoutinePreview>
      </Modal>
    );
  const artwork = cardImage(routine.image);
  return (
    <Modal title="Routine overview" onClose={onClose} wide>
      <div className="modal-content routine-overview" ref={overview}>
        <div className="routine-blueprint">
          <div>
            <h2 className="detail-name">{routine.name}</h2>
            <div className="detail-meta">
              <span>
                <Clock size={16} />
                {routine.minutes} min
              </span>
              <span>{routine.level}</span>
            </div>
            <RoutineSetMap items={routine.exercises} />
          </div>
          <img
            src={artwork.src}
            srcSet={artwork.srcSet}
            sizes="(max-width: 600px) 40vw, 240px"
            width="864"
            height="576"
            alt=""
          />
        </div>
        <div className="modal-actions routine-launch">
          {startButton}
          {onCut && !isArchived(routine) && (
            <Button variant="secondary" onClick={() => onCut(routine)}>
              <SlidersHorizontal size={17} /> Session Cut
            </Button>
          )}
          <Button
            variant="secondary"
            className="routine-preview-opener"
            onClick={(event) => openPreview(event)}
          >
            <Eye size={16} /> Preview workout
          </Button>
        </div>
        {routine.description && <p className="muted">{routine.description}</p>}
        <div className="exercise-list">
          {routine.exercises.map((item, i) => {
            const e = exerciseById.get(item.exerciseId);
            return (
              <div
                className="exercise-row"
                key={entryKey(item)}
                data-linked={item.groupId ? "" : undefined}
              >
                <span className="exercise-number">{labels[i]}</span>
                <div>
                  <button
                    type="button"
                    className="exercise-row-link"
                    aria-label={`View ${e.name}`}
                    data-routine-entry={entryKey(item)}
                    onClick={(event) => openPreview(event, i)}
                  >
                    <strong>{e.name}</strong>
                  </button>
                  {item.note && (
                    <span className="program-note">{item.note}</span>
                  )}
                  <span>
                    {e.muscle} · {e.equipment}
                  </span>
                </div>
                <span className="sets-label">
                  {prescriptionText(item, e)}
                  <small className="program-target">
                    {programmingText(
                      item,
                      defaultRest,
                      shouldRest(routine.exercises, i),
                    )}
                  </small>
                </span>
              </div>
            );
          })}
        </div>
        <div className="modal-actions">
          <button
            className="icon-button danger"
            aria-label="Delete routine"
            onClick={() => onDelete(routine)}
          >
            <Trash2 size={19} />
          </button>
          <Button variant="secondary" onClick={() => onEdit(routine)}>
            <Pencil size={16} />
            Edit routine
          </Button>
        </div>
      </div>
    </Modal>
  );
}

// One mark per saved set. A gap separates movements, including repeat entries
// and members of a superset. A per-side target still represents one set.
function RoutineSetMap({ items }) {
  // A single SVG path keeps a 100-exercise routine from adding 1,200 nodes.
  const marks = [];
  let offset = 0;
  for (const item of items) {
    for (let set = 0; set < Math.min(12, item.sets); set++) {
      marks.push(`M${offset + 1} 0v18`);
      offset += 3;
    }
    offset += 2;
  }
  return (
    <div className="routine-set-map">
      <svg
        viewBox={`0 0 ${Math.max(1, offset - 3)} 18`}
        preserveAspectRatio="none"
        aria-hidden="true"
      >
        <path d={marks.join("")} stroke="currentColor" strokeWidth="2" />
      </svg>
      {items.length} {items.length === 1 ? "exercise" : "exercises"} ·{" "}
      {marks.length} {marks.length === 1 ? "set" : "sets"}
    </div>
  );
}

export function TemplatePreview({ template, onClose, onAdd, defaultRest }) {
  const [index, setIndex] = useState(0);
  const [adding, setAdding] = useState(false);
  return (
    <Modal title="Workout preview" onClose={onClose} wide>
      <RoutinePreview
        routine={template}
        index={index}
        onIndex={setIndex}
        defaultRest={defaultRest}
      >
        <Button variant="secondary" onClick={onClose}>
          Close preview
        </Button>
        <Button
          variant="lime"
          loading={adding}
          disabled={adding}
          onClick={async () => {
            setAdding(true);
            try {
              await onAdd(template);
            } finally {
              setAdding(false);
            }
          }}
        >
          <Plus size={17} />
          Add to my routines
        </Button>
      </RoutinePreview>
    </Modal>
  );
}
// Matches the saved routine schema in src/storage.js.
const MAX_ROUTINE_EXERCISES = 100;
export function RoutineEditor({ routine, onClose, onSave, defaultRest = 90 }) {
  const [repInputs, setRepInputs] = useState(() =>
    Object.fromEntries(
      (routine?.exercises ?? []).map((item) => [
        entryKey(item),
        repRangeText(item),
      ]),
    ),
  );
  const [name, setName] = useState(routine?.name || "");
  const [items, setItems] = useState(routine?.exercises || []);
  const [minutes, setMinutes] = useState(routine?.minutes || 45);
  const [query, setQuery] = useState("");
  const [pickerLimit, setPickerLimit] = useState(40);
  const matchingExercises = selectableExercises.filter((exercise) =>
    matchesExercise(exercise, query),
  );
  const [error, setError] = useState("");
  const [discard, setDiscard] = useState(false);
  const discardWasOpen = useRef(false);
  const keepEditing = useRef(null);
  const nameInput = useRef(null);
  const [saving, setSaving] = useState(false);
  const [ordering, setOrdering] = useState(false);
  const [prescriptionsReady, setPrescriptionsReady] = useState(false);
  const loadingTargets = items.length > 0 && !prescriptionsReady;
  const [libraryOpen, setLibraryOpen] = useState(false);
  const libraryOpener = useRef(null);
  const libraryBack = useRef(null);
  const libraryWasOpen = useRef(false);
  const editorScroll = useRef(0);
  useEffect(() => {
    const dialog = libraryOpener.current?.closest("dialog");
    if (libraryOpen) {
      if (dialog) dialog.scrollTop = 0;
      libraryBack.current?.focus({ preventScroll: true });
    } else if (libraryWasOpen.current) {
      libraryOpener.current?.focus({ preventScroll: true });
      if (dialog) dialog.scrollTop = editorScroll.current;
    }
    libraryWasOpen.current = libraryOpen;
  }, [libraryOpen]);
  function openLibrary() {
    if (ordering || saving) return;
    editorScroll.current = libraryOpener.current.closest("dialog").scrollTop;
    setLibraryOpen(true);
  }
  const removed = useRef(new Map());
  const dirty =
    name !== (routine?.name || "") ||
    items.some(
      (item) =>
        tracksLoadReps(exerciseById.get(item.exerciseId)) &&
        repInputs[entryKey(item)] !== undefined &&
        repInputs[entryKey(item)] !== repRangeText(item),
    ) ||
    minutes !== (routine?.minutes || 45) ||
    JSON.stringify(items) !== JSON.stringify(routine?.exercises || []);
  useEffect(() => {
    if (!dirty) return;
    const warn = (event) => {
      event.preventDefault();
      event.returnValue = "";
    };
    window.addEventListener("beforeunload", warn);
    return () => window.removeEventListener("beforeunload", warn);
  }, [dirty]);
  useEffect(() => {
    if (discard) keepEditing.current?.focus();
    else if (discardWasOpen.current) nameInput.current?.focus();
    discardWasOpen.current = discard;
  }, [discard]);
  function close() {
    if (saving || ordering) return;
    if (dirty) setDiscard(true);
    else onClose();
  }
  function toggle(exercise) {
    if (ordering) return;
    const group = items
      .map((item, index) => ({ item, index }))
      .filter(
        ({ item }) => canonicalId(item.exerciseId, curation) === exercise.id,
      );
    if (group.length) {
      removed.current.set(exercise.id, group);
      setItems((current) =>
        normalizeGroups(
          current.filter(
            (item) => canonicalId(item.exerciseId, curation) !== exercise.id,
          ),
        ),
      );
    } else {
      const restored = removed.current.get(exercise.id);
      // Restoring a removed group can add more than one entry back.
      if (items.length + (restored?.length ?? 1) > MAX_ROUTINE_EXERCISES) {
        setError(
          `A routine can hold at most ${MAX_ROUTINE_EXERCISES} exercises. Remove one before adding ${exercise.name}.`,
        );
        return;
      }
      setItems((current) => {
        if (restored) {
          const next = [...current];
          for (const { item, index } of restored)
            next.splice(Math.min(index, next.length), 0, item);
          return normalizeGroups(next);
        }
        return [
          ...current,
          {
            exerciseId: exercise.id,
            ...defaultPrescription(exercise),
          },
        ];
      });
    }
  }
  // Only on the member's request: the entry keeps its key and programming.
  function switchToTimed(key) {
    if (ordering) return;
    setItems((current) =>
      current.map((item) =>
        entryKey(item) === key ? toTimedVersion(item) : item,
      ),
    );
  }
  function update(id, key, value) {
    setItems((current) =>
      current.map((item) =>
        entryKey(item) === id ? { ...item, [key]: value } : item,
      ),
    );
  }
  function reorder(from, to) {
    setItems((current) => {
      const next = [...current];
      const fromIndex = next.findIndex((item) => entryKey(item) === from);
      const toIndex = next.findIndex((item) => entryKey(item) === to);
      if (fromIndex < 0 || toIndex < 0) return current;
      next.splice(toIndex, 0, ...next.splice(fromIndex, 1));
      return normalizeGroups(next);
    });
  }
  function move(index, direction) {
    if (ordering) return;
    reorder(entryKey(items[index]), entryKey(items[index + direction]));
  }
  function finishReorder(keys) {
    setItems((current) => {
      const byKey = new Map(current.map((item) => [entryKey(item), item]));
      if (keys.length !== current.length || keys.some((key) => !byKey.has(key)))
        return current;
      return normalizeGroups(keys.map((key) => byKey.get(key)));
    });
  }
  function join(index, checked) {
    if (ordering) return;
    setItems((current) => {
      if (!checked)
        return normalizeGroups(
          current.map((item, i) =>
            i === index ? { ...item, groupId: null } : item,
          ),
        );
      const previous = current[index - 1].groupId;
      const existing = current[index].groupId;
      const groupId = previous || createId();
      return normalizeGroups(
        current.map((item, i) =>
          i === index ||
          i === index - 1 ||
          (existing && item.groupId === existing)
            ? { ...item, groupId }
            : item,
        ),
      );
    });
  }
  async function save(event) {
    event.preventDefault();
    if (saving || ordering || libraryOpen || loadingTargets) return;
    if (!name.trim() || !items.length) {
      setError("Give your routine a name and choose at least one exercise.");
      return;
    }
    let prescribed;
    try {
      prescribed = items.map((item) =>
        tracksLoadReps(exerciseById.get(item.exerciseId))
          ? {
              ...item,
              ...parseRepRange(repInputs[entryKey(item)] ?? repRangeText(item)),
            }
          : item,
      );
    } catch (cause) {
      setError(cause.message);
      return;
    }
    const sideError = prescribed
      .map((item) =>
        perSideTargetError(item, exerciseById.get(item.exerciseId)),
      )
      .find(Boolean);
    if (sideError) {
      setError(sideError);
      return;
    }
    if (
      !Number.isInteger(minutes) ||
      minutes < 1 ||
      minutes > 1000 ||
      prescribed.some(
        (item) =>
          !Number.isInteger(item.sets) ||
          item.sets < 1 ||
          item.sets > 12 ||
          !validMeasurement(exerciseById.get(item.exerciseId), item),
      )
    ) {
      setError(
        "Use 1–12 sets and valid measurements in the units shown for each exercise.",
      );
      return;
    }
    setSaving(true);
    try {
      const saved = await onSave({
        ...routine,
        id: routine?.id || createId(),
        name: name.trim(),
        description: routine?.description || "Your workout. Your way.",
        minutes,
        level: routine?.level || "Custom",
        image: routine?.image ?? 2,
        exercises: prescribed,
      });
      if (!saved)
        setError("Could not save. Check the message and keep your draft open.");
    } catch {
      setError("Could not save. Check the message and keep your draft open.");
    } finally {
      setSaving(false);
    }
  }
  return (
    <Modal
      title={
        discard
          ? "Discard unsaved changes?"
          : libraryOpen
            ? "Exercise library"
            : routine
              ? "Edit your routine"
              : "Create your routine"
      }
      onClose={
        discard
          ? () => setDiscard(false)
          : libraryOpen
            ? () => setLibraryOpen(false)
            : close
      }
      wide
    >
      {discard ? (
        <div className="modal-content draft-confirm">
          <p>
            Your routine has unsaved changes. Keep editing to preserve them.
          </p>
          <div className="modal-actions">
            <Button
              ref={keepEditing}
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
        <>
          {libraryOpen && (
            <section
              className="modal-content routine-library"
              aria-label="Choose exercises for your routine"
            >
              <div className="editor-heading">
                <Button
                  ref={libraryBack}
                  variant="secondary"
                  onClick={() => setLibraryOpen(false)}
                >
                  <ArrowLeft size={17} /> Back to routine
                </Button>
                <span className="small muted" aria-live="polite">
                  {items.length} selected
                </span>
              </div>
              {error && (
                <p role="alert" className="error">
                  {error}
                </p>
              )}
              <Library
                onToggle={toggle}
                selectedIds={items.map((item) =>
                  canonicalId(item.exerciseId, curation),
                )}
              />
              <div className="modal-actions">
                <Button variant="lime" onClick={() => setLibraryOpen(false)}>
                  Done choosing exercises
                </Button>
              </div>
            </section>
          )}
          <form
            onSubmit={save}
            className="modal-content routine-editor"
            hidden={libraryOpen}
          >
            {/* Keep the submitted snapshot stable until its save settles. */}
            <fieldset className="editor-fields" disabled={saving}>
              <div className="routine-basics">
                <label className="field">
                  Routine name
                  <input
                    ref={nameInput}
                    data-autofocus
                    value={name}
                    onChange={(event) => setName(event.target.value)}
                    placeholder="e.g. Monday upper body"
                    maxLength={60}
                  />
                </label>
                <label className="field duration-field">
                  Estimated duration (minutes)
                  <input
                    type="number"
                    required
                    min="1"
                    max="1000"
                    value={minutes}
                    onChange={(event) =>
                      setMinutes(
                        event.target.value === ""
                          ? ""
                          : Number(event.target.value),
                      )
                    }
                  />
                </label>
              </div>
              <div className="editor-heading">
                <h3>Choose your exercises</h3>
                <span className="muted small" aria-live="polite">
                  {items.length} selected
                </span>
              </div>
              <div className="routine-selection">
                <Button
                  ref={libraryOpener}
                  variant="secondary"
                  className="routine-library-opener"
                  onClick={openLibrary}
                  disabled={saving || ordering}
                >
                  <BookOpen size={17} /> Browse exercise library
                </Button>
                <div className="search-field">
                  <Search size={18} />
                  <input
                    aria-label="Search exercises for routine"
                    value={query}
                    onChange={(event) => {
                      setQuery(event.target.value);
                      setPickerLimit(40);
                    }}
                    placeholder="Search exercises…"
                  />
                </div>
              </div>
              <div className="exercise-picker">
                {!matchingExercises.length && (
                  <p className="picker-empty" aria-live="polite">
                    No matching exercises. Try a different name or muscle group.
                  </p>
                )}
                {matchingExercises.slice(0, pickerLimit).map((exercise) => {
                  const picked = items.some(
                    (item) =>
                      canonicalId(item.exerciseId, curation) === exercise.id,
                  );
                  return (
                    <button
                      type="button"
                      key={exercise.id}
                      aria-pressed={picked}
                      disabled={ordering}
                      className={picked ? "picked" : ""}
                      onClick={() => toggle(exercise)}
                    >
                      <Dumbbell size={17} />
                      <span>
                        {exercise.name}
                        <small>
                          {exercise.muscle} · {exercise.equipment}
                        </small>
                      </span>
                      {picked ? <Check size={18} /> : <Plus size={18} />}
                    </button>
                  );
                })}
              </div>
              {matchingExercises.length > pickerLimit && (
                <Button
                  variant="secondary"
                  onClick={() => setPickerLimit((limit) => limit + 40)}
                >
                  Show more matching exercises
                </Button>
              )}
              {items.length > 0 && (
                <div className="prescriptions">
                  <div className="editor-heading">
                    <h3>Exercise targets</h3>
                    <span className="muted small">
                      Default rest {defaultRest} s
                    </span>
                  </div>
                  <Suspense
                    fallback={<p aria-live="polite">Loading exercise order…</p>}
                  >
                    <RoutinePrescriptions
                      items={items}
                      repInputs={repInputs}
                      onRepInput={(key, value) =>
                        setRepInputs((current) => ({
                          ...current,
                          [key]: value,
                        }))
                      }
                      update={update}
                      move={move}
                      onReorder={finishReorder}
                      onOrderingChange={setOrdering}
                      onReady={setPrescriptionsReady}
                      join={join}
                      onUseTimed={switchToTimed}
                      defaultRest={defaultRest}
                      hidden={libraryOpen}
                    />
                  </Suspense>
                </div>
              )}
              {error && (
                <p role="alert" className="error">
                  {error}
                </p>
              )}
              <div className="modal-actions">
                {/* The bottom actions move down as targets arrive. The
                    fixed header close button and Escape remain available. */}
                <Button
                  variant="secondary"
                  disabled={saving || ordering || loadingTargets}
                  onClick={close}
                >
                  Cancel
                </Button>
                <Button
                  type="submit"
                  variant="lime"
                  disabled={saving || ordering || loadingTargets}
                  loading={saving}
                >
                  <Check size={17} />
                  Save routine
                </Button>
              </div>
            </fieldset>
          </form>
        </>
      )}
    </Modal>
  );
}
