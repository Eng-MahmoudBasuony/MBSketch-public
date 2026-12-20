import { thumbnail, type Choice, type Style } from '../../core/contracts/gallery'

type Props = {
  items: Style[]
  rtl: boolean
  title: string
  hint?: string
  select: (choice: Choice) => void
}
export function StyleGrid({ items, rtl, title, hint, select }: Props) {
  if (!items.length) return null
  return (
    <section aria-label={title}>
      <h2>{title}</h2>
      {hint && <p>{hint}</p>}
      <div className="styles">
        {items.map((style) => (
          <button key={style.styleId} onClick={() => select({ style })}>
            <img src={thumbnail(style)} alt="" />
            <span className="caption">
              <small>{String(style.number).padStart(2, '0')}</small>
              {rtl ? style.ar : style.title}
            </span>
          </button>
        ))}
      </div>
    </section>
  )
}
