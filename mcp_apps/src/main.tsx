import type { Files } from './core/contracts/export'
import { App } from '@modelcontextprotocol/ext-apps'
import { mount } from './core/bridge/mount'
import { monitor, type View } from './core/bridge/monitor'
import { Dashboard } from './features/export_dashboard/Dashboard'
import './core/theme/dashboard.css'

const app = new App({ name: 'MBSketch Export', version: '1.0.0' }, {})
let current: View = {}
let canRetry = false
async function revealFile(proposalId: string, file: keyof Files) {
  const reply = await app.callServerTool({
    name: 'reveal_export_file',
    arguments: { proposalId, file },
  })
  if (reply.isError) throw Error('File unavailable')
}
function dashboard(rtl: boolean) {
  const view = current
  const id = view.data?.proposalId
  return (
    <Dashboard
      {...view}
      rtl={rtl}
      cancel={session.cancel}
      reveal={id && view.files && canCall() ? (file) => revealFile(id, file) : undefined}
      retry={canRetry && canCall() ? session.retry : undefined}
    />
  )
}
const canCall = () => !!app.getHostCapabilities()?.serverTools
const session = monitor(
  (name, proposalId) => app.callServerTool({ name, arguments: { proposalId } }),
  (view) => {
    current = view
    render()
  },
  canCall,
)
app.ontoolinput = ({ arguments: args }) => {
  canRetry = !!args?.proposalId
  session.input(args?.proposalId)
}
app.ontoolresult = (result) => {
  canRetry ||= !!(result.structuredContent as { proposalId?: string })?.proposalId
  session.start(result)
}
app.ontoolcancelled = () => session.interrupt()
const render = mount(app, dashboard, () => session.start({ isError: true }), session.stop)
