import { calorAtual, estaAberto } from '../game/formulas'
import { useGame } from '../game/store'

/** Calor agora: cai 5/h, cada negócio aberto esquenta 0,5/h. */
export function useCalor(agora: number): number {
  const profile = useGame((s) => s.profile)
  const meus = useGame((s) => s.meusNegocios)
  if (!profile) return 0
  const abertos = meus.filter((m) => estaAberto(m, agora)).length
  return calorAtual(profile.calor, profile.calorEm, agora, abertos)
}
