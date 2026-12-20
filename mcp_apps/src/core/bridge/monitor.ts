import { parse, type Files, type Response, type Snapshot } from '../contracts/export'

type Command = 'get_export_status' | 'get_export_result' | 'cancel_export'
type Request = (name: Command, id: string) => Promise<Response>
export type View = {
  data?: Snapshot
  files?: Files
  error?: 'error' | 'interrupted'
  busy?: boolean
  staticOnly?: boolean
}
export const active = (status: string) => status === 'running' || status === 'cancelling'

export function monitor(call: Request, render: (view: View) => void, canCall = () => true) {
  let id: string | undefined
  let timer: ReturnType<typeof setTimeout> | undefined
  let version = 0
  let closed = false
  let view: View = {}
  function publish(next: View) {
    view = next
    render(next)
  }
  function fail(error: 'error' | 'interrupted' = 'error') {
    clearTimeout(timer)
    version++
    publish({ data: view.data, error })
  }
  function receive(reply: Response, requireFiles = false) {
    const next = parse(reply, id, requireFiles)
    id = next.data.proposalId
    if (!canCall()) return publish({ ...next, staticOnly: true })
    publish(next)
    if (active(next.data.status)) {
      timer = setTimeout(() => request('get_export_status'), 2000)
    } else if (next.data.status === 'completed' && !next.files) {
      void request('get_export_result')
    }
  }
  async function request(name: Command) {
    if (!id || closed || !canCall()) return
    const seq = ++version
    clearTimeout(timer)
    if (name === 'cancel_export') publish({ ...view, busy: true })
    try {
      const result = await call(name, id)
      if (seq === version) receive(result, name === 'get_export_result')
    } catch {
      if (seq === version) fail()
    }
  }
  return {
    input(value: unknown) {
      if (!closed && !id && typeof value === 'string' && value) id = value
    },
    start(reply: Response) {
      if (closed || view.data || view.error) return
      try {
        receive(reply)
      } catch {
        fail()
      }
    },
    cancel() {
      if (view.data?.status === 'running' && !view.busy && !view.error) return request('cancel_export')
    },
    retry() {
      if (view.error) return request('get_export_status')
    },
    interrupt() {
      if (!closed && !view.data) fail('interrupted')
    },
    stop() {
      closed = true
      version++
      clearTimeout(timer)
    },
  }
}
