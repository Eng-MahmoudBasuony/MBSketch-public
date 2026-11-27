VTracer 0.6.4 (MIT), https://github.com/visioncortex/vtracer/tree/0.6.4

The bundled macOS universal CLI combines the official arm64 and x86_64 release binaries using lipo and an ad-hoc signature. Source archive URLs and SHA-256 values are in provenance.json. Runtime binary SHA-256: e0b739ff18634dc9abd27497a43bd3a589a887fc8be9a577811ffc8bd3a1dbd8.

This helper only receives an app-owned temporary PNG and writes a temporary SVG. It performs no network calls. Its MIT notice is included in LICENSE.

The sandbox variant contains the same universal executable with an ad-hoc signature using only app-sandbox and inherit entitlements from Sandbox.entitlements. SHA-256: f35dce1627150d454bdac2aedbab1ac9dbd4709182fb9a0cf8c91f67a7ef1ff5. The parent app sandbox remains enabled; this helper inherits its restrictions. The original variant remains for non-sandboxed test hosts.
