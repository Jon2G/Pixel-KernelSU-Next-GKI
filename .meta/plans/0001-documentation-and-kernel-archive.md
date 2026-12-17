# Plan 0001 — Document the build process and archive previous kernels

## Goal

Turn this repository into the complete record of the manual Pixel 11 Pro XL
GKI kernel workflow (KernelSU Next + SUSFS) and archive every previous build
as a GitHub Release asset with changelog entries.

## Scope

1. Fill in `docs/build-guide.md` with the exact current process: environment,
   toolchain, sources, commands, packaging.
2. Fill in `docs/patches-and-config.md`: KernelSU Next and SUSFS versions,
   config changes with reasons, local patches.
3. Fill in `docs/flashing-and-recovery.md`: backup, flash, verify, rollback.
4. Decide the release tag scheme and document it in
   `docs/releases-and-changelog.md`.
5. Upload previous kernel builds as releases (oldest first), each with
   target Android build, included versions, and notes; mirror entries in
   `CHANGELOG.md`.
6. Build the next kernel update following the documented process end to end,
   fixing the docs wherever reality differs.

## Out of scope

- Committing kernel binaries or full kernel sources to git.
- Supporting devices other than the Pixel 11 Pro XL.

## Done when

- A clean machine could reproduce a build from the docs alone.
- Every previous kernel still on hand is a tagged release with notes.
- The next update ships as a release built by following these docs.
