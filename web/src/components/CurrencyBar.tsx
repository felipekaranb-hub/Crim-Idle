import { useGame } from '../game/store'
import type { Currency } from '../game/types'
import { formatGrana } from '../lib/format'

const items: { key: Currency; label: string; color: string }[] = [
  { key: 'suja', label: 'Suja', color: 'text-suja' },
  { key: 'limpa', label: 'Limpa', color: 'text-limpa' },
  { key: 'ficha', label: 'Fichas', color: 'text-ficha' },
  { key: 'diamante', label: 'Diamantes', color: 'text-diamante' },
]

export function CurrencyBar() {
  const wallet = useGame((s) => s.wallet)
  return (
    <header className="sticky top-0 z-10 grid grid-cols-4 gap-1 border-b border-muro bg-concreto/95 px-2 py-2 pt-[max(0.5rem,env(safe-area-inset-top))] backdrop-blur">
      {items.map((i) => (
        <div key={i.key} className="flex flex-col items-center leading-tight">
          <span className="text-[10px] uppercase tracking-wide text-zinc-400">{i.label}</span>
          <span className={`text-sm font-bold tabular-nums ${i.color}`}>
            {formatGrana(wallet[i.key])}
          </span>
        </div>
      ))}
    </header>
  )
}
