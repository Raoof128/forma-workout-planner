import { useLayoutEffect, useMemo, useRef, useState } from "react";
import { ArrowRightLeft, Dumbbell, Plus, Search } from "lucide-react";
import { Button, Modal } from "./UI";
import { selectableExercises } from "../data";
import { matchesExercise } from "../catalog/search.js";
import { matchesEquipment } from "../catalog/curation.js";
import ExerciseMedia, { hasExerciseMedia } from "./ExerciseMedia";

// Both pickers search the same local catalogue. Keep alias matching and the
// curated order, promoting an exact exercise name when it would be buried.
export function useExerciseResults(query, pageSize, filters = {}) {
  const { muscle, equipment, category } = filters;
  const [limit, setLimit] = useState(pageSize);
  const list = useRef(null);
  const firstNew = useRef(null);
  const matches = useMemo(() => {
    const exact = query.trim().toLowerCase();
    const results = selectableExercises.filter(
      (exercise) =>
        (!muscle || exercise.muscle === muscle) &&
        (!equipment || matchesEquipment(exercise, equipment)) &&
        (!category || (exercise.category ?? "strength") === category) &&
        matchesExercise(exercise, query),
    );
    if (exact) {
      const index = results.findIndex((e) => e.name.toLowerCase() === exact);
      if (index > 0) results.unshift(...results.splice(index, 1));
    }
    return results;
  }, [query, muscle, equipment, category]);

  // The final Show more button disappears. Keep keyboard users at the start
  // of the newly revealed batch, including inside the scrollable dialog.
  useLayoutEffect(() => {
    if (firstNew.current === null) return;
    list.current?.children[firstNew.current]?.focus();
    firstNew.current = null;
  }, [limit]);

  function showMore() {
    firstNew.current = limit;
    setLimit(limit + pageSize);
  }
  function resetPage() {
    firstNew.current = null;
    setLimit(pageSize);
    if (list.current) list.current.scrollTop = 0;
  }
  return { list, matches, limit, showMore, resetPage };
}

// A workout pick takes effect immediately. Search stays synchronous so a
// quick selection can never act on the previous query's results.
export default function ExercisePicker({
  title,
  actionLabel,
  onPick,
  onClose,
}) {
  const [query, setQuery] = useState("");
  const { list, matches, limit, showMore, resetPage } = useExerciseResults(
    query,
    40,
  );
  const ActionIcon = actionLabel === "Replace with" ? ArrowRightLeft : Plus;

  return (
    <Modal title={title} onClose={onClose} wide>
      <div className="modal-content exercise-picker-dialog">
        <div className="search-field">
          <Search size={20} aria-hidden="true" />
          <input
            data-autofocus
            aria-label="Search exercises"
            value={query}
            onChange={(event) => {
              setQuery(event.target.value);
              resetPage();
            }}
            placeholder="Search by name, muscle or equipment…"
          />
        </div>
        <p
          className={
            matches.length ? "picker-count" : "picker-count picker-empty"
          }
          role="status"
        >
          {matches.length
            ? `${matches.length.toLocaleString()} ${matches.length === 1 ? "exercise" : "exercises"}`
            : "No matching exercises. Try a different name or muscle group."}
        </p>
        <div className="exercise-picker" ref={list}>
          {matches.slice(0, limit).map((exercise) => (
            <button
              type="button"
              key={exercise.id}
              aria-label={`${actionLabel} ${exercise.name}, ${exercise.muscle} · ${exercise.equipment}`}
              onClick={() => onPick(exercise)}
            >
              {hasExerciseMedia(exercise.id) ? (
                <ExerciseMedia id={exercise.id} name={exercise.name} compact />
              ) : (
                <Dumbbell size={20} aria-hidden="true" />
              )}
              <span>
                {exercise.name}
                <small>
                  {exercise.muscle} · {exercise.equipment}
                </small>
              </span>
              <ActionIcon size={20} aria-hidden="true" />
            </button>
          ))}
        </div>
        {matches.length > limit && (
          <Button variant="secondary" onClick={showMore}>
            Show more matching exercises
          </Button>
        )}
        <div className="modal-actions">
          <Button variant="secondary" onClick={onClose}>
            Cancel
          </Button>
        </div>
      </div>
    </Modal>
  );
}
