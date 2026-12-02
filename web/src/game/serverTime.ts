import { supabase } from '../lib/supabase'

/**
 * O servidor é a autoridade do tempo (idle offline, obras, cadeia).
 * Guardamos a diferença entre o relógio do servidor e o do aparelho
 * e usamos `serverNow()` em tudo que for exibição de tempo.
 * Nenhum cálculo de recompensa é feito no cliente.
 */
let offsetMs = 0

export async function syncServerTime(): Promise<number> {
  if (!supabase) return offsetMs
  const t0 = Date.now()
  const { data, error } = await supabase.rpc('get_server_time')
  const t1 = Date.now()
  if (error || !data) return offsetMs
  const server = new Date(data as string).getTime()
  offsetMs = server - (t0 + t1) / 2
  return offsetMs
}

export function serverNow(): number {
  return Date.now() + offsetMs
}
