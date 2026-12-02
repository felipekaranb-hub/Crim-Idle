/** Moedas do jogo. Ver GDD > Economia. */
export type Currency = 'suja' | 'limpa' | 'ficha' | 'diamante'

export type Wallet = Record<Currency, number>

export type Tab = 'golpes' | 'negocios' | 'bando' | 'gangue' | 'perfil'

export interface Profile {
  id: string
  apelido: string
  nivel: number
  xp: number
  disposicao: number
  calor: number
}
