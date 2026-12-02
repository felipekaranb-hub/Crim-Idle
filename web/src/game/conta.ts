/**
 * Auth e leitura do estado do jogador. Nada aqui escreve moeda ou stats:
 * as tabelas só têm RLS de leitura e o perfil/carteira nascem no trigger
 * `handle_new_user` do banco.
 */
import type { AuthError } from '@supabase/supabase-js'
import { supabase } from '../lib/supabase'
import { validarApelido } from './formulas'
import type { Faccao, Profile, Wallet } from './types'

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
  hospital_ate: string | null
  faccao: Faccao | null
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
    hospitalAte: ms(r.hospital_ate),
    faccao: r.faccao,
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

function precisaBackend() {
  if (!supabase) throw new Error('Backend não configurado.')
  return supabase
}

/** Busca perfil e carteira do jogador logado. */
export async function carregarJogador(userId: string): Promise<{ profile: Profile; wallet: Wallet }> {
  const sb = precisaBackend()
  const [p, w] = await Promise.all([
    sb.from('profiles').select('*').eq('id', userId).single<ProfileRow>(),
    sb.from('wallets').select('suja, limpa, ficha, diamante').eq('user_id', userId).single<WalletRow>(),
  ])
  if (p.error) throw new Error(`Não deu pra carregar o perfil: ${p.error.message}`)
  if (w.error) throw new Error(`Não deu pra carregar a carteira: ${w.error.message}`)
  return { profile: toProfile(p.data), wallet: toWallet(w.data) }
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
