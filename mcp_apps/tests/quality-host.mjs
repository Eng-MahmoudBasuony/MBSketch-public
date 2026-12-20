import { sandbox } from './sandbox.mjs'
import { chromium } from 'playwright-core'
import { readFileSync } from 'node:fs'
import assert from 'node:assert/strict'
const html = readFileSync('dist/quality-review.html', 'utf8')
const png = readFileSync('../assets/startup/logo-rounded.png').toString('base64')
const data = {
  technical: {
    status: 'warnings',
    counts: { composition: 1, timing: 0, hand: 0 },
    issues: [{ scene: 1, layer: 2, code: 'textOverlap', seconds: 4 }],
  },
  status: 'prepared',
  proposalId: 'video',
  fixId: 'draft',
  visual: [{ scene: 1, layer: 2, code: 'spacing', reason: '<script>unsafe</script>', seconds: 4 }],
  reviewedFrames: 12,
  changes: ['moveLabel', 'widenFocus'].map((action) => ({
    action,
    scene: 1,
    layer: 2,
    seconds: 4,
    code: 'spacing',
  })),
  verification: {
    status: 'warnings',
    issues: [{ code: 'audioMismatch', seconds: 2.5 }],
    checkedClips: 2,
    comparedFrames: 5,
    expectedFrames: 170,
    decodedFrames: 170,
  },
  before: png,
  after: png,
}
const capture = process.env.QUALITY_REPORT
  ? JSON.parse(readFileSync(process.env.QUALITY_REPORT, 'utf8'))
  : undefined
const browser = await chromium.launch({ channel: 'chrome', headless: true })
try {
  for (const scenario of capture ? ['ar', 'en'] : ['ar', 'en', 'stale']) {
    const rtl = scenario === 'ar'
    const stale = scenario === 'stale'
    const { page, errors } = await sandbox(browser, capture ? 860 : rtl ? 540 : 350, 1)
    await page.evaluate(
      ({ html, data, rtl, stale }) => {
        const frame = document.querySelector('iframe')
        window.calls = []
        const post = (msg) => frame.contentWindow.postMessage({ jsonrpc: '2.0', ...msg }, '*')
        const notify = (name, params) => post({ method: 'ui/notifications/' + name, params })
        window.addEventListener('message', ({ data: msg, source }) => {
          if (source !== frame.contentWindow) return
          const { method, id, params } = msg
          const reply = (result) => post({ id, result })
          if (method === 'ui/initialize') {
            reply({
              protocolVersion: params.protocolVersion,
              hostInfo: { name: 'Test', version: '1' },
              hostCapabilities: { serverTools: {}, ...(rtl ? { message: { text: {} } } : {}) },
              hostContext: { locale: rtl ? 'ar-EG' : 'en', theme: rtl ? 'dark' : 'light' },
            })
          }
          if (method === 'ui/notifications/initialized') {
            notify('tool-input', { arguments: { proposalId: data.proposalId } })
            notify('tool-result', rtl ? {
              structuredContent: { proposalId: data.proposalId, operation: 'create_video', status: 'applied' },
              _meta: { 'mbsketch/review': data }, content: []
            } : { structuredContent: data, content: [] })
          }
          if (method === 'ui/message') { window.calls.push(params); return reply({}) }
          if (method === 'tools/call') {
            window.calls.push(params)
            if (stale) return reply({ isError: true, content: [{ type: 'text', text: 'STALE_FIX' }] })
            if (params.name === 'compare_video_fixes') {
              reply({
                structuredContent: params.arguments,
                content: [data.before, data.after].map((data) => ({
                  type: 'image',
                  data,
                  mimeType: 'image/png',
                })),
              })
              return
            }
            reply({
              content: [],
              structuredContent: {
                status: rtl ? 'applied' : 'rejected',
                proposalId: rtl ? 'new' : 'video',
              },
            })
          }
        })
        frame.srcdoc = html
      },
      { html, data: capture?.structuredContent ?? capture ?? data, rtl, stale },
    )
    const frame = page.frameLocator('iframe')
    const card = frame.locator('main')
    if (capture) {
      await card.locator('h1').waitFor()
      await card.locator('img').evaluateAll((nodes) => Promise.all(nodes.map((node) => node.decode())))
      assert.deepEqual(errors, [])
      await card.screenshot({
        path: process.env.SCREENSHOTS + '/quality-' + (rtl ? 'ar' : 'en') + '.png',
      })
      await page.close()
      continue
    }
    await frame.locator('footer').waitFor()
    assert.equal(await card.getAttribute('dir'), rtl ? 'rtl' : 'ltr')
    assert.equal(await card.locator('img').count(), 3)
    assert.equal(await card.evaluate((el) => el.scrollWidth <= el.clientWidth), true)
    await frame.getByText('<script>unsafe</script>').waitFor()
    assert.deepEqual(await page.evaluate(() => window.calls), [])
    await frame.getByText(rtl ? 'الصوت غير متطابق' : 'Audio mismatch', { exact: false }).waitFor()
    assert(await card.locator('.qa-accept').isDisabled())
    assert(await card.locator('footer button').last().isEnabled())
    const second = frame.getByRole('button', { name: rtl ? /توسيع الكادر/ : /Widen frame/ })
    await second.click()
    if (stale) {
      await frame.getByText(/Review expired/).waitFor()
      assert.equal(await card.locator('button:enabled').count(), 0)
      assert.deepEqual(errors, [])
      await page.close()
      continue
    }
    await frame
      .locator('section button[aria-pressed="true"]')
      .filter({ hasText: rtl ? /توسيع الكادر/ : /Widen frame/ })
      .waitFor()
    await frame.getByRole('button', { name: rtl ? 'تطبيق وطلب إعادة المراجعة' : 'Keep original' }).click()
    await frame.getByText(rtl ? 'تم تطبيق التعديلات' : 'Original kept').waitFor()
    const [comparison, call, followUp] = await page.evaluate(() => window.calls)
    if (rtl) assert.match(followUp.content[0].text, /get_review_frames.*"new"/)
    else assert.equal(followUp, undefined)
    assert.equal(comparison.name, 'compare_video_fixes')
    assert.deepEqual(comparison.arguments, { proposalId: 'video', fixId: 'draft', index: 1 })
    assert.equal(call.name, 'apply_video_fixes')
    assert.deepEqual(call.arguments, { proposalId: 'video', fixId: 'draft', accept: rtl })
    assert.equal(await card.locator('button:enabled').count(), 0)
    assert.deepEqual(errors, [])
    console.log(rtl ? 'Arabic quality acceptance passed' : 'English quality rejection passed')
    await page.close()
  }
} finally {
  await browser.close()
}
