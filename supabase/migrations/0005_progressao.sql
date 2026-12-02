-- Progressão: começo rápido que desacelera com o tempo (decisão de 2026-12-02,
-- validada em simulação; ver docs/design.md).
--   * XP para o próximo nível: 15 · n²  (era 100 · n^1,5; no nível 49 os dois se encontram)
--   * Pontos por nível: 5 até o nível 10, 4 até o 20, 3 depois
--   * Subir de nível enche a disposição

create or replace function public.xp_proximo(p_nivel int)
returns int language sql immutable as $$
  select (15 * p_nivel * p_nivel)::int
$$;

-- Pontos ganhos ao CHEGAR no nível p_nivel.
create or replace function public.pontos_por_nivel(p_nivel int)
returns int language sql immutable as $$
  select case when p_nivel <= 10 then 5 when p_nivel <= 20 then 4 else 3 end
$$;

-- Quem já subiu pela regra antiga (3 por nível) recebe a diferença.
update public.profiles p set pontos_livres = p.pontos_livres + (
  select coalesce(sum(public.pontos_por_nivel(n) - 3), 0) from generate_series(2, p.nivel) n
) where p.nivel > 1;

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
