import { reinspect } from './core/bridge/reinspect'
import { z } from 'zod'
import { App } from '@modelcontextprotocol/ext-apps'
import { mount } from './core/bridge/mount'
import { comparison, decision, report, pair, type Review } from './core/contracts/quality'
import { QualityCard } from './features/quality_review/QualityCard'

const app = new App({ name: 'MBSketch Quality', version: '1.0.0' }, {})
let value: Review | undefined
let failed = false
let editStatus: string | undefined
let expected: unknown
let epoch = 0
async function call(input: Review, name: string, options: { accept: boolean } | { index: number }) {
  if (input !== value || !input.fixId) throw Error('Stale review')
  const result = await app.callServerTool({
    name,
    arguments: { proposalId: input.proposalId, fixId: input.fixId, ...options },
  })
  if (input !== value) throw Error('Stale review')
  if (result.isError) {
    if (
      result.content.some(
        (item) => item.type === 'text' && /^(STALE_FIX|STALE_CONTEXT|REVOKED)\b/.test(item.text),
      )
    ) {
      value = { ...input, status: 'expired' }
      epoch++
      render()
    }
    throw Error('Review request failed')
  }
  return result
}
async function compare(input: Review, index: number) {
  const result = await call(input, 'compare_video_fixes', { index })
  const meta = comparison.parse(result.structuredContent)
  if (
    input !== value ||
    meta.proposalId !== input.proposalId ||
    meta.fixId !== input.fixId ||
    meta.index !== index
  )
    throw Error('Could not compare')
  return pair.parse(
    result.content.flatMap((item) =>
      item.type === 'image' && item.mimeType === 'image/png' ? [item.data] : [],
    ),
  )
}
async function decide(input: Review, accept: boolean, rtl: boolean) {
  const result = await call(input, 'apply_video_fixes', { accept })
  const update = decision.parse(result.structuredContent)
  if (
    input !== value ||
    (update.proposalId === input.proposalId) === accept ||
    update.status !== (accept ? 'applied' : 'rejected')
  )
    throw Error('Decision failed')
  return reinspect(app, update, rtl)
}
function stop() {
  editStatus = undefined
  value = undefined
  failed = true
  render()
}
app.ontoolinput = ({ arguments: args }) => {
  expected = args?.proposalId
  editStatus = undefined
  value = undefined
  failed = false
  epoch++
  render()
}
const identity = z.object({
  proposalId: z.string().min(1),
  operation: z.string().optional(),
  status: z.string(),
})
app.ontoolresult = (reply) => {
  const status = identity.safeParse(reply.structuredContent).data
  const evidence = reply._meta?.['mbsketch/review']
  if (reply.isError || (expected && status?.proposalId !== expected)) return stop()
  if (status?.operation && !evidence) {
    editStatus = String(status.status)
    value = undefined
    render()
    return
  }
  if (evidence && (status?.operation !== 'create_video' || status.status !== 'applied')) return stop()
  editStatus = undefined
  const result = report.safeParse(evidence ?? reply.structuredContent)
  if (!result.success || result.data.proposalId !== status?.proposalId)
    return stop()
  value = result.data
  epoch++
  failed = false
  render()
}
app.ontoolcancelled = stop
const render = mount(
  app,
  (rtl) => editStatus ? (
    <main className="qa" dir={rtl ? 'rtl' : 'ltr'}>
      <p>{rtl ? 'حالة التعديل' : 'Edit status'} · <bdi>{editStatus}</bdi></p>
    </main>
  ) : (
    <QualityCard
      key={epoch}
      rtl={rtl}
      review={value}
      failed={failed}
      compare={app.getHostCapabilities()?.serverTools ? compare : undefined}
      canRequestReview={!!app.getHostCapabilities()?.message}
      decide={app.getHostCapabilities()?.serverTools ? decide : undefined}
    />
  ),
  stop,
)
