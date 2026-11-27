Based on audioplayers_darwin 6.5.0 (MIT, Blue Fire). Preserve the upstream files and license.

Add the missing terminal return after getDuration responds. Otherwise the branch falls through to the default result(1), responding twice to one Flutter platform-channel request. No source, player, timing, or transport behavior changes. Remove the upstream workspace-resolution directive and use the host analysis options for this standalone path dependency.

The validation first compiles the production channel dispatcher with stubbed external types and proves exactly one reply per request (the upstream getDuration branch fails this check). It then exercises actual macOS players, duration queries and narration source switching. Surfaced duplicate-response diagnostics also fail validation; logs alone are not the regression oracle.
