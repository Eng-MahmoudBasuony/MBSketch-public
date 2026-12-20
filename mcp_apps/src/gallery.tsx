import { App } from '@modelcontextprotocol/ext-apps'
import { mount } from './core/bridge/mount'
import { selection } from './core/bridge/selection'
import { parseGallery, type Style } from './core/contracts/gallery'
import { bundledStyles } from './core/contracts/previews'
import { Gallery } from './features/style_gallery/Gallery'

const app = new App({ name: 'MBSketch Styles', version: '1.0.0' }, {})
const controller = new AbortController()
const submit = selection(app, controller.signal)
let items: Style[] | null = parseGallery({ styles: bundledStyles })
function fail() {
  items = null
  render()
}
app.ontoolcancelled = fail
app.ontoolresult = (result) => {
  if (result.isError) return fail()
  try {
    items = parseGallery(
      result.structuredContent ?? JSON.parse(result.content?.find((c) => c.type === 'text')?.text ?? ''),
    )
    render()
  } catch {
    fail()
  }
}
const render = mount(
  app,
  (rtl) => <Gallery rtl={rtl} items={items} submit={submit} />,
  fail,
  () => controller.abort(),
)
