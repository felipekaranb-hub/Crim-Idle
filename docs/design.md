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
- Custo do nível n de um negócio: `base * 1.18^n` (era 1,15; ver Rebalanceamento)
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

## Bando (M3, implementado)

- 16 personagens em `public.personagens` (5 comuns, 4 incomuns, 3 raros, 2 épicos, 2 lendários). Atributos base: 6 / 10 / 16 / 24 / 34 pontos por raridade. Habilidade estruturada (`habilidade` jsonb) e texto para a tela.
- Gacha `tirar(1|10)`, só com fichas:
  - taxas da tabela `public.raridades`: 60 / 27 / 10 / 2,5 / 0,5%;
  - épico ou melhor garantido no 40º tiro sem; lendário garantido no 120º, com +5 pontos por tiro a partir do 90º;
  - tiro ×10 garante raro ou melhor;
  - duplicata vira fama: 0/1/3/6/10 = 1★ a 5★, cada estrela +25% de atributos.
- Simulação de 20.000 tiros com sorteio real:

  | Raridade | Publicado | Obtido (com pity e garantia do ×10) |
  | --- | --- | --- |
  | Comum | 60% | 57,4% |
  | Incomum | 27% | 25,5% |
  | Raro | 10% | 12,1% |
  | Épico | 2,5% | 3,6% |
  | Lendário | 0,5% | 1,3% (1 a cada ~75 tiros; maior espera 101) |

  Épico ou melhor sai a cada ~20 tiros, nunca mais de 40. A tela publica as taxas base, o pity e essas médias.
- Fichas (nunca compráveis): 10 de boas-vindas (contas antigas também), 2 por dia em `resgatar_diario()` (dia de Brasília) e 3% por golpe completo. Um jogador ativo faz ~4 por dia: épico ou melhor a cada ~5 dias, lendário a cada ~3 semanas.
- `escalar(personagem, lugar, alvo)`: cada personagem fica num lugar só.
  - **Golpe** (até 5): atributos somam com os do jogador, nos requisitos e no poder; habilidades valem no golpe.
  - **Gerente**: produção × (1 + atributo/100), mais a habilidade de gerente.
  - **Auto-golpe**: pede 1★ de maestria no golpe. Rende 50% da grana média × chance (jogador + membro), 1 golpe a cada disposição × 3 min, sem ficha e sem XP, com teto de 8 h. Esquenta metade do calor do golpe.
- Habilidades ativas hoje: +chance por tier, +drop de ficha, recompensa em dobro num golpe, fuga com segunda chance, cadeia −50%, gerente +% num negócio, gerente que esfria o negócio pela metade. `pvp_bonde` espera o M4.
- Inflação: gerentes multiplicam a produção por ~1,1 a ~1,6 e o auto-golpe rende dezenas de GS/h. A grana suja ainda só tem destino nos negócios; a lavagem vem em seguida.

## Rebalanceamento contra inflação e lavagem (decisão de 2026-12-02)

Pedido do jogo: começo rápido que desacelera, sem a economia inflacionar rápido. A simulação de 30 dias (jogador ativo, comprando sempre o melhor upgrade) mostrou dois problemas com os números do GDD:
- **Grana suja:** a produção ia de 1,8 mil a 1 milhão de GS/h no primeiro dia.
- **Grana limpa:** com a lavagem crescendo junto (+12% de capacidade por +15% de custo), acumulava centenas de milhões sem destino.

Aplicado na migration `0008`:
- Negócios produzem 10× menos (Gatonet nível 1: 180 GS/h).
- Cada nível de negócio custa +18% (era +15%).
- Fachada: capacidade +500 GS/h por nível (linear) e custo +30% por nível, então a grana limpa fica escassa.

| Jogador ativo | GDD original | Rebalanceado |
| --- | --- | --- |
| 1 h | 55,8 mil GS/h | 2,5 mil GS/h |
| 6 h | 840 mil | 30,6 mil |
| Dia 1 | 1,07 milhão | 54,5 mil |
| Dia 7 | 9,6 milhões | 545 mil |
| Dia 30 | 11,9 milhões | 756 mil |
| Lava-jato no dia 30 | 36,5 mil GS/h | 14,5 mil GS/h |

Os golpes voltam a contar no começo: 20 a 40 GS de uma velhinha é dinheiro quando o Gatonet rende 180/h.

**Lavagem, fiança e arrego** (vieram do M5):
- **Lava-jato:** nível 8, custa 10 mil GS. Lava da carteira até a capacidade/h, com perda de 30% caindo 0,5 ponto por nível até 10%. Liga e desliga. Esquenta 0,5 de calor por hora.
- **Fiança:** 10 GL por minuto que falta × tier. O Doutor Habeas no golpe dá uma grátis por dia.
- **Arrego:** 50 GL × nível do jogador. Baixa 30 de calor e, se indicado, reabre um negócio fechado.
- **Próximo gasto grande de grana limpa:** as reformas (marcos dos negócios), quando a GL do jogador justificar.

## Reformas (implementado, migration 0009)

- Marcos em `public.marcos` (níveis 10, 25, 50, 100, 150, 200; custo de 5× a 25× o custo do nível, em GL; obra de 5 min a 24 h).
- Cada reforma concluída dobra a produção do negócio (`2^marcos` em `producao_negocio`).
- Não trava a subida de nível: é um bônus comprado com GL quando o negócio chega ao marco.
- Uma obra por vez; em obra o negócio produz, mas não sobe de nível. A obra termina na liquidação, com até 1 h de atraso no efeito dentro do trecho.
- 2º/3º slot de gerente e concluir na hora com diamante ficam para depois.

Simulação de 30 dias (jogador ativo, números rebalanceados):

| | Sem reformas | Reformas ×2 (GDD) |
| --- | --- | --- |
| Dia 1 | 54,5 mil GS/h | 62,3 mil |
| Dia 7 | 545 mil | 1,43 milhão |
| Dia 30 | 756 mil | 2,0 milhões |
| GL gasta em reformas em 30 dias | 0 | 2,8 milhões |

Ainda sobra grana limpa depois da 1ª semana: os próximos gastos (Boate, Laboratório, Contrabando, território) vêm no M5.
