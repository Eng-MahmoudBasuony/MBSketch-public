import type { Review } from '../../core/contracts/quality'
import { quality } from '../../core/localization/quality'
type Props = { rtl: boolean; value: NonNullable<Review['verification']> }
export function Verification({ rtl, value }: Props) {
  const { t, codes } = quality(rtl)
  const statuses = {
    clear: t('No warnings', 'بدون تحذيرات'),
    warnings: t('Warnings', 'تحذيرات'),
    partial: t('Incomplete', 'غير مكتمل'),
  }
  return (
    <details open={value.status !== 'clear'}>
      <summary>
        {t('Export checks', 'فحص التصدير')} · {statuses[value.status]}
      </summary>
      <p>
        {t('Decoded frames', 'اللقطات المفكوكة')}{' '}
        <bdi>
          {value.decodedFrames}/{value.expectedFrames}
        </bdi>{' '}
        · {t('Compared', 'تمت مقارنة')} {value.comparedFrames} ·{' '}
        {t('Audio clips checked', 'المقاطع الصوتية المفحوصة')} {value.checkedClips}
      </p>
      {value.reason && <p>{codes.get(value.reason) ?? value.reason}</p>}
      <ul>
        {value.issues.map(({ code, seconds }, i) => (
          <li key={i}>
            {codes.get(code) ?? code}
            {seconds != null && ' · ' + seconds.toFixed(2) + ' ' + t('s', 'ث')}
          </li>
        ))}
      </ul>
    </details>
  )
}
