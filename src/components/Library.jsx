import { useDeferredValue, useId, useRef, useState } from "react";
import { Search, Dumbbell, ArrowUpRight, Check, Plus } from "lucide-react";
import { PageHeading, Empty, Button } from "./UI";
import { selectableExercises as exercises } from "../data";
import ExerciseGuide from "./ExerciseGuide";
import ExerciseMedia, { hasExerciseMedia } from "./ExerciseMedia";
import { useExerciseResults } from "./ExercisePicker";

// The selectable catalogue is immutable for the life of the page.
const equipmentOptions = [
  ...new Set(
    exercises.flatMap(
      (exercise) => exercise.equipmentTags ?? [exercise.equipment],
    ),
  ),
].sort((a, b) => a.localeCompare(b, "en"));
// Keep native keyboard and screen reader navigation. Give each equipment tag
// one home even when future catalogues add stations we haven't named here.
const equipmentGroups = [
  [
    "Common equipment",
    /^(Bodyweight|Machine|Barbell|Dumbbell|Cable|Kettlebell|Band|Resistance band|Bench|Pull-up bar)$/,
  ],
  [
    "Free weights and racks",
    /^(Hand weight|Weight plate|Landmine|EZ bar|T-bar|Rack|Chains)$/,
  ],
  [
    "Benches, bars and supports",
    /bench|chair|bars?$|rings|suspension|^box$|^step$/i,
  ],
  [
    "Cardio and conditioning",
    /cardio|treadmill|bike|pool|stepper|ergometer|punching|sled|^rope$/i,
  ],
  ["Strength machines", /machine|station/i],
  ["Accessories and other equipment", /.*/],
].map(([label, pattern]) => ({ label, pattern, items: [] }));
for (const item of equipmentOptions) {
  equipmentGroups.find((group) => group.pattern.test(item)).items.push(item);
}
const activityOptions = [
  ...new Set(exercises.map((e) => e.category ?? "strength")),
].sort();
const muscleOptions = [
  "All muscles",
  "Chest",
  "Back",
  "Shoulders",
  "Arms",
  "Legs",
  "Core",
  "Full body",
];

export default function Library({ onToggle, selectedIds = [] }) {
  const choosing = typeof onToggle === "function";
  const search = useRef(null);
  const libraryId = useId();
  const [query, setQuery] = useState("");
  const [muscle, setMuscle] = useState("All muscles");
  const [equipment, setEquipment] = useState("All equipment");
  const [category, setCategory] = useState("All activities");
  const [selected, setSelected] = useState(null);
  const deferredQuery = useDeferredValue(query);
  const filters = {
    muscle: muscle === "All muscles" ? null : muscle,
    equipment: equipment === "All equipment" ? null : equipment,
    category: category === "All activities" ? null : category,
  };
  const filtered = !!query.trim() || Object.values(filters).some(Boolean);
  // A routine toggle changes the draft immediately. Never act on a
  // previous search while a deferred filter is still being resolved.
  const { list, matches, limit, showMore, resetPage } = useExerciseResults(
    choosing ? query : deferredQuery,
    24,
    filters,
  );
  const ResultsTitle = choosing ? "h3" : "h2";
  const MovementTitle = choosing ? "h4" : "h3";
  // The routine editor toggles every entry with the same canonical ID.
  const counts = new Map();
  for (const id of selectedIds) counts.set(id, (counts.get(id) ?? 0) + 1);

  function clearFilters() {
    setQuery("");
    setMuscle("All muscles");
    setEquipment("All equipment");
    setCategory("All activities");
    resetPage();
    search.current?.focus();
  }

  return (
    <div className="movement-library">
      {choosing ? (
        <p className="library-draft-hint">
          Choose your movements. Set targets when you return to the routine.
        </p>
      ) : (
        <PageHeading title="Exercise library" />
      )}
      <div className="library-toolbar">
        <div className="search-field">
          <Search size={22} aria-hidden="true" />
          <input
            ref={search}
            placeholder="Search exercises, muscles, equipment…"
            aria-label="Search exercise library"
            value={query}
            onChange={(event) => {
              setQuery(event.target.value);
              resetPage();
            }}
          />
        </div>
        <select
          aria-label="Filter by equipment"
          value={equipment}
          onChange={(event) => {
            setEquipment(event.target.value);
            resetPage();
          }}
        >
          <option>All equipment</option>
          {equipmentGroups.map(({ label, items }) =>
            items.length ? (
              <optgroup key={label} label={label}>
                {items.map((item) => (
                  <option key={item}>{item}</option>
                ))}
              </optgroup>
            ) : null,
          )}
        </select>
        <select
          aria-label="Filter by activity"
          value={category}
          onChange={(event) => {
            setCategory(event.target.value);
            resetPage();
          }}
        >
          <option>All activities</option>
          {activityOptions.map((item) => (
            <option key={item} value={item}>
              {item[0].toUpperCase() + item.slice(1)}
            </option>
          ))}
        </select>
      </div>
      <div className="filter-tabs" role="group" aria-label="Filter by muscle">
        {muscleOptions.map((item) => (
          <button
            type="button"
            key={item}
            onClick={() => {
              setMuscle(item);
              resetPage();
            }}
            aria-pressed={muscle === item}
            className={muscle === item ? "active" : ""}
          >
            {item}
          </button>
        ))}
      </div>
      <div className="section-title library-results-heading">
        <ResultsTitle>
          {filters.muscle
            ? `${muscle} exercises`
            : filtered
              ? "Results"
              : "All exercises"}
        </ResultsTitle>
        <div className="library-results-info">
          <span role="status">
            {matches.length.toLocaleString()}{" "}
            {matches.length === 1 ? "movement" : "movements"}
          </span>
          {filtered && matches.length > 0 && (
            <button
              className="text-button"
              type="button"
              onClick={clearFilters}
            >
              Clear filters
            </button>
          )}
        </div>
      </div>
      <div className="library-grid" ref={list}>
        {matches.slice(0, limit).map((exercise) => {
          const count = counts.get(exercise.id) ?? 0;
          const picked = choosing && count > 0;
          const warningId =
            count > 1 ? `${libraryId}-remove-${exercise.id}` : undefined;
          const Icon = choosing ? (picked ? Check : Plus) : ArrowUpRight;
          return (
            <button
              type="button"
              key={exercise.id}
              className={`library-card${picked ? " is-selected" : ""}`}
              aria-pressed={choosing ? picked : undefined}
              aria-label={
                choosing ? `Include ${exercise.name} in routine` : undefined
              }
              aria-describedby={warningId}
              onClick={(event) => {
                if (choosing) onToggle(exercise);
                else {
                  event.currentTarget.focus({ preventScroll: true });
                  setSelected(exercise);
                }
              }}
            >
              {hasExerciseMedia(exercise.id) ? (
                <ExerciseMedia id={exercise.id} name={exercise.name} compact />
              ) : (
                <span className="muscle-illustration" aria-hidden="true">
                  <Dumbbell size={32} />
                </span>
              )}
              <div className="library-card-copy">
                <MovementTitle>{exercise.name}</MovementTitle>
                <div className="library-card-meta">
                  <span>{exercise.muscle}</span>
                  <p>{exercise.equipment}</p>
                </div>
                {warningId && (
                  <small id={warningId}>
                    Deselect to remove all {count} entries.
                  </small>
                )}
              </div>
              <Icon size={21} aria-hidden="true" />
            </button>
          );
        })}
      </div>
      {matches.length === 0 && (
        <Empty
          icon={Search}
          heading={ResultsTitle}
          title="No matching movements"
          description="Try a different name, muscle group, or piece of equipment."
        >
          <Button variant="secondary" onClick={clearFilters}>
            Clear filters
          </Button>
        </Empty>
      )}
      {matches.length > limit && (
        <div className="catalog-more">
          <p className="small muted">
            Showing {limit.toLocaleString()} of{" "}
            {matches.length.toLocaleString()} movements
          </p>
          <Button variant="secondary" onClick={showMore}>
            Show more exercises
          </Button>
        </div>
      )}
      {!choosing && matches.length > 0 && (
        <p className="small muted catalog-sources">
          Source and licence details appear in each guide where available.
        </p>
      )}
      {selected && (
        <ExerciseGuide exercise={selected} onClose={() => setSelected(null)} />
      )}
    </div>
  );
}
