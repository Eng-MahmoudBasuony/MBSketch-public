import { readFileSync } from 'node:fs'
export const catalog = JSON.parse(readFileSync('../tool/mcp/tools.json', 'utf8'))
export function tool(name) {
  const entry = catalog.find((entry) => entry.tool.name === name)
  if (!entry) throw Error('Regenerate tool/mcp/tools.json')
  return entry.tool
}
