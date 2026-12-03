# Build 3 session checkpoint

4 December 2026 (Australia/Sydney). Current branch
`release/app-store-hardening-2026-12-04`. Baseline
`c7c871bcfb7c0fc86d840f7c20563c6da691c98c`, 130 commits ahead of the checked
`origin/main` at `766387340ac85e0b92a0c316bb0cd6ca20e0c2f5`. Starting worktree
was clean. The main checkout is on a separate dirty dependency branch.

- Local Codex CLI 0.173.0, Xcode 27.2 (27B52), XcodeGen 2.49.0, Node 24.21.0.
- iPhone Air and Apple Watch Ultra 3 on 27.2.1 are paired over the local
  network and report Developer Mode enabled. Simulator runtime discovery
  returned zero runtimes. Device journeys need evidence from the candidate.
- Existing Watch sync branch `release-fix/b3-sync` at `0abbd71` carries seven
  local work-in-progress modifications. They were copied into an isolated
  worktree with the original branch and changes preserved.
- Baseline checks and official source review are underway. The build-3 unit
  baseline failed one stale build-number assertion. See the findings register.
- Raw test logs, device records and the saved WIP patch are outside Git, in
  the workspace's private backup directory for this run.
