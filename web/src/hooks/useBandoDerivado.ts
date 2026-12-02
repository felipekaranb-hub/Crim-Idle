import {
  atributosDe,
  atributosTotais,
  capacidadeCofre,
  habilidadesEscaladas,
  taxaAuto,
  taxaNegocio,
} from '../game/formulas'
import { useGame } from '../game/store'
import type { Atributos, Habilidade, Negocio } from '../game/types'

/** Atributos com o bando escalado e as habilidades ativas no golpe. */
export function useAtributosTotais(): { attrs: Atributos | null; habs: Habilidade[] } {
  const profile = useGame((s) => s.profile)
  const bando = useGame((s) => s.bando)
  const personagens = useGame((s) => s.personagens)
  if (!profile) return { attrs: null, habs: [] }
  return { attrs: atributosTotais(profile, bando, personagens), habs: habilidadesEscaladas(bando, personagens) }
}

/** GS/s de cada negócio do jogador, com gerente. */
export function useTaxas(): Record<string, number> {
  const meus = useGame((s) => s.meusNegocios)
  const catalogo = useGame((s) => s.negocios)
  const bando = useGame((s) => s.bando)
  const personagens = useGame((s) => s.personagens)
  const taxas: Record<string, number> = {}
  for (const m of meus) {
    const n = catalogo.find((c) => c.id === m.negocioId) as Negocio | undefined
    if (!n) continue
    const ger = bando.find((b) => b.gerenteDe === n.id)
    const p = personagens.find((x) => x.id === ger?.personagemId)
    taxas[n.id] = taxaNegocio(n, m.nivel, p && ger ? { p, fama: ger.fama } : undefined, m.marcos)
  }
  return taxas
}

/** GS juntado pelos auto-golpes agora (só exibição; teto de 8 h como o cofre). */
export function useAutoTotal(agora: number): number {
  const profile = useGame((s) => s.profile)
  const bando = useGame((s) => s.bando)
  const personagens = useGame((s) => s.personagens)
  const golpes = useGame((s) => s.golpes)
  if (!profile) return 0
  const segundos = Math.max(0, agora - profile.liquidadoEm) / 1000
  return bando.reduce((s, b) => {
    const g = golpes.find((x) => x.id === b.autoGolpe)
    const p = personagens.find((x) => x.id === b.personagemId)
    if (!g || !p) return s + b.autoCofre
    const taxa = taxaAuto(g, profile.atributos, atributosDe(p, b.fama))
    return s + Math.min(capacidadeCofre(taxa), b.autoCofre + taxa * segundos)
  }, 0)
}
