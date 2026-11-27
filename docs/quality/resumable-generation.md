# Resumable image generation

## Scope and preserved behavior

This change replaces the ephemeral local image/review/repair loop with one resumable operation. It does not migrate project JSON, regenerate approved assets, change rendering/timing, or commit document history from a background job. The existing ReferenceCubit candidate save and Video Director batch commit remain authoritative. Native technical scene generation and path-only vector revision keep their established paths.

## Responsibilities

- `ProfileGenerationSnapshot` describes immutable checkpoints, bounded request counters, source identity and validated protocol data. `ProfileGenerationFailure` contains a known localized category, actual failed stage and a bounded safe diagnostic code; raw provider text and credentials never enter it.
- `ProfileGenerationJournal` borrows an exclusive lease. It retains the newest checkpoint before attempting persistence, permitting a same-controller storage retry without repeating successful inference.
- `ProfileImageSession` owns one temporary working checkpoint and the lease lifetime, delegates inference and decoding, checks operation currency, and invokes the caller's candidate delivery. It borrows repositories/providers and never disposes them.
- The private generation engine has separate image dispatch, image validation, review advancement and text-request handlers. It persists before dispatch and after each successful result. JSON review and repair schemas remain independently validated domain rules. A malformed reply is repaired on the same pixels, not by purchasing another image.
- `FileProfileGenerationSessions` stores atomic small manifests and immutable SHA256 PNG blobs outside project files. File IO, hashing and serialization use workers. A nonblocking OS lease plus an in-process guard prevents two owners; the OS releases its lease after process termination. Explicit restart preserves the previous manifest and image blobs.
- `ReferenceCubit` owns temporary UI state and delivers a reviewed candidate through existing ordered draft writes. Widgets render stage/diagnostic state and dispatch Resume/Start new intent. A ready candidate can be delivered without reconnecting to inference.
- `ReferenceProduction` uses an isolated durable draft keyed by exact narration, direction, profile/reference, size, model and planning inputs. Reopening retains scene IDs, approved/pending images and prepared parts. Supplied plans and host-owned prepared boards remain authoritative. Director composition supplies separate storage, never the manual reference draft. Explicit raster revisions use the same checkpoint boundary and shared image normalizer.

## Recovery and limits

Completed stages are reusable after reopen. Source, original target, model and the full frozen reference identity must match; a changed account is rejected before new inference. A future reference selection does not replace a board's frozen profile. New input starts a distinct generation; explicit restart archives the previous session.

Image calls are reserved before dispatch and limited to six across restarts. A lost image response may already have incurred remote generation, so its reservation remains counted and no automatic duplicate image dispatch follows an uncertain timeout/connection loss. Resume is explicit in that case. Definitive image failures permit a bounded retry. Reviewed images remain subject to independent quality checks; exhausted correction never becomes approval.

Review/repair protocol and transient text failures permit up to three attempts per invocation, with twenty-one total requests retained across reopen. Explicit Resume may retry the failed stage within that global ceiling. Storage, account, quota, provider rejection, corruption and spending barriers do not trigger schema repair. Impossible recovery requires an actionable UI diagnosis; it does not silently spend indefinitely or discard prior work.

Checkpoint storage is local and independent of portable project data. A durable write cannot retain a response that was never received or could not be written before process termination. Same-controller storage recovery retains the newest result in memory. Archived manifests retain their image blobs; this change performs no destructive history cleanup.

## Qualification

The permanent `resumable-profile-generation-sessions` contract includes process-lock crash release, checkpoint/PNG corruption, disk write failures, quota/connection/protocol errors, persistent budgets, input/account staleness, candidate save recovery, plan reuse, cancellation and bilingual narrow-dialog Resume coverage. Existing cumulative profile, native technical, spending, reference/authentication and preview/export contracts remain required.

`tool/qa/profile_session_resume_live_test.dart` runs only when explicitly invoked with an existing app-owned account and an isolated copied draft. It records real image/review counts and stage transitions, interrupts after saving the first returned image, closes clients/controllers and resumes with new instances. One deliberately malformed review exercises automatic protocol correction; it never supplies a fake passing review. Any visual quality conclusion requires inspecting the actual final artwork against all references and native intermediate/final preview/export frames, save/reopen and Undo/Redo.

The historical screenshot's exception and precise stage had already been discarded. Current account availability cannot establish that historical cause. The durable typed diagnostics address this evidence gap for subsequent requests; they do not retrospectively prove a network or account failure.
