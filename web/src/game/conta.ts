/**
 * Auth e leitura do estado do jogador. Nada aqui escreve moeda ou stats:
 * as tabelas só têm RLS de leitura e o perfil/carteira nascem no trigger
 * `handle_new_user` do banco.
 */
import type { AuthError } from '@supabase/supabase-js'
import { supabase } from '../lib/supabase'
import { validarApelido } from './formulas'
import type {
  Evento,
  Faccao,
  GachaEstado,
  Maestria,
  MeuNegocio,
  MeuPersonagem,
  MinhaFachada,
  Profile,
  Wallet,
} from './types'

interface ProfileRow {
  id: string
  apelido: string
  nivel: number
  xp: number | string
  forca: number
  malicia: number
  labia: number
  volante: number
  hacker: number
  pontos_livres: number
  disposicao: number | string
  disposicao_em: string
  calor: number | string
  calor_em: string
  preso_ate: string | null
  preso_tier: number | null
  fuga_tentada: boolean
  hospital_ate: string | null
  faccao: Faccao | null
  liquidado_em: string
  diario_em: string | null
}

interface WalletRow {
  suja: number | string
  limpa: number | string
  ficha: number
  diamante: number
}

const ms = (iso: string | null) => (iso ? new Date(iso).getTime() : null)

function toProfile(r: ProfileRow): Profile {
  return {
    id: r.id,
    apelido: r.apelido,
    nivel: r.nivel,
    xp: Number(r.xp),
    atributos: {
      forca: r.forca,
      malicia: r.malicia,
      labia: r.labia,
      volante: r.volante,
      hacker: r.hacker,
    },
    pontosLivres: r.pontos_livres,
    disposicao: Number(r.disposicao),
    disposicaoEm: ms(r.disposicao_em)!,
    calor: Number(r.calor),
    calorEm: ms(r.calor_em)!,
    presoAte: ms(r.preso_ate),
    presoTier: r.preso_tier,
    fugaTentada: r.fuga_tentada,
    hospitalAte: ms(r.hospital_ate),
    faccao: r.faccao,
    liquidadoEm: ms(r.liquidado_em)!,
    diarioEm: r.diario_em,
  }
}

function toWallet(r: WalletRow): Wallet {
  return {
    suja: Number(r.suja),
    limpa: Number(r.limpa),
    ficha: Number(r.ficha),
    diamante: Number(r.diamante),
  }
}

export function precisaBackend() {
  if (!supabase) throw new Error('Backend não configurado.')
  return supabase
}

export interface Jogador {
  profile: Profile
  wallet: Wallet
  maestria: Record<string, Maestria>
  negocios: MeuNegocio[]
  eventos: Evento[]
  bando: MeuPersonagem[]
  gacha: GachaEstado
  fachadas: MinhaFachada[]
}

/** Busca perfil, carteira e maestria do jogador logado. */
export async function carregarJogador(userId: string): Promise<Jogador> {
  const sb = precisaBackend()
  const [p, w, m, n, e, b, g, f] = await Promise.all([
    sb.from('profiles').select('*').eq('id', userId).single<ProfileRow>(),
    sb.from('wallets').select('suja, limpa, ficha, diamante').eq('user_id', userId).single<WalletRow>(),
    sb.from('golpes_jogador').select('golpe_id, tentativas, sucessos').eq('user_id', userId),
    sb.from('negocios_jogador').select('negocio_id, nivel, cofre, fechado_ate, marcos, obra_ate').eq('user_id', userId),
    sb.from('eventos').select('id, tipo, dados, criado_em').eq('user_id', userId).eq('visto', false)
      .order('criado_em', { ascending: false }).limit(50),
    sb.from('bando_jogador').select('personagem_id, fama, escalado, gerente_de, auto_golpe, auto_cofre').eq('user_id', userId),
    sb.from('gacha_estado').select('desde_epico, desde_lendario, total').eq('user_id', userId).maybeSingle(),
    sb.from('fachadas_jogador').select('fachada_id, nivel, ativa').eq('user_id', userId),
  ])
  if (f.error) throw new Error(`Não deu pra carregar a lavagem: ${f.error.message}`)
  const fachadas: MinhaFachada[] = (f.data as { fachada_id: string; nivel: number; ativa: boolean }[]).map((r) => ({
    fachadaId: r.fachada_id,
    nivel: r.nivel,
    ativa: r.ativa,
  }))
  if (p.error) throw new Error(`Não deu pra carregar o perfil: ${p.error.message}`)
  if (w.error) throw new Error(`Não deu pra carregar a carteira: ${w.error.message}`)
  if (m.error) throw new Error(`Não deu pra carregar os golpes: ${m.error.message}`)
  if (n.error) throw new Error(`Não deu pra carregar os negócios: ${n.error.message}`)
  if (e.error) throw new Error(`Não deu pra carregar os eventos: ${e.error.message}`)
  if (b.error) throw new Error(`Não deu pra carregar o bando: ${b.error.message}`)
  if (g.error) throw new Error(`Não deu pra carregar o gacha: ${g.error.message}`)
  const bando: MeuPersonagem[] = (
    b.data as {
      personagem_id: string
      fama: number
      escalado: boolean
      gerente_de: string | null
      auto_golpe: string | null
      auto_cofre: number | string
    }[]
  ).map((r) => ({
    personagemId: r.personagem_id,
    fama: r.fama,
    escalado: r.escalado,
    gerenteDe: r.gerente_de,
    autoGolpe: r.auto_golpe,
    autoCofre: Number(r.auto_cofre),
  }))
  const gr = g.data as { desde_epico: number; desde_lendario: number; total: number } | null
  const gacha: GachaEstado = gr
    ? { desdeEpico: gr.desde_epico, desdeLendario: gr.desde_lendario, total: gr.total }
    : { desdeEpico: 0, desdeLendario: 0, total: 0 }
  const negocios: MeuNegocio[] = (
    n.data as {
      negocio_id: string
      nivel: number
      cofre: number | string
      fechado_ate: string | null
      marcos: number
      obra_ate: string | null
    }[]
  ).map((r) => ({
    negocioId: r.negocio_id,
    nivel: r.nivel,
    cofre: Number(r.cofre),
    fechadoAte: ms(r.fechado_ate),
    marcos: r.marcos,
    obraAte: ms(r.obra_ate),
  }))
  const eventos: Evento[] = (
    e.data as { id: number; tipo: string; dados: Evento['dados']; criado_em: string }[]
  ).map((r) => ({ id: r.id, tipo: r.tipo, dados: r.dados, criadoEm: ms(r.criado_em)! }))
  const maestria: Record<string, Maestria> = {}
  for (const r of m.data as { golpe_id: string; tentativas: number; sucessos: number }[]) {
    maestria[r.golpe_id] = { tentativas: r.tentativas, sucessos: r.sucessos }
  }
  return { profile: toProfile(p.data), wallet: toWallet(w.data), maestria, negocios, eventos, bando, gacha, fachadas }
}

const APELIDO_EM_USO = 'Esse apelido já tem dono. Escolhe outro.'

function traduzir(error: AuthError): string {
  switch (error.code) {
    case 'invalid_credentials':
      return 'Email ou senha errados.'
    case 'email_not_confirmed':
      return 'Confirma o email antes de entrar (olha a caixa de entrada).'
    case 'user_already_exists':
    case 'email_exists':
      return 'Esse email já tem conta. Tenta entrar.'
    case 'weak_password':
      return 'Senha fraca. Usa pelo menos 6 caracteres.'
    case 'validation_failed':
    case 'email_address_invalid':
      return 'Email inválido.'
    case 'over_request_rate_limit':
    case 'over_email_send_rate_limit':
      return 'Muitas tentativas. Espera um pouco e tenta de novo.'
  }
  // O trigger de novo usuário falha quando o apelido bate na unique index
  // (corrida entre a checagem e o signUp). O Auth devolve um erro genérico.
  if (/database error saving new user/i.test(error.message)) return APELIDO_EM_USO
  return error.message
}

export async function entrar(email: string, senha: string): Promise<void> {
  const { error } = await precisaBackend().auth.signInWithPassword({ email: email.trim(), password: senha })
  if (error) throw new Error(traduzir(error))
}

/**
 * Cria a conta. Retorna `true` se já entrou logado, `false` se o projeto
 * exige confirmação de email antes do primeiro login.
 */
export async function cadastrar(email: string, senha: string, apelido: string): Promise<boolean> {
  const sb = precisaBackend()
  const erroApelido = validarApelido(apelido)
  if (erroApelido) throw new Error(erroApelido)
  const nome = apelido.trim()

  const livre = await sb.rpc('apelido_disponivel', { p_apelido: nome })
  if (livre.error) throw new Error(`Não deu pra checar o apelido: ${livre.error.message}`)
  if (livre.data === false) throw new Error(APELIDO_EM_USO)

  const { data, error } = await sb.auth.signUp({
    email: email.trim(),
    password: senha,
    options: { data: { apelido: nome } },
  })
  if (error) throw new Error(traduzir(error))
  return data.session !== null
}

export async function sair(): Promise<void> {
  await supabase?.auth.signOut()
}
