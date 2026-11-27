# Shared Flutter menus — 0.7.1

`AppMenuButton`, `AppMenuItem` and `AppMenuField` share rounded, theme-derived surfaces, leading action icons, selection highlighting and trailing checks. Applied to Language/File/Edit/View/Help, library actions, canvas/scene context actions and project/scene/text-style selectors. Commands and project state remain in existing owners. Native macOS system menus remain native.

Flutter popup routes retain focus traversal, keyboard activation, Escape/outside dismissal and scrolling within screen bounds. Form selectors synchronize externally changed values. Disabled entries use subdued colors and reject selection; destructive actions use the theme error color.

Validation: 134 tests passed, including LTR/RTL menu selection, disabled action rejection, Escape dismissal, external form updates and existing Arabic project-content/timeline invariance. Analyzer passed. Language and theme menus were visually checked in an isolated macOS app, including Arabic RTL and light/dark switching. Settings selectors are widget-tested; not every menu was manually exercised on every platform.
