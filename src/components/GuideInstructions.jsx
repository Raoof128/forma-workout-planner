import { useEffect, useState } from "react";
import { creditURL, separateRecordSource } from "../catalog/credits.js";
import { guideRuns } from "../catalog/guideText.js";
import { exerciseById } from "../data.js";
import Loading from "./Loading";
let instructionRequest;
function loadInstructions() {
  instructionRequest ??= import("../catalog/instructions.json")
    .then((module) => module.default)
    .catch((error) => {
      instructionRequest = undefined;
      throw error;
    });
  return instructionRequest;
}
// Display the full credit even when the source supplies no usable web URL.
function CreditLink({ href, children }) {
  const address = creditURL(href);
  if (!address) return children;
  return (
    <a href={address} target="_blank" rel="noopener noreferrer">
      {children}
    </a>
  );
}

function SourceCredit({ label, source }) {
  return (
    <p className="small muted exercise-attribution">
      <strong>{label}</strong>
      {" · "}
      <CreditLink href={source.url}>{source.title}</CreditLink>
      {source.author && " · " + source.author}
      {source.license && (
        <>
          {" · "}
          <CreditLink href={source.licenseUrl}>{source.license}</CreditLink>
        </>
      )}
      {source.modified && ". " + source.modified}
    </p>
  );
}

// The technique text and its attribution, shared by the exercise guide and
// the routine preview. `children` sits between the text and the credits.
export default function GuideInstructions({
  guide,
  exerciseId,
  retryHint,
  children,
}) {
  const [detail, setDetail] = useState(null);
  const record = separateRecordSource(
    exerciseById.get(exerciseId)?.source,
    guide.source,
  );
  useEffect(() => {
    if (!guide.source) return;
    let active = true;
    loadInstructions()
      .then((instructions) => {
        if (active)
          setDetail({
            id: guide.id,
            text: instructions[guide.instructionId ?? guide.id],
          });
      })
      .catch(() => {
        if (active) setDetail({ id: guide.id, error: true });
      });
    return () => {
      active = false;
    };
  }, [guide.id, guide.source, guide.instructionId]);
  // Catalogue previews are left out of the browser bundle (see
  // scripts/vite-lean-catalog.mjs), so a sourced guide may have no text until
  // its full instructions load; curated and original guides still carry one.
  const loading = guide.source && detail?.id !== guide.id;
  const failed = detail?.id === guide.id && detail.error;
  const text = guide.guideUnavailable
    ? "This older entry is kept for your saved workouts. Its source did not provide usable technique instructions."
    : detail?.id === guide.id && detail.text
      ? detail.text
      : guide.description;
  return (
    <>
      {text && (
        <p className="instruction">
          {guideRuns(text).map((run, index) => {
            if (run.style === "strong")
              return <strong key={index}>{run.text}</strong>;
            if (run.style === "em") return <em key={index}>{run.text}</em>;
            return run.text;
          })}
        </p>
      )}
      {!text && !loading && !failed && (
        <p className="instruction">
          Technique instructions are unavailable for this exercise.
        </p>
      )}
      {loading && (
        <Loading
          inline
          className="forma-guide-loading"
          label="Loading full instructions…"
        />
      )}
      {failed && (
        <p className="small" role="alert">
          The full guide could not load. {retryHint}
        </p>
      )}
      {children}
      {guide.source && (
        <SourceCredit label="Instructions" source={guide.source} />
      )}
      {record && (
        <SourceCredit label="Original exercise entry" source={record} />
      )}
      {!!guide.references?.length && (
        <p className="small muted exercise-attribution">
          {!guide.source && guide.referenceUse && "Original FORMA guide. "}
          <strong>Additional references</strong>
          {" · "}
          {guide.references.map((reference, index) => (
            <span key={reference.url}>
              {index > 0 ? " · " : ""}
              <CreditLink href={reference.url}>{reference.title}</CreditLink>
            </span>
          ))}
        </p>
      )}
    </>
  );
}
