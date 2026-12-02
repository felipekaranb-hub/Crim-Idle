import { useEffect } from 'react'
import { carregarGolpes } from '../game/acoes'
import { carregarJogador } from '../game/conta'
import { serverNow, syncServerTime } from '../game/serverTime'
import { useGame } from '../game/store'
import type { Profile } from '../game/types'
import { supabase } from '../lib/supabase'

/** Perfil de vitrine para o modo dev (sem backend). Só exibição, nada é salvo. */
function perfilDev(): Profile {
  const agora = serverNow()
  return {
    id: 'dev',
    apelido: 'pivete_dev',
    nivel: 1,
    xp: 0,
    atributos: { forca: 1, malicia: 5, labia: 1, volante: 1, hacker: 1 },
    pontosLivres: 0,
    disposicao: 100,
    disposicaoEm: agora,
    calor: 0,
    calorEm: agora,
    presoAte: null,
    presoTier: null,
    fugaTentada: false,
    hospitalAte: null,
    faccao: null,
  }
}

/**
 * Liga o Supabase Auth ao store: escuta login/logout, carrega perfil + carteira
 * do banco e recarrega quando o app volta ao primeiro plano (idle offline).
 */
export function useSessao() {
  useEffect(() => {
    const { setSessao, setErro, setGolpes, hydrate, reset } = useGame.getState()

    if (!supabase) {
      hydrate(perfilDev(), { suja: 0, limpa: 0, ficha: 0, diamante: 0 })
      setSessao('dev')
      return
    }

    let ativo = true
    // undefined = ainda não ouvimos o Auth; null = sem sessão.
    let userId: string | null | undefined = undefined

    async function carregar(id: string) {
      try {
        const [{ profile, wallet, maestria }, golpes] = await Promise.all([
          carregarJogador(id),
          useGame.getState().golpes.length ? Promise.resolve(null) : carregarGolpes(),
        ])
        if (!ativo || userId !== id) return
        if (golpes) setGolpes(golpes)
        hydrate(profile, wallet, maestria)
      } catch (e) {
        if (!ativo || userId !== id) return
        setErro(e instanceof Error ? e.message : String(e))
      }
      setSessao('logado')
    }

    const { data } = supabase.auth.onAuthStateChange((_evento, session) => {
      const id = session?.user.id ?? null
      if (id === userId) return // refresh de token etc.
      userId = id
      if (!id) {
        reset()
        setSessao('deslogado')
        return
      }
      setSessao('carregando')
      // Não chamar o supabase dentro do callback do Auth (trava o lock da sessão).
      setTimeout(() => {
        void syncServerTime()
        void carregar(id)
      }, 0)
    })

    const aoVoltar = () => {
      if (document.visibilityState === 'visible' && userId) void carregar(userId)
    }
    document.addEventListener('visibilitychange', aoVoltar)

    return () => {
      ativo = false
      data.subscription.unsubscribe()
      document.removeEventListener('visibilitychange', aoVoltar)
    }
  }, [])
}
