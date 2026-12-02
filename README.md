# Crim Idle

Idle de navegador, mobile-first, de crime brasileiro em tom de paródia: você começa roubando velhinha e termina dono do contrabando. Golpes como dungeons, negócios idle com animação AFK, gachas só com moeda do jogo, gangues e PvP.

Documento de design (GDD): [`docs/GDD.md`](docs/GDD.md) (versão online: https://claude.ai/artifact/R7Tvd763c1A9uaYK7iHtiy)

## Estrutura

```
web/        app React + TypeScript + Vite + Tailwind (PWA, mobile-first)
supabase/   migrations do Postgres (schema, RLS, funções)
docs/       resumo do design e decisões
```

## Jogar

Versão publicada: https://felipekaranb-hub.github.io/Crim-Idle/

## Rodando o app

```bash
cd web
cp .env.example .env.local   # preencha com URL e anon key do Supabase
npm install
npm run dev
```

Sem `.env.local` o app abre em modo dev, sem backend.

## Banco (Supabase)

1. Crie um projeto em supabase.com.
2. Rode as migrations de `supabase/migrations/` em ordem (`0001`, `0002`, ...) no SQL Editor, ou `supabase db push` com a CLI.
3. Copie a URL e a anon key para `web/.env.local`.
4. Em Authentication > Providers, deixe Email ativo. Com "Confirm email" ligado, o jogador confirma o email antes do primeiro login; desligado, entra direto após o cadastro.

## Testes do banco

`supabase/tests/` tem testes em SQL puro (cadastro, apelido, RLS, cliente sem escrita, disposição). O CI roda em todo PR; para rodar local com Docker:

```bash
docker run -d --name crim-test -e POSTGRES_PASSWORD=postgres -p 5433:5432 postgres:16
export PGHOST=localhost PGPORT=5433 PGUSER=postgres PGPASSWORD=postgres
for f in supabase/tests/bootstrap.sql supabase/migrations/*.sql supabase/tests/m*.sql; do psql -v ON_ERROR_STOP=1 -q -f "$f" || break; done
docker rm -f crim-test
```

`bootstrap.sql` só imita os papéis do Supabase para o teste; não rode no projeto real.

## Roadmap

| Marco | Conteúdo | Status |
| --- | --- | --- |
| M0 | Fundação: login, perfil, moedas, relógio do servidor, shell mobile | Pronto |
| M1 | Nível, XP, atributos, disposição, golpes 1–6, cadeia | Pronto (em teste) |
| M2 | Gatonet, Desmanche, Banca; cofre, offline, calor, batida | Pronto (em teste) |
| M3 | Gacha de Bando, gerentes, maestria, auto-golpe | Pronto (em teste) |
| M3+ | Lavagem (Lava-jato), fiança, arrego e rebalanceamento | Pronto (em teste) |
| M3+ | Reformas dos negócios (marcos ×2, gasto de grana limpa) | Pronto (em teste) |
| M4 | Espaços públicos, PvP solo e de bonde, gangues, chat | — |
| M5 | Lavagem, reformas, todos os negócios, outros gachas | — |
| M6 | Pagamentos, VIP, diamantes, voto TopIdle, beta fechado | — |
