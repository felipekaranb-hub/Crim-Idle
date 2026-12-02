/**
 * Fórmulas de balanceamento do cliente: uma fonte só, espelhando o GDD.
 * Servem apenas para EXIBIÇÃO. Quem decide é o servidor; quando houver
 * espelho em SQL, o nome da função fica indicado ao lado.
 */
import type { Atributo } from './types'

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

/** XP para passar do nível atual para o próximo: 100 * nivel^1,5. */
export function xpProximo(nivel: number): number {
  return Math.round(100 * nivel ** 1.5)
}

export const PONTOS_POR_NIVEL = 3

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

// --- Calor -------------------------------------------------------------------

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
