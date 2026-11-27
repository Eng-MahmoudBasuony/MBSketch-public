# Script studio

Open the Script studio sparkle button in the editor toolbar. The manual editor,
existing library, project formats and rendering/export paths remain available.

## Workflow

1. Open Script studio to restore the saved Codex session. Sign in with ChatGPT if needed; browser completion updates the account automatically. The account email and plan appear in the header. Use Sign out to end this app's session. Codex may require sign-in again if credentials expire or are revoked.
2. Choose a model and its supported reasoning effort. Choices are saved across launches, and unsupported saved choices fall back to the model defaults. Model availability comes from Codex, not a fixed list. Lower effort can reduce latency and reasoning usage; it does not guarantee a fixed subscription cost or quota saving.
   This integration uses its own Codex home below application support. It does
   not copy the desktop app's auth files or inherit an OpenAI API key.
3. Enter the video script and an optional audience/style/character brief.
   Inputs are saved locally after a short pause and when closing the studio.
4. Plan scenes. Review narration, visual intent and individual elements before
   generating drawings. A successful replacement plan replaces the draft only;
   a failed replacement retains the previous plan.
5. Generate missing drawings for a scene. Exact approved concept matches are
   reused locally. The user can choose another approved asset, revise one scene,
   or explicitly redraw one element. Completed drawings are saved as drafts so
   retrying an interrupted scene does not regenerate its completed elements.
6. Preview the completed scene and scrub/play the actual drawing animation.
   Approve the scene to save its vector drawings to the reusable library.
7. Add approved scenes. The app appends normal editable scenes in one undoable
   editor change. It does not replace existing scenes. Reopening a draft does
   not append the same scene IDs again. Revisions get new IDs, leaving any
   already imported scene intact.

## Typography and visual direction

Before entering the script, select title and body fonts independently in **Text
and drawing style**. Automatic selection preserves the existing Arabic/Latin
Noto defaults. The picker shares the editor's bundled, saved, device, imported
and downloadable fonts. Custom fonts are embedded in the local draft and in
exported project text objects; font bytes are never sent to the AI. Font changes
are local, preserve SVGs, and require reapproval of affected text scenes. Already
added project scenes remain unchanged.

**Colored sketchnote** provides a clean board direction with connected visual
ideas, short native text, dark outlines and selective pastel fills. It excludes
photographic frames/desks/textures and asks for script-grounded content rather
than invented claims or code. **Classic line art** remains available. The
selected style is saved per draft; changing it preserves the current plan and
applies only after successful replanning. Asset identity and automatic retrieval
include the style, preventing accidental reuse of classic icons in the colored
style. Existing drafts retain their classic settings and asset identities.

These are structured-vector art directions, not an image-to-vector reference
reconstruction or a promise of pixel-identical AI artwork. No bitmap reference
is uploaded. Visual quality and semantic correctness still require reviewing
the proposal. Text is editable and independently styled; the SVG model is told
not to draw lettering. Flat fill colors use the existing completion behavior.

## Data and retrieval

Application support contains `Script Studio/library/<category>/<concept>/<hash>/`
with `artwork.svg`, `preview.svg` and `metadata.json`. Open library folder reveals
this location. Content hashes identify immutable geometry versions; names are
English and Arabic, categories use stable English slugs, and tags support both
languages. Only approved drawings enter this library. Pending work lives in
`Script Studio/drafts/<project-id-hash>.json`, separately for each project.

Search is local, normalized keyword ranking (including Arabic normalization),
not semantic embedding search. Planning receives at most 12 matching metadata
summaries, never the full library or SVG geometry. Generation requests only
missing objects and uses a compact story summary. Explicit redraw requests
include the prior SVG for that one object. Moving/resizing/retiming imported
objects stays in the normal editor without AI requests. Repeating an unchanged
plan reuses the saved result. Displayed token totals cover this studio session,
not the account's total usage or a monetary estimate.

Project scenes embed their SVG source and script/brief/narration metadata.
A project remains self-contained if its external studio library is moved or
removed. Drafts are local recovery state, not a replacement for saving a project.

## Drawing and account boundaries

This version generates structured vector paths, not a raster concept image that
is later segmented. Each drawing is independently editable as a normal SVG
object; its internal path data can be refined externally. Text stays native
editable text, including Arabic. Generated paths use a bounded subset with
explicit colors and no scripts, images, external links, filters or masks.
The drawing parser and renderer check each asset before approval.

The preview uses the existing ProjectPlan and DoodleRenderer. Existing pen color,
width, timing and final-color behavior apply. There is no new gradual-coloring
engine and no second export pipeline.

Codex must be installed locally (the macOS app or a supported local CLI path).
The app uses the documented app-server JSON-RPC handshake and output schemas.
Tools and integrations are disabled in the dedicated process; model replies
are declarative proposals. Before each model request it checks ChatGPT login
and available account limits. It does not purchase credits, redeem resets, or
fall back to API-key billing. Normal ChatGPT/Codex account usage rules still
apply. Sign-in and model availability depend on the installed Codex version and
account. Native browser sign-in uses a loopback server entitlement in Release.

## Verification

- `flutter test test/script_studio_test.dart test/script_studio_rpc_test.dart test/script_studio_widget_test.dart --concurrency=1`
- `dart run tool/probe_studio_connection.dart` checks the installed server in a
  disposable signed-out home, without prompts or token consumption.
- `--dart-define=STUDIO_CAPTURE=true` on the widget test writes optional local UI
  captures to the system temporary folder on the development Mac.
- Normal release preparation also runs the entire suite, analyzer and macOS build.

Automated fake-provider tests verify lifecycle, validation, cancellation, reuse,
recovery, approval, portability, undo/redo, RTL/LTR, narrow layout and themes.
The protocol smoke check does not establish live account image quality. Test
one short real script after signing in before relying on a new model for a full
video. Review the generated paths and animation before approving them.
