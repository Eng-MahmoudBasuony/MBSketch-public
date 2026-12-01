# Feature-first source organization

## Scope and source of truth

The canonical source is `Eng-MahmoudBasuony/MBSketch-public`, based on public
commit `3d8528301574ed729e5dec8d4a9b278544aef62e` (0.8.177+242).
This change reorganizes that public implementation. It does not import private
image-recovery functionality or replace public fixes with older source.

`lib` contains `app`, `core`, `features`, `l10n` and the entry point. Feature data
implementations use `data`. Screen-specific Cubits and same-library State parts
live beside their dialogs/views. Document, drawing, generation and playback
session owners retain their application scope.

## Preserved behavior and ownership

- `EditorCubit` remains the committed document, Undo/Redo and plan-rebuild owner.
  Read/prepare/commit use cases borrow it and its artwork store. Preparation
  leaves the document untouched, stale/cancelled proposals cannot commit, a no-op
  adds no history, and a successful change commits once through the existing path.
- Preview and export keep the same shared planner and renderer, project encoding,
  graphic ordering, fonts, original assets, timing, audio and compositing.
- Shared generation contracts retain one type identity through compatibility
  exports. Provider factories remain in feature data implementations; core does
  not import features. Deterministic cutout geometry and drawing store contracts
  are separated from processing, preference implementations and widgets.
- The full-resolution Reference Studio decoder retains its 40 MB policy. The
  shared analysis decoder retains the separate 10 MiB, 16 MP and 1024-pixel policy
  already used by Director/profile analysis. This change does not lower reference
  artwork quality or introduce a shared image cache.
- Application/bootstrap declarations and extracted State declarations retain the
  original public bodies. Font registration and startup preload/runApp ordering
  stay unchanged. Native Swift implementations move without body changes.
- A shared split view owns interaction only. The editor adapter owns the existing
  `editor.timelineHeight` preference, limits, ordered saves and late-load policy.
  Keyboard, focus, pointer, semantics and screen direction remain covered. Canvas
  and timeline coordinates stay LTR within Arabic application chrome.
- Localization discovery scans all Dart sources recursively, requires real labels
  and source files, and includes the existing drawing-background Done action.

## Validation and evidence

The migration receipts under ignored `artifacts/architecture-public/2026-12-01/`
record the public base, original source hashes, 463 mechanical moves, native file
hashes and original asset hashes. Independent checks compare all 47 original
renderer/demo/font-registration files after masking URI literals only. Native
and asset checks require byte identity, apart from deliberate release metadata.

`tool/architecture/check_structure.py` resolves import/export/conditional/part
edges and enforces the dependency boundaries. These source checks complement
behavior tests; they do not establish pixel, audio or performance acceptance.

`tool/architecture/run_validation.py` captures source identity before and after
an owned, bounded validation run. It requires a complete final passing Flutter
report, rejects a zero-exit interrupted run and retires only its own process
group. Historical QA snapshots keep their original archive member keys and
hashes; source-layout adapters resolve current/historical paths explicitly.

Required acceptance remains: focused registered contracts, complete sequential
native-export suite, analysis, native audio checks, macOS Release build and strict
signature verification. Relevant manual/native checks cover bilingual layout,
project round trip, Undo/Redo, playback and preview/export. Performance acceptance
requires matched workloads and actual measurements; structural checks and a
successful build cannot establish physical frame latency or memory behavior.

This document describes the scope and required evidence. It is not a claim of
100 percent correctness or a replacement for the retained execution logs and
published release manifest.

## Public-source native review

The explicit `FEATURE_STRUCTURE_NATIVE_REVIEW` integration test uses isolated
preferences, app-accessible temporary paths and controlled chooser/bookmarks.
It exercises the actual macOS app, a read-only real 41,065,563-byte project,
English/light and Arabic/dark layouts, pointer/focused-keyboard resizing, the
Arabic background picker, edit/Undo/Redo and save-copy/reopen. The input and its
original external source retain SHA-256
`467d21f4f504472ed32d6a81a8bb9e71ec6ce403287248356212bea599de06d5`.
The saved/reopened document differs only by the explicit test title edit.
Full-resolution snapshots wait for actual theme and route animations to finish.
This is controlled native integration evidence, not physical IME/OS-chooser,
fresh AI generation, export, or matched Profile performance acceptance.

The current application also passed a Web Release compilation. Actual native
foreground frame-time comparison remains separate; the source move preserves
renderer hot paths and makes no measured speed or memory-improvement claim.
