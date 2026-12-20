#!/bin/sh
set -eu
cd "$(dirname "$0")/../../mcp_apps"
npm ci --no-audit --no-fund
npm run build
cp dist/*.html ../tool/mcp/
