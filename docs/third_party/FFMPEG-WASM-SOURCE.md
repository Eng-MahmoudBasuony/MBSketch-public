# FFmpeg WebAssembly source and notices

The bundled UMD files match the locked npm packages byte for byte. Versions,
npm integrity values and SHA-256 runtime hashes are recorded in
[FFMPEG-WASM-PROVENANCE.json](FFMPEG-WASM-PROVENANCE.json).

| Package | Version | Notice bundled with the runtime |
| --- | --- | --- |
| `@ffmpeg/core` | 0.12.10 | [GPL-2.0-or-later](../../web/vendor/ffmpeg/LICENSE.ffmpeg-core) |
| `@ffmpeg/ffmpeg` | 0.12.15 | [MIT](../../web/vendor/ffmpeg/LICENSE.ffmpeg-wrapper) |

The matching upstream package versions and build recipes are available in
the immutable upstream revision
[`71aa99d37c02a7b4c435275ca9ef50e612f6efa1`](https://github.com/ffmpegwasm/ffmpeg.wasm/tree/71aa99d37c02a7b4c435275ca9ef50e612f6efa1).
The [upstream source archive](https://github.com/ffmpegwasm/ffmpeg.wasm/archive/71aa99d37c02a7b4c435275ca9ef50e612f6efa1.tar.gz)
includes the build recipes and dependency source references.

To restore the exact npm distributions used here:

```sh
cd tool/web_encoder
npm ci
```

To copy the pinned runtime files and the project-owned bridge into `web/`:

```sh
tool/web_encoder/vendor.sh
```

The bridge is project source; it is not claimed to be an upstream package file.
Preparing a complete corresponding-source distribution for a compiled
application is a separate distribution obligation; the package references and
notices above do not claim that a native/wasm redistribution bundle is complete.
