#!/bin/sh
set -eu
cd "$(dirname "$0")"
npm ci
mkdir -p ../../web/vendor/ffmpeg
cp node_modules/@ffmpeg/ffmpeg/dist/umd/ffmpeg.js node_modules/@ffmpeg/ffmpeg/dist/umd/814.ffmpeg.js ../../web/vendor/ffmpeg/
cp node_modules/@ffmpeg/core/dist/umd/ffmpeg-core.js node_modules/@ffmpeg/core/dist/umd/ffmpeg-core.wasm ../../web/vendor/ffmpeg/
cp bridge.js ../../web/encoder_bridge.js
