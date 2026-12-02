const suffixes = ['', 'mil', 'mi', 'bi', 'tri', 'qua', 'qui']

/** 1.234 -> "1,2 mil"; 3.400.000 -> "3,4 mi" */
export function formatGrana(value: number): string {
  if (Math.abs(value) < 1000) return Math.floor(value).toLocaleString('pt-BR')
  const tier = Math.min(Math.floor(Math.log10(Math.abs(value)) / 3), suffixes.length - 1)
  const scaled = value / 10 ** (tier * 3)
  return `${scaled.toLocaleString('pt-BR', { maximumFractionDigits: 1 })} ${suffixes[tier]}`
}
