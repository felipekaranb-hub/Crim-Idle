import { useGame } from '../game/store'
import type { Tab } from '../game/types'

const tabs: { key: Tab; label: string }[] = [
  { key: 'golpes', label: 'Golpes' },
  { key: 'negocios', label: 'Negócios' },
  { key: 'bando', label: 'Bando' },
  { key: 'gangue', label: 'Gangue' },
  { key: 'perfil', label: 'Perfil' },
]

export function BottomNav() {
  const tab = useGame((s) => s.tab)
  const setTab = useGame((s) => s.setTab)
  return (
    <nav className="sticky bottom-0 grid grid-cols-5 border-t border-muro bg-concreto pb-[env(safe-area-inset-bottom)]">
      {tabs.map((t) => (
        <button
          key={t.key}
          onClick={() => setTab(t.key)}
          className={`py-3 text-xs font-semibold ${
            tab === t.key ? 'text-suja' : 'text-zinc-400 active:text-zinc-200'
          }`}
        >
          {t.label}
        </button>
      ))}
    </nav>
  )
}
