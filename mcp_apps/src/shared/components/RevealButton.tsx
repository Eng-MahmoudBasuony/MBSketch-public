import { useState } from 'react'
import type { Labels } from '../../core/localization/labels'

type Props = { label: string; t: Labels; reveal: () => Promise<void> }

export function RevealButton({ label, t, reveal }: Props) {
  const title = /Mac/i.test(navigator.platform)
    ? t.finder
    : /Win/i.test(navigator.platform)
      ? t.explorer
      : t.folder
  const [state, setState] = useState<'idle' | 'busy' | 'failed'>('idle')
  async function open() {
    if (state === 'busy') return
    setState('busy')
    try {
      await reveal()
      setState('idle')
    } catch {
      setState('failed')
    }
  }
  return (
    <>
      <button
        className="reveal"
        disabled={state === 'busy'}
        aria-label={title + ' — ' + label}
        onClick={open}
      >
        <svg
          width="16"
          height="16"
          viewBox="0 0 24 24"
          fill="none"
          stroke="currentColor"
          strokeWidth="1.8"
          strokeLinejoin="round"
          aria-hidden="true"
        >
          <path d="M3 5a1 1 0 0 1 1-1h6l3 3h7a1 1 0 0 1 1 1v10a2 2 0 0 1-2 2H5a2 2 0 0 1-2-2Z" />
          <path d="M3 10h18" />
        </svg>
        {state === 'busy' ? t.opening : title}
      </button>
      {state === 'failed' && <span role="alert">{t.revealError}</span>}
    </>
  )
}
