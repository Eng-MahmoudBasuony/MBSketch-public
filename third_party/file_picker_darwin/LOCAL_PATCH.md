# Local patch to file_picker_darwin 1.1.0

This is the already-used published 1.1.0 package, with its license and platform
implementation preserved. The directory-selection runtime patch forwards `initialDirectory`
from `_pickFilesInternal` to the native method channel. Both single and multiple
selection use that method. The macOS handler already reads this argument and
sets `NSOpenPanel.directoryURL`; it was previously never received.

The upstream workspace-only resolution declaration is removed so this pinned
package can be a standalone path override. No other dependency is upgraded.

Regression coverage in `test/file_picker_directory_bridge_test.dart` exercises
MBSketch preferences through the actual Darwin Dart plugin and intercepts the
native channel. Both tests fail against unpatched 1.1.0 with a null initial
directory and pass with the patch. They cover new picker instances, Arabic
folder names, single/batch SVG import, cancellation and independent audio/image
folders. Keep this patch until an upstream replacement passes the same tests.

Native video export additionally uses the separate `saveExportFile` channel
method and `ExportFileCopy.swift`. The source is an app-owned temporary file;
the selected destination's security-scope lease remains active during native
coordination, same-volume replacement staging and atomic publication. This
avoids materializing complete videos as Dart bytes or assuming that choosing
one file grants write access to its parent folder. Existing byte-save, project
read/update and bookmark methods retain their behavior. Failed publication
preserves the existing destination; cleanup warnings remain distinct from a
successfully saved file. Native copy contracts are in
`test/export_file_copy_native_test.dart`; actual sandbox/picker checks accompany
the release validation.

MBSketch also exposes project bookmark/read/update operations through this
existing channel. The `revealProject` operation now resolves the same saved
security-scoped bookmark, checks that the file exists, and asks Finder to
select it. It never deletes, writes or replaces project data. Missing files
return `project_missing`; Dart channel coverage is in
`test/recent_projects_test.dart` alongside persistence and UI regressions.
