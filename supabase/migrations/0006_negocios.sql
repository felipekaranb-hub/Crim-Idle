-- M2: negócios idle (Gatonet, Desmanche, Banca do bicho), cofre de 8 h,
-- calor dos negócios e batida policial. GDD > Negócios idle e > Cofre, offline e calor.
--
-- Tudo é calculado no servidor de forma preguiçosa: liquidar(uid) leva o
-- jogador de liquidado_em até now(), hora a hora (produção, calor e a rolagem
-- de batida de cada hora cheia). Toda ação chama liquidar antes de agir.
-- Marcos/reformas (M5), gerentes (M3) e Respeito (prestígio) entram depois;
-- a fórmula de produção já tem os parâmetros, hoje zerados.

-- ---------------------------------------------------------------------------
-- Catálogo
-- ---------------------------------------------------------------------------
create table public.negocios (
  id              text primary key,
  ordem           int  not null unique,
  nome            text not null,
  descricao       text not null,
  nivel_min       int  not null,
  custo_base      numeric not null check (custo_base > 0),
  producao_base   numeric not null check (producao_base > 0), -- GS/s por nível
  gerente_atributo text not null check (gerente_atributo in ('forca', 'malicia', 'labia', 'volante', 'hacker'))
);

insert into public.negocios values
  ('gatonet',   1, 'Gatonet',
   'Um técnico no poste, cem cabos e a novela liberada pra rua inteira.', 1, 50, 0.5, 'hacker'),
  ('desmanche', 2, 'Desmanche',
   'Carro entra inteiro, sai em peças. Ninguém pergunta de onde veio.', 5, 1000, 5, 'forca'),
  ('banca',     3, 'Banca do bicho',
   'O apontador anota, a fila não para. Tema, não aposta: aqui ninguém joga.', 10, 15000, 40, 'labia');

create table public.negocios_jogador (
  user_id     uuid not null references public.profiles (id) on delete cascade,
  negocio_id  text not null references public.negocios (id),
  nivel       int  not null check (nivel >= 1),
  cofre       numeric not null default 0 check (cofre >= 0),
  fechado_ate timestamptz, -- batida
  primary key (user_id, negocio_id)
);

-- Relógio da liquidação e da última hora de batida rolada.
alter table public.profiles
  add column liquidado_em timestamptz not null default now(),
  add column batida_em    timestamptz not null default now();

-- O que aconteceu enquanto o jogador estava fora (batidas, por enquanto).
create table public.eventos (
  id        bigserial primary key,
  user_id   uuid not null references public.profiles (id) on delete cascade,
  tipo      text not null,
  dados     jsonb not null default '{}',
  visto     boolean not null default false,
  criado_em timestamptz not null default now()
);
create index eventos_user_idx on public.eventos (user_id, visto, criado_em desc);

alter table public.negocios         enable row level security;
alter table public.negocios_jogador enable row level security;
alter table public.eventos          enable row level security;
create policy "catalogo de negocios" on public.negocios for select to authenticated using (true);
create policy "negocios do dono" on public.negocios_jogador for select to authenticated using (auth.uid() = user_id);
create policy "eventos do dono" on public.eventos for select to authenticated using (auth.uid() = user_id);
revoke all on table public.negocios, public.negocios_jogador, public.eventos from anon, authenticated;
revoke all on sequence public.eventos_id_seq from anon, authenticated;
grant select on table public.negocios, public.negocios_jogador, public.eventos to authenticated;

-- ---------------------------------------------------------------------------
-- Fórmulas (espelhadas em web/src/game/formulas.ts)
-- ---------------------------------------------------------------------------

-- Custo para ir do nível n ao n+1: base · 1,15^n. Comprar = nível 0 -> 1.
-- Soma de vários níveis: base · 1,15^n · (1,15^qtd − 1) / 0,15.
create or replace function public.custo_negocio(p_base numeric, p_nivel int, p_qtd int)
returns numeric language sql immutable as $$
  select ceil(p_base * power(1.15, p_nivel) * (power(1.15, p_qtd) - 1) / 0.15)
$$;

-- GS por segundo: base · n · 2^marcos · (1 + atributo_gerente/100) · (1 + 0,02 · respeito).
create or replace function public.producao_negocio(
  p_base numeric, p_nivel int, p_marcos int default 0, p_atributo_gerente int default 0, p_respeito int default 0)
returns numeric language sql immutable as $$
  select p_base * p_nivel * power(2, p_marcos) * (1 + p_atributo_gerente / 100.0) * (1 + 0.02 * p_respeito)
$$;

-- Cofre guarda até 8 h de produção (VIP 12 h, VIP+ 16 h: M6).
create or replace function public.cofre_horas() returns numeric language sql immutable as $$ select 8::numeric $$;

-- Chance de batida por hora, pela faixa de calor.
create or replace function public.chance_batida(p_calor numeric)
returns numeric language sql immutable as $$
  select case when p_calor >= 90 then 0.15 when p_calor >= 70 then 0.06 when p_calor >= 40 then 0.02 else 0 end
$$;

-- Calor: cai 5/h e cada negócio aberto esquenta 0,5/h.
create or replace function public.calor_taxa(p_abertos int)
returns numeric language sql immutable as $$ select 0.5 * p_abertos - 5 $$;

-- ---------------------------------------------------------------------------
-- Liquidação (interna; ninguém de fora chama)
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
  v_abertos  int;
  v_calor    numeric;
  v_batida   timestamptz;
  v_alvo     text;
  v_conf     numeric;
begin
  select * into p from public.profiles where id = p_uid for update;
  if not found then return; end if;

  v_t      := p.liquidado_em;
  v_batida := p.batida_em;
  -- Calor no instante liquidado_em. Depois desta migration calor_em é sempre
  -- igual a liquidado_em; a diferença só existe para quem vem de antes (cai 5/h).
  v_calor  := greatest(0, p.calor - 5 * greatest(0, extract(epoch from (p.liquidado_em - p.calor_em))) / 3600);

  -- Mais de 48 h fora: só as últimas 48 h rolam batida (o cofre já enche em 8 h).
  if v_agora - v_batida > interval '48 hours' then
    v_batida := v_agora - interval '48 hours';
  end if;

  while v_t < v_agora loop
    v_prox := least(v_agora, v_batida + interval '1 hour');
    if v_prox <= v_t then v_prox := v_agora; end if;
    v_seg := extract(epoch from (v_prox - v_t));

    select count(*) into v_abertos from public.negocios_jogador
      where user_id = p_uid and (fechado_ate is null or fechado_ate <= v_t);

    -- Produção do trecho, respeitando quem reabre no meio e o teto do cofre.
    update public.negocios_jogador nj set cofre = least(
        public.producao_negocio(n.producao_base, nj.nivel) * 3600 * public.cofre_horas(),
        nj.cofre + public.producao_negocio(n.producao_base, nj.nivel)
                   * greatest(0, extract(epoch from (v_prox - greatest(v_t, coalesce(nj.fechado_ate, v_t))))))
      from public.negocios n
      where n.id = nj.negocio_id and nj.user_id = p_uid;

    v_calor := least(100, greatest(0, v_calor + public.calor_taxa(v_abertos) * v_seg / 3600));
    v_t := v_prox;

    -- Hora cheia: rola a batida.
    if v_t = v_batida + interval '1 hour' then
      v_batida := v_t;
      if public.sorteio() < public.chance_batida(v_calor) then
        select negocio_id into v_alvo from public.negocios_jogador
          where user_id = p_uid and (fechado_ate is null or fechado_ate <= v_t)
          order by public.sorteio() limit 1;
        if v_alvo is not null then
          -- Fecha por 2 h e confisca 20% do cofre dele.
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

-- ---------------------------------------------------------------------------
-- Ações do jogador
-- ---------------------------------------------------------------------------

-- Compra (nível 0 -> qtd) ou sobe qtd níveis de um negócio.
create or replace function public.subir_negocio(p_negocio text, p_qtd int default 1)
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  n       public.negocios;
  v_nivel int;
  v_custo numeric;
  v_suja  numeric;
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  if p_qtd is null or p_qtd < 1 or p_qtd > 1000 then raise exception 'quantidade_invalida'; end if;
  select * into n from public.negocios where id = p_negocio;
  if not found then raise exception 'negocio_inexistente'; end if;

  perform public.liquidar(v_uid);
  if (select nivel from public.profiles where id = v_uid) < n.nivel_min then
    raise exception 'nivel_insuficiente';
  end if;

  select coalesce((select nivel from public.negocios_jogador where user_id = v_uid and negocio_id = n.id), 0)
    into v_nivel;
  v_custo := public.custo_negocio(n.custo_base, v_nivel, p_qtd);

  select suja into v_suja from public.wallets where user_id = v_uid for update;
  if v_suja < v_custo then raise exception 'sem_grana'; end if;

  update public.wallets set suja = suja - v_custo, atualizado_em = now() where user_id = v_uid;
  insert into public.ledger (user_id, moeda, delta, motivo, ref) values (v_uid, 'suja', -v_custo, 'negocio',
    jsonb_build_object('negocio', n.id, 'de', v_nivel, 'para', v_nivel + p_qtd));
  insert into public.negocios_jogador (user_id, negocio_id, nivel) values (v_uid, n.id, p_qtd)
    on conflict (user_id, negocio_id) do update set nivel = negocios_jogador.nivel + p_qtd;

  return jsonb_build_object('nivel', v_nivel + p_qtd, 'custo', v_custo);
end;
$$;

-- Passa o cofre de todos os negócios para a carteira.
create or replace function public.coletar()
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  v_total numeric;
  v_por   jsonb;
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  perform public.liquidar(v_uid);

  select coalesce(sum(floor(cofre)), 0), coalesce(jsonb_object_agg(negocio_id, floor(cofre)), '{}')
    into v_total, v_por
    from public.negocios_jogador where user_id = v_uid;

  if v_total > 0 then
    update public.negocios_jogador set cofre = cofre - floor(cofre) where user_id = v_uid;
    update public.wallets set suja = suja + v_total, atualizado_em = now() where user_id = v_uid;
    insert into public.ledger (user_id, moeda, delta, motivo, ref)
      values (v_uid, 'suja', v_total, 'coleta', v_por);
  end if;
  update public.eventos set visto = true where user_id = v_uid and not visto;
  return jsonb_build_object('total', v_total, 'por_negocio', v_por);
end;
$$;

-- Leva o jogador até agora (abrir o app, voltar ao app).
create or replace function public.sincronizar()
returns void
language plpgsql
security definer set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'nao_logado'; end if;
  perform public.liquidar(auth.uid());
end;
$$;

create or replace function public.marcar_eventos_vistos()
returns void
language sql
security definer set search_path = public
as $$
  update public.eventos set visto = true where user_id = auth.uid() and not visto
$$;

-- fazer_golpe agora liquida antes (calor dos negócios e batidas contam).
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
  for v_req in select key, value::int as minimo from jsonb_each_text(g.requisitos) loop
    if public.atributo_de(p, v_req.key) < v_req.minimo then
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
      v_poder := v_poder + public.atributo_de(p, v_attr);
    end loop;
    v_chance := public.chance_etapa(v_poder, (v_etapa ->> 'dificuldade')::numeric * v_fator);
    v_ok := public.sorteio() < v_chance;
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
                     * (1 + 0.10 * v_estrelas) * v_feitas / v_total);
  end if;
  v_xp_ganho := floor(g.xp * v_feitas::numeric / v_total);

  -- Drop de ficha: 3% por golpe completo.
  if v_sucesso and public.sorteio() < 0.03 then v_ficha := 1; end if;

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
    v_preso_ate := now() + interval '5 minutes' * g.tier * (case when v_calor > 70 then 1.5 else 1 end);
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
revoke all on function public.subir_negocio(text, int) from public, anon;
revoke all on function public.coletar() from public, anon;
revoke all on function public.sincronizar() from public, anon;
revoke all on function public.marcar_eventos_vistos() from public, anon;
grant execute on function public.subir_negocio(text, int) to authenticated;
grant execute on function public.coletar() to authenticated;
grant execute on function public.sincronizar() to authenticated;
grant execute on function public.marcar_eventos_vistos() to authenticated;
