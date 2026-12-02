# Crim Idle

Idle de navegador, mobile-first, de crime brasileiro em tom de paródia: você começa roubando velhinha e termina dono do contrabando. Golpes como dungeons, negócios idle com animação AFK, gachas só com moeda do jogo, gangues e PvP.

Documento de design (GDD): [`docs/GDD.md`](docs/GDD.md) (versão online: https://claude.ai/artifact/R7Tvd763c1A9uaYK7iHtiy)

## Estrutura

```
web/        app React + TypeScript + Vite + Tailwind (PWA, mobile-first)
supabase/   migrations do Postgres (schema, RLS, funções)
docs/       resumo do design e decisões
```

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

## Roadmap

| Marco | Conteúdo | Status |
| --- | --- | --- |
| M0 | Fundação: login, perfil, moedas, relógio do servidor, shell mobile | Pronto |
| M1 | Nível, XP, atributos, disposição, golpes 1–6, cadeia | — |
| M2 | Gatonet, Desmanche, Banca; cofre, offline, calor, batida | — |
| M3 | Gacha de Bando, gerentes, maestria, auto-golpe | — |
| M4 | Espaços públicos, PvP solo e de bonde, gangues, chat | — |
| M5 | Lavagem, reformas, todos os negócios, outros gachas | — |
| M6 | Pagamentos, VIP, diamantes, voto TopIdle, beta fechado | — |
