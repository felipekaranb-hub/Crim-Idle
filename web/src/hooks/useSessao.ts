import { useEffect } from 'react'
import {
  carregarBandoCatalogo,
  carregarFachadas,
  carregarGolpes,
  carregarMarcos,
  carregarNegocios,
  sincronizar,
} from '../game/acoes'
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
    liquidadoEm: agora,
    diarioEm: null,
  }
}

/**
 * Liga o Supabase Auth ao store: escuta login/logout, carrega perfil + carteira
 * do banco e recarrega quando o app volta ao primeiro plano (idle offline).
 */
export function useSessao() {
  useEffect(() => {
    const { setSessao, setErro, setCatalogos, hydrate, reset } = useGame.getState()

    if (!supabase) {
      hydrate(perfilDev(), { suja: 0, limpa: 0, ficha: 0, diamante: 0 })
      setSessao('dev')
      return
    }

    let ativo = true
    // undefined = ainda não ouvimos o Auth; null = sem sessão.
    let userId: string | null | undefined = undefined

    // Resumo "Enquanto você tava fora..." ao abrir e ao voltar depois de 5 min.
    let saiuEm: number | null = null
    let primeiraCarga = true

    async function carregar(id: string) {
      try {
        // O servidor calcula o tempo que passou antes de lermos o estado.
        await sincronizar()
        const precisaCatalogo = useGame.getState().negocios.length === 0
        const [jogador, catalogos] = await Promise.all([
          carregarJogador(id),
          precisaCatalogo
            ? Promise.all([carregarGolpes(), carregarNegocios(), carregarBandoCatalogo(), carregarFachadas(), carregarMarcos()])
            : Promise.resolve(null),
        ])
        if (!ativo || userId !== id) return
        if (catalogos)
          setCatalogos({ golpes: catalogos[0], negocios: catalogos[1], ...catalogos[2], fachadas: catalogos[3], marcos: catalogos[4] })
        hydrate(jogador.profile, jogador.wallet, jogador)
        const longe = saiuEm !== null && Date.now() - saiuEm > 5 * 60_000
        const temAlgo =
          jogador.eventos.length > 0 ||
          jogador.negocios.some((n) => n.cofre >= 1) ||
          jogador.bando.some((b) => b.autoCofre >= 1)
        if ((primeiraCarga || longe) && temAlgo) useGame.getState().setResumo(true)
        primeiraCarga = false
        saiuEm = null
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
        primeiraCarga = true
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
      if (document.visibilityState === 'hidden') saiuEm = Date.now()
      else if (userId) void carregar(userId)
    }
    document.addEventListener('visibilitychange', aoVoltar)

    return () => {
      ativo = false
      data.subscription.unsubscribe()
      document.removeEventListener('visibilitychange', aoVoltar)
    }
  }, [])
}
