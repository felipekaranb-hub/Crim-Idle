import { BottomNav } from './components/BottomNav'
import { CurrencyBar } from './components/CurrencyBar'
import { sair } from './game/conta'
import { useGame } from './game/store'
import type { Tab } from './game/types'
import { useSessao } from './hooks/useSessao'
import { EnquantoFora } from './components/EnquantoFora'
import { Golpes } from './screens/Golpes'
import { Negocios } from './screens/Negocios'
import { Login } from './screens/Login'
import { Perfil } from './screens/Perfil'
import { Placeholder } from './screens/Placeholder'

const screens: Record<Exclude<Tab, 'golpes' | 'perfil' | 'negocios'>, { title: string; milestone: string; description: string }> = {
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
  const resumo = useGame((s) => s.resumo)
  const setResumo = useGame((s) => s.setResumo)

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
        ) : tab === 'golpes' ? (
          <Golpes />
        ) : tab === 'negocios' ? (
          <Negocios />
        ) : (
          <Placeholder {...screens[tab]} />
        )}
      </main>
      <BottomNav />
      {resumo && <EnquantoFora onFechar={() => setResumo(false)} />}
    </div>
  )
}
