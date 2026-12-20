import { useState } from 'react'
type Props = { label: string; confirm: string; dismiss: string; onConfirm: () => void }

export function ConfirmAction({ label, confirm, dismiss, onConfirm }: Props) {
  const [asked, setAsked] = useState(false)
  if (!asked)
    return (
      <footer>
        <button onClick={() => setAsked(true)}>{label}</button>
      </footer>
    )
  return (
    <footer>
      <button onClick={() => setAsked(false)}>{dismiss}</button>
      <button className="danger" onClick={onConfirm}>
        {confirm}
      </button>
    </footer>
  )
}
