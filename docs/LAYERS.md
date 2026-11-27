# Layers

The Action panel lists frontmost graphics first, with the layer list displayed in reverse drawing order. The top layer draws last; dragging the handle updates both scene timing and canvas stacking through EditorCubit, including undo/redo.

Each outlined card shows the actual cached artwork (including shaped text), with separate bordered visibility, lock, and drag controls. Hidden artwork retains a subdued thumbnail. Labels support English and Arabic; colors follow the active theme.

Regression coverage: layers_widget_test.dart exercises real pointer dragging and visibility/lock controls. layer_order_test.dart verifies overlapping rendered pixels, drawing start times, hiding, and undo. The shared renderer drives preview and export. Widget screenshots verify the layout; these checks do not constitute native validation on every platform.
