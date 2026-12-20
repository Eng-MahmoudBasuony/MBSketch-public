import { writeFileSync } from 'node:fs'
import sharp from 'sharp'
import { catalog, tool } from './catalog.mjs'

const gallery = catalog.find((entry) => entry.tool.name === 'list_drawing_styles').publicGallery
const previews = {}
for (const id of tool('preview_drawing_style').inputSchema.properties.styleId.enum) {
  if (!/^[a-z_]+$/.test(id)) throw Error('Invalid style ID')
  const data = await sharp('../assets/automation/styles/' + id + '.png')
    .resize({ width: 640, withoutEnlargement: true })
    .webp({ quality: 84 })
    .toBuffer()
  previews[id] = 'data:image/webp;base64,' + data.toString('base64')
}
writeFileSync(
  'src/core/contracts/previews.ts',
  [
    'export const previews=' + JSON.stringify(previews) + ' as const',
    'export const bundledStyles=' + JSON.stringify(gallery.styles) + ' as const',
    '',
  ].join('\n'),
)
