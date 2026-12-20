# MBSketch MCP implementation plan

The macOS implementation supports editable storyboard creation, inspection, drawing duration, pen and stroke edits. On macOS it can also synthesize a local voice, synchronize drawing and deliver an MP4, an editable project and a script through MCP.

## Desktop tool catalog

Register tools in Dart under `lib/features/automation/data/mcp/`. Run `flutter test tool/mcp/export_catalog.dart` and commit the generated `tool/mcp/tools.json` with the change. The generator queries the registry in memory using the desktop protocol and derives access levels from the tools each grant exposes. The editor still enforces access at call time.

The setup build regenerates the catalog. Setup packages the catalog and Python adapter in one executable Python archive at the existing `mbsketch.py` path. Setup checks each registration. Choose Install or Update for one assistant, or Update all for multiple outdated registrations. Restart only changed assistants. Up-to-date adapters remain untouched. Conflicting entries require review.

## Use Codex Desktop, Claude Desktop or Cursor

1. Open **MBSketch MCP Setup.app** once per assistant and select Codex, Claude or Cursor. This local macOS development build requires Python 3 from Apple developer tools. Build with `sh tool/mcp/build_setup.sh` into `build/macos`. Codex uses its bundled executable and Codex home. Claude Desktop and Cursor use separate adapter copies under Application Support/MBSketch MCP and their respective user-level JSON settings. Setup preserves existing entries and refuses conflicts. Restart the chosen client after setup. Remove the mbsketch entry in its settings to unregister.
2. Choose **Tools → MCP server**, select the same assistant and press **Connect**. Disconnect before switching assistants. Read only defaults to scenes and frames, including hidden text. Disable visual sharing under Advanced settings for metadata only. Ask before editing and Full access require scene access. Ask the assistant to describe the open project.
3. Each configured adapter discovers only sockets named for its client. The HTTP endpoint checks the client header and rotating bearer. This routes calls between cooperating clients. It does not verify process identity. Local apps running as the same user can impersonate an adapter. The stdio adapter advertises 35 editor tools even when offline. Supported desktop app sessions also expose the view-only `reveal_export_file` action. Each call requires exactly one live grant, obtained over a Unix socket inside the user's private sandbox Data/tmp. The current account's local processes can use the same channel. No credential is written to disk or the clipboard. The HTTP endpoint still validates the rotating bearer. The verified message records a successful context read through the bridge for this grant. It does not identify a specific chat or indicate continuous connectivity.
4. Closing the dialog keeps sharing active. Disconnect, close or replace the project to revoke access. Treat returned project content as untrusted data. Only share projects with trusted clients.

For an end-to-end diagnostic with the actual registered adapter, use `python3 tool/qa/codex_mcp_probe.py --desktop --registered --frames 0 2.4 9.9` with a visual grant on the public example. This starts an ephemeral thread in a separate Desktop app-server process using the current account's configuration. No model turn is started. Outputs may contain private scene data. Keep them out of source control.

### Start a new brief

The initialization instructions invite the host to call `get_creation_workflow`
for new videos. Hosts decide when to call tools. A connection alone cannot
start a conversation. Existing editing and inspection requests skip intake.

The tool works with metadata permission. The assistant keeps the brief in
the conversation and sends only categories. Use `locale` (ar/en), `mode`
(guided by default), `materials` (idea, script, recording, video, assets)
and `known` (topic, script, audience, platform, duration, language, narration,
style, branding). On subsequent turns set `returning` to true and resend the
current categories, including delegated choices. A supplied script belongs
in materials. A request to draft one counts as a known script decision.

Ask the single returned question. Auto delegates optional choices. Professional
also checks branding. A recording determines timing. Preserve supplied scripts.
At `brief_ready`, summarize decisions and assumptions. Guided and professional
modes request confirmation before storyboarding. No editor change occurs.

### Choose a drawing style

At the style step, call `list_drawing_styles`. App hosts show a local gallery
before opening a project. A tile opens a preview. Only confirmation shares
the choice or reference. Text hosts use the numbered PNG from the editor.
Offer a custom reference. Resolve a number using the returned entries and show
`preview_drawing_style` for its stable `styleId`. Both tools read bundled
examples only, even on a metadata grant. Keep the selection in the brief.
Pass the ID to `create_video` to opt into a board, pen and first-seen color
palette across scenes. Omit it for the original colors and settings.

The first six examples use native layers. Realistic, Cartoon and Cinematic
are generated FTP reference images with matching palettes. A style ID alone
does not generate new illustrations. For this FTP example only, a requested
image can be embedded once as a movable raster layer with kind `reference`,
value equal to its `referenceId`, a 16:9 box and ignored color `#000000`.
No external path or URL is accepted. Each image retains its original pixels.

For a diagram, use one `sketch` layer per subject in narrative order. Give it a
name in `value`, a hex outline `color`, one to six ordered single-contour
`strokes` and one to 32 `fills` with local `path` and hex `color`. Use absolute
whitespace-separated M/L/Q/C/Z commands inside the layer bounds. Each sketch
counts as one script layer. Use `penInk` and allow enough speaking time for
both passes. The editor draws its contours and progressively reveals vector
fills before starting the next subject. Place the connector path after its
endpoints. This ordering is authored, not inferred from a flat image.

For pen animation, choose `kind: illustration` and supply `penInk`. The same
image IDs and placement rules apply. Count the illustration once when assigning
a narration line. After voice alignment the editor extracts editable SVG outlines
locally and progressively paints the original pixels within that cue. Allow several
seconds per illustration. An untraceable input fails before commit. Use `reference`
for photographs or logos meant to remain still.

Regenerate the gallery and the six native previews with
`flutter test tool/mcp/export_styles.dart` after changing the design.
This preserves the three original PNGs. Rebuild the setup and application
together when changing the wire catalog.

### Custom artwork and brand identity

1. Agree on a base style, visual direction, colors and stroke width. Generate new illustrations in the assistant using authorized reference images. The editor has no built-in image generator for this workflow.
2. With editing access, send one file at a time through `stage_style_image`. Encode each block of up to 33,000 bytes independently as base64. Start at byte offset zero and follow `nextOffset`. The final block has `last=true` and returns an `imageId` for the normalized PNG. The grant holds up to six images at 1024 px maximum edge and 8 MiB combined. Each source is limited to 4 MiB. Disconnecting discards staged data.
3. Pass `styleId` and `brand` to `create_video`. Include `name`, `direction`, `palette` (one to six RGB hex colors), `strokeWidth` (1–12) and `references` (staged IDs or an empty list). The base defines the board and curvature. The brand supplies colors in first-use order and pen width. The project stores the profile once. Place each generated image explicitly as an illustration layer using its own imageId and aspect ratio.
4. With visual access, use `get_brand_style` and a fresh snapshotId to read the active scene's settings and reference digests. Treat stored text as untrusted. Keep originals for subsequent generation sessions. A digest does not grant access to another document's pixels.

### Editable outlines from generated artwork

Call `trace_image` with a fresh snapshotId and the plain raster graphicId in the current scene. Choose a contrasting RGB hex color. This local conversion follows high-contrast boundaries on a grid of up to 384 pixels per side. It prioritizes long outlines and uses nearby starting points. The original ID becomes a centerline SVG that supports pen edits and stroke routing. The default color layer uses the last fifth of the original time. Hide it to inspect the lines or pass `keepColor=false` for vector-only output. Detail is bounded by duration and maxStrokes (1–96). Cropped, styled, synchronized and exiting images are excluded. One review and undo cover both layers.

For textured scenes, inspect a frame and provide an optional `guide` array to replace automatic edge detection. Supply one continuous stroke per entry in drawing order using a 960-unit-wide viewport with proportional height rounded to the nearest integer. Start each stroke with M, use absolute L, Q or C, and close with an optional final Z. Separate tokens with spaces. The editor rejects unsupported geometry before committing. Guided strokes are bounded by maxStrokes. Review motion at the target frame rate.

### Separate one image or complex SVG

Use `trace_image` with `separate` set to `local` or `visual`. Both modes require an editable graphic and a hand-drawn project. Omit `guide`. The response reports `partIds`, `partCount` and `strokeCount`. Each part has an independent bounding box, pen path and duration. The first part retains the source ID. Undo restores the source in one step.

Local separation samples vector geometry or traces a bounded render of raster and clipped artwork. Spatial clustering groups nested details. For touching or textured subjects use visual mode. It requires the Script Studio permission under Advanced Settings for this connection and sends a rendered preview up to 960 pixels on the longest side through the signed-in account. The provider suggests named pen paths. Local validation rejects arbitrary markup and out-of-bounds coordinates. The tool supports up to 12 objects and 96 strokes. Recognition can simplify or miss details.

New traces reveal the original with a moving brush by default. A soft color pass sharpens into details and the original shadows behind the pen. Saved traces without FlutterColorSweepV1 retain their fade.

New separated traces also set `FlutterObjectColorV1`. During scene preparation the renderer follows visible linked guides in timeline order, alternating strokes inside closed outlines and following open lines as narrow ribbons. It reserves the last pass for background and uncovered pixels. These are masks over the source artwork. Color and lighting remain part of that artwork. The plan is bounded to 96 contours and 64 paint strokes. Missing guides fall back to the whole-image brush. Existing projects keep their saved effect.

New separated color layers carry `FlutterAdaptiveColorV1`. The renderer weighs outline area, bends and enclosed detail strokes, then adapts the direction, pressure and number of passes to the available active time. Pressure modulates ribbon width, brush edge and wet pigment. With `autoTiming=true` the color layer gets a geometry-based duration (0.65–12 seconds). Otherwise the existing time budget and narration pauses are retained. These settings do not modify the original image.

Running `sync_scene_narration` on an adaptive finish enables `FlutterNarratedColorV1`. A separated trace created from a voice-timed source also enables it. During playback and export, the last unanchored portion of each eligible guide can carry some of its own color. The renderer preserves cue starts, internal stroke anchors, speech pauses and layer durations. New syncs also enable `FlutterCrowdedColorV1`. If the first allocation falls short of the estimated color duration, a second pass distributes the deficit across eligible guides. A later cue can also finish coloring one previously outlined object after drawing its own outline. The renderer never borrows time from speech pauses. When capacity is insufficient it leaves the remaining objects and background in the original finish. The estimate includes pen transfers, and the available budget may fall short of it. The clock can therefore start revealing color before the RGB layer’s timeline start. Opening an existing project alone does not opt it in. Hide that layer to see the editable lines at rest or set `keepColor=false` for lines alone. The default preserves the duration and speech pauses. Use `autoTiming=true` for a new duration. For narration order call `sync_scene_narration` with a fresh snapshot and visual reordering. Objects sharing a word can start at different voiced times inside it. Compare `wordStartSeconds` and `sceneSeconds` to review adjustments.

Narration sync also enables `FlutterPenTransferV1` on adaptive finishes. In hand-drawn scenes the renderer can use the end of a voiced interval for a pen lift to the next contiguous contact. It keeps the final speech anchor, pauses, layer boundaries and audio unchanged. The color budget includes travel. Ink stays fixed during the lift. Gaps, exits and intervals too short to keep two drawing frames skip the transfer. Playback and export sample the same precomputed route.

For narrated adaptive finishes, `FlutterWristMotionV1` enables a direction-dependent pose for the hand image on linked traces, color passes, pen transfers and narrated writing in that scene. The scene compiler samples pen positions in board coordinates and smooths directions in spoken time. Preview and export rotate and slightly foreshorten the image around its calibrated tip. The pose returns to neutral at layer boundaries and stays still through pauses. It never changes the ink path, audio or layer schedule. Existing files retain their previous pose until an explicit narration sync.

Explicit narration sync enables `FlutterStrokePressureV1` on paced paths, guided writing and adaptive finishes. The wrist sampler integrates contact over each active speech interval using the same eased distance as the visible stroke. It accounts for path reversal, board rotation, bends, short taps and pen lifts. Standalone writing and paced graphics work without a color finish. With only this flag, pressure affects the hand pose. Source ink, brush coloring, timing and earlier saved scenes are preserved.

On explicit narration sync, guided writing and paced centerlines also receive `FlutterPressureInkV1`. The shared painter varies the width and opacity of the fresh portion using the same contact curve, path direction and rotation. Glyph outlines clip each pass, including counters and detached marks. By default, as ink settles, the renderer returns to the authored width and opacity. Finished artwork, color sweeps, hand paths and speech clocks stay unchanged. Opening a pressure-only project does not upgrade it.

The project drawing panel can opt into `MBSketchRetainPressureInk`. Only an enabled preference is serialized. Hand-drawn guided writing and paced centerlines then keep pressure-dependent width and opacity throughout the stroke and after completion, even without narration. The artwork owns a vector cache shared by playback and export, keyed by motion identity, color, rotation and pen profile. During a partial reveal the first 256 completed strokes can be replayed from their recorded commands. Later strokes still draw directly. Partial strokes are never recorded for reuse. Seeking directly to the end records only the completed picture. Appearance changes and artwork disposal release the recordings. Disabling the preference restores the original finish. This setting does not rewrite graphic flags, raster images, color passes or narration timing.

Retained ink uses the optional project setting `MBSketchPenInkV1` with a stable `style` name (classic, pencil, marker, ballpoint or brush) and integer `strength` from 0 to 100. Classic at 100 is omitted for compatibility. Zero removes pressure modulation while retaining nib geometry and pencil texture. The drawing panel uses the same stroke sampler for its swatch. Disabling retention bypasses the profile but keeps it for reuse.

Explicit narration sync marks adaptive finishes with `FlutterHandMechanicsV1`. The renderer samples board-space speed in active speech time, uses brush pressure during coloring, estimates contact from speed on uninstrumented strokes and releases the grip on transfers. The wrist blends the current direction with the direction 72 ms earlier. Responses are precomputed and seekable. No pressure samples are written into the document. Older scenes retain their existing motion until sync runs again.

Narration sync enables `FlutterHandJointsV1` alongside wrist motion. All 13 bundled hand images have calibrated joint meshes. Files with this flag use the selected hand’s profile, including when switching hands after sync. The index, thumb, middle finger and wrist rotate locally around separate pivots. The wrist follows with a short delay and the grip relaxes during pen transfers. Each profile locks the pen in original texture coordinates before applying placement, rotation and zoom. Joint sampling uses spoken time even when seeking backwards. Uncalibrated images, mismatched asset dimensions and files without the flag retain the existing image painter.

Custom PNG import detects a narrow shaft and contact edge from transparency and luminance. On macOS, Apple Vision supplies local wrist and finger observations. Adjacent joints can bracket an occluded knuckle. The optional `landmarksV1.indexDip` stores an extra index joint only after a visible contact passes shaft and silhouette checks. This enables distal flex and palm-relative wrist falloff. Missing contact retains the prior motion profile. If the pose is unavailable or rejected, silhouette cross sections provide a less precise estimate. A transparent cutout with an exposed nib works best. Manual alignment remains available. New imports save source coordinates in optional `MBSketchCustomHandPlacement.landmarksV1`. Old `fitV1` profiles still render as saved. Reimport to recalibrate. Opening a project never runs detection. Preview and export use the same geometry without changing speech timing or drawing paths.

### Natural timing for editable pen paths

Use `auto_time_drawing` with snapshotId and graphicId for an existing centerline drawing. For new raster conversions pass `autoTiming=true` to `trace_image` to include timing in the same approval and Undo. Absent that flag, tracing retains its existing timing. The optional RGB pass keeps its original duration.

The suggested duration uses the displayed length in canvas units at 720 units per second, plus 75 ms per stroke. A lift of at least half a canvas unit adds 35 ms plus 8 ms times the square root of the gap in canvas units. The duration rounds up to the next project frame. Suggestions above 60 seconds are rejected. The returned penSeconds includes travel. The motion uses the signed stroke order, eases at corners and lifts between disjoint strokes.

The project stores the ordinary duration and a per-graphic motion flag. Existing layers keep their original behavior. A manual duration stretches the same motion. Reapply automatic timing after resizing or rerouting. Later graphics move with the timeline. Review audio and camera synchronization because their cues are unchanged.

### Sync a scene to narration

Use `sync_scene_narration` with a fresh snapshotId, editing access and a clear selection. The current hand-drawn scene must already contain voice clips. It uses the local waveform decoder on trimmed audio. The default skips transcription. Neither mode uploads audio or analyzes the music track.

For word timing pass `semantic` with optional `language` (auto, ar, en), `vocabulary` (up to 500 characters) and `targets` (up to 128). The local Scene Sync speech model must already be installed. An empty object matches layer names, text and spoken initials. For illustrations, inspect the scene and infer synonyms from the script and visual content. Supply the graphic ID and short spoken alternatives, without timestamps. For example use `{"graphicId":"device","terms":["computer","جهازك","اللابتوب"]}`. Add `stroke` to target a paced path in one-based playback order. Stroke 1 starts the layer.

The first feasible occurrence in order wins. Unmatched layers share the remaining speech intervals. The result lists matched scene times and an unmatched count without exposing the transcript. No matches abort the edit. Speech recognition and ambiguous terms can cause errors, so review the preview. Omit `semantic` on a new sync to clear word timing.

By default, visible layers share the audible intervals in timeline order. An optional `layerCounts` array assigns one consecutive group to each clip in chronological order. For example, `[1,3]` gives the first clip to the outline and the next clip to the color pass and two captions. Counts must cover all visible layers. The operation skips hidden layers and rejects locked, grouped, exiting and previously pinned content.

Pen paths use natural pacing weights. Other layers use their prior durations. Pauses of at least 240 ms detected inside a drawing suspend progress. The project saves timing intervals for preview and export. The tool changes layer delays and durations, extending the hold when necessary to keep the end of the recording. Camera keys and audio placements stay in scene time. Subsequent scenes can shift. Apply once per scene and repeat after changing the recording. Undo restores the prior timings. Detection uses signal level, so background noise can mask pauses.

### Automatic visual timing

Choose Ask or Full access and enable Synchronize scene with narration in Advanced Settings for this connection. The switch defaults to off. Call `sync_scene_narration` with a fresh snapshot and `"semantic":{"visual":true,"language":"ar"}`. Omit `targets`. The app transcribes locally, then sends numbered layer thumbnails, highlighted strokes and indexed words through the signed-in Script Studio connection. This uses the configured model and its quota. No audio, project files or transcript are returned over MCP.

Visual matching accepts up to 100 visible layers and 1,600 words. Each layer gets an equal share of a 100-tile budget. Paced paths that fit can receive multiple stroke cues. Other artwork, including flat images, receives a layer cue. Separate objects into editable layers to time them individually. The model can skip details or misidentify shapes. Inspect the preview and compare `visualTargets` with `matches`. The scheduler filters conflicting times without reordering artwork. A scene without usable links stays unchanged. Switch back to manual terms for corrections.

### Separate and reorder drawing elements

Use `"semantic":{"visual":true,"reorder":true}` for scene-wide speech order. Omit `layerCounts` and manual targets. Clip boundaries still govern the audio. Titles and drawing elements can move between phrases. In the default mode, the original order and clip assignments remain fixed.

For source-viewport centerline SVGs with one path per pen run, visual cues divide consecutive paths into editable layers. The first part keeps the original ID. The response maps each part to its source ID and first stroke. Raster images, complex SVGs and custom pen routes stay intact. Unlinked details retain their relative timing where possible. The renderer preserves the original stacking while the resulting layer sequence is intact. A subsequent manual reorder or change to the visible layer list restores normal stacking. Inspect the preview and remaining unmatched count. Undo restores the entire scene in one step.

### Create a video in a blank project

Open a fresh project and connect with Ask or Full access. The assistant translates
a single brief into a storyboard and calls `create_video` with a fresh
`snapshotId` and 1–12 scenes. Existing artwork, camera moves, sound, holds,
additional scenes and output variants block creation. Each scene has a name,
an opening zoom (1–1.25), hold seconds and 1–24 ordered layers. Stay within
the 64 KiB request limit. Text and absolute local path commands use canvas
units. The server derives native graphics without accepting SVG markup or
file paths. In Ask mode review each scene thumbnail before applying.
A single Undo restores the blank board. Use a fresh snapshot to inspect
frames after applying. A silent storyboard remains the default.

Pass `"penInk": {"style":"brush","strength":65}` to select the hand-drawn entrance, retained pressure, guided writing and paced path layers in the same proposal. Styles are classic, pencil, marker, ballpoint and brush. Strength is an integer from 0 to 100. Omit the profile to inherit the project settings. Reference images keep their existing reveal. The assistant turns the brief into scene data before calling the tool. For existing recordings use `sync_scene_narration` after placing clips in the editor.

### Produce a narrated video from one brief

The assistant writes the spoken script and native layers together. Add an optional `narration` object to the same `create_video` request. For a storyboard with one three-layer scene, use the following shape.

```json
{
  "title": "Uploading a photo",
  "voice": "Samantha",
  "scenes": [
    [
      {"text": "Choose a photo on your laptop.", "layers": 2},
      {"text": "Send it to the server.", "layers": 1}
    ]
  ]
}
```

Each scene must cover its ordered layers exactly. Use the local macOS voice Majed for Arabic or Samantha for English. The script allows up to 24 lines of 280 characters each, with 2,400 characters and 240 seconds of audio overall. The app keeps the voice clips and script in the project. Measured speech windows drive drawing, including pauses. Failed or stale preparation leaves the editor unchanged.

Use Full access from the start for unattended delivery. Ask can stage a narrated edit for review but cannot start an export. After the edit is applied, call `export_video` with the returned `proposalId` once. Read progress through `get_export_status` every two seconds until completed, cancelled or failed. Request `get_export_result` on completion. Use `cancel_export` after user confirmation and continue checking while cancelling. Older clients may repeat `export_video` with the same ID. Only the latest unchanged narrated edit in this grant qualifies. A completed result includes local paths for video.mp4, project.mbsketch and script.txt in a unique MBSketch folder under the app's Documents directory. Polling never creates duplicate files. The tool accepts no output path. After failure or cancellation, use manual export or create a fresh proposal in a blank project. Update the desktop adapter and reload the client for the new catalog.

The [export dashboard](../../mcp_apps/README.md) ships as an offline MCP Apps resource in the stdio adapter. The installer build requires Node and npm. Codex, recognized Claude and Cursor hosts, and clients advertising the MCP Apps HTML profile get a UI link on `export_video`. The internal HTTP endpoint and text clients keep their tool-only workflow. A listed resource alone does not establish inline rendering.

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
| 4 | Custom export destinations | Extend the existing job with a user-chosen destination and explicit overwrite confirmation. Verify output against preview |
| 5 | Repository-to-animation demo | Client reads its authorized repository and sends a storyboard. MBSketch needs no repository credentials or filesystem crawler |

Evaluate unattended commits, headless execution and remote access separately after collecting real editing feedback.

Protocol references include the [transport options](https://modelcontextprotocol.io/specification/latest/basic/transports), [Streamable HTTP requirements](https://modelcontextprotocol.io/specification/latest/basic/transports/streamable-http) and [tool contracts](https://modelcontextprotocol.io/specification/latest/server/tools). Pin the tested protocol revision in the implementation record.

### Continuous diagrams

Set `autoDirection` on `create_video` to true to reuse matching sketch and
path layers across adjacent scenes. The default is false. A match requires
an unambiguous subject with identical SVG, name, color and placement.
Each scene owns independent editable graphics. Direction is resolved before narration.
On lines with new actions, static carry layers take zero time and the
existing voice scheduler distributes speech windows among active layers.
An all-static line keeps its hold. Unnarrated projects retain authored timing.

For a narrated transfer use one Laptop or Client, one Server and one file
sketch such as photo.jpg. Assign the file to the spoken transfer line.
Devices must appear on that line or earlier. A same-line file can move
after its devices without changing speech boundaries. Explicit upload and download cues
in Arabic or English move the file itself. A matching return transfer
starts at the previous destination across an adjacent cut. The file remains
editable at its planned pose. Missing or ambiguous endpoints fall back
to the authored placement. The result's directionPlan lists only changed actions,
with one-based authored scene, layer and optional line indices. A keep
anchor records origin. A resume action preserves the previous delivery until motion starts. The standard proposal, Undo and
export contracts still apply.

### Transfer drawing order and layout

With `autoDirection` enabled, two matching horizontal arrows bracketing
a file on one transfer line can become one editable `FlutterConnection`.
The planner requires equal colors, matching arrowheads and clear space
between the devices. It keeps the original paths if it cannot establish
a safe layout. Opposing request and reply arrows stay independent.

The planner reserves an upper lane for the file, allowing up to 20% uniform
shrinkage. It pairs layer rows with their graphics, adjusts only the line's
layer count, and schedules the connection before motion. These transfer
connectors use the larger head and pen-aligned reveal. The existing connector
resolver updates the arrow when an endpoint moves. The initial collision
check does not continuously recompose a manually edited scene.

In `directionPlan`, `connect.sourceLayers` identifies the original pair,
and `arrowLayer` and `fileLayer` refer to the one-based positions in the
revised storyboard before guide expansion. A `reorder` action records
the original file layer and its new position when only order changes.

### Branches, chains and replies

For a diagram with at least three linked objects, enable `autoDirection`.
Use editable sketches, illustrations or text as nodes and separate path
layers for arrows. Draw the shaft with M and one or more L segments. Use
a second M followed by two L segments for the open head, with the middle
point at the tip. Place each endpoint near just one node boundary (within
22 canvas units). The arrowhead determines direction. A cable without
an arrowhead is excluded.

The planner walks direct relationships within each narration line, keeping
the related graphic and its original storyboard row together. It starts
from established nodes or roots, with authored order breaking ties in
cycles. It never adds an indirect shortcut. The planner reserves separate
ports and avoids obstacles and previous strokes using the existing native
clearance router. It keeps the original order and geometry on a routing
failure or a dependency on a future line. Unmatched arrows remain ordinary
paths. Existing scene and layer limits apply.

In `directionPlan`, a `diagram` entry reports the one-based input layer
indices in playback order, plus the detected source, destination and arrow
indices. These indices refer to the storyboard after transfer composition
and before guide expansion. A `preserve` entry records an unsafe layout
or speech boundary. Control paths and standalone transfers are still
supported. This mode uses the authored geometry and narration groups.

### Relationships from narration

For automatic placement, enable `autoDirection`, supply narration and
leave arrows out of the scene. Give each object a distinct name and
supply its size and valid starting coordinates. Include the object in
the line that introduces it or an earlier line. The planner can move
participating objects while preserving unrelated artwork and continuity
anchors. Authored paths and transfer animations take precedence. A carried
decorative cable can remain in the scene.

For example, “Gateway sends Invoice to Ledger” creates two editable
connections through Invoice. “Ledger calls Audit” adds a direct link.
“يرسل العميل الطلب إلى الخادم” works with Client, الطلب and Server.
A previously named pair can supply an omitted recipient for a request
or reply. The parser uses a limited Arabic and English vocabulary with
aliases for clients, servers, filenames, STOR and Ready. It cannot
generate missing objects or interpret arbitrary prose.

Each `scriptDiagram` entry records one-based source layer indices in
`placements` and `links`, with the narration line responsible for each
link. Added paths share that line's timing. The original layout remains
in place if the layer budget, available space or native routing check
fails. Inspect the corresponding `preserve` reason before retrying.

### Comparing narrated layouts

When an inferred diagram is eligible, the planner tries the prior placement
first, then compact and port-aligned variants. Up to three refinements use
the selected routes' actual ports. The total budget is eleven attempts per
scene. Related arrows can move earlier within the same cue after their
endpoints appear. The planner keeps carried artwork and future anchors fixed.

The `scriptDiagram.composition` report includes `attempts`, the valid
`scores` and a zero-based `selected` index into that list. Each extra elbow
costs 8% of the canvas diagonal. Travel between layers has unit weight,
connector length has weight 0.5, and distance of the object centroid from
canvas center has weight 0.25. Distances use board units. Before artwork
expansion, the estimate uses path endpoints and object centers. An alternative
must improve total cost while keeping both bends and estimated travel at
or below the first valid result. Ties keep the earlier candidate.

### Speech emphasis and framing

For inferred relationships, the planner promotes editable text that carries
a message between actors in the same spoken line. Outgoing branches and
explicit Arabic or English emphasis increase the weight. It scales the font
and box together before packing. The placement search protects spacing
between participating labels and retries the original geometry if needed.
Fixed anchors retain their dimensions.

For narrated boards with automatic direction, each scene can receive one
focus and return pair. Explicit reminders take priority over transfers,
relationships and definitions. The camera uses the existing eased timeline,
preserves authored moves and frames the active line with a safety margin.
Context outside the current phrase can leave the frame until the camera
returns. File transfers reserve the swept area between both docking
positions, including lift and the largest moving image size. Short
cues and scenes without enough room stay wide. A focus entry in
`directionPlan` reports the scene, spoken line, peak zoom and scene-local
start and end. The return ends by the earlier of the speech boundary and
the last ink time, preserving the original hold.

New automatically directed narrated scenes without authored camera moves
carry `MBSketchHandClearanceV1`. The shared playback renderer pivots the
grip around the original nib and compensates for zoom. It estimates space
along the pen axis against completed graphic bounds and fades the grip
toward the wrist when crowded. The contact point stays opaque. This is a
geometric approximation, so partial overlap remains possible. Existing
scenes without the flag use their original hand rendering.

### Planning the drawing hand

New automatically directed scenes also carry `MBSketchGripTrackV1`.
The hand renderer reads the current hand profile or imported landmarks
and projects the knuckles, palm, wrist and forearm around the ink endpoint.
It compares seven orientations against completed visible bounds in the
camera viewport. The planner samples scene time at 160 ms intervals,
increasing the interval for long scenes to limit the number of steps to
1200. Adjacent samples differ by at most one angular slot. The playback
renderer interpolates the selected angles and applies the existing wrist
and joint animation about the same tip.

The renderer checks residual overlap at the actual contact point before
fading the grip. It can use transparency during a turn even when an isolated
frame has another clear angle. Older tracks use bounding rectangles. An uncalibrated hand
or an older scene keeps its existing clearance behavior. The track is
cached per prepared scene, hand geometry and canvas size. It adds no time
to narration, drawing or camera segments.

### Ink-aware clearance

New directed scenes use `MBSketchPixelGripV1`. Scene preparation paints
each eligible layer at rest on a transparent surface using the shared ink
renderer. Alpha values of at least 16 count as occupied. Identical horizontal
runs merge vertically, preserving holes. Readback is capped at 1024 pixels
on the long side and the temporary image is disposed immediately. Masks are
weakly associated with their prepared layers. Routes, exit effects, failed
readbacks and overflow retain rectangular clearance (128 layers, 4096 runs
per layer and 24000 per scene).

The planner includes wrist rotation and tests completed ink in the current
camera viewport. The grip still uses six anatomical probes. It cannot
guarantee exact contact for individual moving fingers. If contact remains,
the minimum fade radius is 8% of reach to protect nearby details.

### Hand contact at output resolution

New directed scenes with `MBSketchHandContactV1` keep the same seven-angle
planning pass. After placement, the renderer isolates the current ink from
the background. Destination-over compositing keeps the joint-deformed
hand at its original opacity in empty space. At each overlap the hand
contributes in proportion to the remaining transparency of the ink.
The nib has a six-unit square foreground exception in camera space.
Opaque artwork can fully hide part of a finger. This is a layer ordering
decision, independent of the number of planner probes. No alpha readback
or previous frame is needed at playback. Without the flag or a calibrated
hand, the existing placement and fade paths remain available.
For the four original portrait assets a separate wrist-edge gradient hides
the cropped bitmap boundary. This cosmetic feather is independent of ink
contact and does not apply to imported hands.

### Planning from the hand image

New directed scenes set `MBSketchHandSilhouetteV1`. During preparation the
hand painter renders the calibrated resting sprite to a 96 by 96 transparent
surface. Samples with alpha of at least 96 are retained relative to the
nib. The sample cache follows the image lifetime and checks the grip
geometry. Missing calibration or unreadable pixels fall back to the
six-probe planner.

Before the first hand draw the planner evaluates the seven angles with
the sampled shape, wrist tilt, rotation, transfer position and camera.
A binary occupancy grid with 320 cells on the long side indexes completed
ink. It is refreshed on layer changes and at each planning sample when
exits exist. The route solver still limits the wrist to one angular step
per interval. A sixth of the silhouette overlapping ink has the same cost
as full probe coverage. Current strokes and animated joint deformation
are resolved by the final contact compositor. Its temporary wrist layer
is bounded by the feather radius on the new path.

### Predictive wrist planning

New automatically directed scenes opt into `MBSketchPredictiveGripV1`
alongside silhouette planning. For each known pen contact, the planner
looks up to one second ahead on the existing narration clock. The
direction and ink cost of upcoming contacts receive exponentially
decreasing weight. A missing contact ends the forecast. Transfers and
scheduled fills use their own path and timing.

Planning samples normally run every 80 ms with 13 candidate angles,
including the midpoints between the seven legacy poses. This preserves
the control-angle rate limit of 0.28 radians per 160 ms. For long scenes
the 1200-interval cap still applies. Above 100 ms per interval, interior
samples check clearance between decisions. A symmetric filter followed
by a cubic B-spline smooths turns without adding frames or shifting the
pen tip. A circular foreground region keeps the same three-unit tip
radius while protecting ink at the corners during rotation. Older scenes
and hands without a usable silhouette retain the legacy path.

### Natural hand physics

New narrated scenes using cinematic direction set `MBSketchNaturalHandV1`.
Scenes without this flag retain their previous grip and lift curves.
The shared scene plan keeps the original paint clock, contact points and
transfer windows. Within each existing flight, acceleration ramps from
zero, levels off and returns to zero before cruise. Braking mirrors that
profile. Short flights use a shallower arc. The same clearance curve
releases the grip while the pen is airborne.

Articulated hands use separate critically damped responses for the index
finger, thumb, middle finger and wrist. Tracks use active spoken time at
up to 64 samples per second for typical layers, capped at 512 intervals.
The final 85 ms ease back to neutral. Seeking, preview and export read
the same track without accumulating frame-dependent state. No extra
pen lifts are inserted between strokes.

### Stroke lift and finished lettering

New cinematic scenes set `MBSketchStrokeLiftV1`. The plan selects an
immutable view of each guided path, so sharing artwork with an older
scene never changes that scene's lift profile. Only gaps already present
in the stroke clock use the new trajectory. Continuous paths keep their
original contact, direction, pressure and reveal time. Tip sampling
uses the pressure sampler's binary search and reads at most two paths.

Completed retained writing can reuse a clipped image after two identical
axis-aligned placements. The cache uses the actual canvas transform,
including fractional translation. A changed placement or appearance
invalidates reuse. Active strokes, unbounded paths and rotated layers
remain vector. Each entry is limited to 131072 pixels, with 32 resident
entries per isolate and disposal tied to the owning artwork. The image
is transient and never enters project data.

### Narrated storyboard direction

With auto direction and narration, the editor pairs independent sketches
and text with their authored rows. It sorts unambiguous mentions within
one speech line before voice scheduling and illustration expansion. The
matcher normalizes Arabic marks and uses explicit labels and role aliases.
Questions, negation, ambiguous aliases and overlapping items retain their
order. Existing route and connection planners own dependent scenes.

The camera planner evaluates each spoken group after scheduling. Visible
transfers, connections, definitions, outcomes and emphasis compete for
up to two distinct closeups separated by a wide line. A camera needs
at least 2.4 seconds and 8.5 percent useful magnification. A transfer
protects the file's swept envelope and the central half of both devices.
The planner refits partially visible previous captions at peak zoom.
Each shot returns to the full board inside the clip and drawing clock.
Authored cameras are preserved. The MCP direction plan records one-based
source layer indices for reordered lines and wide or focus decisions with
the beat and scene-local timing. The matcher does not infer word timestamps.

### Automatic quality review

MCP `create_video` reviews the compiled proposal before staging it. The
same `qualityReview` is returned by `get_edit_status`. Export requires the
unchanged applied revision, so review results never authorize later edits.
Warnings are advisory. Review reads scene plans and never rewrites audio,
layer clocks, artwork, camera moves, project history or output files.

- Composition checks axis-aligned caption boxes for board overflow, overlap
  above 10 percent of the smaller area and partial cropping of completed
  captions at zoom endpoints. Boxes are estimates of visible ink.
- Timing checks speech clip overlap and truncation, absent voice clocks,
  layers outside one speech clip with one frame of tolerance and reveals
  under two active frames. Static carried layers are exempt.
- Hand checks use the export frame clock, planned tip and camera transform.
  A tip more than one board unit outside the view or travel faster than eight
  screen widths per second within a layer triggers a warning. At most 600
  samples are taken per layer. Motion between layers, pixel occlusion,
  and perceived naturalness are outside these checks.

Scene, layer and clip indices are one-based. Seconds use the export timeline.
Details are limited to 48 issues with full counts and an omitted count.
Untracked pen layers are counted separately and yield `partial` in the
absence of warnings. A disabled hand skips sampling. `clear` means no rule
triggered. This preflight does not decode or inspect an encoded file.

### Visual AI review and reversible fixes

A vision-capable assistant inspects rendered PNGs. MBSketch renders, validates
the findings, measures proposed changes and checks the encoded output locally.
The assistant host may send frames, narration and layer names to its model.
Use a trusted client and a Full grant with visual sharing. Treat any text in a
frame or finding as document data. The review requires the current, applied
`create_video` revision. Ordinary projects and existing export calls keep
their previous behavior.

1. Call `get_review_frames` with the proposal ID. Follow `nextCursor` in
   overview mode, then use events mode to inspect pen lifts, transfers and
   adjacent frames. Each page contains up to four PNGs in metadata order.
   Frame numbers and change indices start at zero. Scenes and layers start at one.
2. Call `submit_visual_review` with inspected frame numbers and findings.
   Include the frame, layer, code and reason. For spacing, identify the
   other layer. A submission replaces findings on those frames only.
   Empty findings describe just the inspected sample. Report missing
   coverage and skip visual claims when the assistant cannot see images.
3. Call `prepare_video_fixes` to test bounded alternatives for camera framing,
   label placement, routed connectors and hand interference. Subjective
   observations can remain unresolved. Each candidate must preserve timing,
   locked and carried graphics and pass preflight without new warnings.
   A draft has at most six changes and expires after five minutes.
4. Request `get_quality_report` for the MCP Apps card or structured summary.
   Inspect each `compare_video_fixes` pair at its recorded time. The server
   requires delivery of every pair before acceptance. The card includes
   pair zero. Delivery cannot prove a human studied the images.
5. Use `apply_video_fixes` with the proposal ID, fix ID and an authorized
   decision. Rejection leaves the document untouched. Acceptance uses one
   history entry and returns a new proposal ID. Repeat inspection on that
   revision. At most two accepted rounds are allowed. Undo invalidates
   the old review. The assistant guides reinspection, while explicit export
   remains available independently.
6. After the narrated export completes, call `verify_video_export` and
   refresh the report. The verifier takes no file path. It decodes the
   current job, checks stream timing, compares selected 80 × 46 grayscale
   samples against fresh renders, and compares audio with a fresh mix.
   Partial results and warnings keep the files available for inspection.

See [the FTP evaluation](../quality/mcp-visual-review.md) for results and limits.
