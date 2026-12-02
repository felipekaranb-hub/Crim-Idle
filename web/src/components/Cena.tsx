/**
 * Cena AFK provisória de cada negócio (placeholder animado). A arte final em
 * Rive substitui isto mantendo os mesmos estados: aberto, fechado (batida),
 * cofre cheio. A velocidade cresce com o nível.
 */
interface Props {
  negocioId: string
  nivel: number
  fechado: boolean
  cheio: boolean
  /** Desligado pelo jogador (fachada parada): sem aviso de batida. */
  parado?: boolean
  /** Em reforma. */
  obra?: boolean
  /** Reformas concluídas (marca visual de tier). */
  marcos?: number
}

function Gatonet() {
  return (
    <>
      <div className="absolute bottom-0 left-6 h-16 w-1.5 rounded-t bg-zinc-500" />
      <div className="absolute bottom-14 left-3 h-1 w-8 bg-zinc-500" />
      <span className="cena-balanca absolute bottom-6 left-1 text-lg">🧑‍🔧</span>
      {[0, 1, 2, 3, 4].map((i) => (
        <div key={i} className="absolute h-px bg-zinc-600" style={{ bottom: 52 - i * 3, left: 28, right: 8 + i * 6 }}>
          <span
            className="cena-pisca absolute -top-[3px] size-1.5 rounded-full bg-limpa"
            style={{ left: `${20 + i * 15}%`, animationDelay: `${i * 0.2}s` }}
          />
        </div>
      ))}
      <span className="absolute right-3 bottom-1 text-xs text-zinc-500">📺📺📺</span>
    </>
  )
}

function Desmanche() {
  return (
    <>
      <div className="absolute inset-x-0 bottom-3 h-px bg-zinc-600" />
      <span className="cena-atravessa absolute bottom-3 left-0 text-2xl">🚗</span>
      <span className="cena-faisca absolute bottom-8 left-1/2 text-sm">✨</span>
      <span className="cena-balanca absolute right-4 bottom-3 text-lg">🔧</span>
      <span className="absolute right-12 bottom-3 text-sm opacity-70">⚙️🛞</span>
    </>
  )
}

function Banca() {
  return (
    <>
      <span className="absolute bottom-2 left-3 text-2xl">🪑</span>
      <span className="cena-balanca absolute bottom-6 left-4 text-lg">📝</span>
      {[0, 1, 2, 3, 4].map((i) => (
        <span
          key={i}
          className="cena-balanca absolute bottom-2 text-lg"
          style={{ left: `${30 + i * 13}%`, animationDelay: `${i * 0.15}s` }}
        >
          🧍
        </span>
      ))}
    </>
  )
}

function LavaJato() {
  return (
    <>
      <div className="absolute inset-x-0 bottom-3 h-px bg-zinc-600" />
      <span className="cena-atravessa absolute bottom-3 left-0 text-2xl">🚙</span>
      <span className="cena-faisca absolute bottom-9 left-1/3 text-sm">🫧</span>
      <span className="cena-faisca absolute bottom-7 left-1/2 text-sm" style={{ animationDelay: '0.5s' }}>🫧</span>
      <span className="cena-balanca absolute right-4 bottom-3 text-lg">🧽</span>
      <span className="cena-pisca absolute top-2 right-3 text-sm">💵➜💶</span>
    </>
  )
}

const cenas: Record<string, () => React.JSX.Element> = {
  gatonet: Gatonet,
  desmanche: Desmanche,
  banca: Banca,
  lava_jato: LavaJato,
}

export function Cena({ negocioId, nivel, fechado, cheio, parado = false, obra = false, marcos = 0 }: Props) {
  const Conteudo = cenas[negocioId]
  // Velocidade cresce devagar com o nível (x1 no 1, ~x2 no 10, ~x3 no 100).
  const vel = 1 + Math.log10(Math.max(1, nivel))
  return (
    <div
      className={`cena relative h-20 overflow-hidden rounded-lg bg-asfalto ${fechado || parado ? 'cena-parada grayscale' : ''}`}
      style={{ '--vel': vel } as React.CSSProperties}
      aria-hidden="true"
    >
      {Conteudo && <Conteudo />}
      {fechado && (
        <div className="absolute inset-0 flex items-center justify-center bg-sirene/25 text-sm font-black tracking-wide text-sirene">
          🚨 BATIDA 🚨
        </div>
      )}
      {obra && !fechado && (
        <div className="absolute inset-0 flex items-center justify-center bg-ficha/15 text-sm font-black tracking-wide text-ficha">
          🚧 EM OBRA 🚧
        </div>
      )}
      {marcos > 0 && (
        <div className="absolute top-1 left-1 rounded bg-limpa/90 px-1.5 py-0.5 text-[10px] font-bold text-asfalto">
          ×{2 ** marcos}
        </div>
      )}
      {cheio && !fechado && (
        <div className="cena-pisca absolute top-1 right-1 rounded bg-ficha px-1.5 py-0.5 text-[10px] font-bold text-asfalto">
          COFRE CHEIO
        </div>
      )}
    </div>
  )
}
