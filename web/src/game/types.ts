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
  /** Tier do golpe que levou à cadeia (dificuldade da fuga). */
  presoTier: number | null
  fugaTentada: boolean
  hospitalAte: number | null
  faccao: Faccao | null
  /** Até quando o servidor já calculou produção, calor e batidas. */
  liquidadoEm: number
  /** Último dia (aaaa-mm-dd, Brasília) em que resgatou a ficha diária. */
  diarioEm: string | null
}

export interface EtapaGolpe {
  nome: string
  atributos: Atributo[]
  dificuldade: number
}

/** Espelho de `public.golpes` (o catálogo mora no banco). */
export interface Golpe {
  id: string
  tier: number
  nome: string
  descricao: string
  nivelMin: number
  requisitos: Partial<Atributos>
  disposicao: number
  etapas: EtapaGolpe[]
  espaco: string | null
  recompensaMin: number
  recompensaMax: number
  xp: number
  calor: number
}

export interface Maestria {
  tentativas: number
  sucessos: number
}

/** O que `fazer_golpe` devolve. */
export interface ResultadoGolpe {
  golpeId: string
  sucesso: boolean
  etapas: { nome: string; chance: number; sucesso: boolean }[]
  grana: number
  xp: number
  ficha: number
  nivel: number
  subiu: number
  /** Pontos de atributo ganhos com a subida. */
  pontos: number
  presoAte: number | null
}

export interface ResultadoFuga {
  sucesso: boolean
  chance: number
  presoAte: number | null
}

/** Espelho de `public.negocios` (catálogo no banco). */
export interface Negocio {
  id: string
  ordem: number
  nome: string
  descricao: string
  nivelMin: number
  custoBase: number
  /** GS por segundo por nível. */
  producaoBase: number
  gerenteAtributo: Atributo
}

/** Espelho de `public.negocios_jogador`. */
export interface MeuNegocio {
  negocioId: string
  nivel: number
  /** Cofre no instante `liquidadoEm` do perfil. */
  cofre: number
  fechadoAte: number | null
  /** Reformas concluídas (produção × 2^marcos). */
  marcos: number
  obraAte: number | null
}

/** Espelho de `public.marcos` (reformas). */
export interface Marco {
  indice: number
  nivel: number
  multCusto: number
  horas: number
}

/** Espelho de `public.fachadas` (lavagem). */
export interface Fachada {
  id: string
  ordem: number
  nome: string
  descricao: string
  nivelMin: number
  custoBase: number
  /** GS/h lavados por nível. */
  capacidadeBase: number
  perdaBase: number
}

export interface MinhaFachada {
  fachadaId: string
  nivel: number
  ativa: boolean
}

export interface Evento {
  id: number
  tipo: 'batida' | string
  dados: { negocio?: string; confiscado?: number; ate?: string }
  criadoEm: number
}

export type RaridadeId = 'comum' | 'incomum' | 'raro' | 'epico' | 'lendario'

export interface Raridade {
  id: RaridadeId
  ordem: number
  nome: string
  chance: number
}

export interface Habilidade {
  tipo:
    | 'chance_golpe'
    | 'drop_ficha'
    | 'recompensa_golpe'
    | 'fuga_vantagem'
    | 'cadeia_reducao'
    | 'gerente_producao'
    | 'gerente_calor'
    | 'pvp_bonde'
  tiers?: number[]
  golpe?: string
  negocio?: string
  valor?: number
}

/** Espelho de `public.personagens`. */
export interface Personagem {
  id: string
  nome: string
  raridade: RaridadeId
  descricao: string
  atributos: Partial<Atributos>
  habilidade: Habilidade
  habilidadeTexto: string
}

/** Espelho de `public.bando_jogador`. */
export interface MeuPersonagem {
  personagemId: string
  fama: number
  escalado: boolean
  gerenteDe: string | null
  autoGolpe: string | null
  autoCofre: number
}

export interface GachaEstado {
  desdeEpico: number
  desdeLendario: number
  total: number
}

export interface ResultadoTiro {
  personagemId: string
  raridade: RaridadeId
  novo: boolean
  fama: number
}

/**
 * - `carregando`: checando sessão ou buscando perfil
 * - `deslogado`: mostra a tela de login
 * - `logado`: dados reais do banco
 * - `dev`: sem .env.local, sem backend
 */
export type Sessao = 'carregando' | 'deslogado' | 'logado' | 'dev'
