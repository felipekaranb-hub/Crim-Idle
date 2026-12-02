# Crim Idle — regras do projeto

Idle de navegador de crime brasileiro (paródia). Design completo no GDD:
`docs/GDD.md` (online: https://claude.ai/artifact/R7Tvd763c1A9uaYK7iHtiy) — resumo em `docs/design.md`.

## Regras que não se quebram

1. **Servidor é a autoridade.** Golpes, gacha, PvP, produção offline, obras, cadeia: tudo é calculado no backend (funções Postgres `security definer` ou Edge Functions). O cliente só exibe e envia intenção ("quero fazer o golpe X").
2. **Cliente nunca escreve moeda.** Tabelas de jogo têm RLS só de leitura para o dono; toda mudança de moeda passa por função e grava no `ledger`.
3. **Diamante nunca vira sorte.** Diamante (dinheiro real) não compra ficha, grana suja nem grana limpa. Nenhum pacote pago entrega fichas. Gacha só com fichas.
4. **Tempo vem do servidor.** Use `serverNow()` no cliente; no banco, `now()`.
5. **Nada de nomes reais** de facções, pessoas ou lugares. Facções: SCC, CA, Milícia, Bicheiros.
6. **Jogo do bicho é tema, não aposta.** Nenhum minigame de aposta.
7. **Chat isolado.** O chat de gangue fica num módulo próprio que dá pra desligar ou restringir por conta.

## Stack

- `web/`: React 19 + TypeScript + Vite + Tailwind v4 + Zustand. Mobile-first (`max-w-md`), PWA.
- `supabase/`: Postgres + Auth + Realtime (presença nos espaços públicos) + pg_cron.
- Animações AFK dos negócios: Rive (entra no M2).

## Convenções

- Código e nomes de domínio em português (`golpe`, `negocio`, `disposicao`, `calor`).
- Migrations numeradas em `supabase/migrations/NNNN_descricao.sql`, nunca editar uma já aplicada.
- Fórmulas de balanceamento ficam centralizadas (uma fonte só) e espelham o GDD.
- Antes de commitar: `cd web && npm run build && npm run lint`.
- Mudou o banco? Cubra a regra em `supabase/tests/` (o CI aplica `bootstrap.sql`, todas as migrations e os testes).
