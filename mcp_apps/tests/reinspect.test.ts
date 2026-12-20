import { expect, it, vi } from 'vitest'
import type { App } from '@modelcontextprotocol/ext-apps'
import { reinspect } from '../src/core/bridge/reinspect'

const update = { status: 'applied', proposalId: 'new-id' } as const

function mockHost(message = true, updateModelContext = true) {
  return {
    getHostCapabilities: () => ({ message, updateModelContext }),
    sendMessage: vi.fn().mockResolvedValue({}),
    updateModelContext: vi.fn().mockResolvedValue({}),
  }
}

it('requests one fresh review for the accepted ID', async () => {
  const app = mockHost()
  expect((await reinspect(app as unknown as App, update, true)).followUp).toBe('requested')
  expect(app.sendMessage).toHaveBeenCalledOnce()
  const text = app.sendMessage.mock.calls[0][0].content[0].text
  for (const item of ['new-id', 'get_review_frames', 'submit_visual_review', 'get_quality_report', 'ولا تصدّر'])
    expect(text).toContain(item)
  expect(app.updateModelContext).not.toHaveBeenCalled()
})

it('never requests a review when the original was retained', async () => {
  const app = mockHost()
  const reject = { ...update, status: 'rejected' } as const
  expect(await reinspect(app as unknown as App, reject, false)).toBe(reject)
  expect(app.sendMessage).not.toHaveBeenCalled()
  expect(app.updateModelContext).not.toHaveBeenCalled()
})

it('preserves acceptance when a message fails or neither channel exists', async () => {
  const app = mockHost()
  app.sendMessage.mockRejectedValue(new Error('denied'))
  expect(await reinspect(app as unknown as App, update, false)).toEqual({ ...update, followUp: 'context' })
  expect(app.updateModelContext).toHaveBeenCalledOnce()
  const offline = mockHost(false, false)
  expect(await reinspect(offline as unknown as App, update, false)).toEqual({ ...update, followUp: 'manual' })
  expect(offline.sendMessage).not.toHaveBeenCalled()
})
