import { create } from 'zustand'
import type { Profile, Sessao, Tab, Wallet } from './types'

interface GameState {
  tab: Tab
  sessao: Sessao
  /** Erro ao carregar o jogador depois do login. */
  erro: string | null
  profile: Profile | null
  wallet: Wallet
  setTab: (tab: Tab) => void
  setSessao: (sessao: Sessao) => void
  setErro: (erro: string | null) => void
  /** Estado vem sempre do servidor; o cliente só substitui o que recebeu. */
  hydrate: (profile: Profile, wallet: Wallet) => void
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
  setTab: (tab) => set({ tab }),
  setSessao: (sessao) => set({ sessao }),
  setErro: (erro) => set({ erro }),
  hydrate: (profile, wallet) => set({ profile, wallet, erro: null }),
  reset: () => set({ tab: 'golpes', profile: null, wallet: emptyWallet, erro: null }),
}))
