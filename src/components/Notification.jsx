import { useEffect, useState } from "react";
import { createPortal } from "react-dom";
import { Check, CircleAlert, Info, X } from "lucide-react";
export default function Notification({ message, kind, onDismiss }) {
  const [target, setTarget] = useState(document.body);
  useEffect(() => {
    const sync = () =>
      setTarget(document.querySelector("dialog[open]") || document.body);
    sync();
    const observer = new MutationObserver(sync);
    observer.observe(document.body, {
      childList: true,
      subtree: true,
      attributes: true,
      attributeFilter: ["open"],
    });
    return () => observer.disconnect();
  }, []);
  // A previous save should never cover controls in a newly opened dialog.
  // Errors and information, including unsaved-work warnings, stay visible.
  if (kind === "success" && target !== document.body) return null;
  const Icon =
    kind === "success" ? Check : kind === "error" ? CircleAlert : Info;
  return createPortal(
    <div className="toast" data-kind={kind} role="status">
      <span aria-hidden="true">
        <Icon size={17} />
      </span>
      {message}
      <button aria-label="Dismiss notification" onClick={onDismiss}>
        <X size={16} />
      </button>
    </div>,
    target,
  );
}
