// workerd interprets named exports in an entry module as additional
// entrypoints. Keep the policy helpers and Apple association constants
// available to tests without publishing them as Worker handlers.
export { default } from "./index.ts";
