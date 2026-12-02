const suffixes = ['', 'mil', 'mi', 'bi', 'tri', 'qua', 'qui']

/** 1.234 -> "1,2 mil"; 3.400.000 -> "3,4 mi" */
export function formatGrana(value: number): string {
  if (Math.abs(value) < 1000) return Math.floor(value).toLocaleString('pt-BR')
  const tier = Math.min(Math.floor(Math.log10(Math.abs(value)) / 3), suffixes.length - 1)
  const scaled = value / 10 ** (tier * 3)
  return `${scaled.toLocaleString('pt-BR', { maximumFractionDigits: 1 })} ${suffixes[tier]}`
}

/** 95_000 -> "1:35"; 3_725_000 -> "1:02:05" */
export function formatarTempo(ms: number): string {
  const total = Math.max(0, Math.ceil(ms / 1000))
  const h = Math.floor(total / 3600)
  const m = Math.floor((total % 3600) / 60)
  const s = String(total % 60).padStart(2, '0')
  return h > 0 ? `${h}:${String(m).padStart(2, '0')}:${s}` : `${m}:${s}`
}

/** 0.8333 -> "83%" */
export function formatarChance(chance: number): string {
  return `${Math.round(chance * 100)}%`
}

/** Faixa de grana compacta: (2200, 3800) -> "2,2–3,8 mil"; (20, 40) -> "20–40" */
export function formatFaixa(min: number, max: number): string {
  const a = formatGrana(min)
  const b = formatGrana(max)
  const [na, sa] = a.split(' ')
  const [nb, sb] = b.split(' ')
  return sa && sa === sb ? `${na}–${nb} ${sb}` : `${a}–${b}`
}
