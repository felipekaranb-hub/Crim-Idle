import { useState, type FormEvent } from 'react'
import { cadastrar, entrar } from '../game/conta'
import { APELIDO_MAX, APELIDO_MIN, validarApelido } from '../game/formulas'

type Modo = 'entrar' | 'cadastrar'

const campo =
  'w-full rounded-lg border border-muro bg-asfalto px-3 py-2.5 text-base text-zinc-100 placeholder:text-zinc-600 focus:border-suja focus:outline-none'

export function Login() {
  const [modo, setModo] = useState<Modo>('entrar')
  const [email, setEmail] = useState('')
  const [senha, setSenha] = useState('')
  const [apelido, setApelido] = useState('')
  const [enviando, setEnviando] = useState(false)
  const [erro, setErro] = useState<string | null>(null)
  const [aviso, setAviso] = useState<string | null>(null)

  const trocarModo = (m: Modo) => {
    setModo(m)
    setErro(null)
    setAviso(null)
  }

  async function enviar(e: FormEvent) {
    e.preventDefault()
    setErro(null)
    setAviso(null)
    if (modo === 'cadastrar') {
      const erroApelido = validarApelido(apelido)
      if (erroApelido) return setErro(erroApelido)
    }
    setEnviando(true)
    try {
      if (modo === 'entrar') {
        await entrar(email, senha)
      } else {
        const logou = await cadastrar(email, senha, apelido)
        if (!logou) {
          setAviso('Conta criada! Confirma o email que a gente mandou e depois entra.')
          setModo('entrar')
        }
      }
      // Com sessão, o useSessao percebe o login e troca a tela.
    } catch (err) {
      setErro(err instanceof Error ? err.message : String(err))
    } finally {
      setEnviando(false)
    }
  }

  return (
    <div className="mx-auto flex min-h-full max-w-md flex-col justify-center gap-6 bg-asfalto p-6">
      <header className="text-center">
        <h1 className="text-3xl font-black tracking-tight">
          Crim <span className="text-suja">Idle</span>
        </h1>
        <p className="mt-1 text-sm text-zinc-400">De pivete a dono da cidade.</p>
      </header>

      <div className="grid grid-cols-2 rounded-lg bg-concreto p-1 text-sm font-semibold" role="tablist">
        {(['entrar', 'cadastrar'] as const).map((m) => (
          <button
            key={m}
            type="button"
            role="tab"
            aria-selected={modo === m}
            onClick={() => trocarModo(m)}
            className={`rounded-md py-2 ${modo === m ? 'bg-muro text-zinc-100' : 'text-zinc-400'}`}
          >
            {m === 'entrar' ? 'Entrar' : 'Criar conta'}
          </button>
        ))}
      </div>

      <form onSubmit={enviar} className="flex flex-col gap-3">
        {modo === 'cadastrar' && (
          <label className="flex flex-col gap-1 text-sm">
            <span className="text-zinc-300">Apelido</span>
            <input
              className={campo}
              value={apelido}
              onChange={(e) => setApelido(e.target.value)}
              minLength={APELIDO_MIN}
              maxLength={APELIDO_MAX}
              autoComplete="nickname"
              placeholder="Como a quebrada te chama"
              required
            />
            <span className="text-xs text-zinc-500">
              {APELIDO_MIN} a {APELIDO_MAX} caracteres. Único no jogo.
            </span>
          </label>
        )}
        <label className="flex flex-col gap-1 text-sm">
          <span className="text-zinc-300">Email</span>
          <input
            className={campo}
            type="email"
            value={email}
            onChange={(e) => setEmail(e.target.value)}
            autoComplete="email"
            inputMode="email"
            required
          />
        </label>
        <label className="flex flex-col gap-1 text-sm">
          <span className="text-zinc-300">Senha</span>
          <input
            className={campo}
            type="password"
            value={senha}
            onChange={(e) => setSenha(e.target.value)}
            autoComplete={modo === 'entrar' ? 'current-password' : 'new-password'}
            minLength={6}
            required
          />
        </label>

        {erro && (
          <p role="alert" className="rounded-lg border border-sirene/40 bg-sirene/10 p-3 text-sm text-sirene">
            {erro}
          </p>
        )}
        {aviso && <p className="rounded-lg border border-suja/40 bg-suja/10 p-3 text-sm text-suja">{aviso}</p>}

        <button
          type="submit"
          disabled={enviando}
          className="mt-2 rounded-lg bg-suja py-3 font-bold text-asfalto active:brightness-90 disabled:opacity-50"
        >
          {enviando ? 'Aguenta aí...' : modo === 'entrar' ? 'Entrar' : 'Criar conta'}
        </button>
      </form>
    </div>
  )
}
