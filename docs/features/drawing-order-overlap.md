# Overlapping canvas choices

The canvas previously stopped at the topmost visible bounding rectangle before
the draft checked eligibility. A previously chosen connector could cover an
unchosen label; choosing that connector again was correctly ignored, leaving
the label unreachable at that point. Selected-only drafts had the same issue
when an element outside the captured scope covered an eligible element.

`DrawingOrderSpec.remainingIds` owns the eligible unchosen-unit calculation.
`DrawingOrderCubit.chooseAt` validates the captured session and uses the shared
rotation-aware geometry to pick the topmost remaining eligible element. The
widget sends only the canvas point. Layer choices still use `choose`; committing,
Undo/Redo, persistence, plans and shared preview/export keep their existing owners.
Ordinary canvas selection and dragging retain their established hit testing.

Repeated canvas clicks can advance through overlapping remaining units. Once a
group is chosen, all its eligible members are skipped; Undo or Reset makes those
members eligible again. Hidden elements and elements outside the captured scope
cannot intercept choices. Locked-element eligibility remains unchanged. This
does not introduce pixel-alpha hit testing: unchosen overlapping elements still
use the existing topmost rotated-rectangle rule.

Regression coverage exercises overlapping clicks through the actual editor,
ordinary selection before/after cancellation, immutable document/plan ownership,
selection scope, hidden/locked/group eligibility, Undo/Reset, rotation and stale
scene rejection. Existing drawing-order integration and visual cases remain in
the validation cohort.
