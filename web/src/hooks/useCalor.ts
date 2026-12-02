import { calorAtual, calorNegocio, estaAberto } from '../game/formulas'
import { useGame } from '../game/store'

/**
 * Calor agora (SQL: liquidar): cai 5/h, cada negócio aberto esquenta 0,5/h
 * (menos com gerente que esfria) e cada auto-golpe esquenta metade do calor
 * do golpe no ritmo da disposição; cada fachada ativa esquenta 0,5/h.
 */
export function useCalor(agora: number): number {
  const profile = useGame((s) => s.profile)
  const meus = useGame((s) => s.meusNegocios)
  const bando = useGame((s) => s.bando)
  const personagens = useGame((s) => s.personagens)
  const golpes = useGame((s) => s.golpes)
  const fachadas = useGame((s) => s.minhasFachadas)
  if (!profile) return 0
  const negocios = meus
    .filter((m) => estaAberto(m, agora))
    .reduce((s, m) => {
      const ger = bando.find((b) => b.gerenteDe === m.negocioId)
      return s + calorNegocio(personagens.find((p) => p.id === ger?.personagemId))
    }, 0)
  const autos = bando.reduce((s, b) => {
    const g = golpes.find((x) => x.id === b.autoGolpe)
    return g ? s + (10 * g.calor) / g.disposicao : s
  }, 0)
  const lavagem = 0.5 * fachadas.filter((f) => f.ativa).length
  return calorAtual(profile.calor, profile.calorEm, agora, negocios + autos + lavagem)
}
