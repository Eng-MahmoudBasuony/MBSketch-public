import { chromium } from 'playwright-core'
import { readFileSync } from 'node:fs'
import assert from 'node:assert/strict'
import { sandbox } from './sandbox.mjs'
import { catalog } from '../scripts/catalog.mjs'

const html = readFileSync('dist/style-gallery.html', 'utf8')
const data = catalog.find((entry) => entry.tool.name === 'list_drawing_styles').publicGallery
const browser = await chromium.launch({ channel: 'chrome', headless: true })
try {
  for (const rtl of [true, false]) {
    const { page, errors } = await sandbox(browser, rtl ? 680 : 340)
    await page.evaluate(
      ({ html, data, rtl }) => {
        const frame = document.querySelector('iframe')
        window.requests = []
        const post = (msg) => frame.contentWindow.postMessage({ jsonrpc: '2.0', ...msg }, '*')
        window.addEventListener('message', ({ data: msg, source }) => {
          if (source !== frame.contentWindow) return
          const { method, id, params } = msg
          const reply = (result) => post({ id, result })
          if (method === 'ui/initialize') {
            reply({
              protocolVersion: params.protocolVersion,
              hostInfo: { name: 'Test', version: '1' },
              hostCapabilities: rtl
                ? { message: { text: {}, image: {} } }
                : { updateModelContext: { text: {} }, serverTools: {} },
              hostContext: { locale: rtl ? 'ar-EG' : 'en', theme: rtl ? 'dark' : 'light' },
            })
          }
          if (method === 'ui/notifications/initialized') {
            window.deliverGallery = () => post({
              method: 'ui/notifications/tool-result',
              params: { structuredContent: data, content: [] },
            })
          }
          if (['ui/message', 'ui/update-model-context', 'tools/call'].includes(method)) {
            window.requests.push(msg)
            if (method === 'tools/call') {
              const { last, offset, chunk } = params.arguments
              reply({
                content: [],
                structuredContent: last
                  ? { imageId: 'test-digest' }
                  : { nextOffset: offset + atob(chunk).length },
              })
            } else reply({})
          }
        })
        frame.srcdoc = html
      },
      { html, data, rtl },
    )
    const frame = page.frameLocator('iframe')
    const card = frame.locator('main')
    await page.waitForFunction(() => typeof window.deliverGallery === 'function')
    await frame.locator('.styles img').last().waitFor({ timeout: 3000 })
    assert.equal(await frame.locator('.styles button').count(), data.styles.length)
    await frame.locator(rtl ? 'main[dir=rtl]' : 'main[dir=ltr]').waitFor()
    await frame.locator('.styles img').evaluateAll((list) => Promise.all(list.map((el) => el.decode())))
    assert.ok(await card.evaluate((el) => el.scrollWidth <= el.clientWidth))
    const capture = async (name) => {
      if (process.env.SCREENSHOTS)
        await card.screenshot({ path: process.env.SCREENSHOTS + '/' + name + '.png' })
    }
    await capture(rtl ? 'gallery-ar' : 'gallery-en')
    const requests = () => page.evaluate(() => window.requests)
    await frame.locator('.styles button').nth(5).click()
    assert.equal((await requests()).length, 0)
    await frame.locator('.art').evaluate((img) => img.decode())
    if (rtl) await page.evaluate(() => window.deliverGallery())
    assert.equal(await frame.locator('.art').getAttribute('alt'), rtl ? 'نيون' : 'Neon')
    if (rtl) await capture('neon')
    await frame.locator('.primary').click()
    await frame.getByRole('status').waitFor()
    const [first] = await requests()
    assert.equal(first.method, rtl ? 'ui/message' : 'ui/update-model-context')
    assert.match(first.params.content[0].text, /styleId: neon/)
    await frame.locator('.back').click()
    const input = frame.locator('input')
    await input.setInputFiles({ name: 'bad.png', mimeType: 'image/png', buffer: Buffer.from('invalid') })
    await frame.getByRole('alert').waitFor()
    await input.setInputFiles('../assets/automation/styles/neon.png')
    await frame.locator('.art').waitFor()
    assert.equal((await requests()).length, 1)
    await frame.locator('.primary').click()
    await frame.getByRole('status').waitFor()
    const sent = await requests()
    if (rtl) assert.equal(sent.at(-1).params.content[1].type, 'image')
    else {
      assert.equal(sent[1].params.name, 'stage_style_image')
      assert.match(sent.at(-1).params.content[0].text, /test-digest/)
    }
    assert.deepEqual(errors, [])
    await page.close()
    console.log(rtl ? 'RTL selection and image passed' : 'LTR context and staging passed')
  }
} finally {
  await browser.close()
}
