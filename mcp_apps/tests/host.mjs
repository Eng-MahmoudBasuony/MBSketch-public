import { sandbox } from './sandbox.mjs'
import { chromium } from 'playwright-core'
import { readFileSync } from 'node:fs'
import assert from 'node:assert/strict'

const html = readFileSync('dist/export-dashboard.html', 'utf8')
const fixture = {
  title: 'FTP',
  proposalId: 'fixture',
  width: 1920,
  height: 1080,
  fps: 30,
  duration: 76,
  status: 'running',
  percent: 62,
}
const sample = process.env.HISTORY ? JSON.parse(readFileSync(process.env.HISTORY, 'utf8')) : [fixture]
const data = sample.reduce((a, b) => (Math.abs(a.percent - 62) < Math.abs(b.percent - 62) ? a : b))
const files = process.env.RESULT
  ? JSON.parse(readFileSync(process.env.RESULT, 'utf8'))
  : { video: 'video.mp4', project: 'project.mbsketch', script: 'script.txt' }
const browser = await chromium.launch({ channel: 'chrome', headless: true })
try {
  for (const rtl of [true, false]) {
    const { page, errors } = await sandbox(browser, rtl ? 540 : 350, 2)
    await page.evaluate(
      ({ html, data, files, rtl }) => {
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
              hostCapabilities: { serverTools: {} },
              hostContext: { locale: rtl ? 'ar-EG' : 'en', theme: rtl ? 'dark' : 'light' },
            })
          }
          if (method === 'ui/notifications/initialized') {
            notify('tool-input', { arguments: { proposalId: data.proposalId } })
            notify('tool-result', { structuredContent: data, content: [] })
          }
          if (method === 'tools/call') {
            window.calls.push(params)
            if (params.name === 'reveal_export_file') {
              reply({ content: [], isError: params.arguments.file === 'script' })
              return
            }
            const cancelled = params.name === 'cancel_export'
            reply({
              content: [],
              structuredContent: {
                ...data,
                status: cancelled ? 'cancelled' : 'completed',
                percent: cancelled ? data.percent : 100,
                ...(params.name === 'get_export_result' ? files : {}),
              },
            })
          }
        })
        frame.srcdoc = html
      },
      { html, data, files, rtl },
    )
    const frame = page.frameLocator('iframe')
    const card = frame.locator('main')
    await frame.getByRole('progressbar').waitFor()
    assert.equal(await card.getAttribute('dir'), rtl ? 'rtl' : 'ltr')
    const logo = frame.getByRole('img', { name: 'MBSketch' })
    await logo.evaluate((img) => img.decode())
    const asset = readFileSync('../assets/startup/logo-rounded.png').toString('base64')
    assert.equal((await logo.getAttribute('src')) === 'data:image/png;base64,' + asset, true)
    const capture = async (name) => {
      if (process.env.SCREENSHOTS)
        await card.screenshot({ path: process.env.SCREENSHOTS + '/' + name + '.png' })
    }
    await capture(rtl ? 'arabic' : 'english')
    if (!rtl) {
      await frame.getByText('Cancel export', { exact: true }).click()
      await frame.getByText('Confirm cancellation').click()
      await frame.getByText('Export cancelled').waitFor()
    } else {
      await frame.locator('input').last().waitFor()
      assert.equal(await frame.locator('input').first().inputValue(), files.video)
      await capture('compact')
      await page.setViewportSize({ width: 760, height: 1600 })
      await capture('complete')
      const buttons = frame.getByRole('button', { name: /Finder|مستكشف الملفات|إظهار في المجلد/ })
      assert.equal(await buttons.count(), 3)
      for (const button of await buttons.all()) await button.click()
      await frame.getByRole('alert').waitFor()
      assert.equal(await frame.locator('input').first().inputValue(), files.video)
    }
    const calls = await page.evaluate(() => window.calls)
    if (rtl) {
      const reveals = calls.splice(2)
      assert.deepEqual(
        reveals.map((c) => c.arguments),
        ['video', 'project', 'script'].map((file) => ({ file, proposalId: data.proposalId })),
      )
    }
    assert.deepEqual(
      calls.map((c) => c.name),
      rtl ? ['get_export_status', 'get_export_result'] : ['cancel_export'],
    )
    for (const call of calls) assert.deepEqual(call.arguments, { proposalId: data.proposalId })
    assert.deepEqual(errors, [])
    console.log(rtl ? 'Arabic completion passed' : 'English cancellation passed')
    await page.close()
  }
} finally {
  await browser.close()
}
