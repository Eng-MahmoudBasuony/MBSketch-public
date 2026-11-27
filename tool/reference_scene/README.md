# Original scene timeline reference

`original/SceneTimelineEngine.cs` is copied without algorithm changes from the
original OpenDoodler source. Its source hash is checked against the Windows
capture, accepting only Git's LF/CRLF checkout conversion. Camera math and the
upstream license are retained. `Bridge.cs` supplies data-only model adapters and
the original geometry-conversion algorithms; text throws rather than pretending
to run the full original text UI.

The fixture is a 720×540 logical canvas, two SVG graphics, delays, a camera move,
and 12 times including completion. Matching the logical canvas matters: output
resolution and authoring coordinates are not interchangeable in MBSketch.
The reference is captured at 4× via WPF; Flutter runs the shared DoodleRenderer.

This validates a composed core scene, not the full original editor, hand image,
transitions, audio, project serialization, or encoded video. Captured run:
`34664627400`, reference commit `524949b`. Earlier `34664019720` used a different
logical canvas; its cross-app positional comparison is superseded.
