import { useState } from 'react'
import { Barra } from '../components/Barra'
import { fazerGolpe, pagarFianca, tentarFuga } from '../game/acoes'
import {
  ATRIBUTOS,
  BANDO_MAX,
  DISPOSICAO_MAX,
  MARCOS_MAESTRIA,
  chanceFuga,
  chanceGolpe,
  custoFianca,
  disposicaoAtual,
  estrelas,
  faixaCalor,
  faltaParaGolpe,
} from '../game/formulas'
import { useGame } from '../game/store'
import type { Atributos, Golpe, Habilidade, Profile, ResultadoFuga, ResultadoGolpe } from '../game/types'
import { useAtributosTotais } from '../hooks/useBandoDerivado'
import { useCalor } from '../hooks/useCalor'
import { useServerNow } from '../hooks/useServerNow'
import { formatarChance, formatFaixa, formatGrana, formatarTempo } from '../lib/format'

const card = 'rounded-xl border border-muro bg-concreto p-4'
const nomeAtributo = Object.fromEntries(ATRIBUTOS.map((a) => [a.key, a.nome]))

function Estrelas({ n }: { n: number }) {
  return (
    <span className="text-ficha" aria-label={`${n} de 3 estrelas de maestria`}>
      {'★'.repeat(n)}
      <span className="text-zinc-700">{'★'.repeat(3 - n)}</span>
    </span>
  )
}

function Cadeia({ profile, agora, onFuga, onFianca, limpa, ocupado }: {
  profile: Profile
  agora: number
  onFuga: () => void
  onFianca: () => void
  limpa: number
  ocupado: boolean
}) {
  const falta = (profile.presoAte ?? 0) - agora
  const fianca = custoFianca(profile.presoTier ?? 1, falta)
  const chance = chanceFuga(profile.atributos.malicia, profile.presoTier ?? 1)
  return (
    <div className="rounded-xl border border-sirene/50 bg-sirene/10 p-4" role="status">
      <p className="text-xs font-semibold uppercase tracking-wide text-sirene">Cadeia</p>
      <p className="mt-1 text-3xl font-black tabular-nums">{formatarTempo(falta)}</p>
      <p className="mt-1 text-sm text-zinc-300">
        Seus negócios seguem rodando. Golpe só quando sair.
      </p>
      <button
        type="button"
        onClick={onFuga}
        disabled={profile.fugaTentada || ocupado}
        className="mt-3 w-full rounded-lg bg-sirene py-2.5 text-sm font-bold text-asfalto active:brightness-90 disabled:opacity-40"
      >
        {profile.fugaTentada ? 'Já tentou fugir dessa vez' : `Tentar fugir (${formatarChance(chance)}, falhou dobra o tempo)`}
      </button>
      <button
        type="button"
        onClick={onFianca}
        disabled={ocupado || limpa < fianca}
        className="mt-2 w-full rounded-lg border border-limpa/60 py-2.5 text-sm font-bold text-limpa active:bg-limpa/10 disabled:opacity-40"
      >
        Pagar fiança ({formatGrana(fianca)} GL)
      </button>
    </div>
  )
}

function Resultado({ r, golpe, onFechar }: { r: ResultadoGolpe; golpe?: Golpe; onFechar: () => void }) {
  const setTab = useGame((s) => s.setTab)
  return (
    <div
      className={`rounded-xl border p-4 ${r.sucesso ? 'border-suja/50 bg-suja/10' : 'border-sirene/50 bg-sirene/10'}`}
      role="status"
      aria-live="polite"
    >
      <div className="flex items-start justify-between gap-2">
        <p className={`font-black ${r.sucesso ? 'text-suja' : 'text-sirene'}`}>
          {r.sucesso ? 'Deu bom!' : 'Deu ruim. Rodou.'} <span className="font-normal text-zinc-400">{golpe?.nome}</span>
        </p>
        <button type="button" onClick={onFechar} className="text-zinc-500" aria-label="Fechar resultado">
          ✕
        </button>
      </div>
      <ul className="mt-2 flex flex-col gap-1 text-sm">
        {r.etapas.map((e) => (
          <li key={e.nome} className="flex justify-between">
            <span>
              {e.sucesso ? '✓' : '✗'} {e.nome}
            </span>
            <span className="tabular-nums text-zinc-400">{formatarChance(e.chance)}</span>
          </li>
        ))}
      </ul>
      <p className="mt-2 text-sm tabular-nums">
        {r.grana > 0 && <span className="mr-3 text-suja">+{formatGrana(r.grana)} GS</span>}
        {r.xp > 0 && <span className="mr-3">+{r.xp} XP</span>}
        {r.ficha > 0 && <span className="text-ficha">+{r.ficha} ficha!</span>}
      </p>
      {r.subiu > 0 && (
        <button
          type="button"
          onClick={() => setTab('perfil')}
          className="mt-3 w-full rounded-lg bg-ficha py-2 text-sm font-bold text-asfalto"
        >
          Subiu pro nível {r.nivel}! Disposição cheia. Distribuir {r.pontos} pontos
        </button>
      )}
    </div>
  )
}

function CardGolpe({ golpe, profile, attrs, habs, disp, calor, agora, ocupado, onFazer }: {
  golpe: Golpe
  profile: Profile
  attrs: Atributos
  habs: Habilidade[]
  disp: number
  calor: number
  agora: number
  ocupado: boolean
  onFazer: () => void
}) {
  const m = useGame((s) => s.maestria[golpe.id])
  const falta = faltaParaGolpe(profile.nivel, attrs, golpe)
  const liberado = falta.length === 0
  const preso = (profile.presoAte ?? 0) > agora
  const semDisp = disp < golpe.disposicao
  const chance = chanceGolpe(attrs, golpe, calor, habs)
  const sucessos = m?.sucessos ?? 0
  const est = estrelas(sucessos)
  const proximo = MARCOS_MAESTRIA.find((x) => x > sucessos)

  let rotulo = 'Partir pro corre'
  if (!liberado) rotulo = `Precisa de ${falta.join(', ')}`
  else if (preso) rotulo = 'Preso'
  else if (semDisp) rotulo = `Falta disposição (${golpe.disposicao})`

  return (
    <article className={`${card} ${liberado ? '' : 'opacity-60'}`}>
      <header className="flex items-start justify-between gap-2">
        <div className="min-w-0">
          <p className="text-[10px] font-semibold uppercase tracking-wide text-zinc-500">
            Tier {golpe.tier}
            {golpe.espaco ? ` · ${golpe.espaco}` : ''}
            {golpe.etapas.length > 1 ? ` · ${golpe.etapas.length} etapas` : ''}
          </p>
          <h2 className="font-bold">{golpe.nome}</h2>
        </div>
        {liberado && (
          <div className="text-right">
            <p className="text-lg font-black tabular-nums text-suja">{formatarChance(chance)}</p>
            <p className="text-[10px] uppercase text-zinc-500">chance</p>
          </div>
        )}
      </header>
      <p className="mt-1 text-sm text-zinc-400">{golpe.descricao}</p>

      <dl className="mt-3 grid grid-cols-4 gap-1 text-center text-xs">
        <div>
          <dt className="text-zinc-500">Disposição</dt>
          <dd className="font-semibold tabular-nums text-ficha">{golpe.disposicao}</dd>
        </div>
        <div>
          <dt className="text-zinc-500">Grana</dt>
          <dd className="font-semibold tabular-nums text-suja">
            {formatFaixa(golpe.recompensaMin, golpe.recompensaMax)}
          </dd>
        </div>
        <div>
          <dt className="text-zinc-500">XP</dt>
          <dd className="font-semibold tabular-nums">{golpe.xp}</dd>
        </div>
        <div>
          <dt className="text-zinc-500">Calor</dt>
          <dd className="font-semibold tabular-nums text-orange-400">+{golpe.calor}</dd>
        </div>
      </dl>

      <div className="mt-3 flex flex-wrap gap-1 text-[11px]">
        {golpe.nivelMin > 1 && (
          <span className={`rounded px-1.5 py-0.5 ${profile.nivel >= golpe.nivelMin ? 'bg-muro text-zinc-300' : 'bg-sirene/20 text-sirene'}`}>
            Nível {golpe.nivelMin}
          </span>
        )}
        {Object.entries(golpe.requisitos).map(([k, v]) => {
          const ok = attrs[k as keyof Atributos] >= (v ?? 0)
          return (
            <span key={k} className={`rounded px-1.5 py-0.5 ${ok ? 'bg-muro text-zinc-300' : 'bg-sirene/20 text-sirene'}`}>
              {nomeAtributo[k]} {v}
            </span>
          )
        })}
      </div>

      {m && (
        <p className="mt-2 flex justify-between text-xs text-zinc-500">
          <span>
            <Estrelas n={est} /> maestria{est > 0 ? ` (+${est * 10}% grana)` : ''}
          </span>
          <span className="tabular-nums">{proximo ? `${sucessos}/${proximo}` : `${sucessos} feitos`}</span>
        </p>
      )}

      <button
        type="button"
        onClick={onFazer}
        disabled={!liberado || preso || semDisp || ocupado}
        className="mt-3 w-full rounded-lg bg-suja py-2.5 text-sm font-bold text-asfalto active:brightness-90 disabled:bg-muro disabled:text-zinc-500"
      >
        {ocupado ? 'Aguenta aí...' : rotulo}
      </button>
    </article>
  )
}

export function Golpes() {
  const profile = useGame((s) => s.profile)
  const golpes = useGame((s) => s.golpes)
  const wallet = useGame((s) => s.wallet)
  const bando = useGame((s) => s.bando)
  const setTab = useGame((s) => s.setTab)
  const { attrs, habs } = useAtributosTotais()
  const sessao = useGame((s) => s.sessao)
  const agora = useServerNow()
  const calor = useCalor(agora)
  const [ocupado, setOcupado] = useState(false)
  const [resultado, setResultado] = useState<ResultadoGolpe | null>(null)
  const [fuga, setFuga] = useState<ResultadoFuga | null>(null)
  const [erro, setErro] = useState<string | null>(null)

  if (!profile) return null

  if (sessao === 'dev') {
    return (
      <section className="flex flex-1 flex-col gap-3 p-4">
        <h1 className="text-xl font-black">Golpes</h1>
        <p className={`${card} text-sm text-zinc-400`}>
          Os golpes moram no servidor. Configure o Supabase no .env.local para jogar.
        </p>
      </section>
    )
  }

  const disp = disposicaoAtual(profile.disposicao, profile.disposicaoEm, agora)
  const faixa = faixaCalor(calor)
  const preso = (profile.presoAte ?? 0) > agora

  async function executar<T>(acao: () => Promise<T>, depois: (r: T) => void) {
    setOcupado(true)
    setErro(null)
    // O resultado anterior some na hora: nunca mostrar um "Deu bom!" velho
    // enquanto o servidor decide o golpe novo.
    setResultado(null)
    setFuga(null)
    try {
      depois(await acao())
    } catch (e) {
      setErro(e instanceof Error ? e.message : String(e))
    } finally {
      setOcupado(false)
    }
  }

  return (
    <section className="flex flex-1 flex-col gap-3 p-4">
      <header className="flex items-end justify-between">
        <h1 className="text-xl font-black">Golpes</h1>
        <p className="text-xs text-zinc-400">
          Calor <span className="font-semibold text-zinc-200">{Math.floor(calor)}</span> · {faixa.nome}
        </p>
      </header>

      <div>
        <div className="mb-1 flex justify-between text-xs text-zinc-400">
          <span>Disposição</span>
          <span className="tabular-nums">
            {disp} / {DISPOSICAO_MAX}
          </span>
        </div>
        <Barra valor={disp} max={DISPOSICAO_MAX} cor="bg-ficha" rotulo="Disposição" />
      </div>

      <button
        type="button"
        onClick={() => setTab('bando')}
        className="flex items-center justify-between rounded-lg border border-muro bg-concreto px-3 py-2 text-left text-xs text-zinc-400"
      >
        <span>
          Bando no golpe:{' '}
          <span className="font-semibold text-zinc-200">
            {bando.filter((b) => b.escalado).length}/{BANDO_MAX}
          </span>{' '}
          (atributos somam com os seus)
        </span>
        <span className="text-suja">Escalar ›</span>
      </button>

      {erro && (
        <p role="alert" className="rounded-lg border border-sirene/40 bg-sirene/10 p-3 text-sm text-sirene">
          {erro}
        </p>
      )}

      {preso && (
        <Cadeia
          profile={profile}
          agora={agora}
          ocupado={ocupado}
          onFuga={() => executar(tentarFuga, (r) => { setFuga(r); setResultado(null) })}
          onFianca={() => executar(pagarFianca, () => setResultado(null))}
          limpa={wallet.limpa}
        />
      )}
      {fuga && (
        <p
          role="status"
          className={`rounded-lg p-3 text-sm ${fuga.sucesso ? 'bg-suja/10 text-suja' : 'bg-sirene/10 text-sirene'}`}
        >
          {fuga.sucesso ? 'Fugiu! Tá na rua de novo.' : 'Pegaram você na fuga. Tempo dobrado.'}
        </p>
      )}

      {resultado && (
        <Resultado r={resultado} golpe={golpes.find((g) => g.id === resultado.golpeId)} onFechar={() => setResultado(null)} />
      )}

      {golpes.map((g) => (
        <CardGolpe
          key={g.id}
          golpe={g}
          profile={profile}
          attrs={attrs ?? profile.atributos}
          habs={habs}
          disp={disp}
          calor={calor}
          agora={agora}
          ocupado={ocupado}
          onFazer={() => executar(() => fazerGolpe(g.id), (r) => { setResultado(r); setFuga(null) })}
        />
      ))}
    </section>
  )
}
