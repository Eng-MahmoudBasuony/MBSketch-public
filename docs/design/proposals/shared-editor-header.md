# Shared editor header

The approved layout places the application wordmark and File/Edit/View/Scene/Tools/Help navigation in one header, the project title between navigation and command groups, and grouped Undo/Redo, scene/project settings and Save/Preview/Export actions. Arabic mirrors navigation while command groups retain the reference order.

`ApplicationHeader` composes injected branding, menu slots and immutable `HeaderAction` descriptors. It owns no Cubit, document mutation, persistence or disposable resources. The editor supplies existing command callbacks; the native-menu command map remains the authority for shared command availability. Menu widgets retain their existing Flutter keyboard, focus, dismissal and accessibility behavior.

`HeaderMenuTokens` defines named dimensions and the shared compact-layout policy, including system text scaling. Existing File/Edit/View compact behavior retains its 600-pixel boundary. On a compact editor, every header action remains in its action menu and existing sidebar/drawer workflows remain available. On a wide editor, toolbar commands move to the header rather than being repeated above the layers. Language, visual reference studio, snapping and help remain accessible. Project identity, rendering, timing, personal video branding and saved formats are unchanged.

Acceptance includes RTL/LTR and compact/expanded/text-scale layout contracts, disabled-command dispatch, live File save flags, language switching without changing project content, independent Save a New Copy, settings cancellation and nested audio ownership. Required full release validation and practical Release checks govern publication.
