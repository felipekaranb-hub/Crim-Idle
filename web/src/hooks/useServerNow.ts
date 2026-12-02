import { useEffect, useState } from 'react'
import { serverNow } from '../game/serverTime'

/** `serverNow()` que re-renderiza a cada `intervaloMs` (contadores na tela). */
export function useServerNow(intervaloMs = 1000): number {
  const [agora, setAgora] = useState(serverNow)
  useEffect(() => {
    const id = setInterval(() => setAgora(serverNow()), intervaloMs)
    return () => clearInterval(id)
  }, [intervaloMs])
  return agora
}
