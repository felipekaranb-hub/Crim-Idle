import { create } from 'zustand'
import type { Golpe, Maestria, Profile, Sessao, Tab, Wallet } from './types'

interface GameState {
  tab: Tab
  sessao: Sessao
  /** Erro ao carregar o jogador depois do login. */
  erro: string | null
  profile: Profile | null
  wallet: Wallet
  maestria: Record<string, Maestria>
  /** Catálogo de golpes vindo do banco. */
  golpes: Golpe[]
  setTab: (tab: Tab) => void
  setSessao: (sessao: Sessao) => void
  setErro: (erro: string | null) => void
  setGolpes: (golpes: Golpe[]) => void
  /** Estado vem sempre do servidor; o cliente só substitui o que recebeu. */
  hydrate: (profile: Profile, wallet: Wallet, maestria?: Record<string, Maestria>) => void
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
  golpes: [],
  setTab: (tab) => set({ tab }),
  setSessao: (sessao) => set({ sessao }),
  setErro: (erro) => set({ erro }),
  setGolpes: (golpes) => set({ golpes }),
  hydrate: (profile, wallet, maestria) =>
    set((s) => ({ profile, wallet, maestria: maestria ?? s.maestria, erro: null })),
  reset: () => set({ tab: 'golpes', profile: null, wallet: emptyWallet, maestria: {}, erro: null }),
}))
