/**
 * Fórmulas de balanceamento do cliente: uma fonte só, espelhando o GDD.
 * Servem apenas para EXIBIÇÃO. Quem decide é o servidor; quando houver
 * espelho em SQL, o nome da função fica indicado ao lado.
 */
import type { Atributo, Golpe, Profile } from './types'

// --- Apelido -----------------------------------------------------------------

export const APELIDO_MIN = 3
export const APELIDO_MAX = 20

/** Retorna a mensagem de erro, ou null se o apelido é válido. */
export function validarApelido(apelido: string): string | null {
  const a = apelido.trim()
  if (a.length < APELIDO_MIN || a.length > APELIDO_MAX) {
    return `O apelido precisa ter de ${APELIDO_MIN} a ${APELIDO_MAX} caracteres.`
  }
  return null
}

// --- Nível e XP --------------------------------------------------------------

// SQL: public.xp_proximo e public.pontos_por_nivel (migration 0005).
// Começo rápido que desacelera: no nível 49 a curva encontra a do GDD (100·n^1,5).

/** XP para passar do nível atual para o próximo: 15 · nível². */
export function xpProximo(nivel: number): number {
  return 15 * nivel * nivel
}

/** Pontos ganhos ao chegar no nível: 5 até o 10, 4 até o 20, 3 depois. */
export function pontosPorNivel(nivel: number): number {
  if (nivel <= 10) return 5
  if (nivel <= 20) return 4
  return 3
}

export const ATRIBUTOS: { key: Atributo; nome: string; uso: string }[] = [
  { key: 'forca', nome: 'Força', uso: 'Assaltos, porrada no PvP, defesa' },
  { key: 'malicia', nome: 'Malícia', uso: 'Furtos, golpes de rua, fugir da cadeia' },
  { key: 'labia', nome: 'Lábia', uso: 'Golpes de conversa, baixar calor, arrego' },
  { key: 'volante', nome: 'Volante', uso: 'Roubo de carro, fuga, contrabando' },
  { key: 'hacker', nome: 'Hacker', uso: 'Golpes digitais, clonagem' },
]

// --- Disposição (SQL: public.disposicao_atual) -------------------------------

export const DISPOSICAO_MAX = 100
/** +1 de disposição a cada 3 min. */
export const MS_POR_DISPOSICAO = 3 * 60 * 1000

export function disposicaoAtual(gravada: number, gravadaEm: number, agora: number): number {
  const ganho = Math.floor(Math.max(0, agora - gravadaEm) / MS_POR_DISPOSICAO)
  return Math.min(DISPOSICAO_MAX, gravada + ganho)
}

/** Milissegundos até o próximo ponto, ou null se já está cheia. */
export function msAteProximaDisposicao(gravada: number, gravadaEm: number, agora: number): number | null {
  if (disposicaoAtual(gravada, gravadaEm, agora) >= DISPOSICAO_MAX) return null
  const decorrido = Math.max(0, agora - gravadaEm)
  return MS_POR_DISPOSICAO - (decorrido % MS_POR_DISPOSICAO)
}

// --- Calor (SQL: public.calor_atual, public.fator_calor) ----------------------

/** Calor cai 5 por hora desde o último registro. */
export function calorAtual(gravado: number, gravadoEm: number, agora: number): number {
  const horas = Math.max(0, agora - gravadoEm) / 3_600_000
  return Math.max(0, gravado - 5 * horas)
}

/** Quente (70+): dificuldade +10%. Operação policial (90+): +25%. */
export function fatorCalor(calor: number): number {
  if (calor >= 90) return 1.25
  if (calor >= 70) return 1.1
  return 1
}

export interface FaixaCalor {
  nome: string
  batidaPorHora: number
  cor: string
}

/** Faixas do GDD > Cofre, offline e calor. */
export function faixaCalor(calor: number): FaixaCalor {
  if (calor >= 90) return { nome: 'Operação policial', batidaPorHora: 0.15, cor: 'bg-sirene' }
  if (calor >= 70) return { nome: 'Quente', batidaPorHora: 0.06, cor: 'bg-orange-500' }
  if (calor >= 40) return { nome: 'Vigiado', batidaPorHora: 0.02, cor: 'bg-ficha' }
  return { nome: 'Tranquilo', batidaPorHora: 0, cor: 'bg-limpa' }
}

// --- Golpes (SQL: public.chance_etapa e public.fazer_golpe) ------------------

/** chance = clamp(50% + (poder - D) / D * 50%, 10%, 95%) */
export function chanceEtapa(poder: number, dificuldade: number): number {
  return Math.min(0.95, Math.max(0.1, 0.5 + ((poder - dificuldade) / dificuldade) * 0.5))
}

/** Chance de completar todas as etapas (o servidor rola uma por uma). */
export function chanceGolpe(profile: Profile, golpe: Golpe, calor: number): number {
  const fator = fatorCalor(calor)
  return golpe.etapas.reduce((acc, e) => {
    const poder = e.atributos.reduce((s, a) => s + profile.atributos[a], 0)
    return acc * chanceEtapa(poder, e.dificuldade * fator)
  }, 1)
}

/** O que falta para liberar o golpe (vazio = liberado). */
export function faltaParaGolpe(profile: Profile, golpe: Golpe): string[] {
  const falta: string[] = []
  if (profile.nivel < golpe.nivelMin) falta.push(`Nível ${golpe.nivelMin}`)
  for (const a of ATRIBUTOS) {
    const min = golpe.requisitos[a.key]
    if (min !== undefined && profile.atributos[a.key] < min) falta.push(`${a.nome} ${min}`)
  }
  return falta
}

/** Maestria: 10/50/150 sucessos = 1/2/3 estrelas (+10% de recompensa cada). */
export function estrelas(sucessos: number): number {
  if (sucessos >= 150) return 3
  if (sucessos >= 50) return 2
  if (sucessos >= 10) return 1
  return 0
}

export const MARCOS_MAESTRIA = [10, 50, 150]

/** Fuga da cadeia: Malícia contra 5 × tier do golpe. */
export function chanceFuga(malicia: number, tier: number): number {
  return chanceEtapa(malicia, 5 * tier)
}
