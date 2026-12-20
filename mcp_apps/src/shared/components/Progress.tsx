export function Progress({ value, label }: { value: number; label: string }) {
  return (
    <div role="progressbar" aria-label={label} aria-valuenow={value}>
      <div style={{ width: value + '%' }} />
    </div>
  )
}
