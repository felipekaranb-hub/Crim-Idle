import { Barra } from '../components/Barra'
import { sair } from '../game/conta'
import {
  ATRIBUTOS,
  DISPOSICAO_MAX,
  disposicaoAtual,
  faixaCalor,
  msAteProximaDisposicao,
  xpProximo,
} from '../game/formulas'
import { useGame } from '../game/store'
import { useServerNow } from '../hooks/useServerNow'

function mmss(ms: number): string {
  const s = Math.ceil(ms / 1000)
  return `${Math.floor(s / 60)}:${String(s % 60).padStart(2, '0')}`
}

const card = 'rounded-xl border border-muro bg-concreto p-4'

export function Perfil() {
  const profile = useGame((s) => s.profile)
  const sessao = useGame((s) => s.sessao)
  const agora = useServerNow()

  if (!profile) return null

  const xpMax = xpProximo(profile.nivel)
  const disp = disposicaoAtual(profile.disposicao, profile.disposicaoEm, agora)
  const proxDisp = msAteProximaDisposicao(profile.disposicao, profile.disposicaoEm, agora)
  const faixa = faixaCalor(profile.calor)

  return (
    <section className="flex flex-1 flex-col gap-3 p-4">
      <header className="flex items-end justify-between">
        <div>
          <h1 className="text-xl font-black">{profile.apelido}</h1>
          <p className="text-xs text-zinc-400">{profile.faccao ? `Facção ${profile.faccao}` : 'Sem facção'}</p>
        </div>
        <div className="text-right">
          <span className="text-xs uppercase tracking-wide text-zinc-400">Nível</span>
          <p className="text-3xl font-black leading-none text-suja tabular-nums">{profile.nivel}</p>
        </div>
      </header>

      <div className={card}>
        <div className="mb-2 flex justify-between text-sm">
          <span className="font-semibold">XP</span>
          <span className="tabular-nums text-zinc-400">
            {profile.xp.toLocaleString('pt-BR')} / {xpMax.toLocaleString('pt-BR')}
          </span>
        </div>
        <Barra valor={profile.xp} max={xpMax} cor="bg-suja" rotulo="Experiência" />
      </div>

      <div className={card}>
        <div className="mb-2 flex justify-between text-sm">
          <span className="font-semibold">Disposição</span>
          <span className="tabular-nums text-zinc-400">
            {disp} / {DISPOSICAO_MAX}
          </span>
        </div>
        <Barra valor={disp} max={DISPOSICAO_MAX} cor="bg-ficha" rotulo="Disposição" />
        <p className="mt-2 text-xs text-zinc-500">
          {proxDisp === null ? 'Cheia. Bora pro corre.' : `+1 em ${mmss(proxDisp)}`}
        </p>
      </div>

      <div className={card}>
        <div className="mb-2 flex justify-between text-sm">
          <span className="font-semibold">Calor</span>
          <span className="tabular-nums text-zinc-400">{Math.floor(profile.calor)} / 100</span>
        </div>
        <Barra valor={profile.calor} max={100} cor={faixa.cor} rotulo="Calor" />
        <p className="mt-2 text-xs text-zinc-500">
          {faixa.nome}
          {faixa.batidaPorHora > 0 && ` · ${(faixa.batidaPorHora * 100).toLocaleString('pt-BR')}% de batida por hora`}
        </p>
      </div>

      <div className={card}>
        <div className="mb-3 flex justify-between text-sm">
          <span className="font-semibold">Atributos</span>
          {profile.pontosLivres > 0 && (
            <span className="text-ficha">{profile.pontosLivres} pontos livres</span>
          )}
        </div>
        <ul className="flex flex-col gap-2.5">
          {ATRIBUTOS.map((a) => (
            <li key={a.key} className="flex items-center justify-between gap-3">
              <div className="min-w-0">
                <p className="text-sm font-semibold">{a.nome}</p>
                <p className="truncate text-xs text-zinc-500">{a.uso}</p>
              </div>
              <span className="text-lg font-bold tabular-nums">{profile.atributos[a.key]}</span>
            </li>
          ))}
        </ul>
      </div>

      {sessao === 'logado' && (
        <button
          type="button"
          onClick={() => void sair()}
          className="mt-2 rounded-lg border border-muro py-3 text-sm font-semibold text-zinc-300 active:bg-muro"
        >
          Sair
        </button>
      )}
    </section>
  )
}
