# MBSketch MCP Apps

The desktop stdio adapter serves each MCP App as a self-contained HTML page. The Flutter
editor owns the job, cancellation and output files. The web view receives only
the tool input and result through the host. It never connects to the editor,
reads credentials or opens a local filesystem URL.

## Build and verify

From the repo root on macOS with Flutter, Xcode, Apple Python, Node 20.19+ and npm,
run the following commands. The browser test uses an installed Google Chrome.

```sh
sh tool/mcp/build_setup.sh
(cd mcp_apps && npm test && npm run test:host && python3 tests/bridge.py && python3 -B tests/reveal_export_test.py)
/usr/bin/python3 -IB mcp_apps/tests/codex_revision_test.py
flutter test --no-pub --dart-define=NATIVE_EXPORT_TEST=true test/automation/contracts/export_dashboard_test.dart test/automation/contracts/narrated_video_test.dart
```

The setup build regenerates the Dart catalog, runs npm ci, builds all pages and
packages them with the adapter. Run `sh tool/mcp/build_apps.sh` alone after a
frontend-only change. Generated HTML and TypeScript are build outputs. A
source checkout without a built page supports text tools only. End users
need no Node runtime. Update the selected assistant through the setup app
and reload the client after changing the adapter.

Codex setup records the bundle SHA-256 in the MBSketch server environment.
This makes a changed adapter distinguishable when Codex reloads its MCP servers.
If an existing chat still lists only the export dashboard, disable and re-enable
the MBSketch server in Codex and retry the gallery in the next turn.

## Style gallery

`list_drawing_styles` links to `ui://mbsketch/style-gallery.html`. The packaged
adapter returns public style descriptions from the Dart catalog for app hosts,
even without an editor. Text clients retain the editor's numbered PNG.
The build packages the public catalog alongside WebP previews of the nine source PNGs.
The view displays them on mount, even when the host delays the tool result.
Call the tool on its own and return the full result. Check inline presentation
in the host separately from MCP discovery and resource loading.
The first six styles are editable presets. The last three show example art.

Selecting a tile only previews it. Confirmation sends the stable style ID
through the host's user message channel, or updates context for the next turn.
Hosts with neither capability prompt the user to reply manually.
Custom PNG/JPEG previews are local until confirmation. Image-capable message
hosts receive the confirmed image. Other supported hosts stage it through
`stage_style_image` with an active edit grant and send the resulting ID.
The gallery never starts a video or changes the document.

## Export dashboard

1. The desktop adapter links the view after Codex initialization, when the
   client identifies itself as the configured Claude or Cursor host, or when
   it advertises the MCP Apps HTML profile. Only `export_video` links to
   `ui://mbsketch/export-dashboard.html`. The resource can be read offline.
2. Start a narrated video export with Full access on the same applied proposal.
   Hosts supporting server tools can poll `get_export_status` every two
   seconds. Only one poll is outstanding. The view drops stale responses.
3. Cancellation requires confirmation. An interrupted host request, a closed
   view or an unavailable editor stops updates without requesting cancellation.
4. On completion, `get_export_result` returns the video, project and script paths.
   The view lets the user select paths when the clipboard is unavailable.
   The app-only action `reveal_export_file` asks the editor for
   the completed result again. It accepts only a proposal ID and a file key.
   Finder selects that file while the original Full connection remains active.
   The Windows Explorer and Linux FileManager1 handlers are tested in isolation.
   Editor discovery and the one-click installer still require macOS.
   Copying the displayed path remains available after disconnection.
5. A host without server tool calls displays a snapshot. For a text client,
   follow the same status/result sequence in chat. Resource discovery and
   resource reads alone do not verify inline rendering.

The browser test uses a sandboxed iframe and a simulated host. Set
`SCREENSHOTS` to an existing directory to save captures. For a live check,
use an isolated editor and assistant profile. Verify progress increases,
the encoded duration matches the card, and a cancelled proposal cannot
return output paths. Never use a live user document for cancellation tests.

## Quality review

Call `get_quality_report` on the applied video proposal with Full access.
The card shows submitted findings, technical warnings and the latest export
checks when available. Prepared repairs show the original and proposed frames.
Choose another change to load its comparison through `compare_video_fixes`.
Open each comparison before applying. Keeping the original is always available while the draft is active. Applying creates a new proposal ID
which needs its own visual review. Hosts without tool calls show the initial
comparison and leave the decision to chat.

In Codex the existing `get_edit_status` entry also links to the original
quality card. For an applied video the adapter requests the matching report
under the same client permissions and passes it in `_meta["mbsketch/review"]`.
Other edits retain their status payload. Stale or inaccessible reports are
omitted. This fallback requires the host to load the updated tool metadata.
A successful call from a separate app-server cannot confirm inline display
in an existing conversation.

**Apply and request review** sends the new proposal ID and a read-only review
request through the host message channel after acceptance. If messaging is
unavailable, the card updates model context or displays the ID on demand.
A failed follow-up never repeats the edit. Rejection sends no review request.
