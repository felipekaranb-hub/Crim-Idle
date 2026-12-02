interface Props {
  valor: number
  max: number
  cor: string
  rotulo: string
}

export function Barra({ valor, max, cor, rotulo }: Props) {
  const pct = max > 0 ? Math.min(100, Math.max(0, (valor / max) * 100)) : 0
  return (
    <div
      className="h-2.5 w-full overflow-hidden rounded-full bg-muro"
      role="progressbar"
      aria-label={rotulo}
      aria-valuenow={Math.floor(valor)}
      aria-valuemin={0}
      aria-valuemax={max}
    >
      <div className={`h-full rounded-full ${cor} transition-[width] duration-500`} style={{ width: `${pct}%` }} />
    </div>
  )
}
