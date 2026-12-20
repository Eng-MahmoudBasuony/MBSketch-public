import type { App } from '@modelcontextprotocol/ext-apps'
import type { Decision } from '../contracts/quality'

// A failed follow-up must never replay a successful document edit.
export async function reinspect(app: App, result: Decision, rtl: boolean): Promise<Decision> {
  if (result.status !== 'applied') return result
  const caps = app.getHostCapabilities()
  const context = JSON.stringify({ proposalId: result.proposalId, reviewRequired: true })
  const prompt = rtl
    ? 'راجع صور النسخة المعدلة باستخدام get_review_frames، وسجّل الملاحظات عبر submit_visual_review واعرض get_quality_report. لا تطبق تعديلات إضافية ولا تصدّر.'
    : 'Inspect the revised get_review_frames images, submit_visual_review and show get_quality_report. Do not apply further edits or export.'
  if (caps?.message) {
    try {
      const reply = await app.sendMessage({
        role: 'user',
        content: [{ type: 'text', text: prompt + ' ' + context }],
      })
      if (!reply.isError) return { ...result, followUp: 'requested' }
    } catch {
      // The host may decline a new turn after the edit was committed.
    }
  }
  if (caps?.updateModelContext) {
    try {
      await app.updateModelContext({ content: [{ type: 'text', text: context }] })
      return { ...result, followUp: 'context' }
    } catch {
      // Keep the new proposal ID available to hosts without a context channel.
    }
  }
  return { ...result, followUp: 'manual' }
}
