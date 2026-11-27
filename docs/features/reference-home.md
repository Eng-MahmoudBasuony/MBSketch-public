# Reference home page

The home page reuses approved startup raster layers and the existing appearance
palette. A separate local welcome-board illustration expresses idea → sketch →
video. It deliberately contains no user-project decoration or fake recent data.
Light mode places the unchanged pale logo on the theme's inverse surface for
contrast; dark mode retains its transparent backing.

`HomePage` composes welcome actions, recovery and the existing `RecentProjects`
workflow. Document opening stays in the editor composition boundary, protected
against overlapping operations. Recovery still attaches the existing saved
snapshot. Search changes presentation only; removal, undo, reordering, reveal and
copy-path actions use the original recent-project Cubit and persistence.

`ProjectPreviewService` serializes visible-card requests, caches at most eight
640-pixel images and invalidates on immutable source or file-stat revision changes.
It resolves with an isolated ProjectStore, builds only the first scene with visible elements (falling back to the first empty scene) and paints
with the shared DoodleRenderer, without hand, selection or branding. Each job
disposes its own artwork, picture and image; page disposal drains active work and
skips pending requests. No user file is rewritten. Missing-file recovery follows
ProjectStore's existing cached-snapshot fallback; unrecoverable rendering displays
a broken-image placeholder. File stamps are checked on thumbnail requests, not
continuously watched while the page remains open.

## Visual review and limits

The macOS Release application was opened and visually inspected with actual saved
projects. It shows approved wordmark/pencil/background layers, RTL hero placement,
the recovery project and real scene thumbnails. Automated layouts cover
360, 800 and 1440 logical pixels in Arabic/English, reference/classic palettes and
light/dark modes. The independent board illustration differs from the reference
illustration; menu placement follows the existing application and native titlebar.
These are intentional differences, and this is not a claim of pixel-exact parity.

The test-render capture under ignored `artifacts/review/reference-home/` is useful
for geometry only: Flutter test fonts are substitutes, so it is not typography
evidence. Native visual review supplies that check. No before/after startup CPU or
RSS comparison has been completed; bounded serial work and visibility gating are
implementation guarantees, not a measured performance improvement.

A supplemental headless capture loaded production fonts and matched the reference's
1586×904 content area (excluding its native title/menu bars). Side-by-side, overlay
and RGB difference images are in the ignored review directory. Its fixture projects
are not the reference's projects, so full-image pixel metrics are descriptive only.
Native review additionally verified populated previews after empty leading scenes,
search by project name, clearing search, and the preserved project-action menu.

Focused checks cover existing recent actions, new multilingual/theme/width layouts,
search without document mutation, revision caching, source preservation, thumbnail
aspect ratio, failure isolation and disposal during pending work. Release validation
must additionally run the complete native-enabled suite and build from clean source.
