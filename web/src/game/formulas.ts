/**
 * Fórmulas de balanceamento do cliente: uma fonte só, espelhando o GDD.
 * Servem apenas para EXIBIÇÃO. Quem decide é o servidor; quando houver
 * espelho em SQL, o nome da função fica indicado ao lado.
 */
import type {
  Atributo,
  Atributos,
  Golpe,
  Habilidade,
  MeuNegocio,
  MeuPersonagem,
  Negocio,
  Personagem,
  Profile,
} from './types'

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

/**
 * Calor agora, a partir do valor gravado (entre 0 e 100). Cai 5/h; `aquecimento`
 * é o que negócios e auto-golpes somam por hora (ver hooks/useCalor).
 */
export function calorAtual(gravado: number, gravadoEm: number, agora: number, aquecimento = 0): number {
  const horas = Math.max(0, agora - gravadoEm) / 3_600_000
  return Math.min(100, Math.max(0, gravado + (aquecimento - 5) * horas))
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

/** Chance de batida por hora (SQL: public.chance_batida). */
export function chanceBatidaPorHora(calor: number): number {
  return faixaCalor(calor).batidaPorHora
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

/** Bônus das habilidades do bando escalado num golpe (SQL: fazer_golpe). */
export function bonusHabilidades(habs: Habilidade[], golpe: Golpe) {
  let chance = 0
  let mult = 1
  let vantagemFuga = false
  let cadeia = 1
  for (const h of habs) {
    if (h.tipo === 'chance_golpe' && h.tiers?.includes(golpe.tier)) chance += h.valor ?? 0
    if (h.tipo === 'recompensa_golpe' && h.golpe === golpe.id) mult *= h.valor ?? 1
    if (h.tipo === 'fuga_vantagem') vantagemFuga = true
    if (h.tipo === 'cadeia_reducao') cadeia *= 1 - (h.valor ?? 0)
  }
  return { chance, mult, vantagemFuga, cadeia }
}

/** Chance de completar todas as etapas (o servidor rola uma por uma). */
export function chanceGolpe(attrs: Atributos, golpe: Golpe, calor: number, habs: Habilidade[] = []): number {
  const fator = fatorCalor(calor)
  const b = bonusHabilidades(habs, golpe)
  return golpe.etapas.reduce((acc, e) => {
    const poder = e.atributos.reduce((s, a) => s + attrs[a], 0)
    let c = Math.min(0.95, chanceEtapa(poder, e.dificuldade * fator) + b.chance)
    if (b.vantagemFuga && e.nome === 'Fuga') c = 1 - (1 - c) ** 2
    return acc * c
  }, 1)
}

/** O que falta para liberar o golpe (vazio = liberado). Atributos já com o bando. */
export function faltaParaGolpe(nivel: number, attrs: Atributos, golpe: Golpe): string[] {
  const falta: string[] = []
  if (nivel < golpe.nivelMin) falta.push(`Nível ${golpe.nivelMin}`)
  for (const a of ATRIBUTOS) {
    const min = golpe.requisitos[a.key]
    if (min !== undefined && attrs[a.key] < min) falta.push(`${a.nome} ${min}`)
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

// --- Negócios (SQL: custo_negocio, producao_negocio, cofre_horas, liquidar) --

/** Crescimento do custo por nível (migration 0008, rebalanceamento). */
export const CRESCE_NEGOCIO = 1.18
export const CRESCE_FACHADA = 1.3

/** Custo para subir `qtd` níveis a partir do nível `nivel` (0 = comprar). */
export function custoNegocio(base: number, nivel: number, qtd = 1, cresce = CRESCE_NEGOCIO): number {
  return Math.ceil((base * cresce ** nivel * (cresce ** qtd - 1)) / (cresce - 1))
}

/** Quantos níveis dá pra comprar com `grana` (máx. 1000 por vez). */
export function niveisQueDa(base: number, nivel: number, grana: number, cresce = CRESCE_NEGOCIO): number {
  let qtd = 0
  while (qtd < 1000 && custoNegocio(base, nivel, qtd + 1, cresce) <= grana) qtd++
  return qtd
}

// --- Lavagem, fiança e arrego (SQL: capacidade_fachada, perda_fachada, custo_fianca, custo_arrego)

/** GS/h que a fachada lava: base × nível. */
export function capacidadeFachada(base: number, nivel: number): number {
  return base * nivel
}

/** Parte perdida na lavagem: −0,5 ponto por nível, piso de 10%. */
export function perdaFachada(base: number, nivel: number): number {
  return Math.max(0.1, base - 0.005 * (nivel - 1))
}

/** Fiança: 10 GL por minuto que falta × tier do golpe. */
export function custoFianca(tier: number, msRestantes: number): number {
  return Math.ceil((10 * tier * Math.max(0, msRestantes)) / 60_000)
}

/** Reforma: mult × custo do nível do marco, em GL (SQL: custo_reforma). */
export function custoReforma(base: number, nivelMarco: number, mult: number): number {
  return Math.ceil(mult * base * CRESCE_NEGOCIO ** (nivelMarco - 1))
}

/** Arrego: 50 GL × nível do jogador (baixa 30 de calor; reabre negócio fechado). */
export function custoArrego(nivel: number): number {
  return 50 * nivel
}

/** GS por segundo. Marcos (M5), gerente (M3) e respeito (prestígio) entram depois. */
export function producaoNegocio(base: number, nivel: number, marcos = 0, atributoGerente = 0, respeito = 0): number {
  return base * nivel * 2 ** marcos * (1 + atributoGerente / 100) * (1 + 0.02 * respeito)
}

/** O cofre guarda até 8 h de produção. */
export const COFRE_HORAS = 8

/** Cofre cheio para uma taxa (GS/s). */
export function capacidadeCofre(taxa: number): number {
  return taxa * 3600 * COFRE_HORAS
}

export function estaAberto(meu: MeuNegocio, agora: number): boolean {
  return meu.fechadoAte === null || meu.fechadoAte <= agora
}

/** Cofre agora, só para exibir (o servidor recalcula ao coletar). `taxa` em GS/s. */
export function cofreAtual(meu: MeuNegocio, taxa: number, liquidadoEm: number, agora: number): number {
  const desde = Math.max(liquidadoEm, meu.fechadoAte ?? liquidadoEm)
  const segundos = Math.max(0, agora - desde) / 1000
  return Math.min(capacidadeCofre(taxa), meu.cofre + taxa * segundos)
}

// --- Bando (SQL: estrelas_fama, atributo_personagem, atributos_totais, taxa_negocio, taxa_auto) --

/** Fama (duplicatas) → estrelas: 0 → 1★, 1 → 2★, 3 → 3★, 6 → 4★, 10 → 5★. */
export function estrelasFama(fama: number): number {
  if (fama >= 10) return 5
  if (fama >= 6) return 4
  if (fama >= 3) return 3
  if (fama >= 1) return 2
  return 1
}

/** Próximo marco de fama (ou null no 5★). */
export function proximaFama(fama: number): number | null {
  return [1, 3, 6, 10].find((x) => x > fama) ?? null
}

/** Cada estrela acima da primeira soma +25% (5★ = dobro). */
export function atributoPersonagem(base: number | undefined, fama: number): number {
  return Math.round((base ?? 0) * (1 + 0.25 * (estrelasFama(fama) - 1)))
}

export function atributosDe(p: Personagem, fama: number): Atributos {
  return Object.fromEntries(ATRIBUTOS.map((a) => [a.key, atributoPersonagem(p.atributos[a.key], fama)])) as Atributos
}

export const BANDO_MAX = 5

/** Atributos do jogador + bando escalado no golpe. */
export function atributosTotais(profile: Profile, bando: MeuPersonagem[], catalogo: Personagem[]): Atributos {
  const total = { ...profile.atributos }
  for (const m of bando) {
    if (!m.escalado) continue
    const p = catalogo.find((c) => c.id === m.personagemId)
    if (!p) continue
    for (const a of ATRIBUTOS) total[a.key] += atributoPersonagem(p.atributos[a.key], m.fama)
  }
  return total
}

export function habilidadesEscaladas(bando: MeuPersonagem[], catalogo: Personagem[]): Habilidade[] {
  return bando
    .filter((m) => m.escalado)
    .map((m) => catalogo.find((c) => c.id === m.personagemId)?.habilidade)
    .filter((h): h is Habilidade => !!h)
}

/** GS/s de um negócio com marcos (×2 cada) e gerente (atributo/100 + habilidade). */
export function taxaNegocio(
  negocio: Negocio,
  nivel: number,
  gerente?: { p: Personagem; fama: number },
  marcos = 0,
): number {
  const attr = gerente ? atributoPersonagem(gerente.p.atributos[negocio.gerenteAtributo], gerente.fama) : 0
  const h = gerente?.p.habilidade
  const hab = h?.tipo === 'gerente_producao' && h.negocio === negocio.id ? (h.valor ?? 0) : 0
  return producaoNegocio(negocio.producaoBase, nivel, marcos, attr) * (1 + hab)
}

/** Calor/h de um negócio aberto: 0,5, menos a habilidade do gerente. */
export function calorNegocio(gerente?: Personagem): number {
  const h = gerente?.habilidade
  return 0.5 * (1 - (h?.tipo === 'gerente_calor' ? (h.valor ?? 0) : 0))
}

/** Auto-golpe: 1 golpe a cada disposição × 3 min, 50% da grana média, sem ficha e sem XP. */
export function taxaAuto(golpe: Golpe, attrsJogador: Atributos, membro: Atributos): number {
  const chance = golpe.etapas.reduce((acc, e) => {
    const poder = e.atributos.reduce((s, a) => s + attrsJogador[a] + membro[a], 0)
    return acc * chanceEtapa(poder, e.dificuldade)
  }, 1)
  return (0.5 * ((golpe.recompensaMin + golpe.recompensaMax) / 2) * chance) / (golpe.disposicao * 180)
}

export const MAESTRIA_AUTO = 10

/** Pity do gacha (SQL: tirar). */
export const PITY_EPICO = 40
export const PITY_LENDARIO = 120
export const PITY_SUAVE = 90

