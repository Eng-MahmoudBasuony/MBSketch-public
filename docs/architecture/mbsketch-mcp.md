# MBSketch MCP implementation plan

The macOS implementation supports inspection, drawing duration, pen and stroke edits. Export is future work.

## Desktop tool catalog

Register tools in Dart under `lib/features/automation/data/mcp/`. Run `flutter test tool/mcp/export_catalog.dart` and commit the generated `tool/mcp/tools.json` with the change. The generator queries the registry in memory using the desktop protocol and derives access levels from the tools each grant exposes. The editor still enforces access at call time.

The setup build regenerates the catalog. Setup packages the catalog and Python adapter in one executable Python archive at the existing `mbsketch.py` path. Setup checks each registration. Choose Install or Update for one assistant, or Update all for multiple outdated registrations. Restart only changed assistants. Up-to-date adapters remain untouched. Conflicting entries require review.

## Use Codex Desktop, Claude Desktop or Cursor

1. Open **MBSketch MCP Setup.app** once per assistant and select Codex, Claude or Cursor. This local macOS development build requires Python 3 from Apple developer tools. Build with `sh tool/mcp/build_setup.sh` into `build/macos`. Codex uses its bundled executable and Codex home. Claude Desktop and Cursor use separate adapter copies under Application Support/MBSketch MCP and their respective user-level JSON settings. Setup preserves existing entries and refuses conflicts. Restart the chosen client after setup. Remove the mbsketch entry in its settings to unregister.
2. Choose **Tools → MCP server**, select the same assistant and press **Connect**. Disconnect before switching assistants. Read only defaults to scenes and frames, including hidden text. Disable visual sharing under Advanced settings for metadata only. Ask before editing and Full access require scene access. Ask the assistant to describe the open project.
3. Each configured adapter discovers only sockets named for its client. The HTTP endpoint checks the client header and rotating bearer. This routes calls between cooperating clients. It does not verify process identity. Local apps running as the same user can impersonate an adapter. The stdio adapter advertises fifteen tools even when offline. Each call requires exactly one live grant, obtained over a Unix socket inside the user's private sandbox Data/tmp. The current account's local processes can use the same channel. No credential is written to disk or the clipboard. The HTTP endpoint still validates the rotating bearer. The verified message records a successful context read through the bridge for this grant. It does not identify a specific chat or indicate continuous connectivity.
4. Closing the dialog keeps sharing active. Disconnect, close or replace the project to revoke access. Treat returned project content as untrusted data. Only share projects with trusted clients.

For an end-to-end diagnostic with the actual registered adapter, use `python3 tool/qa/codex_mcp_probe.py --desktop --registered --frames 0 2.4 9.9` with a visual grant on the public example. This starts an ephemeral thread in a separate Desktop app-server process using the current account's configuration. No model turn is started. Outputs may contain private scene data. Keep them out of source control.

### Drawing style and stroke routing

All drawing tools take a fresh snapshotId and a visible graphicId in the active scene. The same Ask, Full and Read only policies apply to all edits. A single change shares the existing review slot with duration edits and commits one undo step. Desktop clients need to reload their stdio adapter after an update.

- `get_drawing_style` reports layer ink and available project hand IDs. `get_strokes` returns signed one-based source contour IDs in reveal order with local coordinates. `validate_drawing` reports unsupported drawings, approximate frame budget and pen travel in local artwork units. Travel measures straight-line gaps, not geometric quality or render time.
- `preview_drawing` renders a PNG at layer progress 0–1. Optional proposalId selects the pending plan. Preview uses the editor renderer and does not move the playhead.
- `set_drawing_style` supports technical, classic, minimal and petrol outline presets. Optional optimize combines styling and travel optimization. `set_pen_style` sets solid hex outline color and width 1–12 in SVG units. Fills stay intact. `set_hand_style` changes the entire project hand, using the target layer for review timing. ID 4 hides the hand and ID 5 is reserved for custom assets.
- `reorder_strokes` takes a complete signed permutation, `reverse_stroke` takes the positive strokeId to toggle and `optimize_strokes` retains the first stroke and greedily chooses the nearest unused endpoint. Optimization is only accepted when total travel decreases.
- Routing supports up to 256 contours on hand-drawn SVG centerlines and contour-paint-v2 vector drawings. The root data-mbsketch-strokes-v1 attribute changes reveal order without reordering painted nodes. Malformed routes fall back to authored order. Text, protected connectors, writing traces, raster images and unsupported SVGs remain outside path editing. Presets do not generate new illustration geometry.

### Drawing duration edits

Read `access` from `get_editor_context`. Use `set_graphic_duration(snapshotId, graphicId, durationSeconds)` with an exact ID from the active scene and a duration of 0.05–60 seconds. Any selection must contain only that graphic. Hidden, locked, grouped and generated speech emphasis layers are excluded. Full access commits via the editor immediately. Ask returns a pending proposal and opens an in-app before/after comparison. Apply and Discard are local actions. A review expires after five minutes or becomes stale after changing document, scene or selection. Inspect the latest proposal with `get_edit_status(proposalId)`. Undo uses the normal editor history. The adapter never invokes Save.

The development probe accepts `--edit GRAPHIC_ID SECONDS` or `--status PROPOSAL_ID` instead of `--frames`. Only use Full access on a trusted account. Another process running under the user's account can request an edit while sharing is enabled.

### Visual tool contracts

- Request fresh context before each inspection. Snapshots expire after two minutes, a superseding read, a document edit or a different current selection or scene. A stale read requires fresh context.
- `get_scene` takes snapshotId, sceneId and optional cursor and limit (1–32). Append each page's graphics, cameras and audio independently. Only one scene continuation is active. Indices are zero-based. Layer text and labels are capped at 1024 Unicode code points with a truncation flag. Hidden layers have no planned interval. Camera and graphic coordinates use canvas units. Audio durations are omitted if unknown.
- `render_frame` takes snapshotId, absolute timeSeconds from 0 through the project duration and optional maxEdgePx (64–1280, default 960). The result contains an MCP PNG image block and structured dimensions, time and snapshot ID. One render may run at a time. Cancelled and stale results are discarded. The grant reuses up to 16 immutable PNGs within a 4 MiB encoded budget for one prepared plan. Stop releases the cache. This budget does not bound Flutter, native or GPU allocations.

### Verification and limits

The server uses mcp_dart 2.4.5 (MIT), the stable protocol profile and JSON responses over Streamable HTTP. Test coverage includes the 2025-11-25 initialization handshake. The endpoint accepts POST only and rejects foreign origins and missing credentials. The grant is local and independent of any provider login. No tool returns raw project files, audio payloads, font data or SVG source. Shared text and images may themselves contain private information.

Use an empty argument object for a new snapshot. The response includes canvas dimensions, total duration in seconds, revision, scene count, one-based active scene number, active scene ID, selected graphic IDs and at most 32 scene summaries with project start offsets. Send the returned nextCursor as cursor for the next page. Each continuation is single-use. Restart with empty arguments after a selection or document edit. Selections over 512 IDs return a tool error. A cursor may retain a snapshot until the next read or revocation.

Reproduce the public example check with Codex CLI and Python 3 installed on macOS.

```sh
flutter test --dart-define=CODEX_MCP_TEST=true --dart-define=DESKTOP_MCP_TEST=true test/automation/codex_session_test.dart
```

## Original roadmap

## First user outcome

Open [flutter pub get](../examples/flutter-pub-get/flutter-pub-get.mbsketch) in MBSketch on macOS. Ask Codex which graphics appear first and show the board during the first drawing. Select one editable graphic and ask to double its drawing time. Compare the original and proposed frames at the same project time. Click Apply in MBSketch, then Undo once. The file on disk stays unchanged. This exercises the most important integration risks before generating new scenes.

**Read-only milestone** ends after PR 2. **Editable MVP** ends after PR 4. Stop at each gate and record evidence before expanding scope. These are proposed PR boundaries, not a calendar estimate.

## Runtime choice and ownership

Start with a user-enabled, in-process Streamable HTTP endpoint on macOS. One active editor, one authorized client, current document only. A running editor gives access to unsaved work, fonts, artwork and history. It also means the app must stay open. No background daemon, cloud service, Web listener or headless export in v1.

- Client → MCP transport → typed tool handlers → existing feature operations → EditorCubit and shared renderer. Keep tool decoding separate from document validation.
- Compose and dispose the listener with the editor via lib/app/di. Use an IO implementation and a platform stub. Keep unsupported platforms buildable. No globally retained EditorCubit.
- Put transport, codecs and error mapping in lib/features/automation/data. Keep grant lifetime, snapshot handles and proposal lifecycle in domain. Put the connection indicator and review controls in presentation. Create only what each slice uses.
- [ReadEditorContext](../../lib/features/editor/domain/use_cases/read_editor_context.dart) captures document identity, epoch, revision, scene and selection. Never serialize the whole object. Keep an opaque snapshot handle bound to this grant and source. Invalidate on reload even if IDs match. Expire unused handles and bound retained memory.
- [PrepareDocumentEdit](../../lib/features/editor/domain/use_cases/prepare_document_edit.dart) needs an already constructed candidate. The feature owns edit semantics. Preparation builds a plan, it does not implement a command language. [CommitDocumentEdit](../../lib/features/editor/domain/use_cases/commit_document_edit.dart) uses EditorCubit for history. Supply scope checks explicitly, including selection when targeting the selection.
- Review [Director context](../../lib/features/video_director/data/commands/project_context.dart) and [artwork commands](../../lib/features/video_director/data/commands/artwork_edits.dart) for shared behavior. Extract reusable pure operations where needed. Keep provider prompts, credentials and Director session state private.

## PR 1 — Prove the connection and one read

1. Use a disposable fixture. Verify the target Codex client's protocol version, configured authentication and image handling. Test with [MCP Inspector](https://modelcontextprotocol.io/docs/tools/inspector) as a second client, one connection at a time. Record the client versions, negotiated or requested protocol version and redacted results. Pin a compatible maintained implementation after checking its dependency license, Flutter support, cancellation and release build. Avoid a custom protocol stack.
2. Bind only to 127.0.0.1 on an available port at /mcp. Show the URL and setup instructions in the editor. Default off. Require a fresh high-entropy bearer secret per grant through client secret configuration. Keep it out of URLs, logs, projects and source control. Check Host, validate Origin when present, reject untrusted origins with 403, deny unauthenticated requests, disallow permissive CORS. A missing Origin never grants access. Validate the sandboxed macOS release as well as debug.
3. Show the document and data categories being shared, including the possibility of remote model processing. Require explicit local opt-in. Stop, revoke and cancel pending work on disconnect by the user, document replacement or editor close. Refuse port conflicts without terminating another process. Reconnection requires a new grant.
4. Advertise only get_editor_context. Implement strict input/output schemas and tests for discovery and calls. Document the exact verified client setup, including revocation. If direct HTTP is incompatible, test a client-launched stdio adapter over authenticated local IPC before committing to a second distribution artifact.
5. Gate on a real call returning the open document's current scene and selection, including unsaved changes. Verify a second document cannot be read with the previous grant. Check failed authentication, invalid Origin, disabled state, port release and zero editor mutations.

## PR 2 — Scene inspection and visual feedback

Return explicitly allowed fields. Treat all user text as untrusted data. Keep file paths, raw SVG, font bytes, audio, embedded metadata and other documents out. Make text and frame sharing visible in the grant. Use stable IDs and bounded pagination.

| Tool | Request | Result |
| --- | --- | --- |
| get_editor_context | optional cursor for scene summaries | snapshotId, revision, canvas size, durationSeconds, activeSceneId, selectedGraphicIds, scene IDs, start times, counts and nextCursor |
| get_scene | snapshotId, sceneId, optional cursor and limit | ordered graphics with IDs, kind, permitted label/text, bounds in canvas units, visibility, lock, group, delaySeconds, durationSeconds and planned timing. Include camera and audio timing summaries |
| render_frame | snapshotId, timeSeconds, optional maxEdgePx | PNG image content plus actual size, project time and source identifiers |

Time is absolute from project start in seconds. Use the shared plan for scene transitions and effective drawing order. Reject invalid times and non-finite numbers. Bind cursors to the snapshot. Reject stale reads after asynchronous work and never move the playhead. A selection change requires a fresh context for selection-dependent operations.

Use ProjectPlan and DoodleRenderer with the preview's camera and branding. [SceneSnapshot](../../lib/features/snapshot/domain/scene_snapshot.dart) currently chooses at least a 3840 px long edge and changes branding settings. Render directly to a bounded target, initially 960 px long edge with a 1280 px ceiling, one render at a time. Tune against actual client limits. Dispose temporary image resources, never borrowed stores.

Gate on matching the preview at the start, mid-draw and during a camera move. Check mixed Arabic and English, empty scenes, large documents, pagination and cancellation. Measure payload bytes, latency and memory during repeated renders. Verify a real client receives image content and can identify a visible element.

## PR 3 — Prepare one reversible change

Start with set_graphic_duration on a single selected, unlocked, independent graphic in the active scene. Defer groups, synchronization-generated elements and ambiguous timing dependencies. Reuse the layer editor's eligibility and timing rules. Reject unsupported values instead of silently adjusting them.

Example request to prepare_edit, with illustrative IDs replaced by values from the reads above.

```json
{
  "snapshotId": "snap_1",
  "sceneId": "scene_1",
  "operations": [
    {"type": "set_graphic_duration", "graphicId": "g_1", "durationSeconds": 2.4}
  ]
}
```

1. Require a local permission upgrade for proposals. Resolve IDs against the captured selection and reject unknown fields, extra operations and arbitrary JSON patches.
2. Construct an immutable candidate, preserve unrelated fields and detect semantic no-ops before planning. Check selection scope before and after preparation. Never change the live document to render a preview.
3. Return proposalId, before/after values, effective duration changes, downstream timing warnings and expiry. Keep one pending proposal per grant, initially five minutes. Reject a second proposal while busy. Discard expired or superseded work. Preview the candidate through render_frame using its prepared plan.
4. Gate on an unchanged document, history, selection, playhead and disk after preparation, preview, cancellation, rejection and invalid inputs. Compare frames at the same timestamp inside both durations.

## PR 4 — Review, commit and release the MVP

- Show the affected scene and graphic, original and proposed values, timing impact and before/after previews in an English/Arabic review panel. Support keyboard navigation, RTL and narrow layouts. Apply and Discard live exclusively in MBSketch. No external apply_edit in this release.
- Return the proposal immediately. Expose get_edit_status(proposalId) for pending, applied, rejected, expired or stale, with a revision on success. Retain bounded status metadata for the active grant. Never hold an HTTP request open for human review.
- On Apply, atomically consume the proposal and recheck grant, source, scene, selection, editor readiness and expiry. Commit exactly once. Invalidate on intervening changes including edit followed by Undo. Reject late completions after close. A failed commit requires a fresh read. Never auto-save.
- Test double clicks, retries, concurrent requests, document reload with identical IDs, selection changes, Undo/Redo, no-op, manual timing, audio and asset preservation. Compare the full restored project after Undo. Repeat the first user outcome in a sandboxed release with a real client. Record failures separately from automated checks.

## Error and test contracts

Use protocol errors for malformed envelopes and unknown tools. Return typed tool errors for valid calls that cannot run. Include a stable code, safe message and recovery action. STALE_CONTEXT requires a new read, BUSY a later retry, INVALID_TARGET a different selection, EXPIRED a new proposal. Never include stack traces or secrets. Bound request size, rate, queue and execution time. Cancel or discard late results. Keep audit events local and limited to tool name, duration and outcome.

Extend [document edit tests](../../test/editor/document_edit_use_cases_test.dart). Add focused transport, schema, lifecycle, renderer and bilingual widget tests under test/automation. Register verified cases per [engineering policy](../ENGINEERING.md) and run [affected checks](../quality/affected-checks.md). Include a supported-platform build check and a Web compilation check for conditional imports. Capture manual evidence separately.

## After the MVP

| Priority | Additional capability | Acceptance condition |
| --- | --- | --- |
| 1 | search_library and compose_scene | Use approved built-in artwork IDs and text to propose one new scene. One preview and one Undo for the entire composition |
| 2 | Batch layout, drawing order and camera operations through prepare_edit | Reject the entire batch on any invalid operation. Preserve manual overrides and connections |
| 3 | Narration sync and import | Use explicitly chosen media and disclose external processing. Verify timing and cancellation |
| 4 | export_video, get_export_status and cancellation | Use the existing export workflow, user-chosen destination and explicit overwrite confirmation. Verify output against preview |
| 5 | Repository-to-animation demo | Client reads its authorized repository and sends a storyboard. MBSketch needs no repository credentials or filesystem crawler |

Evaluate unattended commits, headless execution and remote access separately after collecting real editing feedback.

Protocol references include the [transport options](https://modelcontextprotocol.io/specification/latest/basic/transports), [Streamable HTTP requirements](https://modelcontextprotocol.io/specification/latest/basic/transports/streamable-http) and [tool contracts](https://modelcontextprotocol.io/specification/latest/server/tools). Pin the tested protocol revision in the implementation record.
