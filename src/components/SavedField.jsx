import { useEffect, useRef, useState } from "react";

// Keep the editing value synchronous. Async storage acknowledgments must not
// replace text or move the caret while the user is still typing.
export default function SavedField({
  as: Tag = "input",
  value,
  onChange,
  ...props
}) {
  const [draft, setDraft] = useState(value);
  const [focused, setFocused] = useState(false);
  const [invalid, setInvalid] = useState(false);
  const [pending, setPending] = useState(false);
  const latest = useRef(null);
  const disabled = props.disabled;
  useEffect(() => {
    // Another device can complete the set while this field has an invalid
    // draft. A locked row must show the measurements that were logged.
    if (disabled) {
      setInvalid(false);
      setFocused(false);
    }
    if (disabled || (!focused && !invalid && !pending)) setDraft(value);
  }, [value, disabled, focused, invalid, pending]);
  function edit(event) {
    setDraft(event.target.value);
    setInvalid(event.target.validity?.valid === false);
    // Moving to another set can blur this field before its save resolves.
    // An earlier acknowledgement must not release the latest draft.
    const saving = onChange(event);
    latest.current = saving;
    setPending(Boolean(saving));
    if (!saving) return;
    const settled = () => {
      if (latest.current === saving) setPending(false);
    };
    void Promise.resolve(saving).then(settled, settled);
  }
  // An incomplete number and a cleared number can both read as "". Native
  // input events still distinguish these edits via validity.badInput.
  const numeric = props.type === "number";
  return (
    <Tag
      {...props}
      value={disabled ? value : draft}
      aria-invalid={(!disabled && invalid) || undefined}
      onFocus={() => setFocused(true)}
      onBlur={() => setFocused(false)}
      onInput={numeric ? edit : undefined}
      onChange={numeric ? undefined : edit}
    />
  );
}
