import { create } from 'zustand'
import type {
  Evento,
  Fachada,
  GachaEstado,
  Golpe,
  Maestria,
  Marco,
  MeuNegocio,
  MeuPersonagem,
  MinhaFachada,
  Negocio,
  Personagem,
  Profile,
  Raridade,
  Sessao,
  Tab,
  Wallet,
} from './types'
import type { Jogador } from './conta'

interface GameState {
  tab: Tab
  sessao: Sessao
  /** Erro ao carregar o jogador depois do login. */
  erro: string | null
  profile: Profile | null
  wallet: Wallet
  maestria: Record<string, Maestria>
  meusNegocios: MeuNegocio[]
  /** Eventos ainda não vistos (batidas enquanto estava fora). */
  eventos: Evento[]
  bando: MeuPersonagem[]
  gacha: GachaEstado
  minhasFachadas: MinhaFachada[]
  /** Catálogos vindos do banco. */
  golpes: Golpe[]
  negocios: Negocio[]
  personagens: Personagem[]
  raridades: Raridade[]
  fachadas: Fachada[]
  marcos: Marco[]
  setTab: (tab: Tab) => void
  setSessao: (sessao: Sessao) => void
  setErro: (erro: string | null) => void
  setCatalogos: (c: {
    golpes: Golpe[]
    negocios: Negocio[]
    personagens: Personagem[]
    raridades: Raridade[]
    fachadas: Fachada[]
    marcos: Marco[]
  }) => void
  setEventos: (eventos: Evento[]) => void
  /** Mostrar "Enquanto você tava fora..." */
  resumo: boolean
  setResumo: (resumo: boolean) => void
  /** Estado vem sempre do servidor; o cliente só substitui o que recebeu. */
  hydrate: (
    profile: Profile,
    wallet: Wallet,
    extras?: Partial<Pick<Jogador, 'maestria' | 'negocios' | 'eventos' | 'bando' | 'gacha' | 'fachadas'>>,
  ) => void
  /** Limpa tudo ao sair. */
  reset: () => void
}

const emptyWallet: Wallet = { suja: 0, limpa: 0, ficha: 0, diamante: 0 }

export const useGame = create<GameState>((set) => ({
  tab: 'golpes',
  sessao: 'carregando',
  erro: null,
  profile: null,
  wallet: emptyWallet,
  maestria: {},
  meusNegocios: [],
  eventos: [],
  bando: [],
  gacha: { desdeEpico: 0, desdeLendario: 0, total: 0 },
  golpes: [],
  negocios: [],
  personagens: [],
  raridades: [],
  fachadas: [],
  marcos: [],
  minhasFachadas: [],
  setTab: (tab) => set({ tab }),
  setSessao: (sessao) => set({ sessao }),
  setErro: (erro) => set({ erro }),
  setCatalogos: (c) => set(c),
  setEventos: (eventos) => set({ eventos }),
  resumo: false,
  setResumo: (resumo) => set({ resumo }),
  hydrate: (profile, wallet, extras) =>
    set((s) => ({
      profile,
      wallet,
      maestria: extras?.maestria ?? s.maestria,
      meusNegocios: extras?.negocios ?? s.meusNegocios,
      eventos: extras?.eventos ?? s.eventos,
      bando: extras?.bando ?? s.bando,
      gacha: extras?.gacha ?? s.gacha,
      minhasFachadas: extras?.fachadas ?? s.minhasFachadas,
      erro: null,
    })),
  reset: () =>
    set({ tab: 'golpes', profile: null, wallet: emptyWallet, maestria: {}, meusNegocios: [], eventos: [], bando: [], minhasFachadas: [], erro: null, resumo: false }),
}))
