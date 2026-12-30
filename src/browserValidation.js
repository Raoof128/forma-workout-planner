import { z } from "zod";

// Zod checks for dynamic code generation as it constructs object schemas.
// Use the interpreter before loading the workspace so the Worker's strict
// script policy and the offline preview never need to allow that probe.
// This entry is browser-only. Node and the native resource builder keep
// their normal configuration and share the same validation rules.
z.config({ jitless: true });
