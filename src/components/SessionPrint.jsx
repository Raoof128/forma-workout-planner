import { useId, useMemo, useState } from "react";
import { useSessionPrint } from "../hooks/useSessionPrint.js";
import {
  Check,
  ChevronDown,
  Download,
  Orbit,
  RotateCcw,
  RotateCw,
} from "lucide-react";
import { printAccents, printView, sessionPrintData } from "../sessionPrint.js";

export default function SessionPrint({ session }) {
  const art = useMemo(() => sessionPrintData(session), [session]);
  const [expanded, setExpanded] = useState(false);
  const contentId = useId();
  if (!art.done) return null;
  return (
    <div className="session-print">
      <button
        type="button"
        className="print-toggle"
        aria-expanded={expanded}
        aria-controls={contentId}
        onClick={() => setExpanded((open) => !open)}
      >
        <span className="print-symbol">
          <Orbit size={26} aria-hidden="true" />
        </span>
        <span>
          <strong>Session Print</strong>
          <span>Turn your sets into a sculpture.</span>
        </span>
        <ChevronDown size={20} aria-hidden="true" />
      </button>
      <div id={contentId} hidden={!expanded}>
        {expanded && <PrintStudio art={art} />}
      </div>
    </div>
  );
}

function PrintStudio({ art }) {
  const {
    canvas,
    finish,
    setFinish,
    setView,
    drawFailed,
    description,
    angleLabel,
    saving,
    retryDraw,
    ready,
    saveFailed,
    turnByKeyboard,
    download,
  } = useSessionPrint(art);
  return (
    <div className="print-studio">
      <div className="print-stage">
        <canvas
          ref={canvas}
          hidden={drawFailed}
          role="img"
          aria-label={`Session Print. ${description} ${finish}. ${angleLabel}.`}
          aria-busy={!ready}
        />
        {drawFailed && (
          <div className="print-failure">
            <p role="alert">
              Couldn’t draw this print. Your workout is unchanged.
            </p>
            <button
              type="button"
              className="button secondary"
              onClick={retryDraw}
            >
              Try again
            </button>
          </div>
        )}
      </div>
      <div className="print-controls">
        <div className="print-caption">
          <strong>{description}</strong>
          <p>
            {art.bands.length < art.rows
              ? "Each band groups neighbouring exercises in order. Completed sets add colour."
              : "Each band represents an exercise. Completed sets add colour. The rest stays graphite."}
          </p>
        </div>
        <div className="print-finishes" role="group" aria-label="Print finish">
          {Object.entries(printAccents).map(([name, accent]) => (
            <button
              key={name}
              type="button"
              disabled={saving}
              aria-pressed={finish === name}
              onClick={() => setFinish(name)}
            >
              <span style={{ backgroundColor: accent }} aria-hidden="true">
                {finish === name && <Check size={14} strokeWidth={3} />}
              </span>
              {name}
            </button>
          ))}
        </div>
        <div className="print-turn" role="group" aria-label="Sculpture angle">
          <button
            type="button"
            aria-label="Turn sculpture counterclockwise"
            aria-keyshortcuts="ArrowLeft"
            onKeyDown={turnByKeyboard}
            disabled={saving}
            onClick={() => setView((index) => printView(index - 1))}
          >
            <RotateCcw size={19} aria-hidden="true" />
          </button>
          <span aria-live="polite" aria-atomic="true">
            {angleLabel}
          </span>
          <button
            type="button"
            aria-label="Turn sculpture clockwise"
            aria-keyshortcuts="ArrowRight"
            onKeyDown={turnByKeyboard}
            disabled={saving}
            onClick={() => setView((index) => printView(index + 1))}
          >
            <RotateCw size={19} aria-hidden="true" />
          </button>
        </div>
        <button
          type="button"
          className="button lime"
          disabled={saving || drawFailed || !ready}
          aria-busy={saving}
          onClick={download}
        >
          <Download size={18} aria-hidden="true" />
          {saving ? "Preparing PNG…" : "Download PNG"}
        </button>
        {saveFailed && (
          <p role="alert" className="error">
            Couldn’t save the PNG. Try downloading it again.
          </p>
        )}
        <p>
          Made on this device. The 1080 × 1350 PNG includes only the artwork and
          counts.
        </p>
      </div>
    </div>
  );
}
