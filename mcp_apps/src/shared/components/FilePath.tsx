import './FilePath.css'
import { RevealButton } from './RevealButton'
import { useState } from 'react'
import type { Labels } from '../../core/localization/labels'

type Props = { label: string; path: string; t: Labels; reveal?: () => Promise<void> }
export function FilePath({ label, path, t, reveal }: Props) {
  const [state, set] = useState<'copy' | 'copied' | 'manual'>('copy')
  async function copy() {
    try {
      await navigator.clipboard.writeText(path)
      set('copied')
    } catch {
      set('manual')
    }
  }
  return (
    <div className="file">
      <div className="row">
        <strong>{label}</strong>
        <div className="row file-actions">
          {reveal && <RevealButton label={label} t={t} reveal={reveal} />}
          {state !== 'manual' && <button onClick={copy}>{t[state]}</button>}
        </div>
      </div>
      <input dir="ltr" aria-label={label} value={path} readOnly onFocus={(e) => e.target.select()} />
    </div>
  )
}
