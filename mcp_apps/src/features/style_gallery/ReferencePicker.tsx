import { useRef, useState } from 'react'
import type { GalleryLabels } from '../../core/localization/gallery'
import { previewFile } from '../../core/bridge/reference'
import type { Choice } from '../../core/contracts/gallery'

type Props = {
  t: GalleryLabels
  select: (choice: Choice) => void
  replace?: boolean
  onLoading?: (busy: boolean) => void
}
export function ReferencePicker({ t, select, replace, onLoading }: Props) {
  const input = useRef<HTMLInputElement>(null)
  const [state, set] = useState<'ready' | 'loading' | 'invalid'>('ready')
  async function load(file?: File) {
    if (!file) return
    onLoading?.(true)
    set('loading')
    try {
      const reference = await previewFile(file)
      set('ready')
      select({ reference })
    } catch {
      set('invalid')
    } finally {
      onLoading?.(false)
    }
  }
  return (
    <>
      <input
        ref={input}
        type="file"
        hidden
        accept="image/png,image/jpeg"
        onChange={(event) => {
          void load(event.target.files?.[0])
          event.target.value = ''
        }}
      />
      <button className="upload" disabled={state === 'loading'} onClick={() => input.current?.click()}>
        <svg
          viewBox="0 0 24 24"
          width="23"
          height="23"
          fill="none"
          stroke="currentColor"
          strokeWidth="1.7"
          strokeLinejoin="round"
          aria-hidden="true"
        >
          <path d="M12 16V3m-5 5 5-5 5 5M4 14v5q0 2 2 2h12q2 0 2-2v-5" />
        </svg>
        <span>
          {replace ? t.change : t.custom}
          <small>{t.limits}</small>
        </span>
      </button>
      {state === 'invalid' && <p role="alert">{t.invalid}</p>}
    </>
  )
}
