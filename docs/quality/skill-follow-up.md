# Architecture skill follow-up

This review reapplies `clean-feature-architecture` and the thin
`mbsketch-engineering` adapter to the current public source. It is a bounded
follow-up, not a claim that every feature has been manually requalified.

## Compatibility decision

`PlatformExportCubit.choose` is also the completion command used by the editor
after approving an output composition. It must remain available while
`prepare` is pending. Blocking all choices in that state, or changing the
callback API just to enforce that rule, would risk leaving the newly approved
composition unselected. Preserve that behavior and the existing modal owner.

The actual correction is narrower: `mode`, `toggle` and `choose` now ignore
callbacks after the session closes, just as `prepare` already did. The
previous implementation threw a `StateError` for a retained callback. No open
session behavior, document mutation, rendering, storage or UI layout changes.

## Verification scope

`platform-export-session-lifecycle` registers the closed-session regression,
pending completion selection, cancellation/failure retry, serialized preparation
and existing bilingual narrow-dialog behavior. The focused contract contains
18 passing tests. Analysis and the source ownership/dependency check pass.

Keep native runtime, affected-consumer results and exact source receipts under
the task's ignored `artifacts/skill-follow-up` directory. Controller/widget
tests do not establish physical interaction performance, native picker behavior
or encoder fidelity. No new layer, transport, state manager or dependency is
required by this change.

## Language persistence ownership

The language preference implementation now lives in
`features/appearance/data/language_store.dart`, alongside the existing appearance
preference implementation. Bootstrap supplies it to the unchanged `LanguageStore`
contract. The Cubit retains supported-language validation, ordered writes, failure
recovery and stale-load protection without importing a persistence plugin.

This extraction retains `mbsketch.language`, the English default and all stored
values. It adds the same optional preferences injection already used by the
appearance store. No new layer, use case, migration, translation catalog or UI
state is needed. Tests cover pre-existing English/Arabic preferences, unrelated
settings/recovery, unavailable storage and the existing fallback policy. Native
preference verification uses an isolated application identity, never real user
settings.
