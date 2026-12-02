-- M3: bando. Gacha de Bando com fichas (taxas e pity publicados), personagens
-- com atributos e habilidade, escalação em golpe (até 5), gerentes nos negócios
-- e auto-golpe com maestria. Também: 10 fichas de boas-vindas e ficha diária.
-- GDD > Bando e gachas, > Golpes (maestria e auto-golpe), > Negócios (gerente).
--
-- Regra de ouro (CLAUDE.md #3): gacha só com fichas. Nada aqui aceita diamante.

-- ---------------------------------------------------------------------------
-- Catálogo
-- ---------------------------------------------------------------------------
create table public.raridades (
  id     text primary key,
  ordem  int not null unique,
  nome   text not null,
  chance numeric not null check (chance > 0 and chance < 1)
);
insert into public.raridades values
  ('comum', 1, 'Comum', 0.60),
  ('incomum', 2, 'Incomum', 0.27),
  ('raro', 3, 'Raro', 0.10),
  ('epico', 4, 'Épico', 0.025),
  ('lendario', 5, 'Lendário', 0.005);

create table public.personagens (
  id               text primary key,
  nome             text not null,
  raridade         text not null references public.raridades (id),
  descricao        text not null,
  atributos        jsonb not null,  -- base com 1 estrela; ex.: {"malicia": 4, "volante": 2}
  -- {"tipo": "chance_golpe", "tiers": [1, 2], "valor": 0.05} | drop_ficha | recompensa_golpe
  -- | fuga_vantagem | cadeia_reducao | gerente_producao | gerente_calor | pvp_bonde
  habilidade       jsonb not null,
  habilidade_texto text not null
);

insert into public.personagens values
  -- Comuns (6 pontos de atributo)
  ('ze_pivete', 'Zé Pivete', 'comum', 'Cresceu na praça. Conhece cada bolsa pelo barulho.',
   '{"malicia": 5, "volante": 1}', '{"tipo": "chance_golpe", "tiers": [1, 2], "valor": 0.05}', '+5% de chance em golpes de rua (tier 1 e 2)'),
  ('tonho_olheiro', 'Tonho Olheiro', 'comum', 'Fica na esquina vendo quem chega. Nunca viu nada.',
   '{"malicia": 3, "labia": 3}', '{"tipo": "chance_golpe", "tiers": [1], "valor": 0.03}', '+3% de chance no tier 1'),
  ('cleitinho_grau', 'Cleitinho do Grau', 'comum', 'Empina a moto do terminal até a praia.',
   '{"volante": 5, "forca": 1}', '{"tipo": "chance_golpe", "tiers": [4, 5], "valor": 0.03}', '+3% de chance em golpes com carro'),
  ('marquinho_bombado', 'Marquinho Bombado', 'comum', 'Treina todo dia. Pergunta tudo duas vezes.',
   '{"forca": 6}', '{"tipo": "chance_golpe", "tiers": [4, 5], "valor": 0.03}', '+3% de chance em assaltos'),
  ('dona_neide', 'Dona Neide Fofoqueira', 'comum', 'Sabe de tudo do bairro antes de acontecer.',
   '{"labia": 5, "hacker": 1}', '{"tipo": "chance_golpe", "tiers": [3, 6], "valor": 0.03}', '+3% de chance em golpes de conversa'),
  -- Incomuns (10)
  ('mao_leve', 'Mão Leve', 'incomum', 'Tira o relógio do pulso e ainda te diz as horas.',
   '{"malicia": 8, "volante": 2}', '{"tipo": "drop_ficha", "tiers": [1, 2], "valor": 0.03}', '+3% de chance de ficha em furtos (tier 1 e 2)'),
  ('biba_do_zap', 'Biba do Zap', 'incomum', 'Tem 14 chips e uma voz pra cada um.',
   '{"labia": 6, "hacker": 4}', '{"tipo": "chance_golpe", "tiers": [3], "valor": 0.08}', '+8% de chance no Golpe do Pix'),
  ('tiao_desmanche', 'Tião do Desmanche', 'incomum', 'Desmonta um carro em 12 minutos. Cronometrado.',
   '{"forca": 6, "volante": 4}', '{"tipo": "gerente_producao", "negocio": "desmanche", "valor": 0.20}', 'Gerente: Desmanche +20%'),
  ('kelly_motoca', 'Kelly Motoca', 'incomum', 'Entrega qualquer coisa em qualquer lugar. Não pergunta o quê.',
   '{"volante": 7, "malicia": 3}', '{"tipo": "fuga_vantagem"}', 'Fuga rola duas vezes'),
  -- Raros (16)
  ('biel_do_grau', 'Biel do Grau', 'raro', 'Se tem rua, tem fuga. Se não tem, ele inventa.',
   '{"volante": 12, "forca": 4}', '{"tipo": "fuga_vantagem"}', 'Fuga sempre rola com vantagem (duas vezes)'),
  ('dona_cida', 'Dona Cida da Banca', 'raro', 'Trinta anos de banca e nunca errou uma conta.',
   '{"labia": 12, "malicia": 4}', '{"tipo": "gerente_producao", "negocio": "banca", "valor": 0.40}', 'Gerente: Banca do bicho +40%'),
  ('nerd_gatonet', 'Nerd do Gatonet', 'raro', 'Puxa sinal até de satélite desligado.',
   '{"hacker": 12, "labia": 4}', '{"tipo": "gerente_producao", "negocio": "gatonet", "valor": 0.40}', 'Gerente: Gatonet +40%'),
  -- Épicos (24)
  ('hacker_do_pix', 'Hacker do Pix', 'epico', 'O "oi mãe, troquei de número" mais famoso do país.',
   '{"hacker": 16, "labia": 8}', '{"tipo": "recompensa_golpe", "golpe": "golpe_pix", "valor": 2}', 'Golpe do Pix dá recompensa em dobro'),
  ('cabo_arrego', 'Cabo Arrego', 'epico', 'Farda de dia, envelope de noite.',
   '{"labia": 16, "forca": 8}', '{"tipo": "gerente_calor", "valor": 0.5}', 'Gerente: −50% de calor gerado pelo negócio'),
  -- Lendários (34)
  ('doutor_habeas', 'Doutor Habeas', 'lendario', 'Nunca perdeu um caso. Às vezes nem sabe qual era.',
   '{"labia": 24, "malicia": 10}', '{"tipo": "cadeia_reducao", "valor": 0.5}', 'Cadeia −50% (fiança grátis 1× por dia chega com a fiança)'),
  ('brabo_do_morro', 'Brabo do Morro', 'lendario', 'Quando ele chega, a conversa acaba.',
   '{"forca": 24, "volante": 10}', '{"tipo": "pvp_bonde", "valor": 0.3}', 'PvP: +30% de dano quando ataca de bonde (PvP chega no M4)');

-- ---------------------------------------------------------------------------
-- Do jogador
-- ---------------------------------------------------------------------------
create table public.bando_jogador (
  user_id       uuid not null references public.profiles (id) on delete cascade,
  personagem_id text not null references public.personagens (id),
  fama          int  not null default 0 check (fama >= 0), -- duplicatas
  -- Um lugar por vez: golpe (escalado), gerente de um negócio ou auto-golpe.
  escalado      boolean not null default false,
  gerente_de    text references public.negocios (id),
  auto_golpe    text references public.golpes (id),
  auto_cofre    numeric not null default 0 check (auto_cofre >= 0),
  criado_em     timestamptz not null default now(),
  primary key (user_id, personagem_id),
  check ((escalado::int + (gerente_de is not null)::int + (auto_golpe is not null)::int) <= 1)
);
create unique index bando_um_gerente on public.bando_jogador (user_id, gerente_de) where gerente_de is not null;
create unique index bando_um_auto on public.bando_jogador (user_id, auto_golpe) where auto_golpe is not null;

create table public.gacha_estado (
  user_id        uuid primary key references public.profiles (id) on delete cascade,
  desde_epico    int not null default 0,  -- tiros sem épico ou melhor
  desde_lendario int not null default 0,  -- tiros sem lendário
  total          int not null default 0
);

create table public.tiros (
  id            bigserial primary key,
  user_id       uuid not null references public.profiles (id) on delete cascade,
  personagem_id text not null references public.personagens (id),
  raridade      text not null,
  criado_em     timestamptz not null default now()
);
create index tiros_user_idx on public.tiros (user_id, criado_em desc);

alter table public.profiles add column diario_em date; -- último resgate da ficha diária

alter table public.raridades     enable row level security;
alter table public.personagens   enable row level security;
alter table public.bando_jogador enable row level security;
alter table public.gacha_estado  enable row level security;
alter table public.tiros         enable row level security;
create policy "raridades publicas" on public.raridades for select to authenticated using (true);
create policy "personagens publicos" on public.personagens for select to authenticated using (true);
create policy "bando do dono" on public.bando_jogador for select to authenticated using (auth.uid() = user_id);
create policy "gacha do dono" on public.gacha_estado for select to authenticated using (auth.uid() = user_id);
create policy "tiros do dono" on public.tiros for select to authenticated using (auth.uid() = user_id);
revoke all on table public.raridades, public.personagens, public.bando_jogador, public.gacha_estado, public.tiros
  from anon, authenticated;
revoke all on sequence public.tiros_id_seq from anon, authenticated;
grant select on table public.raridades, public.personagens, public.bando_jogador, public.gacha_estado, public.tiros
  to authenticated;

-- ---------------------------------------------------------------------------
-- Fórmulas (espelhadas em web/src/game/formulas.ts)
-- ---------------------------------------------------------------------------

-- Fama (duplicatas) vira estrelas: 0 → 1★, 1 → 2★, 3 → 3★, 6 → 4★, 10 → 5★.
create or replace function public.estrelas_fama(p_fama int)
returns int language sql immutable as $$
  select case when p_fama >= 10 then 5 when p_fama >= 6 then 4 when p_fama >= 3 then 3 when p_fama >= 1 then 2 else 1 end
$$;

-- Cada estrela acima da primeira soma +25% aos atributos (5★ = dobro).
create or replace function public.atributo_personagem(p_base int, p_fama int)
returns int language sql immutable as $$
  select round(coalesce(p_base, 0) * (1 + 0.25 * (public.estrelas_fama(p_fama) - 1)))::int
$$;

-- Atributos do jogador + do bando escalado em golpe.
create or replace function public.atributos_totais(p_uid uuid)
returns jsonb language sql stable as $$
  select jsonb_build_object(
    'forca',   p.forca   + coalesce(sum(public.atributo_personagem((pe.atributos ->> 'forca')::int,   bj.fama)), 0),
    'malicia', p.malicia + coalesce(sum(public.atributo_personagem((pe.atributos ->> 'malicia')::int, bj.fama)), 0),
    'labia',   p.labia   + coalesce(sum(public.atributo_personagem((pe.atributos ->> 'labia')::int,   bj.fama)), 0),
    'volante', p.volante + coalesce(sum(public.atributo_personagem((pe.atributos ->> 'volante')::int, bj.fama)), 0),
    'hacker',  p.hacker  + coalesce(sum(public.atributo_personagem((pe.atributos ->> 'hacker')::int,  bj.fama)), 0))
  from public.profiles p
  left join public.bando_jogador bj on bj.user_id = p.id and bj.escalado
  left join public.personagens pe on pe.id = bj.personagem_id
  where p.id = p_uid
  group by p.id
$$;

-- GS/s de um negócio com gerente: produção × (1 + atributo/100) × (1 + habilidade).
create or replace function public.taxa_negocio(p_uid uuid, p_negocio text)
returns numeric language sql stable as $$
  select public.producao_negocio(n.producao_base, nj.nivel, 0,
           coalesce(public.atributo_personagem((pe.atributos ->> n.gerente_atributo)::int, bj.fama), 0), 0)
         * (1 + case when pe.habilidade ->> 'tipo' = 'gerente_producao' and pe.habilidade ->> 'negocio' = n.id
                     then (pe.habilidade ->> 'valor')::numeric else 0 end)
  from public.negocios_jogador nj
  join public.negocios n on n.id = nj.negocio_id
  left join public.bando_jogador bj on bj.user_id = nj.user_id and bj.gerente_de = nj.negocio_id
  left join public.personagens pe on pe.id = bj.personagem_id
  where nj.user_id = p_uid and nj.negocio_id = p_negocio
$$;

-- Calor por hora de um negócio aberto: 0,5, menos a habilidade do gerente.
create or replace function public.calor_negocio(p_uid uuid, p_negocio text)
returns numeric language sql stable as $$
  select 0.5 * (1 - coalesce(case when pe.habilidade ->> 'tipo' = 'gerente_calor'
                                  then (pe.habilidade ->> 'valor')::numeric end, 0))
  from (select 1) x
  left join public.bando_jogador bj on bj.user_id = p_uid and bj.gerente_de = p_negocio
  left join public.personagens pe on pe.id = bj.personagem_id
$$;

-- Auto-golpe: o membro repete o golpe no ritmo da disposição (1 golpe a cada
-- disposição × 3 min), com 50% da grana média, sem ficha e sem XP. A chance usa
-- os atributos do jogador + os do membro.
create or replace function public.chance_auto(p_uid uuid, p_personagem text, p_golpe text)
returns numeric language plpgsql stable as $$
declare
  g       public.golpes;
  p       public.profiles;
  v_pe    jsonb;
  v_fama  int;
  v_etapa jsonb;
  v_attr  text;
  v_poder numeric;
  v_c     numeric := 1;
begin
  select * into g from public.golpes where id = p_golpe;
  select * into p from public.profiles where id = p_uid;
  select pe.atributos, bj.fama into v_pe, v_fama from public.bando_jogador bj
    join public.personagens pe on pe.id = bj.personagem_id
    where bj.user_id = p_uid and bj.personagem_id = p_personagem;
  for v_etapa in select value from jsonb_array_elements(g.etapas) loop
    v_poder := 0;
    for v_attr in select jsonb_array_elements_text(v_etapa -> 'atributos') loop
      v_poder := v_poder + public.atributo_de(p, v_attr) + public.atributo_personagem((v_pe ->> v_attr)::int, v_fama);
    end loop;
    v_c := v_c * public.chance_etapa(v_poder, (v_etapa ->> 'dificuldade')::numeric);
  end loop;
  return v_c;
end;
$$;

create or replace function public.taxa_auto(p_uid uuid, p_personagem text, p_golpe text)
returns numeric language sql stable as $$
  select 0.5 * (g.recompensa_min + g.recompensa_max) / 2 * public.chance_auto(p_uid, p_personagem, p_golpe)
         / (g.disposicao * 180.0)
  from public.golpes g where g.id = p_golpe
$$;

-- ---------------------------------------------------------------------------
-- Liquidação: agora com gerentes e auto-golpe
-- ---------------------------------------------------------------------------
create or replace function public.liquidar(p_uid uuid)
returns void
language plpgsql
security definer set search_path = public
as $$
declare
  p          public.profiles;
  v_agora    timestamptz := now();
  v_t        timestamptz;
  v_prox     timestamptz;
  v_seg      numeric;
  v_taxa     numeric;
  v_calor    numeric;
  v_batida   timestamptz;
  v_alvo     text;
  v_conf     numeric;
begin
  select * into p from public.profiles where id = p_uid for update;
  if not found then return; end if;

  v_t      := p.liquidado_em;
  v_batida := p.batida_em;
  v_calor  := greatest(0, p.calor - 5 * greatest(0, extract(epoch from (p.liquidado_em - p.calor_em))) / 3600);

  if v_agora - v_batida > interval '48 hours' then
    v_batida := v_agora - interval '48 hours';
  end if;

  while v_t < v_agora loop
    v_prox := least(v_agora, v_batida + interval '1 hour');
    if v_prox <= v_t then v_prox := v_agora; end if;
    v_seg := extract(epoch from (v_prox - v_t));

    -- Calor/h: −5, + cada negócio aberto (gerente pode reduzir), + auto-golpes
    -- (metade do calor do golpe, no ritmo de 1 golpe a cada disposição × 3 min).
    select -5
      + coalesce((select sum(public.calor_negocio(p_uid, nj.negocio_id)) from public.negocios_jogador nj
                   where nj.user_id = p_uid and (nj.fechado_ate is null or nj.fechado_ate <= v_t)), 0)
      + coalesce((select sum(10.0 * g.calor / g.disposicao) from public.bando_jogador bj
                   join public.golpes g on g.id = bj.auto_golpe where bj.user_id = p_uid), 0)
      into v_taxa;

    update public.negocios_jogador nj set cofre = least(
        public.taxa_negocio(p_uid, nj.negocio_id) * 3600 * public.cofre_horas(),
        nj.cofre + public.taxa_negocio(p_uid, nj.negocio_id)
                   * greatest(0, extract(epoch from (v_prox - greatest(v_t, coalesce(nj.fechado_ate, v_t))))))
      where nj.user_id = p_uid;

    update public.bando_jogador bj set auto_cofre = least(
        public.taxa_auto(p_uid, bj.personagem_id, bj.auto_golpe) * 3600 * public.cofre_horas(),
        bj.auto_cofre + public.taxa_auto(p_uid, bj.personagem_id, bj.auto_golpe) * v_seg)
      where bj.user_id = p_uid and bj.auto_golpe is not null;

    v_calor := least(100, greatest(0, v_calor + v_taxa * v_seg / 3600));
    v_t := v_prox;

    if v_t = v_batida + interval '1 hour' then
      v_batida := v_t;
      if public.sorteio() < public.chance_batida(v_calor) then
        select negocio_id into v_alvo from public.negocios_jogador
          where user_id = p_uid and (fechado_ate is null or fechado_ate <= v_t)
          order by public.sorteio() limit 1;
        if v_alvo is not null then
          select floor(cofre * 0.2) into v_conf from public.negocios_jogador
            where user_id = p_uid and negocio_id = v_alvo;
          update public.negocios_jogador
            set cofre = cofre - v_conf, fechado_ate = v_t + interval '2 hours'
            where user_id = p_uid and negocio_id = v_alvo;
          insert into public.eventos (user_id, tipo, dados, criado_em) values (p_uid, 'batida',
            jsonb_build_object('negocio', v_alvo, 'confiscado', v_conf, 'ate', v_t + interval '2 hours'), v_t);
        end if;
      end if;
    end if;
  end loop;

  update public.profiles set
    calor = v_calor, calor_em = v_agora, liquidado_em = v_agora, batida_em = v_batida
  where id = p_uid;
end;
$$;

-- Coleta agora inclui o que os auto-golpes juntaram.
create or replace function public.coletar()
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  v_neg   numeric;
  v_auto  numeric;
  v_por   jsonb;
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  perform public.liquidar(v_uid);

  select coalesce(sum(floor(cofre)), 0), coalesce(jsonb_object_agg(negocio_id, floor(cofre)), '{}')
    into v_neg, v_por from public.negocios_jogador where user_id = v_uid;
  select coalesce(sum(floor(auto_cofre)), 0) into v_auto from public.bando_jogador where user_id = v_uid;
  if v_auto > 0 then v_por := v_por || jsonb_build_object('auto_golpes', v_auto); end if;

  if v_neg + v_auto > 0 then
    update public.negocios_jogador set cofre = cofre - floor(cofre) where user_id = v_uid;
    update public.bando_jogador set auto_cofre = auto_cofre - floor(auto_cofre) where user_id = v_uid;
    update public.wallets set suja = suja + v_neg + v_auto, atualizado_em = now() where user_id = v_uid;
    insert into public.ledger (user_id, moeda, delta, motivo, ref)
      values (v_uid, 'suja', v_neg + v_auto, 'coleta', v_por);
  end if;
  update public.eventos set visto = true where user_id = v_uid and not visto;
  return jsonb_build_object('total', v_neg + v_auto, 'por_negocio', v_por);
end;
$$;

-- ---------------------------------------------------------------------------
-- Gacha
-- Taxas da tabela raridades. Pity: épico ou melhor garantido no 40º tiro sem;
-- lendário garantido no 120º, com +5% por tiro a partir do 90º. Tiro ×10 (10
-- fichas) garante raro ou melhor. Duplicata vira fama (estrelas).
-- ---------------------------------------------------------------------------
create or replace function public.tirar(p_qtd int)
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  est     public.gacha_estado;
  c_l     numeric; c_e numeric; c_r numeric; c_i numeric;
  v_pl    numeric;
  v_r     double precision;
  v_rar   text;
  v_raro  boolean := false;
  v_n     int;
  v_pid   text;
  v_fama  int;
  v_novo  boolean;
  v_res   jsonb := '[]';
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  if p_qtd is null or p_qtd not in (1, 10) then raise exception 'quantidade_invalida'; end if;

  if (select ficha from public.wallets where user_id = v_uid for update) < p_qtd then
    raise exception 'sem_fichas';
  end if;
  update public.wallets set ficha = ficha - p_qtd, atualizado_em = now() where user_id = v_uid;
  insert into public.ledger (user_id, moeda, delta, motivo, ref)
    values (v_uid, 'ficha', -p_qtd, 'gacha', jsonb_build_object('banner', 'bando', 'tiros', p_qtd));

  insert into public.gacha_estado (user_id) values (v_uid) on conflict do nothing;
  select * into est from public.gacha_estado where user_id = v_uid for update;
  select chance into c_l from public.raridades where id = 'lendario';
  select chance into c_e from public.raridades where id = 'epico';
  select chance into c_r from public.raridades where id = 'raro';
  select chance into c_i from public.raridades where id = 'incomum';

  for i in 1..p_qtd loop
    v_n := est.desde_lendario + 1;
    v_pl := case when v_n >= 120 then 1 when v_n >= 90 then c_l + 0.05 * (v_n - 89) else c_l end;
    v_r := public.sorteio();
    v_rar := case
      when v_r < v_pl then 'lendario'
      when est.desde_epico + 1 >= 40 then 'epico'
      when v_r < v_pl + c_e then 'epico'
      when v_r < v_pl + c_e + c_r then 'raro'
      when v_r < v_pl + c_e + c_r + c_i then 'incomum'
      else 'comum' end;
    if p_qtd = 10 and i = 10 and not v_raro and v_rar in ('comum', 'incomum') then v_rar := 'raro'; end if;
    if v_rar in ('raro', 'epico', 'lendario') then v_raro := true; end if;

    if v_rar = 'lendario' then
      est.desde_lendario := 0; est.desde_epico := 0;
    elsif v_rar = 'epico' then
      est.desde_lendario := est.desde_lendario + 1; est.desde_epico := 0;
    else
      est.desde_lendario := est.desde_lendario + 1; est.desde_epico := est.desde_epico + 1;
    end if;
    est.total := est.total + 1;

    select id into v_pid from public.personagens where raridade = v_rar order by id
      offset floor(public.sorteio() * (select count(*) from public.personagens where raridade = v_rar)) limit 1;
    insert into public.bando_jogador (user_id, personagem_id) values (v_uid, v_pid)
      on conflict (user_id, personagem_id) do update set fama = bando_jogador.fama + 1
      returning (xmax = 0), fama into v_novo, v_fama;
    insert into public.tiros (user_id, personagem_id, raridade) values (v_uid, v_pid, v_rar);
    v_res := v_res || jsonb_build_object('personagem', v_pid, 'raridade', v_rar, 'novo', v_novo, 'fama', v_fama);
  end loop;

  update public.gacha_estado set desde_epico = est.desde_epico, desde_lendario = est.desde_lendario, total = est.total
    where user_id = v_uid;
  return jsonb_build_object('tiros', v_res, 'desde_epico', est.desde_epico, 'desde_lendario', est.desde_lendario);
end;
$$;

-- ---------------------------------------------------------------------------
-- Escalação: golpe (até 5), gerente de um negócio, auto-golpe ou nenhum.
-- Quem ocupava a vaga de gerente/auto sai dela.
-- ---------------------------------------------------------------------------
create or replace function public.escalar(p_personagem text, p_lugar text, p_alvo text default null)
returns void
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
  bj    public.bando_jogador;
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  perform public.liquidar(v_uid); -- produção até agora com a escalação antiga

  select * into bj from public.bando_jogador where user_id = v_uid and personagem_id = p_personagem for update;
  if not found then raise exception 'personagem_nao_tem'; end if;

  if p_lugar = 'nenhum' then
    update public.bando_jogador set escalado = false, gerente_de = null, auto_golpe = null
      where user_id = v_uid and personagem_id = p_personagem;
  elsif p_lugar = 'golpe' then
    if not bj.escalado and (select count(*) from public.bando_jogador where user_id = v_uid and escalado) >= 5 then
      raise exception 'bando_cheio';
    end if;
    update public.bando_jogador set escalado = true, gerente_de = null, auto_golpe = null
      where user_id = v_uid and personagem_id = p_personagem;
  elsif p_lugar = 'gerente' then
    if not exists (select 1 from public.negocios_jogador where user_id = v_uid and negocio_id = p_alvo) then
      raise exception 'negocio_nao_tem';
    end if;
    update public.bando_jogador set gerente_de = null where user_id = v_uid and gerente_de = p_alvo;
    update public.bando_jogador set escalado = false, gerente_de = p_alvo, auto_golpe = null
      where user_id = v_uid and personagem_id = p_personagem;
  elsif p_lugar = 'auto' then
    if coalesce((select sucessos from public.golpes_jogador where user_id = v_uid and golpe_id = p_alvo), 0) < 10 then
      raise exception 'sem_maestria';
    end if;
    update public.bando_jogador set auto_golpe = null where user_id = v_uid and auto_golpe = p_alvo;
    update public.bando_jogador set escalado = false, gerente_de = null, auto_golpe = p_alvo
      where user_id = v_uid and personagem_id = p_personagem;
  else
    raise exception 'lugar_invalido';
  end if;
end;
$$;

-- ---------------------------------------------------------------------------
-- Fichas grátis: 10 de boas-vindas e 2 por dia (horário de Brasília).
-- ---------------------------------------------------------------------------
create or replace function public.resgatar_diario()
returns int
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid  uuid := auth.uid();
  v_hoje date := (now() at time zone 'America/Sao_Paulo')::date;
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  update public.profiles set diario_em = v_hoje
    where id = v_uid and (diario_em is null or diario_em < v_hoje);
  if not found then raise exception 'diario_ja_resgatado'; end if;
  update public.wallets set ficha = ficha + 2, atualizado_em = now() where user_id = v_uid;
  insert into public.ledger (user_id, moeda, delta, motivo) values (v_uid, 'ficha', 2, 'diario');
  return 2;
end;
$$;

create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
declare
  v_apelido text := nullif(trim(new.raw_user_meta_data ->> 'apelido'), '');
begin
  insert into public.profiles (id, apelido)
  values (new.id, coalesce(v_apelido, 'pivete_' || substr(new.id::text, 1, 8)));
  insert into public.wallets (user_id, suja, ficha) values (new.id, 100, 10);
  insert into public.ledger (user_id, moeda, delta, motivo) values
    (new.id, 'suja', 100, 'bonus_inicial'),
    (new.id, 'ficha', 10, 'boas_vindas_bando');
  return new;
end;
$$;

-- Quem já joga também ganha as 10 fichas de boas-vindas.
update public.wallets set ficha = ficha + 10, atualizado_em = now();
insert into public.ledger (user_id, moeda, delta, motivo) select user_id, 'ficha', 10, 'boas_vindas_bando' from public.wallets;

-- ---------------------------------------------------------------------------
-- fazer_golpe: atributos do bando escalado e habilidades
-- ---------------------------------------------------------------------------
create or replace function public.fazer_golpe(p_golpe text)
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid       uuid := auth.uid();
  p           public.profiles;
  g           public.golpes;
  v_req       record;
  v_ganho     int;
  v_disp      numeric;
  v_disp_em   timestamptz;
  v_calor     numeric;
  v_fator     numeric;
  v_etapa     jsonb;
  v_attr      text;
  v_poder     numeric;
  v_chance    numeric;
  v_ok        boolean;
  v_etapas    jsonb := '[]';
  v_total     int;
  v_feitas    int := 0;
  v_sucesso   boolean;
  v_estrelas  int;
  v_grana     numeric := 0;
  v_xp_ganho  int;
  v_xp        bigint;
  v_nivel     int;
  v_pontos    int;
  v_ficha     int := 0;
  v_preso_ate timestamptz;
  v_attrs     jsonb;
  v_hab       jsonb;
  v_bonus     numeric := 0;   -- habilidade: +chance por etapa
  v_bonus_fic numeric := 0;   -- habilidade: +chance de ficha
  v_mult      numeric := 1;   -- habilidade: multiplicador de grana
  v_vantagem  boolean := false; -- habilidade: fuga rola duas vezes
  v_cadeia    numeric := 1;   -- habilidade: redução da cadeia
begin
  if v_uid is null then raise exception 'nao_logado'; end if;

  -- Leva produção, calor e batidas até agora antes de decidir o golpe.
  perform public.liquidar(v_uid);

  select * into g from public.golpes where id = p_golpe;
  if not found then raise exception 'golpe_inexistente'; end if;

  select * into p from public.profiles where id = v_uid for update;
  if not found then raise exception 'sem_perfil'; end if;
  if p.preso_ate > now() then raise exception 'preso'; end if;
  if p.hospital_ate > now() then raise exception 'hospital'; end if;
  if p.nivel < g.nivel_min then raise exception 'nivel_insuficiente'; end if;

  -- Atributos do jogador + bando escalado (GDD > Progressão) e habilidades do bando.
  v_attrs := public.atributos_totais(v_uid);
  for v_hab in select pe.habilidade from public.bando_jogador bj
      join public.personagens pe on pe.id = bj.personagem_id
      where bj.user_id = v_uid and bj.escalado loop
    case v_hab ->> 'tipo'
      when 'chance_golpe' then
        if v_hab -> 'tiers' @> to_jsonb(g.tier) then v_bonus := v_bonus + (v_hab ->> 'valor')::numeric; end if;
      when 'drop_ficha' then
        if v_hab -> 'tiers' @> to_jsonb(g.tier) then v_bonus_fic := v_bonus_fic + (v_hab ->> 'valor')::numeric; end if;
      when 'recompensa_golpe' then
        if v_hab ->> 'golpe' = g.id then v_mult := v_mult * (v_hab ->> 'valor')::numeric; end if;
      when 'fuga_vantagem' then v_vantagem := true;
      when 'cadeia_reducao' then v_cadeia := v_cadeia * (1 - (v_hab ->> 'valor')::numeric);
      else null;
    end case;
  end loop;

  for v_req in select key, value::int as minimo from jsonb_each_text(g.requisitos) loop
    if coalesce((v_attrs ->> v_req.key)::int, 0) < v_req.minimo then
      raise exception 'requisito_insuficiente';
    end if;
  end loop;

  -- Disposição: valor atual = gravado + 1 a cada 3 min (máx. 100). Ao gastar,
  -- o relógio guarda o progresso parcial do próximo ponto.
  v_ganho := floor(extract(epoch from (now() - p.disposicao_em)) / 180);
  v_disp  := least(100, p.disposicao + v_ganho);
  if v_disp < g.disposicao then raise exception 'sem_disposicao'; end if;
  v_disp_em := case when v_disp >= 100 then now()
                    else p.disposicao_em + v_ganho * interval '3 minutes' end;

  v_calor := public.calor_atual(p.calor, p.calor_em);
  if v_calor >= 90 and g.tier >= 7 then raise exception 'operacao_policial'; end if;
  v_fator := public.fator_calor(v_calor);

  -- Etapas: rola uma por uma; a primeira que falhar encerra o golpe.
  v_total := jsonb_array_length(g.etapas);
  for v_etapa in select value from jsonb_array_elements(g.etapas) loop
    v_poder := 0;
    for v_attr in select jsonb_array_elements_text(v_etapa -> 'atributos') loop
      v_poder := v_poder + coalesce((v_attrs ->> v_attr)::int, 0);
    end loop;
    v_chance := least(0.95, public.chance_etapa(v_poder, (v_etapa ->> 'dificuldade')::numeric * v_fator) + v_bonus);
    v_ok := public.sorteio() < v_chance;
    if not v_ok and v_vantagem and v_etapa ->> 'nome' = 'Fuga' then
      v_ok := public.sorteio() < v_chance; -- fuga com vantagem: segunda chance
    end if;
    v_etapas := v_etapas || jsonb_build_object(
      'nome', v_etapa ->> 'nome', 'chance', round(v_chance, 3), 'sucesso', v_ok);
    exit when not v_ok;
    v_feitas := v_feitas + 1;
  end loop;
  v_sucesso := v_feitas = v_total;

  -- Maestria atual (antes desta tentativa).
  select coalesce(max(case when sucessos >= 150 then 3 when sucessos >= 50 then 2
                           when sucessos >= 10 then 1 else 0 end), 0)
    into v_estrelas
    from public.golpes_jogador where user_id = v_uid and golpe_id = g.id;

  -- Recompensa e XP saem por etapa concluída.
  if v_feitas > 0 then
    v_grana := floor((g.recompensa_min + (g.recompensa_max - g.recompensa_min) * public.sorteio())
                     * (1 + 0.10 * v_estrelas) * v_mult * v_feitas / v_total);
  end if;
  v_xp_ganho := floor(g.xp * v_feitas::numeric / v_total);

  -- Drop de ficha: 3% por golpe completo (+ habilidade).
  if v_sucesso and public.sorteio() < 0.03 + v_bonus_fic then v_ficha := 1; end if;

  -- XP e nível (MVP vai até o 50). Pontos por nível: ver pontos_por_nivel.
  v_xp := p.xp + v_xp_ganho;
  v_nivel := p.nivel;
  v_pontos := p.pontos_livres;
  while v_nivel < 50 and v_xp >= public.xp_proximo(v_nivel) loop
    v_xp := v_xp - public.xp_proximo(v_nivel);
    v_nivel := v_nivel + 1;
    v_pontos := v_pontos + public.pontos_por_nivel(v_nivel);
  end loop;
  -- Subiu de nível: disposição cheia na hora.
  if v_nivel > p.nivel then
    v_disp := 100 + g.disposicao; -- o gasto abaixo deixa em 100
    v_disp_em := now();
  end if;

  -- Falhou = preso: 5 min × tier, +50% com calor acima de 70.
  if not v_sucesso then
    v_preso_ate := now() + interval '5 minutes' * g.tier * (case when v_calor > 70 then 1.5 else 1 end) * v_cadeia;
  end if;

  update public.profiles set
    disposicao    = v_disp - g.disposicao,
    disposicao_em = v_disp_em,
    calor         = least(100, v_calor + g.calor),
    calor_em      = now(),
    xp            = v_xp,
    nivel         = v_nivel,
    pontos_livres = v_pontos,
    preso_ate     = coalesce(v_preso_ate, preso_ate),
    preso_tier    = case when v_sucesso then preso_tier else g.tier end,
    fuga_tentada  = case when v_sucesso then fuga_tentada else false end
  where id = v_uid;

  if v_grana > 0 then
    update public.wallets set suja = suja + v_grana, atualizado_em = now() where user_id = v_uid;
    insert into public.ledger (user_id, moeda, delta, motivo, ref)
      values (v_uid, 'suja', v_grana, 'golpe', jsonb_build_object('golpe', g.id, 'etapas', v_feitas));
  end if;
  if v_ficha > 0 then
    update public.wallets set ficha = ficha + v_ficha, atualizado_em = now() where user_id = v_uid;
    insert into public.ledger (user_id, moeda, delta, motivo, ref)
      values (v_uid, 'ficha', v_ficha, 'drop_golpe', jsonb_build_object('golpe', g.id));
  end if;

  insert into public.golpes_jogador (user_id, golpe_id, tentativas, sucessos)
    values (v_uid, g.id, 1, case when v_sucesso then 1 else 0 end)
    on conflict (user_id, golpe_id) do update set
      tentativas = golpes_jogador.tentativas + 1,
      sucessos   = golpes_jogador.sucessos + excluded.sucessos;

  return jsonb_build_object(
    'sucesso',   v_sucesso,
    'etapas',    v_etapas,
    'grana',     v_grana,
    'xp',        v_xp_ganho,
    'ficha',     v_ficha,
    'nivel',     v_nivel,
    'subiu',     v_nivel - p.nivel,
    'pontos',    v_pontos - p.pontos_livres,
    'preso_ate', v_preso_ate
  );
end;
$$;
revoke all on function public.liquidar(uuid) from public, anon, authenticated;
revoke all on function public.tirar(int) from public, anon;
revoke all on function public.escalar(text, text, text) from public, anon;
revoke all on function public.resgatar_diario() from public, anon;
grant execute on function public.tirar(int) to authenticated;
grant execute on function public.escalar(text, text, text) to authenticated;
grant execute on function public.resgatar_diario() to authenticated;
