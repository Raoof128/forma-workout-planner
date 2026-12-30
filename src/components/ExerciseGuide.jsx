import { useState } from "react";
import { ArrowLeft, BookOpen, ListOrdered } from "lucide-react";
import { Button, Modal } from "./UI";
import { loadType, visibleFields } from "../exerciseLoad.js";
import { guideExercise } from "../data.js";
import ExerciseMedia, { hasExerciseMedia } from "./ExerciseMedia";
import ExerciseDemo, { hasExerciseDemo } from "./ExerciseDemo";
import ExerciseAnimation, {
  guideStepCount,
  hasExerciseAnimation,
} from "./ExerciseAnimation";
import GuideInstructions from "./GuideInstructions";

// If a local file is unavailable, retain the author's caption and credits
// alongside the text guide without showing an unusable playback control.
function VideoDemonstration({ children }) {
  const [unavailable, setUnavailable] = useState(false);
  return (
    <div
      className="guide-demonstration"
      data-unavailable={unavailable || undefined}
      onErrorCapture={() => setUnavailable(true)}
    >
      {unavailable && <p role="status">Video unavailable.</p>}
      {children}
    </div>
  );
}

export default function ExerciseGuide({ exercise, onClose }) {
  return <Guide key={exercise.id} exercise={exercise} onClose={onClose} />;
}

function Guide({ exercise, onClose }) {
  const guide = guideExercise(exercise.id);
  const illustrated = hasExerciseMedia(guide.id);
  const animated = hasExerciseAnimation(guide.id);
  const filmed = hasExerciseDemo(guide.id);
  const study = useState(null);
  const [step, setStep] = study;
  const studying = step !== null;
  const count = guideStepCount(guide.id);
  // Old workouts can resolve to a newer guide. Keep the logging format of
  // the actual exercise, including any added weight or side-specific fields.
  const fields = visibleFields(exercise, null, []).map((field) =>
    field.key === "weight" && loadType(exercise) === "added"
      ? "any added weight (kg)"
      : field.label.toLowerCase(),
  );

  return (
    <Modal title={exercise.name} onClose={onClose} wide>
      <div
        className="modal-content movement-guide"
        data-studying={studying || undefined}
      >
        <div className="guide-setup">
          <div className="guide-summary">
            <div className="tags guide-equipment">
              <strong>{guide.muscle}</strong>
              <span>{guide.equipment}</span>
            </div>
            {count > 0 && (
              <button
                className="guide-steps"
                type="button"
                onClick={(event) => {
                  event.currentTarget.focus();
                  setStep(studying ? null : 0);
                }}
              >
                {studying ? (
                  <ArrowLeft size={18} aria-hidden="true" />
                ) : (
                  <ListOrdered size={18} aria-hidden="true" />
                )}
                {studying ? "Back to guide" : "Study " + count + " steps"}
              </button>
            )}
          </div>
          <p hidden={studying}>
            Log {fields.join(" and ")}
            {exercise.level ? ` · ${exercise.level}` : ""}.
          </p>
          {guide.measurementNotes && !studying && (
            <p>{guide.measurementNotes}</p>
          )}
        </div>

        <div
          hidden={studying}
          className={`guide-overview${illustrated ? " has-illustration" : ""}`}
        >
          {illustrated && <ExerciseMedia id={guide.id} name={guide.name} />}
          <div className="guide-technique">
            <h3>How to perform</h3>
            <GuideInstructions
              key={guide.id}
              guide={guide}
              exerciseId={exercise.id}
              retryHint="Close and reopen this guide to retry. You can still see the exercise setup above."
            />
          </div>
        </div>

        {(animated || filmed) && (
          <div className="guide-demos">
            {animated && (
              <div className="guide-demonstration">
                <ExerciseAnimation
                  id={guide.id}
                  name={exercise.name}
                  study={study}
                />
              </div>
            )}
            {filmed && !studying && (
              <VideoDemonstration>
                <ExerciseDemo id={guide.id} name={guide.name} />
              </VideoDemonstration>
            )}
          </div>
        )}
        <div className="guide-footer">
          <div className="tip">
            <BookOpen size={20} aria-hidden="true" />
            <p>
              Use a comfortable weight and controlled movement. Stop if you feel
              pain.
            </p>
          </div>
          <Button variant="lime" onClick={onClose}>
            Got it
          </Button>
        </div>
      </div>
    </Modal>
  );
}
