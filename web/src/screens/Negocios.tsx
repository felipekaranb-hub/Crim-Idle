import { useState } from 'react'
import { Barra } from '../components/Barra'
import { Cena } from '../components/Cena'
import { coletar, subirNegocio } from '../game/acoes'
import {
  capacidadeCofre,
  chanceBatidaPorHora,
  cofreAtual,
  custoNegocio,
  estaAberto,
  faixaCalor,
  niveisQueDa,
  producaoNegocio,
} from '../game/formulas'
import { useGame } from '../game/store'
import type { MeuNegocio, Negocio } from '../game/types'
import { useCalor } from '../hooks/useCalor'
import { useServerNow } from '../hooks/useServerNow'
import { formatGrana, formatarTempo } from '../lib/format'

const card = 'rounded-xl border border-muro bg-concreto p-4'

function CardNegocio({ negocio, meu, agora, liquidadoEm, suja, nivelJogador, ocupado, onSubir }: {
  negocio: Negocio
  meu?: MeuNegocio
  agora: number
  liquidadoEm: number
  suja: number
  nivelJogador: number
  ocupado: boolean
  onSubir: (qtd: number) => void
}) {
  const nivel = meu?.nivel ?? 0
  const travado = nivelJogador < negocio.nivelMin
  const aberto = meu ? estaAberto(meu, agora) : true
  const cofre = meu ? cofreAtual(negocio, meu, liquidadoEm, agora) : 0
  const cap = meu ? capacidadeCofre(negocio, meu.nivel) : 0
  const porHora = producaoNegocio(negocio.producaoBase, Math.max(1, nivel)) * 3600
  const custo1 = custoNegocio(negocio.custoBase, nivel, 1)
  const custo10 = custoNegocio(negocio.custoBase, nivel, 10)
  const max = niveisQueDa(negocio.custoBase, nivel, suja)

  return (
    <article className={`${card} ${travado ? 'opacity-60' : ''}`}>
      {meu ? (
        <Cena negocioId={negocio.id} nivel={meu.nivel} fechado={!aberto} cheio={cofre >= cap} />
      ) : (
        <div className="flex h-20 items-center justify-center rounded-lg border border-dashed border-muro text-xs text-zinc-500">
          {travado ? `Libera no nível ${negocio.nivelMin}` : 'Ponto à venda'}
        </div>
      )}

      <header className="mt-3 flex items-start justify-between gap-2">
        <div className="min-w-0">
          <h2 className="font-bold">{negocio.nome}</h2>
          <p className="text-sm text-zinc-400">{negocio.descricao}</p>
        </div>
        {meu && (
          <div className="text-right">
            <p className="text-[10px] uppercase text-zinc-500">Nível</p>
            <p className="text-xl font-black leading-none tabular-nums">{meu.nivel}</p>
          </div>
        )}
      </header>

      <p className="mt-2 text-xs text-zinc-400">
        {meu ? 'Produz' : 'Nível 1 produz'}{' '}
        <span className="font-semibold text-suja">{formatGrana(porHora)} GS/h</span>
      </p>

      {meu && (
        <div className="mt-3">
          <div className="mb-1 flex justify-between text-xs text-zinc-400">
            <span>Cofre</span>
            <span className="tabular-nums">
              {formatGrana(cofre)} / {formatGrana(cap)}
            </span>
          </div>
          <Barra valor={cofre} max={cap} cor={cofre >= cap ? 'bg-ficha' : 'bg-suja'} rotulo={`Cofre do ${negocio.nome}`} />
          {!aberto && meu.fechadoAte && (
            <p className="mt-2 text-xs font-semibold text-sirene">
              Fechado pela polícia. Reabre em {formatarTempo(meu.fechadoAte - agora)}.
            </p>
          )}
        </div>
      )}

      {!travado && (
        <div className="mt-3 grid grid-cols-3 gap-2">
          {[
            { qtd: 1, rotulo: meu ? '+1' : 'Comprar', custo: custo1 },
            { qtd: 10, rotulo: '+10', custo: custo10 },
            { qtd: max, rotulo: `+${max} (máx)`, custo: custoNegocio(negocio.custoBase, nivel, Math.max(1, max)) },
          ].map((b) => (
            <button
              key={b.rotulo}
              type="button"
              onClick={() => onSubir(b.qtd)}
              disabled={ocupado || b.qtd < 1 || b.custo > suja}
              className="flex flex-col items-center rounded-lg bg-suja py-1.5 text-asfalto active:brightness-90 disabled:bg-muro disabled:text-zinc-500"
            >
              <span className="text-sm font-bold">{b.qtd < 1 ? 'Máx' : b.rotulo}</span>
              <span className="text-[10px] tabular-nums">{b.qtd < 1 ? '—' : `${formatGrana(b.custo)} GS`}</span>
            </button>
          ))}
        </div>
      )}
    </article>
  )
}

export function Negocios() {
  const profile = useGame((s) => s.profile)
  const wallet = useGame((s) => s.wallet)
  const catalogo = useGame((s) => s.negocios)
  const meus = useGame((s) => s.meusNegocios)
  const sessao = useGame((s) => s.sessao)
  const agora = useServerNow()
  const calor = useCalor(agora)
  const [ocupado, setOcupado] = useState(false)
  const [msg, setMsg] = useState<{ ok: boolean; texto: string } | null>(null)

  if (!profile) return null
  if (sessao === 'dev') {
    return (
      <section className="flex flex-1 flex-col gap-3 p-4">
        <h1 className="text-xl font-black">Negócios</h1>
        <p className={`${card} text-sm text-zinc-400`}>Os negócios moram no servidor. Configure o Supabase para jogar.</p>
      </section>
    )
  }

  const faixa = faixaCalor(calor)
  const total = meus.reduce((s, m) => {
    const n = catalogo.find((c) => c.id === m.negocioId)
    return n ? s + cofreAtual(n, m, profile.liquidadoEm, agora) : s
  }, 0)
  const porHora = meus.reduce((s, m) => {
    const n = catalogo.find((c) => c.id === m.negocioId)
    return n && estaAberto(m, agora) ? s + producaoNegocio(n.producaoBase, m.nivel) * 3600 : s
  }, 0)

  async function executar(acao: () => Promise<string>) {
    setOcupado(true)
    setMsg(null)
    try {
      setMsg({ ok: true, texto: await acao() })
    } catch (e) {
      setMsg({ ok: false, texto: e instanceof Error ? e.message : String(e) })
    } finally {
      setOcupado(false)
    }
  }

  return (
    <section className="flex flex-1 flex-col gap-3 p-4">
      <header className="flex items-end justify-between">
        <h1 className="text-xl font-black">Negócios</h1>
        <p className="text-right text-xs text-zinc-400">
          Calor <span className="font-semibold text-zinc-200">{Math.floor(calor)}</span> · {faixa.nome}
          {chanceBatidaPorHora(calor) > 0 && (
            <span className="block text-sirene">
              {Math.round(chanceBatidaPorHora(calor) * 100)}% de batida por hora
            </span>
          )}
        </p>
      </header>

      <div className={`${card} flex items-center justify-between gap-3`}>
        <div>
          <p className="text-xs uppercase tracking-wide text-zinc-500">Nos cofres</p>
          <p className="text-2xl font-black tabular-nums text-suja">{formatGrana(total)}</p>
          <p className="text-xs text-zinc-500">{formatGrana(porHora)} GS/h · cofre guarda 8 h</p>
        </div>
        <button
          type="button"
          disabled={ocupado || total < 1}
          onClick={() =>
            executar(async () => {
              const r = await coletar()
              return `Coletou ${formatGrana(r.total)} GS`
            })
          }
          className="rounded-lg bg-suja px-4 py-3 font-bold text-asfalto active:brightness-90 disabled:bg-muro disabled:text-zinc-500"
        >
          Coletar
        </button>
      </div>

      {msg && (
        <p
          role={msg.ok ? 'status' : 'alert'}
          className={`rounded-lg p-3 text-sm ${msg.ok ? 'bg-suja/10 text-suja' : 'border border-sirene/40 bg-sirene/10 text-sirene'}`}
        >
          {msg.texto}
        </p>
      )}

      {catalogo.map((n) => (
        <CardNegocio
          key={n.id}
          negocio={n}
          meu={meus.find((m) => m.negocioId === n.id)}
          agora={agora}
          liquidadoEm={profile.liquidadoEm}
          suja={wallet.suja}
          nivelJogador={profile.nivel}
          ocupado={ocupado}
          onSubir={(qtd) =>
            executar(async () => {
              const r = await subirNegocio(n.id, qtd)
              return `${n.nome} no nível ${r.nivel} (−${formatGrana(r.custo)} GS)`
            })
          }
        />
      ))}

      <p className="text-center text-xs text-zinc-600">Boate, Laboratório e Contrabando chegam depois.</p>
    </section>
  )
}
