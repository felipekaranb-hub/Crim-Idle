import { useEffect } from 'react'
import { BottomNav } from './components/BottomNav'
import { CurrencyBar } from './components/CurrencyBar'
import { syncServerTime } from './game/serverTime'
import { useGame } from './game/store'
import type { Tab } from './game/types'
import { Placeholder } from './screens/Placeholder'

const screens: Record<Tab, { title: string; milestone: string; description: string }> = {
  golpes: {
    title: 'Golpes',
    milestone: 'M1',
    description: 'Do roubo de velhinha ao carro-forte. Requisitos de nível e atributo, disposição e cadeia.',
  },
  negocios: {
    title: 'Negócios',
    milestone: 'M2',
    description: 'Gatonet, Desmanche, Banca... produção idle, cofre de 8 h e animações AFK.',
  },
  bando: {
    title: 'Bando',
    milestone: 'M3',
    description: 'Gacha de bando com fichas, gerentes e escalação para golpes.',
  },
  gangue: {
    title: 'Gangue',
    milestone: 'M4',
    description: 'Crie ou entre numa gangue, chame o bonde e parta pra cima nos espaços públicos.',
  },
  perfil: {
    title: 'Perfil',
    milestone: 'M0/M1',
    description: 'Nível, XP, atributos, disposição e calor.',
  },
}

export default function App() {
  const tab = useGame((s) => s.tab)

  useEffect(() => {
    void syncServerTime()
  }, [])

  return (
    <div className="mx-auto flex min-h-full max-w-md flex-col bg-asfalto">
      <CurrencyBar />
      <main className="flex flex-1 flex-col">
        <Placeholder {...screens[tab]} />
      </main>
      <BottomNav />
    </div>
  )
}
