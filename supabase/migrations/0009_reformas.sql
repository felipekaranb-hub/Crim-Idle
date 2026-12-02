-- Reformas (marcos dos negócios): o gasto grande de grana limpa.
-- GDD > Negócios idle > Marcos e reformas. Decisões de 2026-12-02:
--   * Reforma é um bônus comprado com GL quando o negócio chega no marco; ela
--     NÃO trava a subida de nível (para o começo não empacar).
--   * Efeito ×2 na produção por marco, como no GDD (simulação em docs/design.md:
--     dia 30 com ~2 mi GS/h contra 756 mil sem reformas).
--   * Uma obra por vez; durante a obra o negócio produz, mas não sobe de nível.
--   * Concluir na hora com diamante e o 2º/3º slot de gerente ficam para o M6/M5.

create table public.marcos (
  indice     int primary key,          -- 1 = primeira reforma
  nivel      int not null unique,      -- nível do negócio que libera
  mult_custo numeric not null,         -- × custo do nível, em GL
  horas      numeric not null          -- tempo de obra
);
insert into public.marcos values
  (1, 10, 5, 5.0 / 60), (2, 25, 8, 0.5), (3, 50, 12, 2), (4, 100, 15, 8), (5, 150, 20, 16), (6, 200, 25, 24);

alter table public.negocios_jogador
  add column marcos   int not null default 0 check (marcos >= 0),
  add column obra_ate timestamptz;

alter table public.marcos enable row level security;
create policy "marcos publicos" on public.marcos for select to authenticated using (true);
revoke all on table public.marcos from anon, authenticated;
grant select on table public.marcos to authenticated;

-- Custo da reforma: mult × custo do nível do marco (o que custou chegar nele), em GL.
create or replace function public.custo_reforma(p_base numeric, p_nivel_marco int, p_mult numeric)
returns numeric language sql immutable as $$
  select ceil(p_mult * p_base * power(1.18, p_nivel_marco - 1))
$$;

-- Obras que terminaram até p_ate viram marco.
create or replace function public.concluir_obras(p_uid uuid, p_ate timestamptz)
returns void language sql as $$
  update public.negocios_jogador set marcos = marcos + 1, obra_ate = null
  where user_id = p_uid and obra_ate is not null and obra_ate <= p_ate
$$;

-- Produção agora conta os marcos (×2 cada).
create or replace function public.taxa_negocio(p_uid uuid, p_negocio text)
returns numeric language sql stable as $$
  select public.producao_negocio(n.producao_base, nj.nivel, nj.marcos,
           coalesce(public.atributo_personagem((pe.atributos ->> n.gerente_atributo)::int, bj.fama), 0), 0)
         * (1 + case when pe.habilidade ->> 'tipo' = 'gerente_producao' and pe.habilidade ->> 'negocio' = n.id
                     then (pe.habilidade ->> 'valor')::numeric else 0 end)
  from public.negocios_jogador nj
  join public.negocios n on n.id = nj.negocio_id
  left join public.bando_jogador bj on bj.user_id = nj.user_id and bj.gerente_de = nj.negocio_id
  left join public.personagens pe on pe.id = bj.personagem_id
  where nj.user_id = p_uid and nj.negocio_id = p_negocio
$$;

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
    -- Obra que termina neste trecho vale a partir do fim dele (até 1 h de atraso).
    perform public.concluir_obras(p_uid, v_t);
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

  perform public.concluir_obras(p_uid, v_agora);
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

-- Não sobe nível durante a obra.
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

  if exists (select 1 from public.negocios_jogador where user_id = v_uid and negocio_id = n.id and obra_ate > now()) then
    raise exception 'em_obra';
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

create or replace function public.iniciar_reforma(p_negocio text)
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid   uuid := auth.uid();
  nj      public.negocios_jogador;
  n       public.negocios;
  m       public.marcos;
  v_custo numeric;
  v_fim   timestamptz;
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  perform public.liquidar(v_uid);
  select * into nj from public.negocios_jogador where user_id = v_uid and negocio_id = p_negocio for update;
  if not found then raise exception 'negocio_nao_tem'; end if;
  if exists (select 1 from public.negocios_jogador where user_id = v_uid and obra_ate > now()) then
    raise exception 'obra_em_andamento';
  end if;
  select * into m from public.marcos where indice = nj.marcos + 1;
  if not found then raise exception 'sem_marco'; end if;
  if nj.nivel < m.nivel then raise exception 'nivel_insuficiente'; end if;

  select * into n from public.negocios where id = p_negocio;
  v_custo := public.custo_reforma(n.custo_base, m.nivel, m.mult_custo);
  if (select limpa from public.wallets where user_id = v_uid for update) < v_custo then raise exception 'sem_grana_limpa'; end if;

  v_fim := now() + m.horas * interval '1 hour';
  update public.wallets set limpa = limpa - v_custo, atualizado_em = now() where user_id = v_uid;
  insert into public.ledger (user_id, moeda, delta, motivo, ref)
    values (v_uid, 'limpa', -v_custo, 'reforma', jsonb_build_object('negocio', p_negocio, 'marco', m.indice));
  update public.negocios_jogador set obra_ate = v_fim where user_id = v_uid and negocio_id = p_negocio;
  return jsonb_build_object('custo', v_custo, 'fim', v_fim, 'marco', m.indice);
end;
$$;

revoke all on function public.liquidar(uuid) from public, anon, authenticated;
revoke all on function public.concluir_obras(uuid, timestamptz) from public, anon, authenticated;
revoke all on function public.subir_negocio(text, int) from public, anon;
revoke all on function public.iniciar_reforma(text) from public, anon;
grant execute on function public.subir_negocio(text, int) to authenticated;
grant execute on function public.iniciar_reforma(text) to authenticated;
