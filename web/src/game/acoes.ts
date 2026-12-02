/**
 * Ações do jogador. O cliente só manda a intenção ("quero fazer o golpe X");
 * o servidor decide tudo e devolve o resultado. Depois de cada ação o estado
 * é recarregado do banco.
 */
import { carregarJogador, precisaBackend } from './conta'
import { useGame } from './store'
import type {
  Atributo,
  EtapaGolpe,
  Fachada,
  Golpe,
  Habilidade,
  Marco,
  Negocio,
  Personagem,
  Raridade,
  RaridadeId,
  ResultadoFuga,
  ResultadoGolpe,
  ResultadoTiro,
} from './types'

const ERROS: Record<string, string> = {
  nao_logado: 'Sessão expirou. Entra de novo.',
  sem_perfil: 'Perfil não encontrado.',
  golpe_inexistente: 'Esse golpe não existe.',
  preso: 'Tá preso, parceiro. Espera ou tenta fugir.',
  hospital: 'Tá no hospital. Descansa aí.',
  nivel_insuficiente: 'Nível baixo pra esse golpe.',
  requisito_insuficiente: 'Falta atributo pra esse golpe.',
  sem_disposicao: 'Sem disposição. Dá um tempo que ela volta.',
  operacao_policial: 'Operação policial na área. Golpe grande tá bloqueado.',
  nao_preso: 'Você não tá preso.',
  fuga_ja_tentada: 'Já tentou fugir dessa vez.',
  sem_pontos: 'Sem pontos livres.',
  negocio_inexistente: 'Esse negócio não existe.',
  sem_grana: 'Grana suja insuficiente.',
  sem_fichas: 'Fichas insuficientes. Ganhe em golpes ou resgate a diária.',
  diario_ja_resgatado: 'Já resgatou as fichas de hoje. Volta amanhã.',
  personagem_nao_tem: 'Você não tem esse personagem.',
  bando_cheio: 'Bando do golpe cheio (máximo 5).',
  negocio_nao_tem: 'Você ainda não tem esse negócio.',
  sem_maestria: 'Precisa de 1 estrela de maestria (10 sucessos) nesse golpe.',
  lugar_invalido: 'Lugar inválido.',
  fachada_inexistente: 'Essa fachada não existe.',
  fachada_nao_tem: 'Você ainda não tem essa fachada.',
  sem_grana_limpa: 'Grana limpa insuficiente. Lave mais grana suja.',
  negocio_aberto: 'Esse negócio já está aberto.',
  em_obra: 'Negócio em obra: espere terminar para subir de nível.',
  obra_em_andamento: 'Já tem uma obra rolando. Uma por vez.',
  sem_marco: 'Esse negócio já fez todas as reformas.',
  atributo_invalido: 'Atributo inválido.',
  quantidade_invalida: 'Quantidade inválida.',
}

function traduzir(message: string): string {
  return ERROS[message] ?? `Deu ruim: ${message}`
}

interface GolpeRow {
  id: string
  tier: number
  nome: string
  descricao: string
  nivel_min: number
  requisitos: Partial<Record<Atributo, number>>
  disposicao: number
  etapas: EtapaGolpe[]
  espaco: string | null
  recompensa_min: number | string
  recompensa_max: number | string
  xp: number
  calor: number | string
}

/** Catálogo de golpes (fonte única: tabela public.golpes). */
export async function carregarGolpes(): Promise<Golpe[]> {
  const { data, error } = await precisaBackend().from('golpes').select('*').order('tier')
  if (error) throw new Error(`Não deu pra carregar os golpes: ${error.message}`)
  return (data as GolpeRow[]).map((r) => ({
    id: r.id,
    tier: r.tier,
    nome: r.nome,
    descricao: r.descricao,
    nivelMin: r.nivel_min,
    requisitos: r.requisitos,
    disposicao: r.disposicao,
    etapas: r.etapas,
    espaco: r.espaco,
    recompensaMin: Number(r.recompensa_min),
    recompensaMax: Number(r.recompensa_max),
    xp: r.xp,
    calor: Number(r.calor),
  }))
}

/** Recarrega perfil, carteira e maestria do jogador atual no store. */
export async function recarregar(): Promise<void> {
  const id = useGame.getState().profile?.id
  if (!id) return
  const j = await carregarJogador(id)
  useGame.getState().hydrate(j.profile, j.wallet, j)
}

async function rpc<T>(fn: string, args?: Record<string, unknown>): Promise<T> {
  const { data, error } = await precisaBackend().rpc(fn, args)
  if (error) throw new Error(traduzir(error.message))
  return data as T
}

const ms = (iso: string | null) => (iso ? new Date(iso).getTime() : null)

export async function fazerGolpe(golpeId: string): Promise<ResultadoGolpe> {
  const r = await rpc<{
    sucesso: boolean
    etapas: { nome: string; chance: number; sucesso: boolean }[]
    grana: number
    xp: number
    ficha: number
    nivel: number
    subiu: number
    pontos: number
    preso_ate: string | null
  }>('fazer_golpe', { p_golpe: golpeId })
  await recarregar()
  return {
    golpeId,
    sucesso: r.sucesso,
    etapas: r.etapas,
    grana: Number(r.grana),
    xp: r.xp,
    ficha: r.ficha,
    nivel: r.nivel,
    subiu: r.subiu,
    pontos: r.pontos ?? 0,
    presoAte: ms(r.preso_ate),
  }
}

export async function tentarFuga(): Promise<ResultadoFuga> {
  const r = await rpc<{ sucesso: boolean; chance: number; preso_ate: string | null }>('tentar_fuga')
  await recarregar()
  return { sucesso: r.sucesso, chance: Number(r.chance), presoAte: ms(r.preso_ate) }
}

export async function distribuirPontos(atributo: Atributo, qtd = 1): Promise<void> {
  await rpc<null>('distribuir_pontos', { p_atributo: atributo, p_qtd: qtd })
  await recarregar()
}

// --- Negócios ------------------------------------------------------------------

interface NegocioRow {
  id: string
  ordem: number
  nome: string
  descricao: string
  nivel_min: number
  custo_base: number | string
  producao_base: number | string
  gerente_atributo: Atributo
}

/** Catálogo de negócios (fonte única: tabela public.negocios). */
export async function carregarNegocios(): Promise<Negocio[]> {
  const { data, error } = await precisaBackend().from('negocios').select('*').order('ordem')
  if (error) throw new Error(`Não deu pra carregar os negócios: ${error.message}`)
  return (data as NegocioRow[]).map((r) => ({
    id: r.id,
    ordem: r.ordem,
    nome: r.nome,
    descricao: r.descricao,
    nivelMin: r.nivel_min,
    custoBase: Number(r.custo_base),
    producaoBase: Number(r.producao_base),
    gerenteAtributo: r.gerente_atributo,
  }))
}

/** Pede ao servidor para calcular o tempo que passou (produção, calor, batidas). */
export async function sincronizar(): Promise<void> {
  await rpc<null>('sincronizar')
}

export async function subirNegocio(negocioId: string, qtd = 1): Promise<{ nivel: number; custo: number }> {
  const r = await rpc<{ nivel: number; custo: number | string }>('subir_negocio', { p_negocio: negocioId, p_qtd: qtd })
  await recarregar()
  return { nivel: r.nivel, custo: Number(r.custo) }
}

export async function coletar(): Promise<{ total: number; porNegocio: Record<string, number> }> {
  const r = await rpc<{ total: number | string; por_negocio: Record<string, number | string> }>('coletar')
  await recarregar()
  return {
    total: Number(r.total),
    porNegocio: Object.fromEntries(Object.entries(r.por_negocio).map(([k, v]) => [k, Number(v)])),
  }
}

export async function marcarEventosVistos(): Promise<void> {
  await rpc<null>('marcar_eventos_vistos')
  useGame.getState().setEventos([])
}

// --- Bando --------------------------------------------------------------------

export async function carregarBandoCatalogo(): Promise<{ personagens: Personagem[]; raridades: Raridade[] }> {
  const sb = precisaBackend()
  const [p, r] = await Promise.all([
    sb.from('personagens').select('*'),
    sb.from('raridades').select('*').order('ordem'),
  ])
  if (p.error) throw new Error(`Não deu pra carregar os personagens: ${p.error.message}`)
  if (r.error) throw new Error(`Não deu pra carregar as raridades: ${r.error.message}`)
  const personagens = (
    p.data as {
      id: string
      nome: string
      raridade: RaridadeId
      descricao: string
      atributos: Personagem['atributos']
      habilidade: Habilidade
      habilidade_texto: string
    }[]
  ).map((x) => ({
    id: x.id,
    nome: x.nome,
    raridade: x.raridade,
    descricao: x.descricao,
    atributos: x.atributos,
    habilidade: x.habilidade,
    habilidadeTexto: x.habilidade_texto,
  }))
  const raridades = (r.data as { id: RaridadeId; ordem: number; nome: string; chance: number | string }[]).map((x) => ({
    ...x,
    chance: Number(x.chance),
  }))
  return { personagens, raridades }
}

export async function tirar(qtd: 1 | 10): Promise<ResultadoTiro[]> {
  const r = await rpc<{ tiros: { personagem: string; raridade: RaridadeId; novo: boolean; fama: number }[] }>('tirar', {
    p_qtd: qtd,
  })
  await recarregar()
  return r.tiros.map((t) => ({ personagemId: t.personagem, raridade: t.raridade, novo: t.novo, fama: t.fama }))
}

export type Lugar = 'golpe' | 'gerente' | 'auto' | 'nenhum'

export async function escalar(personagemId: string, lugar: Lugar, alvo?: string): Promise<void> {
  await rpc<null>('escalar', { p_personagem: personagemId, p_lugar: lugar, p_alvo: alvo ?? null })
  await recarregar()
}

export async function resgatarDiario(): Promise<number> {
  const n = await rpc<number>('resgatar_diario')
  await recarregar()
  return n
}

// --- Lavagem, fiança e arrego -------------------------------------------------------

export async function carregarFachadas(): Promise<Fachada[]> {
  const { data, error } = await precisaBackend().from('fachadas').select('*').order('ordem')
  if (error) throw new Error(`Não deu pra carregar as fachadas: ${error.message}`)
  return (
    data as {
      id: string
      ordem: number
      nome: string
      descricao: string
      nivel_min: number
      custo_base: number | string
      capacidade_base: number | string
      perda_base: number | string
    }[]
  ).map((r) => ({
    id: r.id,
    ordem: r.ordem,
    nome: r.nome,
    descricao: r.descricao,
    nivelMin: r.nivel_min,
    custoBase: Number(r.custo_base),
    capacidadeBase: Number(r.capacidade_base),
    perdaBase: Number(r.perda_base),
  }))
}

export async function subirFachada(fachadaId: string, qtd = 1): Promise<{ nivel: number; custo: number }> {
  const r = await rpc<{ nivel: number; custo: number | string }>('subir_fachada', { p_fachada: fachadaId, p_qtd: qtd })
  await recarregar()
  return { nivel: r.nivel, custo: Number(r.custo) }
}

export async function alternarFachada(fachadaId: string, ativa: boolean): Promise<void> {
  await rpc<null>('alternar_fachada', { p_fachada: fachadaId, p_ativa: ativa })
  await recarregar()
}

export async function pagarFianca(): Promise<{ custo: number; gratis: boolean }> {
  const r = await rpc<{ custo: number | string; gratis: boolean }>('pagar_fianca')
  await recarregar()
  return { custo: Number(r.custo), gratis: r.gratis }
}

export async function pagarArrego(negocioId?: string): Promise<number> {
  const r = await rpc<{ custo: number | string }>('pagar_arrego', { p_negocio: negocioId ?? null })
  await recarregar()
  return Number(r.custo)
}

// --- Reformas ----------------------------------------------------------------------

export async function carregarMarcos(): Promise<Marco[]> {
  const { data, error } = await precisaBackend().from('marcos').select('*').order('indice')
  if (error) throw new Error(`Não deu pra carregar as reformas: ${error.message}`)
  return (data as { indice: number; nivel: number; mult_custo: number | string; horas: number | string }[]).map((r) => ({
    indice: r.indice,
    nivel: r.nivel,
    multCusto: Number(r.mult_custo),
    horas: Number(r.horas),
  }))
}

export async function iniciarReforma(negocioId: string): Promise<{ custo: number; fim: number }> {
  const r = await rpc<{ custo: number | string; fim: string }>('iniciar_reforma', { p_negocio: negocioId })
  await recarregar()
  return { custo: Number(r.custo), fim: new Date(r.fim).getTime() }
}
