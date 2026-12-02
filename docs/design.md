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
