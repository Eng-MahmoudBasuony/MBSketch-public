import type { Review } from '../../core/contracts/quality'
import { quality } from '../../core/localization/quality'
export function ReviewNotes({ rtl, review }: { rtl: boolean; review: Review }) {
  const { t, codes } = quality(rtl)
  const issues = [...review.visual, ...review.technical.issues]
  if (!issues.length) return null
  return (
    <details open={issues.length <= 3}>
      <summary>
        {t('Review notes', 'ملاحظات المراجعة')} · {issues.length + (review.technical.omitted ?? 0)}
      </summary>
      <ul>
        {issues.map((issue, i) => (
          <li key={i}>
            <small>
              {t('Scene', 'مشهد')} {issue.scene} · {issue.seconds.toFixed(2)} {t('s', 'ث')}
              {issue.layer && ' · ' + t('Layer', 'طبقة') + ' ' + issue.layer}
            </small>
            <div>
              <b>{codes.get(issue.code) ?? issue.code}</b> <bdi>{issue.reason}</bdi>
            </div>
          </li>
        ))}
      </ul>
      {!!review.technical.omitted && (
        <p>
          {t('Additional findings', 'ملاحظات إضافية')} · {review.technical.omitted}
        </p>
      )}
    </details>
  )
}
