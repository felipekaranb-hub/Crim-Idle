/**
 * Ações do jogador. O cliente só manda a intenção ("quero fazer o golpe X");
 * o servidor decide tudo e devolve o resultado. Depois de cada ação o estado
 * é recarregado do banco.
 */
import { carregarJogador, precisaBackend } from './conta'
import { useGame } from './store'
import type { Atributo, EtapaGolpe, Golpe, Negocio, ResultadoFuga, ResultadoGolpe } from './types'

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
