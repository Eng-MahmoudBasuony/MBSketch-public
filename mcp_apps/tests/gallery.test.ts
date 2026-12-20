import type { App } from '@modelcontextprotocol/ext-apps'
import { describe, expect, it, vi } from 'vitest'
import { parseGallery } from '../src/core/contracts/gallery'
import { selection } from '../src/core/bridge/selection'
import { stage } from '../src/core/bridge/reference'
import { chunkLimit } from '../src/core/contracts/upload'

const item = {
  styleId: 'neon',
  title: 'Neon',
  ar: 'نيون',
  number: 6,
  palette: ['#102030'],
  sample: 'native_drawing',
}
const style = parseGallery({ styles: [item] })[0]
const reference = { data: 'YQ==', mimeType: 'image/png' as const }
function host(caps: object) {
  const app = {
    getHostCapabilities: () => caps,
    sendMessage: vi.fn(),
    callServerTool: vi.fn(),
    updateModelContext: vi.fn(),
  }
  const controller = new AbortController()
  return { app, controller, submit: selection(app as unknown as App, controller.signal) }
}

describe('gallery', () => {
  it('rejects missing, unknown or duplicate IDs', () => {
    for (const styles of [
      [],
      [item, item],
      [{ ...item, styleId: 'constructor' }],
      [{ ...item, styleId: 'invalid' }],
    ]) {
      expect(() => parseGallery({ styles })).toThrow()
    }
  })
  it('keeps choices local when host messaging is absent', async () => {
    const { app, submit } = host({ serverTools: {} })
    expect(await submit({ reference }, false)).toBe('manual')
    expect(await submit({ style }, true)).toBe('manual')
    expect(app.callServerTool).not.toHaveBeenCalled()
  })
  it('does not retry a rejected message via another channel', async () => {
    const { app, submit } = host({ message: { text: {} }, updateModelContext: { text: {} } })
    app.sendMessage.mockResolvedValue({ isError: true })
    await expect(submit({ style }, false)).rejects.toThrow()
    expect(app.updateModelContext).not.toHaveBeenCalled()
  })
  it('stops before sending on teardown', async () => {
    const { app, controller, submit } = host({ message: { text: {} } })
    controller.abort()
    await expect(submit({ style }, true)).rejects.toThrow()
    expect(app.sendMessage).not.toHaveBeenCalled()
  })
  it('aborts a staged reference on incorrect offset', async () => {
    const upload = vi.fn().mockResolvedValue({ structuredContent: { nextOffset: 1 } })
    await expect(stage({ ...reference, data: 'a'.repeat(chunkLimit + 4) }, upload)).rejects.toThrow()
    expect(upload).toHaveBeenCalledTimes(1)
  })
  it('sends a staged image ID only after acknowledgement', async () => {
    const { app, submit } = host({ message: { text: {} }, serverTools: {} })
    app.callServerTool.mockResolvedValue({ structuredContent: { imageId: 'abc' } })
    app.sendMessage.mockResolvedValue({})
    expect(await submit({ reference }, true)).toBe('sent')
    expect(app.sendMessage.mock.calls[0][0].content[0].text).toContain('imageId: abc')
  })
})
