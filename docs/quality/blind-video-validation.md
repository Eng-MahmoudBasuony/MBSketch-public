# Blind validation of narrated video repairs

Run the native benchmark on macOS with the Majed voice, Flutter, FFmpeg and
Python with Pillow. Use an unused local output directory for each run.

```sh
flutter test --no-pub --dart-define=NATIVE_EXPORT_TEST=true \
  --dart-define=QUALITY_BENCH=artifacts/panel \
  test/automation/contracts/quality_validation_test.dart
python3 tool/qa/blind_pairs.py artifacts/panel
```

The fixture creates isolated projects through the desktop bridge. It exercises
production preflight, draft repair and native export directly. The expected
defect is used for assertions only. No user document or installed adapter is
changed. This is separate from approval and reinspection in the chat UI.

## Protocol

1. Freeze the four inputs before judging. The cases cover centered camera
   cropping, overlapping multilingual text, a label outside a flow diagram
   and a clean square waveform. The drawing styles are native palettes.
2. Compare audio packet hashes with timestamps and check decoded frame counts.
   Reject any change to the control's decoded picture or any invalid export.
3. Give each independent reviewer only their numbered folder under `review/`.
   Keep the mapping and reports private until all ballots are complete.
   The packaging script shuffles cases and sides and strips container metadata.
   Reviewers share a filesystem in local runs. Separation is procedural.
4. Inspect all 12 sampled frames per variant and seek the MP4 for extra evidence.
   Record a pick of A, B or tie, timestamps and three scores from 1 to 5
   for composition, legibility and motion. A 1 indicates a serious defect,
   3 indicates distracting flaws and 5 indicates no observed defect.
5. Save all ballots in `artifacts/panel/ballots.json`. Each judge ID maps to a
   dictionary keyed by pair number. Each entry has the form
   `["B", [2,2,3], [4,5,4]]` with A's scores first. Run
   `python3 tool/qa/score_pairs.py artifacts/panel` to reveal the votes.

## Validation record

Two independent panels of three agents from the same model family reviewed
the same topics. Each panel preferred all three repaired examples unanimously
and tied on the control. The second panel reviewed a new export after improved
caption alignment and centered zoom margins. Shorter end holds and the existing
hand protection for rain and sound applied to both sides of that round.

| Final pair | Original issue | Repair | Draft votes | Frames per variant |
| --- | --- | --- | --- | --- |
| Orbit | Captions cropped during zoom | Widen camera focus | 3/3 | 315 |
| Rain | Arabic and English overlap | Separate labels | 3/3 | 235 |
| Queue | Processor clipped, pen outside frame | Align label under box | 3/3 | 249 |
| Sound | None seeded | Unchanged control | 3 ties | 218 |

These are short, deliberately constructed examples. Repeated votes do not
increase the number of independent videos. Sampled frames cannot establish
continuous motion quality, pronunciation or general detection accuracy.

## Separate hand study

Three fresh reviewers compared hand settings on already repaired compositions.
The queue and rain comparisons favored predictive tracking and a smaller hand
for SVG drawings by three votes each. On sound all three preferred the existing
contact rendering to a non-contact variant that faded the hand. This comparison
changed several settings together and cannot attribute the preference to one.

The repair engine can propose diagram tracking when a reviewer reports
occlusion in a mixed scene with at least three drawable SVG layers. It keeps
the standard candidate as a fallback. Changes still require a reduction in
measured interference of at least 25 percent, existing timing and continuity
checks, and user approval. The visual study compared rendered settings directly.
It does not establish that an occlusion will be reported or accepted every time.
The pen can still compete with lettering and contact rendering can put an
existing line over the hand. Neither issue is covered by the three seeded cases.

## Foreground hand follow-up

The earlier study used the old ink-over-hand compositor. The revised contact
path draws foreground fingers once, with the wrist fade isolated from the
board. The planner also scores the palm against the active line using the
paragraph direction and rotation. It leaves the tip, stroke order and speech
clocks unchanged. A pen reaching back to place a dot may briefly cover a letter.

For this comparison the same repaired scenes used contact protection on both
sides, including queue and orbit. Two panels of three new independent reviewers
compared shuffled exports and an identical queue pair. The second pass allowed
the palm to lean further into unwritten space. Check the rain caption at 5.20 s,
waveform at 3.33 s, orbit at 3.47 s and processor caption at 6.87 s. Compare
every video presentation timestamp, layer and speech interval, and audio packet
hash and timestamp across each pair. The four exports contain 1,017 frames per
side. The identical pair is excluded from the totals.

The final panel favored the new version unanimously for rain, sound and orbit.
Queue received two slight preferences and one tie. All three tied on the
identical control. The reviewers noted brief coverage of the sound title at
0.60 s. These ratings describe selected frames, not continuous motion.

## Fine writing grip and dot visibility

The grip adjustment applies to the four original calibrated hand sprites in
contact mode during guided lettering. It keeps the nib vertex fixed, moves the
grasp along the calibrated pencil axis and narrows the exposed point. The grip
stays constant through the word, including the pen lifts around detached dots.
Imported hands and additional tools retain their previous calibration.

For full frame review run `python3 tool/qa/motion_pairs.py artifacts/panel/review`
after packaging, once per fresh review directory. Each numbered subdirectory
contains consecutive pairs of frames, A on the left and B on the right.
Check the MP4 at native resolution for small marks. This aids frame-by-frame
review and does not simulate watching a clip at normal playback speed.

On the four narrated scenes, compare separate ink and hand masks for each
active text layer at 30 fps. A pixel counts when both masks have alpha at
least 128. Count pixels across frames, including repeated coverage. The tap
subset includes travel to and from detached marks. The isolated masks measure
geometric overlap on the board, not human readability or all screen content.

| Scene | Writing frames | Original covered pixels | Shorter point |
| --- | ---: | ---: | ---: |
| Sound | 93 | 3,641 | 1,412 |
| Orbit | 90 | 5,455 | 2,346 |
| Queue | 111 | 3,259 | 1,175 |
| Rain | 99 | 6,693 | 2,300 |

In 18 tap-related frames, coverage fell from 4,010 to 1,494. The longer
experimental point reached 1,054 but reviewers found it overly elongated.
The shorter version leaves some contact overlap. The test retains the same
drawing clock, so it does not remove pre-existing jumps between elements.

Three independent sessions of the same model reviewed all 1,017 chronological
frame pairs plus a repeated 249-frame identical control, with selected native
resolution checks. The shorter point won 10 of 12 blind comparisons against
the original (Orbit and Rain 3/3 each, Sound and Queue 2/3 each). All three
called the control a tie. One reviewer preferred the original contact on
Sound and Queue. Check apparent tip distance on the dots at Sound 0.633–0.667 s
and Queue 0.533 s. A fixed anchor does not guarantee visually perfect contact.
These clips use cartoon hand 2. Video timestamps and encoded audio packet
hashes and timestamps matched across all four pairs.

## Pen contact and travel between guided elements

Use the shorter point above as the baseline. For consecutive narrated guided
elements in contact mode, reserve travel within the outgoing layer's last
continuous speech interval, after any protected stroke anchors. The existing
transfer clock finishes that layer's ink early. The next element starts at
its original cue. Interpolate grip during flight, keeping the hand on top.
The cartoon hand has an additional texture offset for the opaque point.

For uninterrupted lettering without explicit timing knots, allocate short taps
at least 1.15 frames when doing so retains at least 75% of the other strokes'
and lifts' original time. Skip the adjustment when that budget is unavailable.
Test 24, 30 and 60 fps at ten different frame phases. The measured exports
below are 30 fps, with cartoon hand 2. The time inside a layer can change.

| Measure | Previous | Updated |
| --- | ---: | ---: |
| Mean tip step crossing 21 element starts, board units | 280.8 | 14.9 |
| Largest step between adjacent visible poses, board units | 553.4 | 127.2 |
| Largest one-frame change in hand scale | 0.450 | 0.192 |
| Frames sampled within a dot stroke | 2 | 16 |

Sample the renderer pose every frame, excluding pairs where either pose is
absent. For each layer after the first, compare the first frame on or after
its start to the preceding frame. Dot counts use the stroke clock, excluding
flights. They do not count individual dots or certify visible pixel contact.
Layer and speech windows, video presentation timestamps (1,017 frames) and
encoded audio packets including timestamps matched in all four comparisons.

Three separate blinded sessions inspected the complete chronological sheets
and selected native detail crops. All 12 scene votes favored the updated
motion and all three identical controls tied. One reviewer tied the Queue dot.
Rainfall exposed a missed Latin dot. The final pass marks the last stroke of
i, j, fi and ffi, and only Rain changed in decoded frame comparisons.
Three fresh blinded sessions checked all 235 Rain frame pairs again. All
preferred the revised movement and the i contact at 6.033–6.067 s. These are
independent runs of one model using ordered frames, without real-time viewing.
Long transfers can still be fast, and hand entry and final disappearance
remain abrupt. The Queue dot remains a difficult single-frame contact.
