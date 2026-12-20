import { writeFileSync } from 'node:fs'
import { tool } from './catalog.mjs'
function contract(name) {
  const schema = tool(name).outputSchema
  if (!schema) throw Error('Regenerate tool/mcp/tools.json')
  return JSON.stringify(schema)
}
writeFileSync(
  'src/core/contracts/generated.ts',
  '// Generated from the Dart desktop catalog.\n' +
    'export const statusSchema=' +
    contract('get_export_status') +
    ' as const\n' +
    'export const resultSchema=' +
    contract('get_export_result') +
    ' as const\n',
)
const chunkLimit = tool('stage_style_image').inputSchema.properties.chunk.maxLength
if (!Number.isInteger(chunkLimit) || chunkLimit % 4) throw Error('Invalid chunk size')
writeFileSync('src/core/contracts/upload.ts', 'export const chunkLimit=' + chunkLimit + '\n')
