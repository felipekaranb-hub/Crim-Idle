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

- XP para o próximo nível: `100 * nivel^1.5`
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
