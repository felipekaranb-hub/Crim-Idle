import { useState } from 'react'
import { coletar, marcarEventosVistos } from '../game/acoes'
import { cofreAtual } from '../game/formulas'
import { useGame } from '../game/store'
import { formatGrana, formatarTempo } from '../lib/format'
import { serverNow } from '../game/serverTime'
import { useAutoTotal, useTaxas } from '../hooks/useBandoDerivado'

/**
 * Tela "Enquanto você tava fora...": o que os negócios juntaram e as batidas
 * que rolaram. Aparece ao abrir o app (ou voltar depois de um tempo).
 */
export function EnquantoFora({ onFechar }: { onFechar: () => void }) {
  const profile = useGame((s) => s.profile)
  const catalogo = useGame((s) => s.negocios)
  const meus = useGame((s) => s.meusNegocios)
  const eventos = useGame((s) => s.eventos)
  const taxas = useTaxas()
  const autoTotal = useAutoTotal(serverNow())
  const [ocupado, setOcupado] = useState(false)
  const [erro, setErro] = useState<string | null>(null)
  if (!profile) return null

  const agora = serverNow()
  const linhas = [
    ...meus.map((m) => ({
      nome: catalogo.find((c) => c.id === m.negocioId)?.nome ?? m.negocioId,
      valor: cofreAtual(m, taxas[m.negocioId] ?? 0, profile.liquidadoEm, agora),
    })),
    { nome: 'Auto-golpes do bando', valor: autoTotal },
  ].filter((l) => l.valor >= 1)
  const total = linhas.reduce((s, l) => s + l.valor, 0)
  const batidas = eventos.filter((e) => e.tipo === 'batida')
  const nomeDe = (id?: string) => catalogo.find((c) => c.id === id)?.nome ?? id

  async function agir(acao: () => Promise<unknown>) {
    setOcupado(true)
    setErro(null)
    try {
      await acao()
      onFechar()
    } catch (e) {
      setErro(e instanceof Error ? e.message : String(e))
    } finally {
      setOcupado(false)
    }
  }

  return (
    <div className="fixed inset-0 z-20 flex items-end justify-center bg-black/70 p-3 sm:items-center" role="dialog" aria-modal="true" aria-labelledby="fora-titulo">
      <div className="w-full max-w-md rounded-2xl border border-muro bg-concreto p-5">
        <h2 id="fora-titulo" className="text-lg font-black">Enquanto você tava fora...</h2>

        {linhas.length > 0 && (
          <ul className="mt-3 flex flex-col gap-1.5 text-sm">
            {linhas.map((l) => (
              <li key={l.nome} className="flex justify-between">
                <span className="text-zinc-300">{l.nome}</span>
                <span className="font-semibold tabular-nums text-suja">+{formatGrana(l.valor)}</span>
              </li>
            ))}
            <li className="mt-1 flex justify-between border-t border-muro pt-2 font-bold">
              <span>Total nos cofres</span>
              <span className="tabular-nums text-suja">{formatGrana(total)} GS</span>
            </li>
          </ul>
        )}

        {batidas.length > 0 && (
          <ul className="mt-4 flex flex-col gap-2">
            {batidas.map((b) => {
              const ate = b.dados.ate ? new Date(b.dados.ate).getTime() : 0
              return (
                <li key={b.id} className="rounded-lg border border-sirene/40 bg-sirene/10 p-3 text-sm">
                  <p className="font-bold text-sirene">🚨 Batida no {nomeDe(b.dados.negocio)}</p>
                  <p className="text-zinc-300">
                    Levaram {formatGrana(Number(b.dados.confiscado ?? 0))} GS do cofre.
                    {ate > agora ? ` Reabre em ${formatarTempo(ate - agora)}.` : ' Já reabriu.'}
                  </p>
                </li>
              )
            })}
          </ul>
        )}

        {erro && <p role="alert" className="mt-3 text-sm text-sirene">{erro}</p>}

        <div className="mt-5 grid grid-cols-2 gap-2">
          <button
            type="button"
            disabled={ocupado}
            onClick={() => agir(marcarEventosVistos)}
            className="rounded-lg border border-muro py-3 text-sm font-semibold text-zinc-300"
          >
            Depois
          </button>
          <button
            type="button"
            disabled={ocupado || total < 1}
            onClick={() => agir(coletar)}
            className="rounded-lg bg-suja py-3 font-bold text-asfalto active:brightness-90 disabled:bg-muro disabled:text-zinc-500"
          >
            {ocupado ? 'Aguenta aí...' : 'Coletar'}
          </button>
        </div>
      </div>
    </div>
  )
}
