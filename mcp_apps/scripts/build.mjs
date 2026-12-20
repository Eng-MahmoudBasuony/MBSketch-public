import { build } from 'vite'
import { viteSingleFile } from 'vite-plugin-singlefile'
import { catalog } from './catalog.mjs'

// Build separately so no view depends on a shared script or external stylesheet.
const views = new Set(
  catalog.flatMap((entry) => (entry.ui ? [new URL(entry.ui.resourceUri).pathname.slice(1)] : [])),
)
let emptyOutDir = true
for (const input of views) {
  if (!/^[a-z-]+\.html$/.test(input)) throw Error('Invalid view filename')
  await build({
    configFile: false,
    plugins: [viteSingleFile()],
    build: { emptyOutDir, rollupOptions: { input } },
  })
  emptyOutDir = false
}
