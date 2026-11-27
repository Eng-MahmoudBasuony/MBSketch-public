# Branded startup

Status: published as 0.8.118+183 under the owner's explicit instruction, with native verification deferred at the user's request. Corrected application source `c24240d` passes 1303 full sequential native-export-enabled tests (zero skipped), analysis and macOS Release. Native interaction remains unverified; the owner subsequently authorized publication with this check deferred. Automated/source/package review is accepted within that explicit limit. Reference: 60c564dcc1f87a2b6f0949099836a7e5db52f26d (v0.8.117).

StartupView is presentation-only: shared BrandWordmark, theme surface with a subtle paper dot texture, independently painted line/pencil, localized preparing/failure/retry content. Animation has no renderer/assets dependency. Reduced motion/accessibility stops the drawing and removes the destination fade. Readiness never waits for an animation cycle; the ready child mounts immediately and fades in for 160ms. No percentage, fake phase, timer-based readiness or minimum display duration.

StartupCubit borrows phase preparation from EditorWindow, owns immutable loading/failed/ready state and completed checkpoints, and serializes attempts. EditorWindow retains existing service/controller/resource ownership. Completed phases are not repeated after failure; the failed phase is retried. Closing prevents later phases and late ready/error publication. The existing nonfatal recent-project-metadata policy stays unchanged.

The initial Flutter frame shows no editor header, drawers or native actionable menu. This does not claim control over the native window before the Flutter engine presents its first frame. Real readiness requires a current, nonbusy, error-free editor plan; demo waits for its asynchronous plan. Optional startup sound stays nonblocking.

Direct retry requirements: loadHands skips already decoded slots (including partially completed loading), retaining owner disposal; library/editor subscriptions install once; catalogue and demo asset reads do not cache failed string futures. Document IDs/history/assets/timing, project loading, preview/export and drawing order are unchanged.

Validation: see docs/refactoring/validation-register.md. Eight static goldens cover English/Arabic, light/dark and 360/1000 logical widths; actual fonts and DPR1 are recorded in artifacts/review/startup-view/wordmark/visual-manifest.json. These snapshots verify the new presentation rather than compare an unchanged spinner design. Narrow high text scaling, keyboard retry, reduced motion, controller disposal and immediate transition mounting have focused tests.

Native QA is prepared only; a gated isolated copy keeps original preferences/projects untouched. Gates deliberately control a QA phase and cannot be interpreted as startup performance measurements. Native checks: first frame without tools, moving pencil, error/retry using actual dependencies, no forced animation wait, both languages/themes, reduced motion, close while waiting and successful transition to launcher/demo. No startup speed/RAM improvement claim. The line repaint is isolated by RepaintBoundary; no Profile measurement is automatically required without evidence of a material issue. Full suite, analysis and macOS Release passed on the corrected source because initialization and artwork retry handling changed. Other platforms/devices and pre-Flutter native launch remain unverified.

Focused evidence: artifacts/review/startup-view/behavior-evidence.json (15 targeted checks, no GUI/performance claim), full-analyze.log (clean), and wordmark/visual-manifest.json (eight static reference captures). Initial independent review: docs/refactoring/reviews/branded-startup-initial-20261007.md. Failed attempts retained separately; the initial test harness hang has no proven cause.


### Preservation corrections before final validation

The initial candidate `eddda70` is not accepted. Its official preparation attempt
was interrupted after a confirmed demo-only recovery regression; the partial
suite and interrupted build are not recorded as passes. The complete raw log,
source hashes and stop evidence are preserved in
`artifacts/review/startup-view/official-release-eddda70-20261007-evidence.json`.
No QA application was launched and no candidate was published.

The same real-consumer recovery test passes on reference `60c564d` and fails on
`eddda70`: an untouched demo misses its initial two-second recovery snapshot
because waiting for its plan moves the completion emission before subscription
installation. The correction observes that validated demo project once after
listener installation; default launcher behavior, timer, history and close
cancellation remain unchanged. Selection-only emissions do not duplicate it.
Before/after evidence is retained separately from the interrupted full suite.

A separate fail-once font I/O test demonstrates that Retry remains stuck on the
failed artwork Future. The correction clears only failed artwork entries for
that startup demo's graphics before rebuilding on Retry, and checks Future
identity before removal. It adds no normal-load listeners or new resource cache;
successful Futures/artwork and disposal ownership are preserved. It does not
reset nested raster/font caches or claim arbitrary image retry coverage.
The four unchanged consumer oracles and three direct cache ownership/scope/close
checks now pass. Ten existing text-cache and retention checks also pass (17
targeted checks total). Scoped analysis is clean. Fresh full-suite, Release,
native QA and independent final review remain required before acceptance.
Fixed evidence: `artifacts/review/startup-view/demo-recovery-fixed-evidence.json`.


### Historical prepared gate — before owner publication override

Corrected clean application source `c24240d` completed the official preparation
workflow: catalog/diff/analysis, 1303 full sequential native-export-enabled tests
with zero skips, macOS Release and package preparation. All 4596 tracked input
hashes remained unchanged during that run. [Durable verification summary](evidence/startup/preparation-c24240d-20261007.json).

The independent reviewer accepted a canonical artifact **only at package scope**:
a fresh copy's outer signature has the checked-in five Release permissions;
nested code, AOT, resources and links remain identical. Unsigned runner bytes
match for both architectures, and extracted ZIP/deep-signature checks passed.
The original raw package and the previous interrupted attempt are preserved.
This is ad-hoc signing, not notarization or feature/publication acceptance.

Both isolated Release QA copies passed compiled source/identity/path/signature
chain review. Runtime readiness is not inferred from their builds or manifests.
The user deferred the actual check immediately after device inventory; neither
QA application was launched and no sleep-prevention process was started. The
remaining native gate needs a fresh 8–10-minute availability confirmation.
No native case, performance measurement, push, promotion or publication is
recorded as complete. The screenshots remain automated presentation evidence.


### Owner-authorized publication with deferred native QA

After postponing the actual device check, the owner explicitly instructed
publication and branch updates. The independent reviewer accepted publication
under that override, using only the verified `c24240d` source and canonical
package. This changes the publication decision; it does not convert the native
check into a pass. The release notes disclose the deferred cases, other-platform
limits, ad-hoc/non-notarized signing and lack of measured speed/RAM improvement.
The original package, failed attempts and isolated QA copies remain preserved.


### Published — 2026-10-07

[MBSketch 0.8.118](https://github.com/Eng-MahmoudBasuony/MBSketch/releases/tag/v0.8.118),
build183, is published from validated application source `c24240d`. The annotated
tag and main/develop promotion were verified against that source; all three
release assets were downloaded and matched to the reviewed local hashes before
publication. [Publication evidence](evidence/startup/publication-0.8.118-20261007.json).
This subsequent documentation update changes no application/test/catalog/native
input and is not another app version. Native verification remains deferred and
unverified under the explicit owner publication instruction.
