# Resumo do design

Fonte da verdade: [`GDD.md`](GDD.md) (versão online: https://claude.ai/artifact/R7Tvd763c1A9uaYK7iHtiy)

## Moedas

| Moeda | Como ganha | Gasta em |
| --- | --- | --- |
| Grana suja (GS) | Golpes, negócios | Níveis de negócio |
| Grana limpa (GL) | Só lavagem (fachadas) | Reformas, território, arrego, fiança |
| Ficha | Drops, missões, voto TopIdle, passe grátis | Gachas |
| Diamante | Dinheiro real | VIP, turbo, obra, advogado, cosméticos |

## Fórmulas base

- XP para o próximo nível: `15 * nivel^2` (era `100 * nivel^1.5`; ver Progressão abaixo)
- Custo do nível n de um negócio: `base * 1.15^n`
- Produção: `prod_base * n * 2^marcos * (1 + atributo_gerente/100) * (1 + 0.02 * respeito)`
- Chance de sucesso num golpe: `clamp(0.5 + (poder - D) / D * 0.5, 0.10, 0.95)`
- Disposição: máx. 100, +1 a cada 3 min
- Calor: 0–100, cai 5/h; batida 2% / 6% / 15% por hora nas faixas 40 / 70 / 90

## Decisões tomadas

- Web 100%, mobile-first.
- Gacha só com fichas; dinheiro real nunca compra ficha.
- PvP sem comunicação nos golpes; chat de gangue liberado, sem verificação de idade (risco aceito).
- Falhou em golpe = cadeia.
- Lavagem de dinheiro e reformas com tempo de obra entram.

## Golpes (M1, implementado)

- Catálogo na tabela `public.golpes` (fonte única: o app lê de lá). Golpes 1 a 6 do GDD.
- `fazer_golpe(id)` decide tudo no servidor: requisitos de nível e atributo, gasto de disposição, uma rolagem por etapa (`chance_etapa`), calor (+10%/+25% de dificuldade a partir de 70/90), XP e nível (+3 pontos por nível, teto 50), recompensa e XP por etapa concluída, drop de ficha (3% por golpe completo) e maestria (+10% de grana por estrela, 10/50/150 sucessos).
- Dificuldade D de cada etapa: primeiro chute, calibrado para ~70% de chance com o atributo no mínimo exigido (velhinha: 83%).
- Falhou = cadeia por 5 min × tier (+50% com calor acima de 70). Uma tentativa de fuga por prisão: Malícia contra 5 × tier; falhou, dobra o tempo que falta.
- Fiança (GL) e advogado (diamante) ficam para quando essas moedas existirem (M5/M6).

## Progressão (decisão de 2026-12-02)

Pedido: sensação de progressão rápida no começo que cai com o tempo. Simulação de 100 jogadores (catálogo do M1, sem bando):

| Jogador ativo | GDD original (100·n^1,5, 3 pts) | Atual (15·n², 5/4/3 pts, subir enche a disposição) |
| --- | --- | --- |
| Nível 3 | 6 h | 1 min |
| Nível 5 | 1,7 dia | 1,6 h |
| Nível 10 | 11 dias | 2,4 dias |
| Nível 20 | não chega em 45 dias | 16 dias |
| Libera Golpe do Pix | 9 dias | 7 h |
| Libera Falso sequestro | não libera | 19 dias |

Refazer a simulação quando o bando (M3) passar a somar atributos.

## Negócios (M2, implementado)

- Catálogo em `public.negocios` (Gatonet, Desmanche, Banca do bicho; números do GDD). Boate, Laboratório e Contrabando entram no M5.
- Tudo é calculado no servidor por `liquidar(uid)`, chamada antes de qualquer ação (`sincronizar`, `subir_negocio`, `coletar`, `fazer_golpe`). Ela leva o jogador de `liquidado_em` até agora, hora a hora:
  - produção de cada negócio aberto, com o cofre limitado a 8 h de produção;
  - calor: −5/h e +0,5/h por negócio aberto;
  - a cada hora cheia, rola a batida pela faixa de calor (2% / 6% / 15%). A batida fecha um negócio aleatório por 2 h, confisca 20% do cofre dele e grava um evento.
  - Mais de 48 h fora: só as últimas 48 h rolam batida.
- Custo de n → n+1: `base · 1,15^n`. Produção: `base · n · 2^marcos · (1 + gerente/100) · (1 + 0,02 · respeito)`; marcos, gerente e respeito ainda valem zero.
- "Enquanto você tava fora...": aparece ao abrir o app (ou voltar depois de 5 min) quando há algo nos cofres ou batida não vista. Coletar zera os cofres e marca os eventos como vistos.
- Cenas AFK provisórias em CSS/emoji (`components/Cena.tsx`), com velocidade que cresce com o nível e estados fechado e cofre cheio. A arte em Rive substitui depois.
- Ficam para depois: reabrir com advogado/arrego, bônus de anúncio, VIP do cofre.
