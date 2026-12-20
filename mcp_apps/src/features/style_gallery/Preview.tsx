import { useState } from 'react'
import type { Choice } from '../../core/contracts/gallery'
import { thumbnail } from '../../core/contracts/gallery'
import type { Submit, Outcome } from '../../core/bridge/selection'
import { galleryLabels } from '../../core/localization/gallery'
import { ReferencePicker } from './ReferencePicker'

type Props = {
  choice: Choice
  rtl: boolean
  submit: Submit
  back: () => void
  change: (choice: Choice) => void
}
export function Preview({ choice, rtl, submit, back, change }: Props) {
  const t = galleryLabels(rtl)
  const [status, set] = useState<Outcome | 'failed' | 'sending'>()
  const [replacing, replace] = useState(false)
  const busy = status === 'sending'
  const style = 'style' in choice ? choice.style : undefined
  const title = style ? (rtl ? style.ar : style.title) : t.custom
  const src =
    'style' in choice
      ? thumbnail(choice.style)
      : 'data:' + choice.reference.mimeType + ';base64,' + choice.reference.data
  async function confirm() {
    if (busy || replacing) return
    set('sending')
    try {
      set(await submit(choice, rtl))
    } catch {
      set('failed')
    }
  }
  return (
    <section className="preview">
      <button className="back" onClick={back} disabled={busy}>
        {rtl ? '→' : '←'} {t.back}
      </button>
      <img className="art" src={src} alt={title} />
      <div className="row">
        <h2>
          {style && String(style.number).padStart(2, '0') + ' · '}
          {title}
        </h2>
        {style && (
          <div className="swatches" dir="ltr">
            {style.palette.map((color) => (
              <span key={color} title={color} style={{ background: color }} />
            ))}
          </div>
        )}
      </div>
      {style?.sample === 'bundled_ftp_image' && <p>{t.hint}</p>}
      {!style && !status && (
        <>
          <p>{t.private}</p>
          <ReferencePicker t={t} replace onLoading={replace} select={change} />
        </>
      )}
      {status && !busy && <p role={status === 'failed' ? 'alert' : 'status'}>{t[status]}</p>}
      {(!status || status === 'failed' || busy) && (
        <button className="primary" disabled={busy || replacing} onClick={confirm}>
          {busy ? t.sending : style ? t.send : t.sendImage}
        </button>
      )}
    </section>
  )
}
