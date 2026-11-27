# Independent native review — Focus on selection

Source: 23a04c326431ced5026f48aa484fc39e72b96a53; reference d422e80. Decision: **partial native evidence accepted; publication blocked**. Previously reviewed 1195 sequential native-enabled tests, analysis and Release package remain valid. No source changes, SDK commands, GUI operations or measurements were performed by reviewer.

Reviewed external native-session-1/session-report.json, all recorded file hashes (zero mismatches), saved portable project, and representative motion-preview, all-missing Arabic and export-hold screenshots. The motion preview at 2.06 seconds and representative decoded output show complete Arabic/English lettering, arrow and intentional white fill inside framing. This is qualitative representative comparison, not pixel-exact native preview/export proof. All-missing screenshot shows retained timing/camera, disabled refresh and translated status. Static framing-guide images are not motion evidence; misleading filenames are explicitly identified in the session record. The saved file is preserved but is not evidence of reopening it through native UI.

Executor-recorded single/multi/group timing, frozen movement, explicit refresh Cancel/Apply, removal/history, ungroup, partial/all deletion and native save/export observations are accepted only within those scenarios. Native MOV metadata records 102 frames, 1920×1080, ProRes yuva444p12le, 3.4 seconds; the still inspected here does not independently establish every intermediate frame or final hold.

Required remaining native gates are unchanged: successful save/reopen; visible locked and hidden target selection; overlap and enable/disable; verified narrow/wide crossing with usable input; representative seek/entry/hold/return interaction. Their automated coverage is supplementary and does not replace explicitly required real interaction. AX resize and GoTo failures identify limitations of this attempt, not a proven production regression or permission to count an incomplete action as passed.

Preserve this attempt and pending cases. Do not publish, promote, tag or push on these partial results. Respect the authorized session deadline and record release/shutdown separately; this review does not authorize extending device use or another automatic attempt. No extra RAM/performance investigation is required by this evidence.


Historical session1 decision: superseded by [native completion review](focus-selection-native-completion-20261005.md). Failed attempts remain preserved.
