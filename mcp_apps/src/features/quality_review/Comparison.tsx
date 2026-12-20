import { useState } from 'react'
import type { Review, Compare, Pair } from '../../core/contracts/quality'
import { quality } from '../../core/localization/quality'

type Props = { review: Review; rtl: boolean; compare?: Compare; onViewed: (index: number) => void }
export function Comparison({ review, rtl, compare, onViewed }: Props) {
  const { t, codes } = quality(rtl)
  const [images, setImages] = useState<Pair>([review.before!, review.after!])
  const [selected, setSelected] = useState(0)
  const [loading, setLoading] = useState(false)
  const [error, setError] = useState(false)
  const changes = review.changes ?? []
  async function show(index: number) {
    if (!compare || loading) return
    setLoading(true)
    setError(false)
    try {
      setImages(await compare(review, index))
      setSelected(index)
      onViewed(index)
    } catch {
      setError(true)
    } finally {
      setLoading(false)
    }
  }
  return (
    <section aria-busy={loading}>
      {changes.map(({ action, scene, seconds, layer }, i) => (
        <button
          key={i}
          disabled={!compare || loading || i === selected}
          aria-pressed={i === selected}
          onClick={() => show(i)}
        >
          {i + 1}. {codes.get(action) ?? action} · {t('Scene', 'مشهد')} {scene} · {t('Layer', 'طبقة')}{' '}
          {layer} · {seconds.toFixed(2)} {t('s', 'ث')}
        </button>
      ))}
      {error && <p role="alert">{t('Could not load this comparison.', 'تعذر تحميل المقارنة.')}</p>}
      <div className="qa-pair">
        {images.map((image, i) => {
          const title = i ? t('Proposed', 'المقترح') : t('Original', 'الأصل')
          return (
            <figure key={title}>
              <figcaption>{title}</figcaption>
              <img src={'data:image/png;base64,' + image} alt={title} />
            </figure>
          )
        })}
      </div>
    </section>
  )
}
