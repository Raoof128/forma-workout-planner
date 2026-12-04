# Build 3 execution plan

The clean baseline is `c7c871bcfb7c0fc86d840f7c20563c6da691c98c` on the existing
release worktree. The 4 December release branch preserves the older release ref
and the primary checkout's local edits. The build-2 reports are historical.

1. Record local tooling, signing availability, target configuration, the
   dependency lockfiles, and the physical device state. Collect baseline test
   results pinned to the baseline commit.
2. Dispatch the read-only specialists in waves. Record concrete findings and
   assign intersecting Watch, HealthKit and sync findings together.
3. Preserve and review the existing `b3-sync` work in an isolated worktree.
   For each new Watch change, confirm recording identity before a terminal
   operation, preserve the discard decision across recovery, and bind queued
   rest actions to the rest the user saw.
4. Keep release version checks and privacy declarations aligned with the
   product. Make media validation reject stale native assets with unchanged
   dimensions. Verify affected changes with synthetic fixtures and repeat the
   release automation on the integrated source.
5. Give one operator the Xcode and device lane. Verify provisioning and data
   isolation before installing. Keep browser and device workloads serial.
6. Inspect and export the Release archive locally. Reconcile Apple
   requirements, reviewer instructions and screenshot evidence with the
   candidate, then perform independent review and record the gate verdict.

Production configuration, App Store Connect edits, build upload, review
submission and publication require separate owner authorisation. Private
device evidence and signed products stay outside the repository.

The [closeout checkpoint](SESSION_CHECKPOINT.md) records the baseline,
integration, verification and App Review phases. Apple received build 3
on 4 December 2026. The [gate matrix](RELEASE_GATES.md) tracks the
remaining physical and compliance work for manual release.
