import { create } from 'zustand'
import type { Evento, Golpe, Maestria, MeuNegocio, Negocio, Profile, Sessao, Tab, Wallet } from './types'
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
  /** Catálogos vindos do banco. */
  golpes: Golpe[]
  negocios: Negocio[]
  setTab: (tab: Tab) => void
  setSessao: (sessao: Sessao) => void
  setErro: (erro: string | null) => void
  setCatalogos: (golpes: Golpe[], negocios: Negocio[]) => void
  setEventos: (eventos: Evento[]) => void
  /** Mostrar "Enquanto você tava fora..." */
  resumo: boolean
  setResumo: (resumo: boolean) => void
  /** Estado vem sempre do servidor; o cliente só substitui o que recebeu. */
  hydrate: (profile: Profile, wallet: Wallet, extras?: Partial<Pick<Jogador, 'maestria' | 'negocios' | 'eventos'>>) => void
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
  golpes: [],
  negocios: [],
  setTab: (tab) => set({ tab }),
  setSessao: (sessao) => set({ sessao }),
  setErro: (erro) => set({ erro }),
  setCatalogos: (golpes, negocios) => set({ golpes, negocios }),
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
      erro: null,
    })),
  reset: () =>
    set({ tab: 'golpes', profile: null, wallet: emptyWallet, maestria: {}, meusNegocios: [], eventos: [], erro: null, resumo: false }),
}))
