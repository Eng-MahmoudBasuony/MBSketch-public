import type { App } from '@modelcontextprotocol/ext-apps'
import type { Choice } from '../contracts/gallery'
import { stage } from './reference'

export type Outcome = 'sent' | 'context' | 'manual'
export type Submit = (choice: Choice, rtl: boolean) => Promise<Outcome>
export function selection(app: App, signal: AbortSignal): Submit {
  return async (choice, rtl) => {
    signal.throwIfAborted()
    const caps = app.getHostCapabilities()
    const message = caps?.message
    const context = caps?.updateModelContext
    if (!message && !context) return 'manual'
    const text = async (value: string) => {
      const content = [{ type: 'text' as const, text: value }]
      signal.throwIfAborted()
      if (message) {
        const reply = await app.sendMessage({ role: 'user', content }, { signal })
        if (reply.isError) throw Error('Request declined')
        return 'sent' as const
      }
      await app.updateModelContext({ content }, { signal })
      return 'context' as const
    }
    if ('style' in choice) {
      const { styleId, number } = choice.style
      return text(
        (rtl ? 'اخترت استايل الرسم رقم ' : 'I chose drawing style ') +
          number +
          ' (styleId: ' +
          styleId +
          ').',
      )
    }
    const image = choice.reference
    const prompt = rtl
      ? 'استخدم الصورة دي كمرجع لأسلوب الرسم.'
      : 'Use this image as a drawing style reference.'
    if (message?.image) {
      const reply = await app.sendMessage(
        {
          role: 'user',
          content: [
            { type: 'text', text: prompt },
            { type: 'image', ...image },
          ],
        },
        { signal },
      )
      if (reply.isError) throw Error('Image declined')
      return 'sent'
    }
    if (!caps?.serverTools) return 'manual'
    const id = await stage(image, (part) => {
      signal.throwIfAborted()
      return app.callServerTool({ name: 'stage_style_image', arguments: part }, { signal })
    })
    return text(prompt + ' brand.references imageId: ' + id)
  }
}
