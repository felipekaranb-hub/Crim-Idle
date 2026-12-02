/** Moedas do jogo. Ver GDD > Economia. */
export type Currency = 'suja' | 'limpa' | 'ficha' | 'diamante'

export type Wallet = Record<Currency, number>

export type Tab = 'golpes' | 'negocios' | 'bando' | 'gangue' | 'perfil'

export type Atributo = 'forca' | 'malicia' | 'labia' | 'volante' | 'hacker'

export type Atributos = Record<Atributo, number>

export type Faccao = 'SCC' | 'CA' | 'MILICIA' | 'BICHEIROS'

/** Espelho somente leitura de `public.profiles`. */
export interface Profile {
  id: string
  apelido: string
  nivel: number
  /** XP acumulado dentro do nível atual. */
  xp: number
  atributos: Atributos
  pontosLivres: number
  /** Valor gravado + instante; o atual é calculado na leitura (ver formulas.ts). */
  disposicao: number
  disposicaoEm: number
  calor: number
  calorEm: number
  presoAte: number | null
  hospitalAte: number | null
  faccao: Faccao | null
}

/**
 * - `carregando`: checando sessão ou buscando perfil
 * - `deslogado`: mostra a tela de login
 * - `logado`: dados reais do banco
 * - `dev`: sem .env.local, sem backend
 */
export type Sessao = 'carregando' | 'deslogado' | 'logado' | 'dev'
