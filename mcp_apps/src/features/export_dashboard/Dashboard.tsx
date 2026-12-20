import type { Files } from '../../core/contracts/export'
import { AppHeader } from '../../shared/components/AppHeader'
import { ConfirmAction } from '../../shared/components/ConfirmAction'
import type { View } from '../../core/bridge/monitor'
import { labels } from '../../core/localization/labels'
import { FilePath } from '../../shared/components/FilePath'
import { Progress } from '../../shared/components/Progress'

type Props = View & {
  rtl: boolean
  cancel: () => void
  retry?: () => void
  reveal?: (file: keyof Files) => Promise<void>
}
export function Dashboard({ rtl, data, files, error, busy, cancel, retry, reveal, staticOnly }: Props) {
  const t = labels(rtl)
  const status = busy ? 'cancelling' : data?.status
  const seconds = Math.round(data?.duration ?? 0)
  const time = Math.floor(seconds / 60) + ':' + String(seconds % 60).padStart(2, '0')
  return (
    <main dir={rtl ? 'rtl' : 'ltr'} lang={rtl ? 'ar' : 'en'}>
      <AppHeader title={t.export} />
      {data && (
        <>
          <h1>{data.title}</h1>
          <div className="spec" dir="ltr">
            <b>MP4</b>
            <span>
              {data.width} × {data.height}
            </span>
            <span>{+data.fps.toFixed(2)} fps</span>
            <time aria-label={t.duration}>{time}</time>
          </div>
          <div className="row state">
            <strong role="status">{t[status ?? 'waiting']}</strong>
            <output dir="ltr">{data.percent}%</output>
          </div>
          <Progress label={t.export} value={data.percent} />
        </>
      )}
      {error && (
        <div role="alert">
          {t[error]} {retry && <button onClick={retry}>{t.retry}</button>}
        </div>
      )}
      {!error && !data && <p role="status">{t.waiting}</p>}
      {staticOnly && !files && <p>{t.staticOnly}</p>}
      {!error && !staticOnly && status === 'running' && (
        <ConfirmAction label={t.cancel} confirm={t.confirm} dismiss={t.keep} onConfirm={cancel} />
      )}
      {files && (
        <section aria-label={t.files}>
          {(['video', 'project', 'script'] as const).map((key) => (
            <FilePath
              key={key}
              label={t[key]}
              path={files[key]}
              t={t}
              reveal={reveal ? () => reveal(key) : undefined}
            />
          ))}
        </section>
      )}
    </main>
  )
}
