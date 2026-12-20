import { afterEach, beforeEach, describe, expect, it, vi } from 'vitest'
import { monitor } from '../src/core/bridge/monitor'

const reply = (status = 'running', proposalId = 'original') => ({
  structuredContent: {
    proposalId,
    status,
    title: 'FTP',
    percent: 42,
    width: 1920,
    height: 1080,
    fps: 30,
    duration: 76,
  },
})
describe('export monitor', () => {
  beforeEach(() => {
    vi.useFakeTimers()
  })
  afterEach(() => {
    vi.useRealTimers()
  })

  it('does not restart or overlap a slow poll and ignores late replies after cancellation', async () => {
    let resolve!: (r: ReturnType<typeof reply>) => void
    const call = vi
      .fn()
      .mockReturnValueOnce(
        new Promise((r) => {
          resolve = r
        }),
      )
      .mockResolvedValue(reply('cancelled'))
    const render = vi.fn()
    const session = monitor(call, render)
    session.start(reply())
    await vi.advanceTimersByTimeAsync(9000)
    expect(call).toHaveBeenCalledTimes(1)
    await session.cancel()
    resolve(reply())
    await vi.advanceTimersByTimeAsync(5000)
    expect(call.mock.calls).toEqual([
      ['get_export_status', 'original'],
      ['cancel_export', 'original'],
    ])
    expect(render.mock.lastCall?.[0].data.status).toBe('cancelled')
  })
  it('pins input and never adopts another proposal', async () => {
    const render = vi.fn()
    const call = vi.fn().mockResolvedValue(reply('failed'))
    const session = monitor(call, render)
    session.input('original')
    session.start(reply('running', 'different'))
    expect(render).toHaveBeenCalledWith({ error: 'error', data: undefined })
    await session.retry()
    await vi.advanceTimersByTimeAsync(5000)
    expect(call.mock.calls).toEqual([['get_export_status', 'original']])
  })
  it('stops on teardown', async () => {
    const call = vi.fn()
    const session = monitor(call, vi.fn())
    session.start(reply())
    session.stop()
    await vi.advanceTimersByTimeAsync(4000)
    expect(call).not.toHaveBeenCalled()
  })
  it('does not loop on incomplete results or revoked grants', async () => {
    for (const result of [reply('completed'), { isError: true }]) {
      const render = vi.fn()
      const call = vi.fn().mockResolvedValue(result)
      monitor(call, render).start(reply('completed'))
      await vi.advanceTimersByTimeAsync(4000)
      expect(call).toHaveBeenCalledTimes(1)
      expect(render.mock.lastCall?.[0].error).toBe('error')
    }
  })
})

it('keeps a read-only snapshot without host tool support', () => {
  const render = vi.fn()
  const call = vi.fn()
  const session = monitor(call, render, () => false)
  session.start(reply())
  session.cancel()
  expect(render.mock.lastCall?.[0].staticOnly).toBe(true)
  expect(call).not.toHaveBeenCalled()
})
it('allows status recovery after the host cancels a request without cancelling the export', async () => {
  const render = vi.fn()
  const call = vi.fn().mockResolvedValue(reply('cancelled'))
  const session = monitor(call, render)
  session.input('original')
  session.interrupt()
  expect(render.mock.lastCall?.[0].error).toBe('interrupted')
  await session.retry()
  expect(call.mock.calls).toEqual([['get_export_status', 'original']])
})
it('rejects invalid percentages, states and missing fields', () => {
  for (const invalid of [{ percent: 101 }, { status: 'ok' }, { fps: undefined }]) {
    const render = vi.fn()
    monitor(vi.fn(), render).start({ structuredContent: { ...reply().structuredContent, ...invalid } })
    expect(render.mock.lastCall?.[0].error).toBe('error')
  }
})
