import wordmark from '../../../../assets/startup/logo-rounded.png'

export function AppHeader({ title }: { title: string }) {
  return (
    <header className="row">
      <img src={wordmark} alt="MBSketch" width="110" height="36" />
      <span>{title}</span>
    </header>
  )
}
