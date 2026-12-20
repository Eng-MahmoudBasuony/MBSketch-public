import { useState } from 'react'
import type { Decision, Review, Compare } from '../../core/contracts/quality'
import { quality } from '../../core/localization/quality'
import { AppHeader } from '../../shared/components/AppHeader'
import { ReviewNotes } from './ReviewNotes'
import { Comparison } from './Comparison'
import { Verification } from './Verification'
import './quality.css'

type Props = {
  rtl: boolean
  review?: Review
  failed: boolean
  compare?: Compare
  canRequestReview?: boolean
  decide?: (r: Review, accept: boolean, rtl: boolean) => Promise<Decision>
}
export function QualityCard({ rtl, review, failed, decide, compare, canRequestReview }: Props) {
  const { t, statuses } = quality(rtl)
  const [busy, setBusy] = useState(false)
  const [receipt, setReceipt] = useState<Decision>()
  const [error, setError] = useState(false)
  const status = receipt?.status ?? review?.status
  const counts = review?.technical.counts
  const [seen, setSeen] = useState(new Set([0]))
  const complete = seen.size === review?.changes?.length
  async function choose(accept: boolean) {
    if (!review || !decide || busy || receipt || (accept && !complete)) return
    setBusy(true)
    setError(false)
    try {
      setReceipt(await decide(review, accept, rtl))
    } catch {
      setError(true)
    } finally {
      setBusy(false)
    }
  }
  return (
    <main dir={rtl ? 'rtl' : 'ltr'} className="qa">
      <AppHeader title={t('Quality review', 'مراجعة الجودة')} />
      {!review || !status || !counts ? (
        <p role="status">
          {failed
            ? t('Review unavailable. Request a new report.', 'تعذر تحميل المراجعة. اطلب تقريرًا جديدًا.')
            : t('Loading report…', 'جارٍ تحميل التقرير…')}
        </p>
      ) : (
        <>
          <h1 aria-live="polite">{statuses[status]}</h1>
          <p>
            {t('Frames reviewed', 'اللقطات المراجعة')} · {review.reviewedFrames}
            {!!review.overviewRemaining &&
              ' · ' + t('Remaining in overview', 'المتبقي من العينة') + ' ' + review.overviewRemaining}
          </p>
          <div className="qa-counts">
            {[
              [t('Layout', 'التكوين'), counts.composition],
              [t('Timing', 'التوقيت'), counts.timing],
              [t('Hand', 'القلم'), counts.hand],
              [t('Visual', 'بصري'), review.visual.length],
            ].map(([label, total]) => (
              <div key={label}>
                <b>{total}</b>
                {label}
              </div>
            ))}
          </div>
          {review.technical.status === 'partial' && (
            <p>{t('Some layers could not be tracked.', 'تعذّر تتبّع بعض الطبقات.')}</p>
          )}
          {review.verification && <Verification value={review.verification} rtl={rtl} />}
          {review.before && review.after && (
            <Comparison
              review={review}
              rtl={rtl}
              onViewed={(index) => setSeen((old) => new Set(old).add(index))}
              compare={status === 'prepared' && !busy ? compare : undefined}
            />
          )}
          <ReviewNotes rtl={rtl} review={review} />
          {status === 'prepared' && review.fixId && (
            <>
              <p>
                {t('Proposed changes', 'التعديلات المقترحة')} · {review.changes?.length ?? 0}
              </p>
              {decide && review.before && review.after ? (
                <>
                  {!complete && (
                    <p role="status">
                      {t('Open each comparison before applying.', 'افتح كل مقارنة قبل تطبيق التعديلات.')}{' '}
                      <bdi>
                        {seen.size}/{review.changes?.length}
                      </bdi>
                    </p>
                  )}
                  <footer>
                    <button
                      disabled={busy || !complete}
                      className="qa-accept"
                      onClick={() => choose(true)}
                    >
                      {canRequestReview
                        ? t('Apply and request review', 'تطبيق وطلب إعادة المراجعة')
                        : t('Apply changes', 'تطبيق التعديلات')}
                    </button>
                    <button disabled={busy} onClick={() => choose(false)}>
                      {t('Keep original', 'الاحتفاظ بالأصل')}
                    </button>
                  </footer>
                </>
              ) : (
                <p>{t('Review and decide in chat.', 'راجع التعديلات واختر من المحادثة.')}</p>
              )}
            </>
          )}
          {error && (
            <p role="alert">
              {t('Could not confirm. Refresh the report.', 'تعذّر التأكيد. حدّث التقرير.')}
            </p>
          )}
          {receipt?.status === 'applied' && (
            <div role="status">
              {receipt.followUp === 'requested'
                ? t('Review requested for this version.', 'تم طلب مراجعة النسخة المعدّلة.')
                : t('Ask the assistant to review this version before export.', 'اطلب من المساعد مراجعة النسخة دي قبل التصدير.')}
              {receipt.followUp === 'manual' && <details><summary>{t('Proposal ID','معرّف النسخة')}</summary><bdi>{receipt.proposalId}</bdi></details>}
            </div>
          )}
        </>
      )}
    </main>
  )
}
