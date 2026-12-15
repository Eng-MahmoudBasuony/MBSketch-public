# MBSketch release maintenance

Preserve existing project files, canvas fonts, rendering/timing, Arabic RTL and English LTR behavior. Use existing immutable Cubit state for application state and shared rendering services for preview and export.

## Clean architecture, SOLID and extensibility

Use the three feature layers in [the ownership guide](ARCHITECTURE.md#feature-ownership-and-dependency-direction). Put screen state in presentation, shared workflow owners and use cases in domain, and concrete adapters in data. Use focused factories under `lib/app/di` and keep route entry points with their screens. Release acquired resources only at their owner.

- Apply SOLID through explicit responsibility and ownership boundaries, not speculative interfaces, generic managers or unnecessary layers. Introduce an abstraction when an actual variation or dependency boundary justifies it.
- Keep business rules and validation in pure, independently testable logic. Presentation widgets display state and send user intent; they must not duplicate domain rules, project mutations or persistence logic.
- Use small dependency contracts. Draft/session controllers borrow dependencies and own only their temporary state; document controllers own committed changes and Undo/Redo. Keep resource creation and disposal at an explicit composition/ownership boundary.
- Reuse existing shared widgets and rendering services. Extract genuinely repeated behavior while preserving focus, keyboard, accessibility, validation and localization contracts. Do not force superficially similar controls into a many-flag universal widget.
- No hardcoded user-facing strings, theme-specific styling, element coordinates, IDs or asset-specific exceptions. Use English/Arabic localization, existing themes/design tokens, and named, justified defaults and limits. Do not create user settings merely to replace internal constants; preserve intentional document colors and compatibility values.
- New implementations must satisfy shared behavioral contracts: retain all elements exactly once, preserve unrelated data and manual overrides, validate inputs, and remain compatible with existing projects. Extend regression coverage when adding a new implementation or input method.

### Required engineering standard for all new and changed code

- These rules apply to every new feature, class, widget, input method and refactor throughout the project. Improve existing areas incrementally within an explicit scope; do not expand a feature into a project-wide rewrite. Establish the existing behavior and dependencies before changing responsibility boundaries.
- Review all five SOLID principles where applicable: single responsibility; extension through genuine variation points; substitutable implementations that satisfy the same behavioral contract; small client-specific interfaces; and dependency inversion at external or replaceable dependency boundaries. Verify interchangeable implementations with shared contract tests. Do not add an interface, inheritance hierarchy or design pattern merely to claim compliance.
- Prefer composition for optional element behaviors. Use strategies when multiple algorithms or animation behaviors actually exist; keep configuration, validation, scheduling and rendering responsibilities separate. Preserve existing serialization keys and defaults when introducing optional behavior.
- Keep code readable through intention-revealing names, cohesive classes, focused functions and explicit data flow. Explain non-obvious constraints and tradeoffs in comments; avoid redundant comments, ambiguous flags, duplicated rules and generic catch-all controllers. Extract reusable code when a shared responsibility or repeated behavior justifies it.
- Follow Flutter lifecycle and state-management contracts: widgets render state and dispatch intent; Cubits own immutable state for their defined scope. Use selective subscriptions where they prevent unrelated rebuilds, preserve stable widget identity where appropriate, and keep side effects and expensive preparation out of build methods and frame callbacks. Do not split state into additional Cubits without a distinct ownership or lifecycle need.
- Give controllers, subscriptions, timers, caches and native resources an explicit owner. Borrowed dependencies must not be disposed by borrowers. Cancel or supersede outdated asynchronous work, reject stale results, and release owned resources at the appropriate lifecycle boundary.
- Prepare reusable playback data ahead of rendering. Bound caches and invalidate them when their inputs change; avoid unnecessary decoding, planning, allocations and document rebuilding during selection, dragging, scrolling or playback. Move heavy work off the UI isolate where supported without violating Flutter or native-resource constraints.
- Before accepting a refactor, document its scope, preserved contracts, responsibility changes and validation evidence. For changes affecting performance, compare matched before/after workloads, including representative real projects and larger fixtures; report frame-time distributions and outliers, interaction latency, and memory behavior. Distinguish measured results from hypotheses and do not claim zero lag from a successful build or subjective observation.
- Keep behavior-preserving refactoring distinguishable from new feature behavior. Validate each small change with relevant existing tests and focused regression coverage. Follow [affected checks](quality/affected-checks.md) for routine source changes; unknown impact and release preparation retain the complete gates. Do not accept unexplained failures, altered output or unaddressed performance regressions.

### Feature workflows and responsive presentation

- Keep screen-specific views, Cubits, State parts and private widgets together. Reuse shared controls/layout in `features/design_system/presentation`; the screen retains its business composition. Add use cases for actual orchestration or rules, not a pass-through around every repository call.
- Separate independent asynchronous operations' loading and errors. Catalog/read completion must not clear a pending download/write or its failure. Coordinate repeated reads, retain newer successful writes, reject late responses and release pending work on close/failure.
- Keep navigation/dialog presentation in the view or existing completion adapter. Headless operations return typed results and preserve the existing prepare/validate/commit boundary.
- Verify settings/dialog constraints with long bilingual text, supported text scaling, narrow and short windows and keyboard insets. Keep bounded independently scrollable content, visible/reachable actions, focus and keyboard semantics. Screen scaling alone does not establish responsiveness.

### Drawing order: one source of truth

- The committed scene graphic sequence remains the single source of drawing/layer order. Canvas ordering, layer-list dragging and existing move commands must use the same ordering policy and commit path. Preserve the layer list's reversed display mapping; do not introduce a parallel persisted order or silently separate drawing order from compositing order.
- Keep order calculation and validation separate from interaction. A drawing-order draft Cubit owns clicks, scope and draft undo; EditorCubit commits the validated result through existing document history and plan rebuilding. Widgets own neither business calculations nor project history.
- Canvas ordering is additive: retain the existing layer-list workflow. Show order badges only in the editor, never in saved artwork or export. Selected-only ordering permutes selected elements within their existing slots; whole-scene ordering places clicked eligible elements first and retains the relative order of the remainder. Make these semantics explicit in the UI.
- Treat a selected group as a unit by default and preserve member order. Hidden elements retain their positions and are excluded from canvas clicks. Preserve the established locked-element policy; characterize it before implementation rather than silently changing it.
- Draft interactions must not mutate the document or rebuild the full project on every click. Apply once as one Undo/Redo step; cancel leaves the document untouched; a no-op creates no history entry. A draft preview must use shared planning/rendering without committing the draft.
- Validate draft identity against the current scene and source order before applying. Cancel or explicitly rebase stale drafts; never overwrite intervening document edits. Preserve IDs, assets, durations and delays; start times may change as a consequence of ordering. Camera/audio timing must not be moved implicitly.
- Future input methods or ordering policies must reuse the same validation, commit, persistence and rendering paths. Verify canvas/list reflection, group and partial-order behavior, overlap/compositing, stale sessions, Undo/Redo, save/reopen and intermediate preview/export frames.

## Regression protection is mandatory

### Permanent regression gate

- Register every new verified bug fix in `tool/regression/contracts.json` with the preserved behavior, durable test/fixture paths and native/manual gates. Extend an existing contract when appropriate.
- Before accepting related edits, run `python3 tool/regression/check.py --run --contract <id>` and the applicable native/manual checks. Select transitive consumers using the [affected-check policy](quality/affected-checks.md); unqualified impact and release preparation retain the full suite and Release build.
- Do not delete, skip or weaken a registered regression to accommodate a new implementation. An intentional behavior change requires explicit owner agreement, replacement coverage for retained behavior, and a documented contract update.
- Catalog existence checks do not establish behavioral correctness. `docs/quality/regression-protection.md` defines execution and evidence requirements.

### Cumulative improvement and pattern coverage

- Treat every verified fix as a permanent compatibility requirement. Each improvement must build on previous fixes rather than replace them with a new special case.
- Turn reported failures into durable regression fixtures and tests. Extend coverage to related patterns (text in both directions, arrows, frames, intentional white fills, transparent backgrounds, overlapping elements and small details), not only the screenshot that exposed the bug.
- Prefer shared, content-aware rules over coordinates, labels or exceptions specific to one generated image. Preserve manual overrides and use a conservative intact-element fallback when separation is uncertain; never silently damage lettering or artwork to force a split.
- For artwork processing and animation, validate intermediate reveal frames as well as the completed image, hand placement, continuous backgrounds and frame/connector integrity. Verify the same cases through the shared preview and export renderer.
- Preserve original approved assets, project identity, layout and timing during repairs. Keep repairs reversible and avoid regenerating approved artwork when a local processing correction is sufficient.
- Before declaring a visual improvement complete, rerun the accumulated regression cases and inspect representative real output. Passing final-frame tests alone is not evidence of correct animation. Document remaining limitations honestly.
- These are persistent engineering rules and expanding test coverage, not a claim that the application automatically learns from usage.

- Before editing, inspect the current implementation and its existing tests so the established behavior is understood and preserved.
- Treat backward compatibility as a requirement for every change. Preserve saved projects, user assets, rendering, timing, preview/export parity, localization, themes and unrelated working flows.
- Fix the root cause with the smallest safe scope. Do not remove working behavior or weaken/delete an existing test merely to make a new change pass.
- Add a focused regression test for every bug fix or behavior change. The test must prove the previous behavior still works alongside the new behavior when both are expected to coexist.
- Run relevant existing tests and transitive consumers after every change. Use the current affected-check policy rather than assuming every shared-code edit needs every test. Unknown runtime/build impact and release preparation require the complete suite and platform Release build.
- Investigate every new failure. Do not mark work complete while a regression, unexplained changed output, or skipped required validation remains.

For every user-visible change:
- Add accurate English and Arabic notes to `assets/releases/history.json`. Keep historical entries; never invent old dates or build numbers.
- Bump the newest version and build for a new release. This catalog is the source for the in-app About/What's New pages, package version and CHANGELOG.
- Run `python3 tool/sync_releases.py`, then `python3 tool/sync_releases.py --check`.
- Run `flutter analyze` and relevant tests. For broad changes, run the full suite and macOS Release build.
- A release archive documents changes; it does not retain installers or Git snapshots. Tag source and preserve build artifacts only when release publication is authorized.

## Git and release policy

- Use English names for all new branches, tags, commit subjects, pull requests and GitHub release titles. Use `feature/<short-name>` and `fix/<short-name>` for task branches.
- `main` holds validated stable source and is the default branch. `develop` holds integration work. Preserve existing branches and history; never force-push or delete historical branches as part of routine publication.
- Publish stable versions with an annotated `v<version>` tag and a GitHub Release. Never create numbered stable branches or duplicate source folders for new releases.
- Keep `assets/releases/history.json` as the version and release-notes source. Keep English and Arabic product release notes.
- Before publication, commit all intended source, assets and required test fixtures, and run `python3 tool/prepare_release.py` from a clean checkout. Publish only the validated commit; if source changes, revalidate.
- Attach the resulting macOS ZIP, `RELEASE.json` and `SHA256SUMS` to a draft GitHub Release, verify uploads, then publish. Keep installers out of Git. Do not overwrite published version tags or assets.
- The owner authorizes publishing a new stable release after each completed code or user-visible change, once all required checks pass. Finish the task by promoting the validated commit to main and develop, pushing its version tag, and publishing the verified release assets. Do not publish partial work or failing checks. This is not authorization for unattended scheduled work.
- Include the actual publication date in Africa/Cairo in each release title, for example `MBSketch 0.8.29 - 2026-09-18`; keep the tag semantic (`v0.8.29`). Use the real date and never backdate releases. Do not issue a new application version for documentation-only housekeeping unless it accompanies an application change.
- See `docs/RELEASING.md` for the full workflow.
