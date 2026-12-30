import { useEffect, useLayoutEffect, useRef, useState } from "react";
import {
  ChevronLeft,
  ChevronRight,
  ImageOff,
  ListOrdered,
  Pause,
  Play,
} from "lucide-react";
import animations from "../catalog/animations.json";

export function hasExerciseAnimation(id) {
  return (
    typeof id === "string" &&
    Object.hasOwn(animations, id) &&
    Boolean(animations[id])
  );
}

function studySteps(id, steps) {
  if (
    !Array.isArray(steps) ||
    steps.length < 2 ||
    steps.length > 12 ||
    !/^[a-z0-9-]+$/.test(id)
  )
    return [];
  // A partial or misnumbered sequence could pair a cue with the wrong pose.
  return steps.every(
    (step, index) =>
      typeof step?.cue === "string" &&
      step.cue.trim() &&
      Number.isFinite(step.time) &&
      step.time >= 0 &&
      step.src === `/exercise-steps/${id}-${index}.png`,
  )
    ? steps
    : [];
}

export function guideStepCount(id) {
  if (!hasExerciseAnimation(id)) return 0;
  return studySteps(id, animations[id].steps).length;
}

function StudyPose({ src, alt, current, onFailure }) {
  const [status, setStatus] = useState("loading");
  return (
    <>
      {status !== "failed" && (
        <img
          src={src}
          hidden={!current}
          alt={current ? alt : ""}
          width="960"
          height="576"
          fetchPriority={current ? "auto" : "low"}
          decoding="async"
          data-loading={status === "loading" || undefined}
          onLoad={async (event) => {
            const image = event.currentTarget;
            if (!current) {
              // Finish warming the next pose before advertising readiness.
              // The browser can still decode on display if it evicted it.
              await image.decode?.().catch(() => {});
            }
            if (image.isConnected) setStatus("ready");
          }}
          onError={() => {
            setStatus("failed");
            onFailure(src);
          }}
        />
      )}
      {current && status === "loading" && (
        <span aria-hidden="true">Loading step…</span>
      )}
      {current && status === "failed" && (
        <span role="status">
          <ImageOff size={22} aria-hidden="true" />
          Step image unavailable. Follow the cue below.
        </span>
      )}
    </>
  );
}

function StudyFrame({ steps, index, name }) {
  const [missed, setMissed] = useState([]);
  const saveData = globalThis.navigator?.connection?.saveData === true;
  // Keep the actual neighbouring elements mounted to avoid a white frame
  // on each tap. Only the selected pose can appear beside its instruction.
  // Failed neighbours unmount so an explicit visit can retry the request.
  function onFailure(src) {
    setMissed((old) => (old.includes(src) ? old : [...old, src]));
  }
  return (
    <div className="exercise-step-frame">
      {steps.map(({ src }, position) => {
        const current = index === position;
        if (
          !current &&
          (saveData || Math.abs(position - index) > 1 || missed.includes(src))
        )
          return null;
        return (
          <StudyPose
            key={src}
            src={src}
            current={current}
            alt={`How to perform ${name}: step ${position + 1} of ${steps.length}`}
            onFailure={onFailure}
          />
        );
      })}
    </div>
  );
}

// Rendering SMIL as an image preserves the page's existing sandbox and CSP.
// The loop always has a pause control. Reduced motion starts on a still.
export default function ExerciseAnimation({ id, name, study }) {
  if (!hasExerciseAnimation(id)) return null;
  return <Demonstration key={id} id={id} name={name} study={study} />;
}

function Demonstration({ id, name, study }) {
  const entry = animations[id];
  const steps = studySteps(id, entry.steps);
  const [preference] = useState(() =>
    globalThis.matchMedia?.("(prefers-reduced-motion: reduce)"),
  );
  const reduced = useRef(preference?.matches);
  const [wantsPlayback, setPlaying] = useState(() => !preference?.matches);
  const [failedSource, setFailedSource] = useState(null);
  // A guide has two entry points into the same sequence. Routine previews
  // embed just this player and keep their own independent position.
  const localStudy = useState(null);
  const [index, setIndex] = study ?? localStudy;
  const studying = index !== null;
  const playing = !studying && wantsPlayback;
  const source = playing ? entry.src : entry.still;
  const nextButton = useRef(null);
  const player = useRef(null);
  const resume = useRef(false);
  const fullGuide = Boolean(study);
  useLayoutEffect(() => {
    if (studying) {
      // Both entry points pause the loop. Back returns to a still until
      // the member explicitly chooses Play, even with normal motion.
      setPlaying(false);
      setFailedSource(null);
      // The original trigger can be at the very bottom of a long guide.
      // Keep the whole pose visible when the shorter study panel opens.
      if (fullGuide) {
        const modal = player.current.closest("dialog");
        if (modal) modal.scrollTop = 0;
      }
      nextButton.current.focus();
    } else if (resume.current) {
      resume.current = false;
      player.current.scrollIntoView({ block: "center", behavior: "instant" });
    }
  }, [studying, fullGuide]);
  useEffect(() => {
    if (!preference) return;
    const pauseForPreference = () => {
      if (!reduced.current && preference.matches) setPlaying(false);
      reduced.current = preference.matches;
    };
    preference.addEventListener("change", pauseForPreference);
    pauseForPreference();
    // Removing Reduce Motion must not restart a demonstration the member paused.
    return () => preference.removeEventListener("change", pauseForPreference);
  }, [preference]);
  return (
    <figure
      ref={player}
      className="exercise-animation"
      data-studying={studying || undefined}
    >
      {studying ? (
        <StudyFrame steps={steps} index={index} name={name} />
      ) : failedSource === entry.still ? (
        <div className="exercise-still-missing">
          <span role="status">Start position unavailable.</span>
          <button
            className="exercise-animation-toggle"
            type="button"
            onClick={() => setFailedSource(null)}
          >
            Retry still image
          </button>
        </div>
      ) : (
        <img
          key={source}
          src={source}
          alt={`How to perform ${name}: ${entry.description}`}
          width="960"
          height="720"
          loading="lazy"
          decoding="async"
          onError={() => {
            setFailedSource(source);
            setPlaying(false);
          }}
        />
      )}
      <figcaption>
        {!studying && failedSource === entry.src && (
          <span role="status">
            Animation unavailable. Select Play to retry.
          </span>
        )}
        <div
          className="exercise-step-cue"
          role="status"
          aria-live="polite"
          aria-atomic="true"
        >
          {studying && (
            <>
              <div className="exercise-step-position">
                <strong>
                  Step {index + 1} of {steps.length}
                </strong>
                <span className="exercise-step-track" aria-hidden="true">
                  {steps.map((step, position) => (
                    <span
                      key={step.src}
                      data-current={position === index || undefined}
                      data-done={position < index || undefined}
                    />
                  ))}
                </span>
              </div>
              <p>{steps[index].cue}</p>
            </>
          )}
        </div>
        {!studying && (
          <span className="small muted exercise-attribution">
            Animated FORMA demonstration · {entry.seconds} s loop
          </span>
        )}
        <div className="exercise-animation-controls">
          <button
            type="button"
            className="exercise-animation-toggle"
            aria-label={`${playing ? "Pause" : "Play"} demonstration of ${name}`}
            onClick={(event) => {
              if (studying) {
                resume.current = true;
                event.currentTarget.focus();
              }
              // A queued preference event can arrive after a person has
              // already chosen Play in the new mode. Honour that choice.
              reduced.current = preference?.matches;
              setFailedSource(null);
              setIndex(null);
              setPlaying(!playing);
            }}
          >
            {playing ? (
              <Pause size={17} aria-hidden="true" />
            ) : (
              <Play size={17} aria-hidden="true" />
            )}
            {playing ? "Pause" : "Play"}
          </button>
          {studying ? (
            <>
              <button
                type="button"
                className="exercise-animation-toggle exercise-step-nav"
                aria-label="Previous step"
                aria-disabled={index === 0 || undefined}
                onClick={() => index > 0 && setIndex(index - 1)}
              >
                <ChevronLeft size={20} aria-hidden="true" />
                <span>Previous</span>
              </button>
              <button
                ref={nextButton}
                type="button"
                className="exercise-animation-toggle exercise-step-nav exercise-step-action"
                aria-label="Next step"
                aria-disabled={index === steps.length - 1 || undefined}
                onClick={() => index < steps.length - 1 && setIndex(index + 1)}
              >
                <span>Next</span>
                <ChevronRight size={20} aria-hidden="true" />
              </button>
            </>
          ) : (
            steps.length > 0 && (
              <button
                type="button"
                className="exercise-animation-toggle exercise-step-action"
                aria-label={`Study ${name} step by step`}
                onClick={() => setIndex(0)}
              >
                <ListOrdered size={18} aria-hidden="true" />
                Step by step
              </button>
            )
          )}
        </div>
      </figcaption>
    </figure>
  );
}
