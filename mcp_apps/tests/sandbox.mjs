export async function sandbox(browser, width, scale = 1) {
  const page = await browser.newPage({
    reducedMotion: 'reduce',
    viewport: { width: width, height: 1600 },
    deviceScaleFactor: scale,
  })
  page.setDefaultTimeout(6500)
  const errors = []
  page.on('pageerror', (e) => {
    console.error(e)
    errors.push(e)
  })
  await page.route('https://test.invalid/', (route) =>
    route.fulfill({
      contentType: 'text/html',
      body: '<style>body{margin:0}iframe{border:none;width:100%;height:1600px}</style><iframe sandbox="allow-scripts"></iframe>',
    }),
  )
  await page.goto('https://test.invalid/')
  page.on('request', (r) => errors.push(r.url()))
  return { page, errors }
}
