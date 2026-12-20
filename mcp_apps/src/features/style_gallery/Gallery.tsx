import { useState } from 'react'
import { AppHeader } from '../../shared/components/AppHeader'
import type { Choice, Style } from '../../core/contracts/gallery'
import type { Submit } from '../../core/bridge/selection'
import { galleryLabels } from '../../core/localization/gallery'
import { StyleGrid } from './StyleGrid'
import { ReferencePicker } from './ReferencePicker'
import { Preview } from './Preview'
import './gallery.css'

type Props = { items?: Style[] | null; rtl: boolean; submit: Submit }
export function Gallery({ items, rtl, submit }: Props) {
  const t = galleryLabels(rtl)
  const [choice, select] = useState<Choice>()
  return (
    <main className="gallery" dir={rtl ? 'rtl' : 'ltr'} lang={rtl ? 'ar' : 'en'}>
      <AppHeader title={t.title} />
      {items === null ? (
        <p role="alert">{t.unavailable}</p>
      ) : !items ? (
        <p role="status">{t.loading}</p>
      ) : choice ? (
        <Preview
          choice={choice}
          rtl={rtl}
          submit={submit}
          back={() => select(undefined)}
          change={select}
        />
      ) : (
        <>
          <h1>{t.heading}</h1>
          <p>{t.intro}</p>
          <StyleGrid
            items={items.filter((s) => s.sample === 'native_drawing')}
            rtl={rtl}
            title={t.native}
            select={select}
          />
          <StyleGrid
            items={items.filter((s) => s.sample === 'bundled_ftp_image')}
            rtl={rtl}
            title={t.reference}
            hint={t.hint}
            select={select}
          />
          <ReferencePicker t={t} select={select} />
        </>
      )}
    </main>
  )
}
