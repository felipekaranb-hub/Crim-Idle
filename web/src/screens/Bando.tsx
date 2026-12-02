import { useState } from 'react'
import { escalar, resgatarDiario, tirar, type Lugar } from '../game/acoes'
import {
  ATRIBUTOS,
  BANDO_MAX,
  MAESTRIA_AUTO,
  PITY_EPICO,
  PITY_LENDARIO,
  PITY_SUAVE,
  atributosDe,
  estrelasFama,
  proximaFama,
} from '../game/formulas'
import { serverNow } from '../game/serverTime'
import { useGame } from '../game/store'
import type { MeuPersonagem, Personagem, RaridadeId, ResultadoTiro } from '../game/types'

const card = 'rounded-xl border border-muro bg-concreto p-4'

const corRaridade: Record<RaridadeId, string> = {
  comum: 'text-zinc-300 border-zinc-600',
  incomum: 'text-suja border-suja/60',
  raro: 'text-limpa border-limpa/60',
  epico: 'text-diamante border-diamante/60',
  lendario: 'text-ficha border-ficha/70',
}
const nomeRaridade: Record<RaridadeId, string> = {
  comum: 'Comum',
  incomum: 'Incomum',
  raro: 'Raro',
  epico: 'Épico',
  lendario: 'Lendário',
}
const ordemRaridade: RaridadeId[] = ['lendario', 'epico', 'raro', 'incomum', 'comum']

function Estrelas({ n }: { n: number }) {
  return (
    <span className="text-ficha" aria-label={`${n} de 5 estrelas`}>
      {'★'.repeat(n)}
      <span className="text-zinc-700">{'★'.repeat(5 - n)}</span>
    </span>
  )
}

function hojeBrasilia(): string {
  return new Date(serverNow()).toLocaleDateString('en-CA', { timeZone: 'America/Sao_Paulo' })
}

function Recrutar() {
  const wallet = useGame((s) => s.wallet)
  const gacha = useGame((s) => s.gacha)
  const profile = useGame((s) => s.profile)
  const raridades = useGame((s) => s.raridades)
  const personagens = useGame((s) => s.personagens)
  const [ocupado, setOcupado] = useState(false)
  const [erro, setErro] = useState<string | null>(null)
  const [resultado, setResultado] = useState<ResultadoTiro[] | null>(null)
  const [verTodos, setVerTodos] = useState(false)
  const jaResgatou = profile?.diarioEm === hojeBrasilia()

  async function agir(fn: () => Promise<void>) {
    setOcupado(true)
    setErro(null)
    try {
      await fn()
    } catch (e) {
      setErro(e instanceof Error ? e.message : String(e))
    } finally {
      setOcupado(false)
    }
  }

  const faltaEpico = PITY_EPICO - gacha.desdeEpico
  const faltaLendario = PITY_LENDARIO - gacha.desdeLendario

  return (
    <div className="flex flex-col gap-3">
      <div className={`${card} flex items-center justify-between gap-3`}>
        <div>
          <p className="text-xs uppercase tracking-wide text-zinc-500">Suas fichas</p>
          <p className="text-2xl font-black tabular-nums text-ficha">{wallet.ficha}</p>
          <p className="text-xs text-zinc-500">Fichas saem de golpes e da diária. Não se compram.</p>
        </div>
        <button
          type="button"
          disabled={ocupado || jaResgatou}
          onClick={() => agir(async () => void (await resgatarDiario()))}
          className="rounded-lg bg-ficha px-3 py-2 text-sm font-bold text-asfalto active:brightness-90 disabled:bg-muro disabled:text-zinc-500"
        >
          {jaResgatou ? 'Diária ok ✓' : '+2 diária'}
        </button>
      </div>

      <div className={card}>
        <h2 className="font-black">Recrutar pro bando</h2>
        <p className="mt-1 text-xs text-zinc-400">
          Épico ou melhor garantido em <span className="font-semibold text-diamante">{faltaEpico}</span> tiros ·
          lendário garantido em <span className="font-semibold text-ficha">{faltaLendario}</span>
          {gacha.desdeLendario + 1 >= PITY_SUAVE && ' (chance de lendário já subindo)'}
        </p>
        <div className="mt-3 grid grid-cols-2 gap-2">
          <button
            type="button"
            disabled={ocupado || wallet.ficha < 1}
            onClick={() => agir(async () => setResultado(await tirar(1)))}
            className="rounded-lg bg-suja py-3 font-bold text-asfalto active:brightness-90 disabled:bg-muro disabled:text-zinc-500"
          >
            Recrutar 1<span className="block text-[11px] font-normal">1 ficha</span>
          </button>
          <button
            type="button"
            disabled={ocupado || wallet.ficha < 10}
            onClick={() => agir(async () => setResultado(await tirar(10)))}
            className="rounded-lg bg-ficha py-3 font-bold text-asfalto active:brightness-90 disabled:bg-muro disabled:text-zinc-500"
          >
            Recrutar 10<span className="block text-[11px] font-normal">10 fichas · raro+ garantido</span>
          </button>
        </div>
        {erro && <p role="alert" className="mt-3 text-sm text-sirene">{erro}</p>}
      </div>

      {resultado && (
        <div className={card} role="status" aria-live="polite">
          <div className="flex items-center justify-between">
            <h2 className="font-black">Chegou no bando</h2>
            <button type="button" onClick={() => setResultado(null)} aria-label="Fechar" className="text-zinc-500">
              ✕
            </button>
          </div>
          <ul className="mt-2 grid grid-cols-2 gap-2">
            {resultado.map((t, i) => {
              const p = personagens.find((x) => x.id === t.personagemId)
              return (
                <li key={i} className={`rounded-lg border bg-asfalto p-2 ${corRaridade[t.raridade]}`}>
                  <p className="text-[10px] uppercase">{nomeRaridade[t.raridade]}</p>
                  <p className="text-sm font-bold text-zinc-100">{p?.nome ?? t.personagemId}</p>
                  <p className="text-[11px]">
                    {t.novo ? <span className="font-bold text-suja">NOVO!</span> : <>+1 fama · <Estrelas n={estrelasFama(t.fama)} /></>}
                  </p>
                </li>
              )
            })}
          </ul>
        </div>
      )}

      <details className={card} open={verTodos} onToggle={(e) => setVerTodos((e.target as HTMLDetailsElement).open)}>
        <summary className="cursor-pointer font-bold">Taxas e personagens</summary>
        <table className="mt-3 w-full text-sm">
          <thead>
            <tr className="text-left text-xs text-zinc-500">
              <th className="font-normal">Raridade</th>
              <th className="text-right font-normal">Chance por tiro</th>
            </tr>
          </thead>
          <tbody>
            {raridades.map((r) => (
              <tr key={r.id} className={corRaridade[r.id].split(' ')[0]}>
                <td>{r.nome}</td>
                <td className="text-right tabular-nums">{(r.chance * 100).toLocaleString('pt-BR')}%</td>
              </tr>
            ))}
          </tbody>
        </table>
        <ul className="mt-3 list-disc pl-4 text-xs text-zinc-400">
          <li>Épico ou melhor garantido a cada {PITY_EPICO} tiros sem.</li>
          <li>
            Lendário garantido a cada {PITY_LENDARIO} tiros sem; a partir do {PITY_SUAVE}º a chance sobe 5 pontos por
            tiro.
          </li>
          <li>Recrutar 10 garante pelo menos um raro ou melhor.</li>
          <li>Com o pity, na média sai 1 lendário a cada ~75 tiros e 1 épico ou melhor a cada ~20.</li>
          <li>Personagem repetido vira fama e sobe estrelas (+25% de atributos por estrela).</li>
          <li>Todas as rolagens são feitas no servidor. Fichas não se compram com dinheiro.</li>
        </ul>
        {ordemRaridade.map((r) => (
          <div key={r} className="mt-3">
            <p className={`text-xs font-bold uppercase ${corRaridade[r].split(' ')[0]}`}>{nomeRaridade[r]}</p>
            <ul className="text-xs text-zinc-400">
              {personagens
                .filter((p) => p.raridade === r)
                .map((p) => (
                  <li key={p.id}>
                    <span className="text-zinc-200">{p.nome}</span> — {p.habilidadeTexto}
                  </li>
                ))}
            </ul>
          </div>
        ))}
      </details>
    </div>
  )
}

function lugarAtual(m: MeuPersonagem): string {
  if (m.escalado) return 'golpe'
  if (m.gerenteDe) return `gerente:${m.gerenteDe}`
  if (m.autoGolpe) return `auto:${m.autoGolpe}`
  return 'nenhum'
}

function CardPersonagem({ m, p, ocupado, onLugar }: {
  m: MeuPersonagem
  p: Personagem
  ocupado: boolean
  onLugar: (valor: string) => void
}) {
  const meusNegocios = useGame((s) => s.meusNegocios)
  const negocios = useGame((s) => s.negocios)
  const golpes = useGame((s) => s.golpes)
  const maestria = useGame((s) => s.maestria)
  const est = estrelasFama(m.fama)
  const prox = proximaFama(m.fama)
  const attrs = atributosDe(p, m.fama)
  return (
    <article className={`rounded-xl border bg-concreto p-3 ${corRaridade[p.raridade]}`}>
      <header className="flex items-start justify-between gap-2">
        <div className="min-w-0">
          <p className="text-[10px] uppercase">{nomeRaridade[p.raridade]}</p>
          <h3 className="font-bold text-zinc-100">{p.nome}</h3>
        </div>
        <div className="text-right text-xs">
          <Estrelas n={est} />
          <p className="text-zinc-500">{prox ? `fama ${m.fama}/${prox}` : 'fama máxima'}</p>
        </div>
      </header>
      <p className="mt-1 text-xs text-zinc-400">{p.descricao}</p>
      <div className="mt-2 flex flex-wrap gap-1 text-[11px]">
        {ATRIBUTOS.filter((a) => attrs[a.key] > 0).map((a) => (
          <span key={a.key} className="rounded bg-muro px-1.5 py-0.5 text-zinc-200">
            {a.nome} {attrs[a.key]}
          </span>
        ))}
      </div>
      <p className="mt-2 text-xs text-ficha">{p.habilidadeTexto}</p>
      <label className="mt-2 flex items-center justify-between gap-2 text-xs text-zinc-400">
        <span>Onde está</span>
        <select
          value={lugarAtual(m)}
          disabled={ocupado}
          onChange={(e) => onLugar(e.target.value)}
          aria-label={`Lugar de ${p.nome}`}
          className="max-w-[65%] rounded-md border border-muro bg-asfalto px-2 py-1 text-zinc-200"
        >
          <option value="nenhum">Na quebrada (livre)</option>
          <option value="golpe">No bando do golpe</option>
          {meusNegocios.map((n) => (
            <option key={n.negocioId} value={`gerente:${n.negocioId}`}>
              Gerente: {negocios.find((x) => x.id === n.negocioId)?.nome}
            </option>
          ))}
          {golpes
            .filter((g) => (maestria[g.id]?.sucessos ?? 0) >= MAESTRIA_AUTO)
            .map((g) => (
              <option key={g.id} value={`auto:${g.id}`}>
                Auto-golpe: {g.nome}
              </option>
            ))}
        </select>
      </label>
    </article>
  )
}

function MeuBando() {
  const bando = useGame((s) => s.bando)
  const personagens = useGame((s) => s.personagens)
  const [ocupado, setOcupado] = useState(false)
  const [erro, setErro] = useState<string | null>(null)
  const escalados = bando.filter((b) => b.escalado).length
  const lista = bando
    .map((m) => ({ m, p: personagens.find((x) => x.id === m.personagemId) }))
    .filter((x): x is { m: MeuPersonagem; p: Personagem } => !!x.p)
    .sort((a, b) => ordemRaridade.indexOf(a.p.raridade) - ordemRaridade.indexOf(b.p.raridade) || b.m.fama - a.m.fama)

  async function mudar(m: MeuPersonagem, valor: string) {
    const [lugar, alvo] = valor.split(':') as [Lugar, string | undefined]
    setOcupado(true)
    setErro(null)
    try {
      await escalar(m.personagemId, lugar, alvo)
    } catch (e) {
      setErro(e instanceof Error ? e.message : String(e))
    } finally {
      setOcupado(false)
    }
  }

  if (lista.length === 0) {
    return <p className={`${card} text-sm text-zinc-400`}>Ninguém no bando ainda. Recrute com fichas.</p>
  }
  return (
    <div className="flex flex-col gap-3">
      <p className="text-xs text-zinc-400">
        No golpe: <span className="font-semibold text-zinc-200">{escalados}/{BANDO_MAX}</span> (somam atributos e
        habilidades). Gerente: +atributo% na produção. Auto-golpe: repete um golpe com 1★ de maestria, 50% da grana.
        Cada um fica em um lugar por vez.
      </p>
      {erro && <p role="alert" className="rounded-lg border border-sirene/40 bg-sirene/10 p-3 text-sm text-sirene">{erro}</p>}
      {lista.map(({ m, p }) => (
        <CardPersonagem key={m.personagemId} m={m} p={p} ocupado={ocupado} onLugar={(v) => void mudar(m, v)} />
      ))}
    </div>
  )
}

export function Bando() {
  const sessao = useGame((s) => s.sessao)
  const [aba, setAba] = useState<'recrutar' | 'bando'>('recrutar')
  if (sessao === 'dev') {
    return (
      <section className="flex flex-1 flex-col gap-3 p-4">
        <h1 className="text-xl font-black">Bando</h1>
        <p className={`${card} text-sm text-zinc-400`}>O bando mora no servidor. Configure o Supabase para jogar.</p>
      </section>
    )
  }
  return (
    <section className="flex flex-1 flex-col gap-3 p-4">
      <h1 className="text-xl font-black">Bando</h1>
      <div className="grid grid-cols-2 rounded-lg bg-concreto p-1 text-sm font-semibold" role="tablist">
        {(['recrutar', 'bando'] as const).map((a) => (
          <button
            key={a}
            type="button"
            role="tab"
            aria-selected={aba === a}
            onClick={() => setAba(a)}
            className={`rounded-md py-2 ${aba === a ? 'bg-muro text-zinc-100' : 'text-zinc-400'}`}
          >
            {a === 'recrutar' ? 'Recrutar' : 'Meu bando'}
          </button>
        ))}
      </div>
      {aba === 'recrutar' ? <Recrutar /> : <MeuBando />}
    </section>
  )
}
