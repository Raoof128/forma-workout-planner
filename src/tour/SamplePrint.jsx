import { ChevronLeft, ChevronRight, Download } from "lucide-react";
import { useSessionPrint } from "../hooks/useSessionPrint.js";
import { PRINT_VIEWS, printAccents, printView } from "../sessionPrint.js";

const twoDigits = (value) => String(value).padStart(2, "0");

export default function SamplePrint({ art }) {
  const {
    canvas,
    finish,
    setFinish,
    view,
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
  } = useSessionPrint(art, true);
  return (
    <>
      <div className="tour-copy">
        <h1 tabIndex={-1}>
          Your sets,
          <br /> in <em>sculpture.</em>
        </h1>
        <p>
          Each band is an exercise. Its bright part shows how many sets you
          checked off.
        </p>
      </div>
      <div className="tour-art tour-print-art">
        <canvas
          ref={canvas}
          role="img"
          hidden={drawFailed}
          aria-busy={!ready && !drawFailed}
          aria-label={
            "Sample Session Print. " +
            description +
            " " +
            finish +
            ". " +
            angleLabel +
            "."
          }
        />
        {drawFailed ? (
          <div className="tour-failure">
            <p role="alert">This browser couldn’t draw your print.</p>
            <button type="button" onClick={retryDraw}>
              Try again
            </button>
          </div>
        ) : (
          <div
            className="tour-angles"
            role="group"
            aria-label="Sculpture angle"
          >
            <button
              type="button"
              aria-label="Turn sculpture counterclockwise"
              aria-keyshortcuts="ArrowLeft"
              onKeyDown={turnByKeyboard}
              disabled={saving}
              onClick={() => setView((n) => printView(n - 1))}
            >
              <ChevronLeft aria-hidden="true" />
            </button>
            <span role="status" aria-atomic="true">
              <span className="tour-sr">{angleLabel}</span>
              <span aria-hidden="true">
                {twoDigits(view + 1)} / {twoDigits(PRINT_VIEWS)}
              </span>
            </span>
            <button
              type="button"
              aria-label="Turn sculpture clockwise"
              aria-keyshortcuts="ArrowRight"
              onKeyDown={turnByKeyboard}
              disabled={saving}
              onClick={() => setView((n) => printView(n + 1))}
            >
              <ChevronRight aria-hidden="true" />
            </button>
          </div>
        )}
      </div>
      <div
        className="tour-settings tour-finishes"
        role="group"
        aria-label="Print finish"
      >
        {Object.entries(printAccents).map(([name, color]) => (
          <button
            key={name}
            type="button"
            aria-pressed={finish === name}
            disabled={saving}
            aria-label={name}
            title={name}
            onClick={() => setFinish(name)}
          >
            <span aria-hidden="true" style={{ backgroundColor: color }} />
          </button>
        ))}
        <span role="status">{finish}</span>
      </div>
      <div className="tour-save">
        <button
          className="tour-next"
          type="button"
          disabled={!ready || saving || drawFailed}
          aria-busy={saving}
          onClick={download}
        >
          <Download aria-hidden="true" />
          {saving ? "Preparing PNG…" : "Save sample print"}
        </button>
        {saveFailed && <p role="alert">Couldn’t save the PNG. Try again.</p>}
      </div>
    </>
  );
}
