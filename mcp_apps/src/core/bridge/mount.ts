import type { App } from '@modelcontextprotocol/ext-apps'
import { createRoot } from 'react-dom/client'
import type { ReactNode } from 'react'
import '../theme/base.css'

export function mount(
  app: App,
  view: (rtl: boolean) => ReactNode,
  fail: () => void,
  dispose?: () => void,
) {
  const root = createRoot(document.getElementById('root')!)
  let rtl = false
  let closed = false
  function render() {
    if (!closed) root.render(view(rtl))
  }
  function context(host?: { theme?: string; locale?: string }) {
    if (host?.theme) document.documentElement.dataset.theme = host.theme
    if (host?.locale) rtl = /^ar\b/i.test(host.locale)
    render()
  }
  function stop() {
    if (closed) return
    closed = true
    dispose?.()
    root.unmount()
  }
  app.onhostcontextchanged = context
  app.onteardown = async () => {
    stop()
    return {}
  }
  window.addEventListener('pagehide', stop, { once: true })
  context({ locale: navigator.language })
  app
    .connect()
    .then(() => context(app.getHostContext()))
    .catch(fail)
  return render
}
