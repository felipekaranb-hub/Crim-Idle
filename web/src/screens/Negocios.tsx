import { useState } from 'react'
import { Barra } from '../components/Barra'
import { Cena } from '../components/Cena'
import {
  alternarFachada,
  coletar,
  escalar,
  iniciarReforma,
  pagarArrego,
  subirFachada,
  subirNegocio,
} from '../game/acoes'
import {
  ATRIBUTOS,
  CRESCE_FACHADA,
  capacidadeFachada,
  custoArrego,
  custoReforma,
  perdaFachada,
  atributoPersonagem,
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
import type { Fachada, MeuNegocio, MinhaFachada, Negocio } from '../game/types'
import { useAutoTotal, useTaxas } from '../hooks/useBandoDerivado'
import { useCalor } from '../hooks/useCalor'
import { useServerNow } from '../hooks/useServerNow'
import { formatGrana, formatarTempo } from '../lib/format'

const card = 'rounded-xl border border-muro bg-concreto p-4'

function CardNegocio({
  negocio,
  meu,
  taxa,
  agora,
  liquidadoEm,
  suja,
  limpa,
  nivelJogador,
  ocupado,
  onSubir,
  onGerente,
  onArrego,
  onReforma,
}: {
  negocio: Negocio
  meu?: MeuNegocio
  /** GS/s com gerente (0 se ainda não tem o negócio). */
  taxa: number
  agora: number
  liquidadoEm: number
  suja: number
  limpa: number
  nivelJogador: number
  ocupado: boolean
  onSubir: (qtd: number) => void
  onGerente: (personagemId: string | null) => void
  onArrego: () => void
  onReforma: () => void
}) {
  const custoArregoAgora = custoArrego(nivelJogador)
  const marcos = useGame((s) => s.marcos)
  const emObra = !!meu?.obraAte && meu.obraAte > agora
  const proxMarco = meu ? marcos.find((m) => m.indice === meu.marcos + 1) : undefined
  const custoRef = proxMarco ? custoReforma(negocio.custoBase, proxMarco.nivel, proxMarco.multCusto) : 0
  const bando = useGame((s) => s.bando)
  const personagens = useGame((s) => s.personagens)
  const gerente = bando.find((b) => b.gerenteDe === negocio.id)
  const gerenteP = personagens.find((p) => p.id === gerente?.personagemId)
  const nivel = meu?.nivel ?? 0
  const travado = nivelJogador < negocio.nivelMin
  const aberto = meu ? estaAberto(meu, agora) : true
  const cofre = meu ? cofreAtual(meu, taxa, liquidadoEm, agora) : 0
  const cap = capacidadeCofre(taxa)
  const porHora = (meu ? taxa : producaoNegocio(negocio.producaoBase, 1)) * 3600
  const semGerente = producaoNegocio(negocio.producaoBase, Math.max(1, nivel), meu?.marcos ?? 0) * 3600
  const bonusGerente = meu && gerente ? Math.round((porHora / semGerente - 1) * 100) : 0
  const nomeAttr = ATRIBUTOS.find((a) => a.key === negocio.gerenteAtributo)?.nome
  const custo1 = custoNegocio(negocio.custoBase, nivel, 1)
  const custo10 = custoNegocio(negocio.custoBase, nivel, 10)
  const max = niveisQueDa(negocio.custoBase, nivel, suja)

  return (
    <article className={`${card} ${travado ? 'opacity-60' : ''}`}>
      {meu ? (
        <Cena
          negocioId={negocio.id}
          nivel={meu.nivel}
          fechado={!aberto}
          cheio={cofre >= cap}
          obra={emObra}
          marcos={meu.marcos}
        />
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
        {bonusGerente > 0 && <span className="text-zinc-500"> (gerente +{bonusGerente}%)</span>}
      </p>

      {meu && (
        <label className="mt-2 flex items-center justify-between gap-2 text-xs text-zinc-400">
          <span>
            Gerente <span className="text-zinc-600">(usa {nomeAttr})</span>
          </span>
          <select
            value={gerente?.personagemId ?? ''}
            disabled={ocupado}
            onChange={(e) => onGerente(e.target.value || null)}
            className="max-w-[60%] rounded-md border border-muro bg-asfalto px-2 py-1 text-zinc-200"
            aria-label={`Gerente do ${negocio.nome}`}
          >
            <option value="">Sem gerente</option>
            {bando.map((b) => {
              const p = personagens.find((x) => x.id === b.personagemId)
              if (!p) return null
              const onde = b.escalado ? ' · no golpe' : b.gerenteDe && b.gerenteDe !== negocio.id ? ' · gerente' : b.autoGolpe ? ' · auto' : ''
              return (
                <option key={b.personagemId} value={b.personagemId}>
                  {p.nome} ({nomeAttr} {atributoPersonagem(p.atributos[negocio.gerenteAtributo], b.fama)}){onde}
                </option>
              )
            })}
          </select>
        </label>
      )}
      {gerenteP && gerenteP.habilidade.tipo.startsWith('gerente_') && (
        <p className="mt-1 text-xs text-ficha">{gerenteP.habilidadeTexto}</p>
      )}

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
            <div className="mt-2 flex items-center justify-between gap-2">
              <p className="text-xs font-semibold text-sirene">
                Fechado pela polícia. Reabre em {formatarTempo(meu.fechadoAte - agora)}.
              </p>
              <button
                type="button"
                disabled={ocupado || limpa < custoArregoAgora}
                onClick={onArrego}
                className="shrink-0 rounded-lg bg-limpa px-2 py-1.5 text-xs font-bold text-asfalto disabled:bg-muro disabled:text-zinc-500"
              >
                Arrego {formatGrana(custoArregoAgora)} GL
              </button>
            </div>
          )}
        </div>
      )}

      {meu && emObra && meu.obraAte && (
        <p className="mt-3 rounded-lg bg-ficha/10 p-2 text-xs font-semibold text-ficha">
          🚧 Reforma em obra: termina em {formatarTempo(meu.obraAte - agora)}. Produz normal, mas não sobe de nível.
        </p>
      )}
      {meu && !emObra && proxMarco && (
        <div className="mt-3 flex items-center justify-between gap-2 rounded-lg border border-limpa/30 p-2 text-xs">
          <span className="text-zinc-400">
            Reforma {proxMarco.indice} (nível {proxMarco.nivel}): <span className="font-semibold text-limpa">produção ×2</span>
            , obra de {proxMarco.horas < 1 ? `${Math.round(proxMarco.horas * 60)} min` : `${proxMarco.horas} h`}
          </span>
          <button
            type="button"
            disabled={ocupado || meu.nivel < proxMarco.nivel || limpa < custoRef}
            onClick={onReforma}
            className="shrink-0 rounded-lg bg-limpa px-2 py-1.5 font-bold text-asfalto disabled:bg-muro disabled:text-zinc-500"
          >
            {meu.nivel < proxMarco.nivel ? `No nível ${proxMarco.nivel}` : `Reformar ${formatGrana(custoRef)} GL`}
          </button>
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
              disabled={ocupado || emObra || b.qtd < 1 || b.custo > suja}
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

function CardFachada({ fachada, minha, suja, nivelJogador, ocupado, onSubir, onAlternar }: {
  fachada: Fachada
  minha?: MinhaFachada
  suja: number
  nivelJogador: number
  ocupado: boolean
  onSubir: (qtd: number) => void
  onAlternar: (ativa: boolean) => void
}) {
  const nivel = minha?.nivel ?? 0
  const travado = nivelJogador < fachada.nivelMin
  const cap = capacidadeFachada(fachada.capacidadeBase, Math.max(1, nivel))
  const perda = perdaFachada(fachada.perdaBase, Math.max(1, nivel))
  const max = niveisQueDa(fachada.custoBase, nivel, suja, CRESCE_FACHADA)
  const botoes = [
    { qtd: 1, rotulo: minha ? '+1' : 'Comprar' },
    { qtd: 5, rotulo: '+5' },
    { qtd: max, rotulo: `+${max} (máx)` },
  ]
  return (
    <article className={`${card} ${travado ? 'opacity-60' : ''}`}>
      {minha ? (
        <Cena negocioId={fachada.id} nivel={nivel} fechado={false} parado={!minha.ativa} cheio={false} />
      ) : (
        <div className="flex h-20 items-center justify-center rounded-lg border border-dashed border-muro text-xs text-zinc-500">
          {travado ? `Libera no nível ${fachada.nivelMin}` : 'Ponto à venda'}
        </div>
      )}
      <header className="mt-3 flex items-start justify-between gap-2">
        <div className="min-w-0">
          <h3 className="font-bold">{fachada.nome}</h3>
          <p className="text-sm text-zinc-400">{fachada.descricao}</p>
        </div>
        {minha && (
          <div className="text-right">
            <p className="text-[10px] uppercase text-zinc-500">Nível</p>
            <p className="text-xl font-black leading-none tabular-nums">{nivel}</p>
          </div>
        )}
      </header>
      <p className="mt-2 text-xs text-zinc-400">
        {minha ? 'Lava' : 'Nível 1 lava'} <span className="font-semibold text-suja">{formatGrana(cap)} GS/h</span> →{' '}
        <span className="font-semibold text-limpa">{formatGrana(cap * (1 - perda))} GL/h</span> (perde{' '}
        {Math.round(perda * 100)}%)
      </p>
      {minha && (
        <button
          type="button"
          disabled={ocupado}
          onClick={() => onAlternar(!minha.ativa)}
          className={`mt-2 w-full rounded-lg border py-1.5 text-xs font-semibold ${
            minha.ativa ? 'border-limpa/50 text-limpa' : 'border-muro text-zinc-400'
          }`}
        >
          {minha.ativa ? 'Lavando · toque para parar' : 'Parado · toque para lavar'}
        </button>
      )}
      {!travado && (
        <div className="mt-3 grid grid-cols-3 gap-2">
          {botoes.map((b) => {
            const custo = custoNegocio(fachada.custoBase, nivel, Math.max(1, b.qtd), CRESCE_FACHADA)
            return (
              <button
                key={b.rotulo}
                type="button"
                onClick={() => onSubir(b.qtd)}
                disabled={ocupado || b.qtd < 1 || custo > suja}
                className="flex flex-col items-center rounded-lg bg-suja py-1.5 text-asfalto active:brightness-90 disabled:bg-muro disabled:text-zinc-500"
              >
                <span className="text-sm font-bold">{b.qtd < 1 ? 'Máx' : b.rotulo}</span>
                <span className="text-[10px] tabular-nums">{b.qtd < 1 ? '—' : `${formatGrana(custo)} GS`}</span>
              </button>
            )
          })}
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
  const taxas = useTaxas()
  const fachadas = useGame((s) => s.fachadas)
  const minhas = useGame((s) => s.minhasFachadas)
  const autoTotal = useAutoTotal(agora)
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
  const total =
    meus.reduce((s, m) => s + cofreAtual(m, taxas[m.negocioId] ?? 0, profile.liquidadoEm, agora), 0) + autoTotal
  const porHora = meus.reduce((s, m) => (estaAberto(m, agora) ? s + (taxas[m.negocioId] ?? 0) * 3600 : s), 0)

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
          <p className="text-xs text-zinc-500">
            {formatGrana(porHora)} GS/h · cofre guarda 8 h
            {autoTotal >= 1 && ` · auto-golpes ${formatGrana(autoTotal)}`}
          </p>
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

      {calor >= 40 && (
        <button
          type="button"
          disabled={ocupado || wallet.limpa < custoArrego(profile.nivel)}
          onClick={() =>
            executar(async () => `Arrego pago (${formatGrana(await pagarArrego())} GL). Calor −30.`)
          }
          className="rounded-lg border border-limpa/50 bg-limpa/10 py-2 text-sm font-semibold text-limpa disabled:opacity-40"
        >
          Pagar arrego: −30 de calor ({formatGrana(custoArrego(profile.nivel))} GL)
        </button>
      )}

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
          taxa={taxas[n.id] ?? 0}
          agora={agora}
          liquidadoEm={profile.liquidadoEm}
          suja={wallet.suja}
          limpa={wallet.limpa}
          nivelJogador={profile.nivel}
          ocupado={ocupado}
          onSubir={(qtd) =>
            executar(async () => {
              const r = await subirNegocio(n.id, qtd)
              return `${n.nome} no nível ${r.nivel} (−${formatGrana(r.custo)} GS)`
            })
          }
          onGerente={(pid) =>
            executar(async () => {
              const atual = useGame.getState().bando.find((b) => b.gerenteDe === n.id)
              if (pid) await escalar(pid, 'gerente', n.id)
              else if (atual) await escalar(atual.personagemId, 'nenhum')
              return pid ? `Novo gerente no ${n.nome}` : `${n.nome} sem gerente`
            })
          }
          onReforma={() =>
            executar(async () => {
              const r = await iniciarReforma(n.id)
              return `Obra no ${n.nome} começou (−${formatGrana(r.custo)} GL).`
            })
          }
          onArrego={() =>
            executar(async () => {
              const c = await pagarArrego(n.id)
              return `Arrego pago (${formatGrana(c)} GL). ${n.nome} reaberto e calor −30.`
            })
          }
        />
      ))}

      <h2 className="mt-2 text-lg font-black">Lavagem</h2>
      <p className="-mt-2 text-xs text-zinc-400">
        A fachada lava grana suja da sua carteira e devolve grana limpa, com perda. Grana limpa paga fiança e arrego (e,
        depois, reformas). Cada fachada ligada esquenta 0,5 de calor por hora.
      </p>
      {fachadas.map((f) => (
        <CardFachada
          key={f.id}
          fachada={f}
          minha={minhas.find((m) => m.fachadaId === f.id)}
          suja={wallet.suja}
          nivelJogador={profile.nivel}
          ocupado={ocupado}
          onSubir={(qtd) =>
            executar(async () => {
              const r = await subirFachada(f.id, qtd)
              return `${f.nome} no nível ${r.nivel} (−${formatGrana(r.custo)} GS)`
            })
          }
          onAlternar={(ativa) =>
            executar(async () => {
              await alternarFachada(f.id, ativa)
              return ativa ? `${f.nome} lavando` : `${f.nome} parado`
            })
          }
        />
      ))}

      <p className="text-center text-xs text-zinc-600">
        Boate, Laboratório, Contrabando e as outras fachadas chegam depois.
      </p>
    </section>
  )
}
