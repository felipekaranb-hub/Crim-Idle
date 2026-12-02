-- Lavagem (vinda do M5 para logo depois do M3, decisão de 2026-12-02): a grana
-- suja ganha destino e nasce a grana limpa. Junto, os dois primeiros gastos de
-- GL: fiança (sair da cadeia) e arrego (reabrir negócio e baixar calor).
-- GDD > Economia (Lavagem) e > Cofre, offline e calor (Batida).
--
-- Rebalanceamento contra inflação (decisão de 2026-12-02, simulação em
-- docs/design.md): com os números do GDD a produção ia de 1,8 mil a 1 milhão
-- de GS/h no 1º dia e a grana limpa acumulava sem destino.
--   * negócios produzem 10× menos (Gatonet nível 1: 180 GS/h)
--   * cada nível de negócio custa +18% (era +15%)
--   * fachada: capacidade +500 GS/h por nível (linear) e custo +30% por nível

update public.negocios set producao_base = producao_base / 10;

create or replace function public.custo_negocio(p_base numeric, p_nivel int, p_qtd int)
returns numeric language sql immutable as $$
  select ceil(p_base * power(1.18, p_nivel) * (power(1.18, p_qtd) - 1) / 0.18)
$$;

create or replace function public.custo_fachada(p_base numeric, p_nivel int, p_qtd int)
returns numeric language sql immutable as $$
  select ceil(p_base * power(1.30, p_nivel) * (power(1.30, p_qtd) - 1) / 0.30)
$$;

create table public.fachadas (
  id               text primary key,
  ordem            int  not null unique,
  nome             text not null,
  descricao        text not null,
  nivel_min        int  not null,
  custo_base       numeric not null check (custo_base > 0),
  capacidade_base  numeric not null check (capacidade_base > 0), -- GS/h no nível 1
  perda_base       numeric not null check (perda_base between 0 and 1)
);
-- Lava-jato com os números do GDD; as outras fachadas (Pastelaria, Loja de
-- celular, Posto) entram no M5.
insert into public.fachadas values
  ('lava_jato', 1, 'Lava-jato', 'Lava o carro, lava o dinheiro. Só não lava a consciência.', 8, 10000, 500, 0.30);

create table public.fachadas_jogador (
  user_id    uuid not null references public.profiles (id) on delete cascade,
  fachada_id text not null references public.fachadas (id),
  nivel      int  not null check (nivel >= 1),
  ativa      boolean not null default true,
  primary key (user_id, fachada_id)
);

alter table public.profiles add column fianca_gratis_em date; -- Doutor Habeas: 1 fiança grátis por dia

alter table public.fachadas         enable row level security;
alter table public.fachadas_jogador enable row level security;
create policy "catalogo de fachadas" on public.fachadas for select to authenticated using (true);
create policy "fachadas do dono" on public.fachadas_jogador for select to authenticated using (auth.uid() = user_id);
revoke all on table public.fachadas, public.fachadas_jogador from anon, authenticated;
grant select on table public.fachadas, public.fachadas_jogador to authenticated;

-- Capacidade: base × nível (Lava-jato: +500 GS/h por nível). Perda: −0,5 ponto
-- por nível, piso de 10% (GDD).
create or replace function public.capacidade_fachada(p_base numeric, p_nivel int)
returns numeric language sql immutable as $$ select p_base * p_nivel $$;
create or replace function public.perda_fachada(p_base numeric, p_nivel int)
returns numeric language sql immutable as $$ select greatest(0.10, p_base - 0.005 * (p_nivel - 1)) $$;

-- Fiança: 10 GL por minuto que falta × tier do golpe.
create or replace function public.custo_fianca(p_tier int, p_segundos numeric)
returns numeric language sql immutable as $$ select ceil(10 * coalesce(p_tier, 1) * p_segundos / 60) $$;

-- Arrego: 50 GL × nível do jogador. Reabre um negócio fechado e baixa 30 de calor.
create or replace function public.custo_arrego(p_nivel int)
returns numeric language sql immutable as $$ select (50 * p_nivel)::numeric $$;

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
  v_suja     numeric;
  v_lavar    numeric;
  v_lavado   numeric := 0;  -- GS que entrou na lavagem
  v_limpo    numeric := 0;  -- GL que saiu
  fa         record;
begin
  select * into p from public.profiles where id = p_uid for update;
  if not found then return; end if;
  select suja into v_suja from public.wallets where user_id = p_uid for update;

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
      + 0.5 * (select count(*) from public.fachadas_jogador where user_id = p_uid and ativa)
      into v_taxa;

    -- Lavagem: cada fachada ativa lava até a capacidade/h da grana suja da
    -- carteira, perdendo uma parte no caminho.
    for fa in select fj.nivel, f.capacidade_base, f.perda_base from public.fachadas_jogador fj
        join public.fachadas f on f.id = fj.fachada_id where fj.user_id = p_uid and fj.ativa order by f.ordem loop
      v_lavar := least(v_suja, public.capacidade_fachada(fa.capacidade_base, fa.nivel) * v_seg / 3600);
      v_suja   := v_suja - v_lavar;
      v_lavado := v_lavado + v_lavar;
      v_limpo  := v_limpo + v_lavar * (1 - public.perda_fachada(fa.perda_base, fa.nivel));
    end loop;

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

  if v_lavado > 0 then
    update public.wallets set suja = suja - v_lavado, limpa = limpa + v_limpo, atualizado_em = now()
      where user_id = p_uid;
    insert into public.ledger (user_id, moeda, delta, motivo) values
      (p_uid, 'suja', -v_lavado, 'lavagem'),
      (p_uid, 'limpa', v_limpo, 'lavagem');
  end if;
end;
$$;

create or replace function public.subir_fachada(p_fachada text, p_qtd int default 1)
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  fa      public.fachadas;
  v_nivel int;
  v_custo numeric;
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  if p_qtd is null or p_qtd < 1 or p_qtd > 1000 then raise exception 'quantidade_invalida'; end if;
  select * into fa from public.fachadas where id = p_fachada;
  if not found then raise exception 'fachada_inexistente'; end if;
  perform public.liquidar(v_uid);
  if (select nivel from public.profiles where id = v_uid) < fa.nivel_min then raise exception 'nivel_insuficiente'; end if;

  select coalesce((select nivel from public.fachadas_jogador where user_id = v_uid and fachada_id = fa.id), 0) into v_nivel;
  v_custo := public.custo_fachada(fa.custo_base, v_nivel, p_qtd);
  if (select suja from public.wallets where user_id = v_uid for update) < v_custo then raise exception 'sem_grana'; end if;

  update public.wallets set suja = suja - v_custo, atualizado_em = now() where user_id = v_uid;
  insert into public.ledger (user_id, moeda, delta, motivo, ref) values (v_uid, 'suja', -v_custo, 'fachada',
    jsonb_build_object('fachada', fa.id, 'de', v_nivel, 'para', v_nivel + p_qtd));
  insert into public.fachadas_jogador (user_id, fachada_id, nivel) values (v_uid, fa.id, p_qtd)
    on conflict (user_id, fachada_id) do update set nivel = fachadas_jogador.nivel + p_qtd;
  return jsonb_build_object('nivel', v_nivel + p_qtd, 'custo', v_custo);
end;
$$;

-- Liga/desliga a lavagem de uma fachada (para guardar GS para outra coisa).
create or replace function public.alternar_fachada(p_fachada text, p_ativa boolean)
returns void
language plpgsql
security definer set search_path = public
as $$
begin
  if auth.uid() is null then raise exception 'nao_logado'; end if;
  perform public.liquidar(auth.uid());
  update public.fachadas_jogador set ativa = p_ativa where user_id = auth.uid() and fachada_id = p_fachada;
  if not found then raise exception 'fachada_nao_tem'; end if;
end;
$$;

-- Fiança em GL. Com o Doutor Habeas escalado no golpe, uma por dia sai de graça.
create or replace function public.pagar_fianca()
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  p       public.profiles;
  v_hoje  date := (now() at time zone 'America/Sao_Paulo')::date;
  v_gratis boolean;
  v_custo numeric;
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  perform public.liquidar(v_uid);
  select * into p from public.profiles where id = v_uid for update;
  if p.preso_ate is null or p.preso_ate <= now() then raise exception 'nao_preso'; end if;

  v_gratis := (p.fianca_gratis_em is null or p.fianca_gratis_em < v_hoje) and exists (
    select 1 from public.bando_jogador bj join public.personagens pe on pe.id = bj.personagem_id
    where bj.user_id = v_uid and bj.escalado and pe.habilidade ->> 'tipo' = 'cadeia_reducao');
  v_custo := case when v_gratis then 0 else public.custo_fianca(p.preso_tier, extract(epoch from (p.preso_ate - now()))) end;

  if v_custo > 0 then
    if (select limpa from public.wallets where user_id = v_uid for update) < v_custo then raise exception 'sem_grana_limpa'; end if;
    update public.wallets set limpa = limpa - v_custo, atualizado_em = now() where user_id = v_uid;
    insert into public.ledger (user_id, moeda, delta, motivo) values (v_uid, 'limpa', -v_custo, 'fianca');
  end if;
  update public.profiles set preso_ate = null,
    fianca_gratis_em = case when v_gratis then v_hoje else fianca_gratis_em end
    where id = v_uid;
  return jsonb_build_object('custo', v_custo, 'gratis', v_gratis);
end;
$$;

-- Arrego em GL: baixa 30 de calor e, se o negócio indicado estiver fechado, reabre.
create or replace function public.pagar_arrego(p_negocio text default null)
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  v_custo numeric;
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  perform public.liquidar(v_uid);
  v_custo := public.custo_arrego((select nivel from public.profiles where id = v_uid));
  if (select limpa from public.wallets where user_id = v_uid for update) < v_custo then raise exception 'sem_grana_limpa'; end if;
  if p_negocio is not null and not exists (
      select 1 from public.negocios_jogador where user_id = v_uid and negocio_id = p_negocio and fechado_ate > now()) then
    raise exception 'negocio_aberto';
  end if;

  update public.wallets set limpa = limpa - v_custo, atualizado_em = now() where user_id = v_uid;
  insert into public.ledger (user_id, moeda, delta, motivo, ref)
    values (v_uid, 'limpa', -v_custo, 'arrego', jsonb_build_object('negocio', p_negocio));
  update public.profiles set calor = greatest(0, calor - 30) where id = v_uid; -- calor_em = agora (liquidado)
  if p_negocio is not null then
    update public.negocios_jogador set fechado_ate = now() where user_id = v_uid and negocio_id = p_negocio;
  end if;
  return jsonb_build_object('custo', v_custo);
end;
$$;

revoke all on function public.liquidar(uuid) from public, anon, authenticated;
revoke all on function public.subir_fachada(text, int) from public, anon;
revoke all on function public.alternar_fachada(text, boolean) from public, anon;
revoke all on function public.pagar_fianca() from public, anon;
revoke all on function public.pagar_arrego(text) from public, anon;
grant execute on function public.subir_fachada(text, int) to authenticated;
grant execute on function public.alternar_fachada(text, boolean) to authenticated;
grant execute on function public.pagar_fianca() to authenticated;
grant execute on function public.pagar_arrego(text) to authenticated;
