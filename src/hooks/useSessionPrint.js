import { useLayoutEffect, useMemo, useRef, useState } from "react";
import {
  PRINT_VIEWS,
  drawSessionPrint,
  drawSampleSculpture,
  printAngle,
  printView,
  sessionPrintPNG,
  turnAngle,
} from "../sessionPrint.js";

// Only this mounted panel owns pixels. A changed view immediately invalidates
// the previous export, even if a frame or PNG encoder is still outstanding.
export function useSessionPrint(art, sample = false) {
  const canvas = useRef(null);
  const position = useRef(null);
  const finished = useRef(null);
  const encoding = useRef(false);
  const [finish, setFinish] = useState("Lime");
  const [view, setView] = useState(0);
  const [retry, setRetry] = useState(0);
  const [failure, setFailure] = useState(null);
  const [ready, setReady] = useState(null);
  const [saving, setSaving] = useState(false);
  const request = useMemo(
    () => ({ art, finish, view, retry, sample }),
    [art, finish, view, retry, sample],
  );
  const drawFailed = failure?.request === request && failure.stage === "draw";
  const description = `${art.done} of ${art.total} ${art.total === 1 ? "set" : "sets"} completed across ${art.rows} ${art.rows === 1 ? "exercise" : "exercises"}.`;
  const angleLabel = `View ${view + 1} of ${PRINT_VIEWS}`;

  useLayoutEffect(() => {
    const surface = canvas.current;
    return () => {
      surface.width = 0;
      surface.height = 0;
    };
  }, []);

  useLayoutEffect(() => {
    const surface = canvas.current;
    const draw = request.sample ? drawSampleSculpture : drawSessionPrint;
    const previous = position.current;
    const target = printAngle(request.view);
    const motion = window.matchMedia?.("(prefers-reduced-motion: reduce)");
    const canAnimate = () => motion?.matches === false && !document.hidden;
    const changingFinish = previous && previous.finish !== request.finish;
    const turn = previous && !changingFinish && previous.angle !== target;
    const start = performance.now();
    let frame;
    let fade;
    function paint(now) {
      try {
        const progress =
          turn && canAnimate() ? Math.min(1, (now - start) / 240) : 1;
        const angle = turn
          ? turnAngle(previous.angle, target, progress)
          : target;
        if (!draw(surface, request.art, request.finish, angle, progress < 1)) {
          throw new Error("Print unavailable");
        }
        position.current = { angle, finish: request.finish };
        if (progress < 1) {
          frame = requestAnimationFrame(paint);
          return;
        }
        if (changingFinish && canAnimate()) {
          fade = surface.animate?.([{ opacity: 0.72 }, { opacity: 1 }], {
            duration: 180,
            easing: "ease-out",
          });
        }
        finished.current = request;
        setReady(request);
      } catch {
        // Release any incomplete frame and its saved drawing transforms.
        surface.width = 0;
        surface.height = 0;
        position.current = null;
        setFailure({ request, stage: "draw" });
      }
    }
    if (turn && canAnimate()) frame = requestAnimationFrame(paint);
    else paint(start);
    return () => {
      finished.current = null;
      if (frame !== undefined) cancelAnimationFrame(frame);
      fade?.cancel();
    };
  }, [request]);

  function turnByKeyboard(event) {
    if (event.altKey || event.metaKey || event.ctrlKey) return;
    if (event.key !== "ArrowLeft" && event.key !== "ArrowRight") return;
    event.preventDefault();
    const step = event.key === "ArrowLeft" ? -1 : 1;
    setView((index) => printView(index + step));
  }

  async function download() {
    if (encoding.current || finished.current !== request) return;
    encoding.current = true;
    setSaving(true);
    setFailure(null);
    let samplePoster;
    try {
      let source = canvas.current;
      if (request.sample) {
        // The tour crops out the poster frame. Draw the complete matching
        // poster only when requested, then immediately release its pixels.
        samplePoster = document.createElement("canvas");
        if (!drawSessionPrint(samplePoster, art, finish, printAngle(view))) {
          throw new Error("Print unavailable");
        }
        source = samplePoster;
      }
      const blob = await sessionPrintPNG(source);
      if (finished.current !== request) return;
      const url = URL.createObjectURL(blob);
      try {
        const link = document.createElement("a");
        link.download = request.sample
          ? "forma-sample-print.png"
          : "forma-session-print.png";
        link.href = url;
        link.click();
      } finally {
        // Allow the browser to consume the URL on its next navigation task.
        setTimeout(() => URL.revokeObjectURL(url), 1000);
      }
    } catch {
      if (finished.current === request) setFailure({ request, stage: "save" });
    } finally {
      if (samplePoster) {
        samplePoster.width = 0;
        samplePoster.height = 0;
      }
      encoding.current = false;
      if (canvas.current) setSaving(false);
    }
  }

  return {
    canvas,
    finish,
    setFinish,
    view,
    setView,
    drawFailed,
    description,
    angleLabel,
    saving,
    retryDraw: () => setRetry((n) => n + 1),
    ready: ready === request,
    saveFailed: failure?.request === request && failure.stage === "save",
    turnByKeyboard,
    download,
  };
}
