import { BottomNav } from './components/BottomNav'
import { CurrencyBar } from './components/CurrencyBar'
import { sair } from './game/conta'
import { useGame } from './game/store'
import type { Tab } from './game/types'
import { useSessao } from './hooks/useSessao'
import { Login } from './screens/Login'
import { Perfil } from './screens/Perfil'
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
    milestone: 'M0',
    description: 'Nível, XP, atributos, disposição e calor.',
  },
}

function Carregando() {
  return (
    <div className="flex min-h-full items-center justify-center bg-asfalto text-sm text-zinc-500">
      Carregando a quebrada...
    </div>
  )
}

function ErroCarregar({ erro }: { erro: string }) {
  return (
    <section className="flex flex-1 flex-col gap-3 p-4">
      <p role="alert" className="rounded-xl border border-sirene/40 bg-sirene/10 p-4 text-sm text-sirene">
        {erro}
      </p>
      <button
        type="button"
        onClick={() => window.location.reload()}
        className="rounded-lg bg-muro py-3 text-sm font-semibold"
      >
        Tentar de novo
      </button>
      <button type="button" onClick={() => void sair()} className="py-2 text-sm text-zinc-400">
        Sair
      </button>
    </section>
  )
}

function AvisoDev() {
  return (
    <p className="border-b border-muro bg-concreto px-3 py-1 text-center text-[11px] text-zinc-500">
      Modo dev: backend não configurado
    </p>
  )
}

export default function App() {
  useSessao()
  const tab = useGame((s) => s.tab)
  const sessao = useGame((s) => s.sessao)
  const profile = useGame((s) => s.profile)
  const erro = useGame((s) => s.erro)

  if (sessao === 'carregando') return <Carregando />
  if (sessao === 'deslogado') return <Login />

  return (
    <div className="mx-auto flex min-h-full max-w-md flex-col bg-asfalto">
      <CurrencyBar />
      {sessao === 'dev' && <AvisoDev />}
      <main className="flex flex-1 flex-col">
        {!profile && erro ? (
          <ErroCarregar erro={erro} />
        ) : tab === 'perfil' ? (
          <Perfil />
        ) : (
          <Placeholder {...screens[tab]} />
        )}
      </main>
      <BottomNav />
    </div>
  )
}
