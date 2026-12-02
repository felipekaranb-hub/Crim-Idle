import { create } from 'zustand'
import type { Profile, Tab, Wallet } from './types'

interface GameState {
  tab: Tab
  profile: Profile | null
  wallet: Wallet
  setTab: (tab: Tab) => void
  /** Estado vem sempre do servidor; o cliente só substitui o que recebeu. */
  hydrate: (profile: Profile, wallet: Wallet) => void
}

const emptyWallet: Wallet = { suja: 0, limpa: 0, ficha: 0, diamante: 0 }

export const useGame = create<GameState>((set) => ({
  tab: 'golpes',
  profile: null,
  wallet: emptyWallet,
  setTab: (tab) => set({ tab }),
  hydrate: (profile, wallet) => set({ profile, wallet }),
}))
