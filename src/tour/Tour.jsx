import { useLayoutEffect, useMemo, useRef, useState } from "react";
import { ArrowRight, ArrowUpRight, Check, RotateCcw } from "lucide-react";
import BrandMark from "../components/BrandMark.jsx";
import { sessionPrintData } from "../sessionPrint.js";
import SamplePrint from "./SamplePrint.jsx";
import { sample, sampleRows, starterChecks } from "./sample.js";

const chapters = ["Session Cut", "Set Map", "Session Print"];
const sum = (values) => values.reduce((total, value) => total + value, 0);

function ChapterAction({ children, onClick, disabled = false }) {
  return (
    <button
      type="button"
      className="tour-next"
      disabled={disabled}
      onClick={onClick}
    >
      {children} <ArrowRight aria-hidden="true" />
    </button>
  );
}

function CountLine({ done, total }) {
  return (
    <div className="tour-count">
      <strong>{sample.name}</strong>
      <span role="status" aria-atomic="true">
        {done} of {total} sets
      </span>
    </div>
  );
}

function Cut({ minutes, setMinutes, advance }) {
  const counts = sample.counts[minutes];
  return (
    <>
      <div className="tour-copy">
        <h1 tabIndex={-1}>
          Make <em key={minutes}>{minutes}</em>
          <br /> minutes count.
        </h1>
        <p>
          Choose a time. FORMA fits the sets to it and leaves your original
          routine alone.
        </p>
      </div>
      <div className="tour-settings" role="group" aria-label="Time available">
        {Object.keys(sample.counts)
          .map(Number)
          .map((value) => (
            <button
              type="button"
              key={value}
              aria-pressed={value === minutes}
              onClick={() => setMinutes(value)}
            >
              {value} min
            </button>
          ))}
      </div>
      <div className="tour-art tour-cut-art">
        <img
          fetchPriority="high"
          width="1536"
          height="1024"
          src="/images/studio/tour.webp"
          alt=""
        />
        <CountLine done={sum(counts)} total={sum(sample.sets)} />
        <div className="tour-marks" aria-hidden="true">
          {sample.sets.map((size, movement) => (
            <span key={sample.movements[movement]}>
              {Array.from({ length: size }, (_, i) => (
                <i key={i} data-kept={i < counts[movement]} />
              ))}
            </span>
          ))}
        </div>
      </div>
      <ChapterAction onClick={advance}>Try Set Map</ChapterAction>
    </>
  );
}

function SetMap({ rows, art, toggle, advance }) {
  return (
    <>
      <div className="tour-copy">
        <h1 tabIndex={-1}>
          Every set
          <br /> leaves a <em>mark.</em>
        </h1>
        <p>Tap the sets you finished. See what they change in your print.</p>
      </div>
      <div className="tour-art tour-set-list">
        <CountLine done={art.done} total={art.total} />
        {rows.map(({ index, name, sets }) => (
          <div
            className="tour-movement"
            role="group"
            aria-label={name}
            key={index}
          >
            <span>{name}</span>
            <div>
              {sets.map(({ done }, set) => (
                <button
                  key={set}
                  type="button"
                  aria-label={name + ", set " + (set + 1)}
                  aria-pressed={done}
                  onClick={() => toggle(index, set)}
                >
                  {done ? (
                    <Check strokeWidth={2.6} aria-hidden="true" />
                  ) : (
                    set + 1
                  )}
                </button>
              ))}
            </div>
          </div>
        ))}
      </div>
      {art.done ? (
        <ChapterAction onClick={advance}>See Session Print</ChapterAction>
      ) : (
        <p className="tour-guidance" role="status">
          Check a set to see your Session Print.
        </p>
      )}
    </>
  );
}

export default function Tour() {
  const [minutes, setMinutes] = useState(20);
  const [checked, setChecked] = useState(starterChecks);
  const [chapter, setChapter] = useState(0);
  const stage = useRef(null);
  const focusStage = useRef(false);
  const rows = useMemo(() => sampleRows(minutes, checked), [minutes, checked]);
  const art = useMemo(() => sessionPrintData({ exercises: rows }), [rows]);

  function changeChapter(next) {
    if (next === 2 && !art.done) return;
    if (next === chapter) {
      focusHeading();
      return;
    }
    focusStage.current = true;
    setChapter(next);
  }
  function focusHeading() {
    stage.current.querySelector("h1")?.focus({ preventScroll: true });
    window.scrollTo({ top: 0, behavior: "instant" });
  }
  useLayoutEffect(() => {
    if (focusStage.current) focusHeading();
    focusStage.current = false;
  }, [chapter]);
  function toggle(row, set) {
    setChecked((current) =>
      current.map((checks, i) =>
        i !== row
          ? checks
          : checks.map((value, j) => (j === set ? !value : value)),
      ),
    );
  }
  function reset() {
    setMinutes(20);
    setChecked(starterChecks());
    changeChapter(0);
  }
  return (
    <div className="tour">
      <header>
        <a className="tour-brand" href="/#overview" aria-label="FORMA home">
          <BrandMark />
        </a>
        <a className="tour-support" href="/#support">
          Support
        </a>
        <a className="tour-open" href="/#overview">
          Open FORMA <ArrowUpRight aria-hidden="true" />
        </a>
      </header>
      <main ref={stage} data-chapter={chapter} aria-label={chapters[chapter]}>
        {chapter === 0 && (
          <Cut
            minutes={minutes}
            setMinutes={setMinutes}
            advance={() => changeChapter(1)}
          />
        )}
        {chapter === 1 && (
          <SetMap
            rows={rows}
            art={art}
            toggle={toggle}
            advance={() => changeChapter(2)}
          />
        )}
        {chapter === 2 && <SamplePrint art={art} />}
      </main>
      <nav className="tour-chapters" aria-label="Sample workout">
        {chapters.map((name, i) => (
          <button
            type="button"
            key={name}
            aria-current={i === chapter ? "step" : undefined}
            disabled={i === 2 && !art.done}
            onClick={() => changeChapter(i)}
          >
            <span aria-hidden="true">0{i + 1}</span>
            {name}
          </button>
        ))}
        <button className="tour-reset" type="button" onClick={reset}>
          <RotateCcw aria-hidden="true" /> Start over
        </button>
      </nav>
      <footer>
        <p>Sample workout · Nothing is saved to your history.</p>
        <a className="tour-support" href="/#support">
          Support
        </a>
        <a href="/#privacy">Privacy</a>
        <a href="/#terms">Terms</a>
      </footer>
    </div>
  );
}
