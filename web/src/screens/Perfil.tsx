import { useState } from 'react'
import { Barra } from '../components/Barra'
import { distribuirPontos } from '../game/acoes'
import { sair } from '../game/conta'
import {
  ATRIBUTOS,
  DISPOSICAO_MAX,
  calorAtual,
  disposicaoAtual,
  faixaCalor,
  msAteProximaDisposicao,
  pontosPorNivel,
  xpProximo,
} from '../game/formulas'
import { useGame } from '../game/store'
import type { Atributo } from '../game/types'
import { useServerNow } from '../hooks/useServerNow'
import { formatarTempo } from '../lib/format'

const card = 'rounded-xl border border-muro bg-concreto p-4'

export function Perfil() {
  const profile = useGame((s) => s.profile)
  const sessao = useGame((s) => s.sessao)
  const agora = useServerNow()
  const [ocupado, setOcupado] = useState(false)
  const [erro, setErro] = useState<string | null>(null)

  if (!profile) return null

  async function somar(atributo: Atributo, qtd: number) {
    setOcupado(true)
    setErro(null)
    try {
      await distribuirPontos(atributo, qtd)
    } catch (e) {
      setErro(e instanceof Error ? e.message : String(e))
    } finally {
      setOcupado(false)
    }
  }

  const xpMax = xpProximo(profile.nivel)
  const disp = disposicaoAtual(profile.disposicao, profile.disposicaoEm, agora)
  const proxDisp = msAteProximaDisposicao(profile.disposicao, profile.disposicaoEm, agora)
  const calor = calorAtual(profile.calor, profile.calorEm, agora)
  const faixa = faixaCalor(calor)
  const podeDistribuir = sessao === 'logado' && profile.pontosLivres > 0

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
        {profile.nivel < 50 && (
          <p className="mt-2 text-xs text-zinc-500">
            Nível {profile.nivel + 1}: +{pontosPorNivel(profile.nivel + 1)} pontos e disposição cheia
          </p>
        )}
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
          {proxDisp === null ? 'Cheia. Bora pro corre.' : `+1 em ${formatarTempo(proxDisp)}`}
        </p>
      </div>

      <div className={card}>
        <div className="mb-2 flex justify-between text-sm">
          <span className="font-semibold">Calor</span>
          <span className="tabular-nums text-zinc-400">{Math.floor(calor)} / 100</span>
        </div>
        <Barra valor={calor} max={100} cor={faixa.cor} rotulo="Calor" />
        <p className="mt-2 text-xs text-zinc-500">
          {faixa.nome}
          {faixa.batidaPorHora > 0 && ` · ${(faixa.batidaPorHora * 100).toLocaleString('pt-BR')}% de batida por hora`}
          {' · cai 5 por hora'}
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
              <div className="flex items-center gap-2">
                <span className="text-lg font-bold tabular-nums">{profile.atributos[a.key]}</span>
                {podeDistribuir && (
                  <button
                    type="button"
                    onClick={() => void somar(a.key, 1)}
                    disabled={ocupado}
                    aria-label={`Somar 1 em ${a.nome}`}
                    className="h-8 w-8 rounded-lg bg-ficha text-lg font-black leading-none text-asfalto active:brightness-90 disabled:opacity-40"
                  >
                    +
                  </button>
                )}
              </div>
            </li>
          ))}
        </ul>
        {erro && (
          <p role="alert" className="mt-3 text-sm text-sirene">
            {erro}
          </p>
        )}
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
