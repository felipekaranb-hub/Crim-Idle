# GDD — Idle de Crime BR

Dec 2, 2026 · @Felipe

## Visão geral

Idle de navegador, mobile-first, em que você começa como pivete roubando velhinha e termina dono de um império do crime numa cidade fictícia brasileira. O tom é de comédia e paródia: nenhuma facção, pessoa ou lugar real.

| Item | Definição |
| --- | --- |
| Nome | A definir (provisório: Idle do Crime) |
| Plataforma | Web 100%, mobile-first, instalável como PWA |
| Público | Jogadores BR de idle de navegador (nicho TopIdle), 16+ ou 18+ (ver Monetização) |
| Referências | The Crims (tema e golpes), GTA (tom), idles clássicos (economia e prestígio) |
| Estética | UI de cards e menus estilo The Crims + telas de negócio com animação AFK |

**Pilares**

1. **Progresso que se vê**: cada negócio tem animação AFK que evolui com o nível.
2. **Golpes como dungeons**: conteúdo travado por nível, XP e atributos, com maestria e auto-repetição.
3. **Coleção de bando**: gachas só com moeda do jogo; os personagens alimentam golpes e negócios.
4. **Humor brasileiro**: paródia (SCC, CA, milícia, bicheiros), golpes que todo brasileiro reconhece.
5. **PvP e gangues**: golpes têm espaços públicos onde você pode cruzar com outros jogadores e partir pra cima, sozinho ou de bonde com a sua gangue.

## Economia

São três moedas e uma ficha de gacha, e o dinheiro real nunca vira sorte: diamante não compra ficha, grana suja nem grana limpa.

| Moeda | Como ganha | Gasta em | Converte em |
| --- | --- | --- | --- |
| Grana suja (GS) | Golpes, negócios, eventos | Níveis de negócio, compra de negócios | Grana limpa, via lavagem |
| Grana limpa (GL) | Somente lavagem | Reformas (marcos), negócios de tier alto, território, arrego | Nada (sentido único) |
| Ficha | Drop de golpes, missões diárias, voto no TopIdle, passe gratuito, eventos | Gachas | Nada |
| Diamante | Somente dinheiro real (+ pequenas quantias no passe gratuito) | VIP, turbo, concluir obra, advogado, cosméticos | Nada |

**Lavagem**

- Feita em negócios de fachada: Lava-jato, Pastelaria, Loja de celular e Posto.
- Cada fachada tem **capacidade por hora** (gargalo intencional) e **taxa de perda**.
- Exemplo: Lava-jato nível 1 lava 500 GS/h com perda de 30%. Cada nível soma +500 GS/h de capacidade e reduz a perda em 0,5 ponto, até o piso de 10%. Cada nível da fachada custa 30% a mais que o anterior (rebalanceamento de dez/2026).
- A lavagem roda no idle, igual à produção, e sobe o calor levemente (+0,5/h por fachada ativa).

**Regras duras**

- GL nunca volta a ser GS.
- Ficha não é comprável com GS, GL ou diamante.
- Nenhuma loja vende pacote com ficha.

## Progressão do jogador

O jogador sobe do nível 1 ao 100 (MVP até o 50), ganha pontos de atributo a cada nível e gasta disposição para fazer golpes. A progressão é rápida no começo e desacelera com o tempo (decisão de dez/2026, validada em simulação).

```latex
XP_{proximo} = 15 \cdot nivel^{2}
```

- No nível 49 essa curva encontra a original (100 · nível^1,5); antes disso é bem mais barata.
- Pontos por nível: 5 até o nível 10, 4 até o 20, 3 depois.
- Subir de nível enche a disposição.

| Atributo | Serve para | Usado por |
| --- | --- | --- |
| Força | Assaltos, porrada no PvP, defesa | Assaltos, PvP, Desmanche |
| Malícia | Furtos, golpes de rua, chance de fugir da cadeia | Golpes de rua, Laboratório |
| Lábia | Golpes de conversa, reduzir calor, negociar arrego | Golpes de lero, Banca, Boate |
| Volante | Roubo de carro, fuga, contrabando | Golpes com carro, Contrabando |
| Hacker | Golpes digitais, clonagem | Golpe do Pix, Gatonet |

**Disposição** (energia)

- Máximo de 100, regenera 1 ponto a cada 3 min (20/h, cheia em 5h).
- VIP: máximo +20%.
- Itens consumíveis (café, marmita) recuperam disposição. São drop de golpe e nunca vendidos por diamante.

**Vida** (para PvP)

- Vida = 100 + 10 × Força.
- Vida zerada = hospital por 10 min (ou cura com GS). No hospital não dá pra golpear nem ser atacado.

Os atributos do jogador somam com os do bando escalado (ver Gachas).

## Golpes (dungeons)

Cada golpe é uma dungeon travada por nível e atributo. Os do tier 3 em diante têm etapas e um espaço público onde outros jogadores podem estar. Falhou, foi preso.

| Golpe | Nível mín. | Requisito | Disposição | Etapas | Espaço público | Recompensa base (GS) | XP | Calor |
| --- | --- | --- | --- | --- | --- | --- | --- | --- |
| Roubar velhinha | 1 | Malícia 5 | 5 | 1 | Praça | 20–40 | 10 | +1 |
| Furtar celular no busão | 3 | Malícia 10 | 8 | 1 | Terminal de ônibus | 60–110 | 20 | +2 |
| Golpe do Pix | 5 | Lábia 15, Hacker 5 | 10 | 1 | — (online) | 150–260 | 35 | +2 |
| Roubar carro | 8 | Volante 15, Força 10 | 12 | 2 | Estacionamento do shopping | 400–700 | 60 | +4 |
| Saidinha de banco | 12 | Volante 25, Força 20 | 15 | 2 | Agência do centro | 1.000–1.700 | 100 | +5 |
| Falso sequestro | 15 | Lábia 35 | 15 | 2 | — (telefone) | 2.200–3.800 | 150 | +5 |
| Assalto à joalheria | 20 | Força 40, Hacker 20 | 20 | 3 | Shopping de luxo | 6.000–10.000 | 260 | +8 |
| Clonagem de cartão | 25 | Hacker 50 | 20 | 3 | Posto na rodovia | 14.000–24.000 | 400 | +8 |
| Roubo de carga | 30 | Volante 60, Força 50 | 25 | 3 | Rodovia | 35.000–60.000 | 650 | +10 |
| Assalto a carro-forte | 40 | Força 80, Volante 70 | 30 | 3 | Avenida principal | 120.000–200.000 | 1.200 | +14 |
| Banco Central (raid de gangue) | 50 | Gangue com 5 membros na sala | 40 cada | 4 | Cofre do BC (só gangues) | 1,5M–2,5M dividido | 4.000 | +25 |

As recompensas crescem perto de 2,3× por tier. Os números são primeiro chute e vão para planilha de balanceamento.

**Resolução**

```latex
chance = clamp\left(50\% + \frac{poder - D}{D} \cdot 50\%,\ 10\%,\ 95\%\right)
```

- *poder* = atributos relevantes do jogador + do bando escalado; *D* = dificuldade da etapa.
- Golpes com etapas (planejamento → execução → fuga) rolam cada etapa. A recompensa sai por etapa concluída, e a fuga usa Volante.
- Calor alto aumenta a dificuldade (ver Calor).
- Drops: fichas, consumíveis, itens de coleção (a dentadura da velhinha é cosmético).

**Falhou = preso**

- Qualquer etapa falhada encerra o golpe e manda o jogador pra cadeia.
- Tempo de cadeia = 5 min × tier do golpe, +50% se o calor estiver acima de 70.
- Na cadeia: os negócios continuam rodando no idle, mas não dá pra golpear nem atacar.
- Saídas: esperar, tentar fugir (rolagem de Malícia; falhou, dobra o tempo), pagar fiança em GL, membro de gangue pagar a fiança, ou advogado (diamante).
- A cadeia é um espaço público: dá pra bater em quem está preso junto.

**Espaços públicos e encontros**

- Ao entrar num golpe com espaço público, você aparece na lista de presença daquele espaço enquanto o golpe dura (mínimo de 2 min).
- Você vê quem está lá (nome, nível, gangue) e pode **partir pra cima**: o combate é resolvido no servidor na hora, com os atributos do atacante contra os do defensor.
- **Chamar o bonde**: o atacante abre uma janela de 60s para membros da gangue que estejam no mesmo espaço entrarem no ataque. O defensor pode chamar o bonde dele também.
- Vencedor leva 10% da GS que o perdedor carrega no golpe + pontos de PvP. Perdedor vai pro hospital e o golpe dele falha (sem cadeia).
- **Proteções**: não dá pra atacar quem está 5 ou mais níveis abaixo; quem acabou de perder tem 15 min de imunidade; níveis 1 a 7 são área segura.

**Maestria e auto-golpe**

- Completar um golpe 10/50/150 vezes dá 1/2/3 estrelas de maestria (+10% recompensa cada).
- Com 1 estrela, dá pra escalar membros do bando para repetir aquele golpe no idle, a 50% do rendimento e sem drop de ficha. É a ponte entre golpe ativo e idle.

## Negócios idle

Negócios produzem grana suja por segundo, inclusive offline. Os níveis são comprados com GS, e os marcos exigem reforma paga em GL e com tempo de obra.

| Negócio | Desbloqueio | Custo base (GS) | Produção base (GS/s por nível) | Gerente usa | Animação AFK |
| --- | --- | --- | --- | --- | --- |
| Gatonet | Nv 1 | 50 | 0,05 | Hacker | Técnico no poste, cabos piscando |
| Desmanche | Nv 5 | 1.000 | 0,5 | Força | Carro entra inteiro, sai em peças |
| Banca do bicho | Nv 10 | 15.000 | 4 | Lábia | Apontador anotando, fila de apostadores |
| Boate | Nv 15 | 200.000 | 30 | Lábia | Pista com luz, silhuetas, segurança na porta |
| Laboratório | Nv 20 | 2.500.000 | 200 | Malícia | Fumaça, balança, esteira |
| Contrabando | Nv 30 | 40.000.000 | 1.500 | Volante | Caminhão na fronteira descarregando |

Produções divididas por 10 em relação ao primeiro chute (rebalanceamento de dez/2026, para a economia não inflacionar rápido; simulação em `docs/design.md`).

Fachadas de lavagem (ver Economia): Lava-jato (Nv 8), Pastelaria (Nv 14), Loja de celular (Nv 22), Posto (Nv 32).

**Fórmulas**

```latex
custo(n) = base \cdot 1{,}18^{\,n}
```

```latex
producao(n) = prod_{base} \cdot n \cdot 2^{marcos} \cdot (1 + \tfrac{atributo_{gerente}}{100}) \cdot (1 + 0{,}02 \cdot respeito)
```

**Marcos e reformas**

| Marco (nível) | Efeito | Custo da reforma | Tempo de obra |
| --- | --- | --- | --- |
| 10 | Produção ×2 | 5× custo do nível, em GL | 5 min |
| 25 | Produção ×2, visual tier 2 | 8×, em GL | 30 min |
| 50 | Produção ×2, 2º slot de gerente | 12×, em GL | 2 h |
| 100 | Produção ×2, visual tier 3 | 15×, em GL | 8 h |
| 150 | Produção ×2 | 20×, em GL | 16 h |
| 200 | Produção ×2, 3º slot de gerente | 25×, em GL | 24 h |

- A reforma é um bônus comprado com GL quando o negócio chega no marco; ela não trava a subida de nível (decisão de dez/2026, para o começo não empacar).
- Durante a obra o negócio continua produzindo no nível atual, mas não sobe de nível.
- Concluir na hora custa 1 diamante a cada 2 min restantes.
- Uma obra por vez (VIP: duas).

**Animação AFK** (Rive, um arquivo por negócio)

- Estados: tier 1, tier 2, tier 3, turbo, batida (fechado), cofre cheio, em obra.
- Os gerentes escalados aparecem na cena (retrato ou sprite).
- 6 negócios + 4 fachadas × 3 tiers. É o maior custo de arte do projeto, então o MVP sai com placeholders animados.

## Cofre, offline e calor

A produção offline enche um cofre de 8 h, e o calor é o freio: quanto mais você produz e golpeia, maior a chance de batida.

**Cofre e offline**

- Capacidade: 8 h de produção (VIP 12 h, VIP+ 16 h; perk de Respeito +1 h).
- Ao entrar, aparece a tela "Enquanto você tava fora...", com o total por negócio, a lavagem feita, as batidas que rolaram e os ataques sofridos. Ações: coletar, ou coletar com bônus de anúncio premiado (+50%).
- Todo o cálculo é feito no servidor pelo tempo decorrido. O cliente só exibe.

**Calor** (0 a 100, global do jogador)

- Sobe com golpes (ver tabela), negócios (+0,5/h cada) e fachadas (+0,5/h cada).
- Cai 5/h naturalmente. Gerente com Lábia alta reduz o calor gerado pelo negócio dele.

| Faixa | Estado | Chance de batida por hora | Efeito nos golpes |
| --- | --- | --- | --- |
| 0–39 | Tranquilo | 0% | — |
| 40–69 | Vigiado | 2% | — |
| 70–89 | Quente | 6% | Dificuldade +10%, cadeia +50% |
| 90–100 | Operação policial | 15% | Dificuldade +25%, tiers 7+ bloqueados |

**Batida**

- Fecha um negócio aleatório por 2 h e confisca 20% do que ele tinha no cofre.
- Reabrir: esperar, advogado (diamante) ou arrego (GL, que também baixa 30 de calor).

## Bando e gachas

São quatro gachas fixos mais um de evento, todos pagos só com fichas. O que sai deles alimenta golpes (bando escalado), negócios (gerentes) e PvP.

| Gacha | O que sai | Para que serve |
| --- | --- | --- |
| Bando | Personagens com atributos e habilidade | Escalação em golpes (até 5), gerentes, auto-golpe |
| Garagem | Carros | Volante, fuga, golpes com carro, velocidade do contrabando |
| Arsenal | Armas e equipamentos | Força, PvP, assaltos |
| Esquemas | Cartas passivas | +% produção, −calor, +lavagem |
| Evento (rotativo) | Personagens e skins temáticos | Carnaval, Copa, Réveillon, São João |

**Taxas** (publicadas dentro do jogo)

| Raridade | Chance |
| --- | --- |
| Comum | 60% |
| Incomum | 27% |
| Raro | 10% |
| Épico | 2,5% |
| Lendário | 0,5% |

- Pity: épico garantido em 40 tiros; lendário garantido em 120, com chance subindo +5% por tiro a partir do 90.
- Tiro único = 1 ficha; tiro ×10 = 10 fichas com raro ou melhor garantido.
- Duplicata vira Fama, que sobe o personagem de 1 a 5 estrelas.
- Todas as rolagens acontecem no servidor.

**Exemplos de personagens**

| Personagem | Raridade | Atributo forte | Habilidade |
| --- | --- | --- | --- |
| Zé Pivete | Comum | Malícia | +5% sucesso em golpes de rua |
| Mão Leve | Incomum | Malícia | +10% drop de fichas em furtos |
| Biel do Grau | Raro | Volante | Fuga sempre rola com vantagem |
| Dona Cida da Banca | Raro | Lábia | Gerente: Banca do bicho +40% |
| Hacker do Pix | Épico | Hacker | Golpe do Pix dá recompensa em dobro |
| Cabo Arrego | Épico | Lábia | Gerente: −50% calor gerado pelo negócio |
| Doutor Habeas | Lendário | Lábia | Cadeia −50%; fiança 1× por dia grátis |
| Brabo do Morro | Lendário | Força | PvP: +30% dano quando ataca de bonde |

**Escalação**

- Bando de golpe: até 5 membros, e os atributos somam com os do jogador.
- Um personagem fica em um lugar por vez: golpe, gerente ou auto-golpe.

## Facções, gangues, território e PvP

Facções são lados controlados pelo jogo. Gangues são grupos de jogadores que se alinham a uma facção, disputam bairros e brigam entre si.

**Facções** (NPC, escolha no Nv 15, troca com cooldown de 30 dias)

| Facção | Inspiração (paródia) | Bônus |
| --- | --- | --- |
| SCC | Crime organizado paulista | +15% Contrabando, −10% tempo de cadeia |
| CA | Crime organizado carioca | +15% produção em bairros dominados, +10% Força no PvP |
| Milícia | Milícias | +25% Gatonet, −20% calor gerado |
| Bicheiros | Contravenção | +25% Banca do bicho, +15% lavagem |

**Gangues** (grupo de jogadores)

- Criar custa GL no Nv 10. Tem até 20 membros (30 com upgrade) e cargos: chefão, gerente, soldado e aviãozinho.
- Caixa da gangue: membros depositam GS/GL, que vão para upgrades (mais slots, bônus coletivos) e fianças.
- Chat de gangue e quadro de avisos.
- Raid exclusiva: Banco Central (ver Golpes).
- Ranking semanal por pontos de PvP, território e raids, com recompensa em fichas e cosméticos.

**Território**

- A cidade fictícia tem 12 bairros no MVP. Cada um gera renda passiva em GL para a gangue dona e +10% produção para os membros.
- Tomar um bairro: a gangue declara invasão e abre uma janela de guerra de 1 h, marcada com 12 h de antecedência. Os membros das duas gangues lutam no espaço público do bairro, e quem somar mais pontos leva.
- Bairro sem dono é defendido por NPC da facção.

**PvP**

| Modo | Como funciona | O que ganha |
| --- | --- | --- |
| Encontro em golpe | Atacar quem está no mesmo espaço público, sozinho ou chamando o bonde (janela de 60 s) | 10% da GS que o alvo carrega + pontos de PvP |
| Cadeia | Bater em quem está preso com você | Pontos de PvP, reputação na cadeia |
| Guerra de bairro | Janelas de 1 h entre gangues | Bairro, renda em GL, ranking |

- Combate resolvido no servidor: Força + arma + bando contra Força + arma + bando do defensor, com variação de ±15%. Ataque de bonde soma o poder dos participantes.
- Proteções: área segura até o Nv 7, diferença máxima de 5 níveis (ou do poder da gangue, no bonde), 15 min de imunidade após perder e no máximo 3 ataques no mesmo alvo por dia.
- Ninguém perde negócio, bando ou GL no PvP. Só perde a GS carregada no golpe, para o PvP não expulsar quem está começando.

## Prestígio: "Virar empresário"

A partir do Nv 40, o jogador pode "sair do crime": reseta o império e ganha Respeito, um bônus permanente de +2% em produção e recompensas por ponto.

```latex
respeito = \left\lfloor \sqrt{\frac{GS_{total\ da\ run}}{1.000.000}} \right\rfloor
```

| Reseta | Mantém |
| --- | --- |
| Negócios e fachadas, GS, GL, calor | Nível, atributos, bando, carros, armas, esquemas |
|  | Maestria de golpes, gangue, diamantes, cosméticos, Respeito |

- Loja de Respeito com perks permanentes: cofre +1 h, +1 slot de obra, começar com Gatonet nível 25, lavagem −5% de perda.
- Território pertence à gangue, então o prestígio individual não enfraquece o grupo.

## Monetização e ECA Digital

O dinheiro real compra tempo, conforto e estilo, nunca fichas nem grana. Isso mantém os gachas fora da definição de loot box paga do ECA Digital (Lei 15.211, art. 20, em vigor desde mar/2026).

| Produto | Preço (R$) | O que dá |
| --- | --- | --- |
| VIP mensal | 19,90 | Cofre 12 h, +1 gerente, +20% disposição máx., 2 obras simultâneas, sem anúncios |
| VIP+ mensal | 39,90 | VIP + cofre 16 h, cosmético exclusivo do mês |
| Passe de temporada (30 dias) | 24,90 | Trilha paga: skins, molduras, emotes de PvP, diamantes. **Sem fichas** |
| Pacotes de diamante | 4,90 a 199,90 | Diamantes |
| Skins de negócio | 300–1.200 diamantes | Boate neon, boate funk, desmanche tunado etc. |
| Turbo 2× (4 h) | 50 diamantes | Produção em dobro num negócio |
| Advogado | 30 diamantes | Sai da cadeia ou reabre negócio na hora |
| Anúncio premiado | Grátis | +50% na coleta offline ou turbo de 30 min |

Os preços são primeiro chute e precisam de teste.

**Regras de conformidade**

1. Diamante nunca compra ficha, GS ou GL.
2. Nenhuma trilha paga, pacote ou oferta entrega fichas.
3. Taxas e pity de todos os gachas publicados no jogo.
4. O jogo do bicho é tema e negócio, nunca minigame de aposta (exigência também do TopIdle).
5. Classificação indicativa provável de 16 ou 18 anos (violência, drogas, crime). PvP sem comunicação (combate resolvido pelo servidor) não é a interação que o ECA Digital restringe; o que conta é chat, áudio ou vídeo. Decisão (dez/2026): chat de gangue liberado e sem verificação de idade. Risco aceito: se o jogo for considerado de acesso provável por menores, o chat entre usuários sem verificação pode ser enquadrado no ECA Digital. Revisar se o jogo crescer ou se houver notificação.
6. Zona cinzenta: VIP e turbo aceleram o jogo, e mais jogo gera mais drop de ficha. Levar para um advogado de games antes do lançamento.

Isto é um mapa do terreno, não parecer jurídico.

## Stack e roadmap do MVP

O servidor é a autoridade sobre tudo: golpes, gacha, PvP e cálculo offline rodam no backend, e o cliente só exibe. Com PvP e dinheiro real, isso é obrigatório.

| Camada | Escolha | Por quê |
| --- | --- | --- |
| Front | React + TypeScript + Vite, Tailwind, Zustand | Jogo é quase todo UI; leve no celular |
| Animação | Rive (@rive-app/react-canvas) | Estados controlados por código, arquivo pequeno |
| Backend | Supabase: Postgres, Auth, Edge Functions | Rolagens e combate em função no servidor; RLS no banco |
| Tempo real | Supabase Realtime (presence) | Lista de quem está em cada espaço público, chat de gangue, guerra de bairro |
| Jobs | pg\_cron | Batidas, regeneração, ranking semanal, fim de obra |
| Pagamento | Mercado Pago (Pix e cartão) via webhook | Padrão BR, Pix nativo |
| Hospedagem | Front estático na Hostinger; backend no Supabase | Usa o plano que você já tem |
| Distribuição | PWA + listagem e voto no TopIdle | Canal do nicho, com recompensa por voto |

**Roadmap** (estimativa grosseira, desenvolvendo solo em meio período com Claude Code)

1. **M0, fundação (2 sem):** login, perfil, moedas, relógio do servidor, esqueleto da UI mobile.
2. **M1, golpes (2 sem):** nível, XP, atributos, disposição, golpes 1 a 6, cadeia.
3. **M2, idle (2 sem):** Gatonet, Desmanche e Banca; cofre, tela de offline, calor e batida; animações placeholder.
4. **M3, bando (2 sem):** gacha de Bando com pity, gerentes, escalação em golpe, maestria e auto-golpe.
5. **M4, PvP e gangues (3 sem):** espaços públicos com presença, ataque solo e de bonde, hospital, gangues com caixa e chat.
6. **M5, economia completa (2 sem):** lavagem, reformas com obra, todos os negócios, Garagem/Arsenal/Esquemas.
7. **M6, lançamento fechado (2 sem):** pagamentos, VIP, diamantes, voto no TopIdle, beta com 50 a 100 jogadores.

Ficam para depois do beta: território e guerra de bairro, raid do Banco Central, prestígio, passe de temporada e arte final em Rive. Total até o beta: perto de 15 semanas. O maior risco é PvP em tempo real virar buraco de tempo, então o combate começa resolvido no servidor, sem ação ao vivo.

## Decisões em aberto

- [ ] Nome do jogo e nome da cidade fictícia
- [ ] Classificação indicativa (16 ou 18) — sem verificação de idade e com chat liberado, já decidido
- [ ] VIP com +20% de disposição fica, sabendo que acelera o drop de fichas indiretamente?
- [ ] Estilo de arte (cartoon ou pixel) e se vai ter freelancer de Rive
- [ ] Tamanho máximo de gangue e regras de deserção (sair levando o caixa?)
- [ ] Território entra no beta ou logo depois
- [ ] Validar todos os números numa planilha de simulação antes do M5
- [ ] Consulta com advogado de games antes de ativar pagamentos
