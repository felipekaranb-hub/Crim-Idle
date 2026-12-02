-- M1: golpes 1 a 6, XP e nível, pontos de atributo, disposição, calor e cadeia.
-- Tudo é decidido aqui no servidor. O cliente só chama fazer_golpe('id') e
-- mostra o resultado. Números são o "primeiro chute" do GDD > Golpes.

-- ---------------------------------------------------------------------------
-- Catálogo (fonte única dos números de cada golpe)
-- ---------------------------------------------------------------------------
create table public.golpes (
  id              text primary key,
  tier            int  not null unique check (tier >= 1),
  nome            text not null,
  descricao       text not null,
  nivel_min       int  not null,
  -- atributo -> mínimo, ex.: {"labia": 15, "hacker": 5}
  requisitos      jsonb not null,
  disposicao      int  not null check (disposicao > 0),
  -- [{"nome": "Bote", "atributos": ["malicia"], "dificuldade": 3}, ...]
  -- poder da etapa = soma dos atributos listados; D = dificuldade.
  etapas          jsonb not null check (jsonb_array_length(etapas) between 1 and 4),
  espaco          text,
  recompensa_min  numeric not null,
  recompensa_max  numeric not null check (recompensa_max >= recompensa_min),
  xp              int not null,
  calor           numeric not null
);

insert into public.golpes values
  ('roubar_velhinha', 1, 'Roubar velhinha',
   'A bolsa tá dando sopa na saída do bingo. Corre que a dentadura dela não alcança.',
   1, '{"malicia": 5}', 5,
   '[{"nome": "Bote", "atributos": ["malicia"], "dificuldade": 3}]',
   'Praça', 20, 40, 10, 1),
  ('celular_busao', 2, 'Furtar celular no busão',
   'Busão lotado, todo mundo no fone. Mão leve e desce no próximo ponto.',
   3, '{"malicia": 10}', 8,
   '[{"nome": "Mão leve", "atributos": ["malicia"], "dificuldade": 7}]',
   'Terminal de ônibus', 60, 110, 20, 2),
  ('golpe_pix', 3, 'Golpe do Pix',
   '"Oi mãe, troquei de número." Um clássico que nunca sai de moda.',
   5, '{"labia": 15, "hacker": 5}', 10,
   '[{"nome": "Lero no zap", "atributos": ["labia", "hacker"], "dificuldade": 14}]',
   null, 150, 260, 35, 2),
  ('roubar_carro', 4, 'Roubar carro',
   'Estacionamento do shopping, sexta à noite. Ligação direta e pé na tábua.',
   8, '{"volante": 15, "forca": 10}', 12,
   '[{"nome": "Ligação direta", "atributos": ["volante", "forca"], "dificuldade": 18},
     {"nome": "Fuga", "atributos": ["volante"], "dificuldade": 9}]',
   'Estacionamento do shopping', 400, 700, 60, 4),
  ('saidinha_banco', 5, 'Saidinha de banco',
   'O tiozinho sacou a aposentadoria. A moto já tá ligada na esquina.',
   12, '{"volante": 25, "forca": 20}', 15,
   '[{"nome": "Abordagem", "atributos": ["volante", "forca"], "dificuldade": 32},
     {"nome": "Fuga", "atributos": ["volante"], "dificuldade": 16}]',
   'Agência do centro', 1000, 1700, 100, 5),
  ('falso_sequestro', 6, 'Falso sequestro',
   'Voz chorando no fundo, pressão no telefone. Quem nunca recebeu essa ligação?',
   15, '{"labia": 35}', 15,
   '[{"nome": "Ligação", "atributos": ["labia"], "dificuldade": 25},
     {"nome": "Cobrança", "atributos": ["labia"], "dificuldade": 22}]',
   null, 2200, 3800, 150, 5);

-- Contagem por jogador (maestria: 10/50/150 sucessos = 1/2/3 estrelas).
create table public.golpes_jogador (
  user_id     uuid not null references public.profiles (id) on delete cascade,
  golpe_id    text not null references public.golpes (id),
  tentativas  int  not null default 0,
  sucessos    int  not null default 0,
  primary key (user_id, golpe_id)
);

-- Cadeia: tier do golpe que deu ruim (dificuldade da fuga) e se já tentou fugir.
alter table public.profiles
  add column preso_tier   int,
  add column fuga_tentada boolean not null default false;

-- Permissões no padrão da 0003: só leitura pela API, escrita só nas funções.
alter table public.golpes         enable row level security;
alter table public.golpes_jogador enable row level security;
create policy "catalogo de golpes" on public.golpes
  for select to authenticated using (true);
create policy "maestria do dono" on public.golpes_jogador
  for select to authenticated using (auth.uid() = user_id);
revoke all on table public.golpes, public.golpes_jogador from anon, authenticated;
grant select on table public.golpes, public.golpes_jogador to authenticated;

-- ---------------------------------------------------------------------------
-- Fórmulas (espelhadas em web/src/game/formulas.ts)
-- ---------------------------------------------------------------------------
create or replace function public.xp_proximo(p_nivel int)
returns int language sql immutable as $$
  select round(100 * power(p_nivel, 1.5))::int
$$;

-- chance = clamp(50% + (poder - D) / D * 50%, 10%, 95%)
create or replace function public.chance_etapa(p_poder numeric, p_dificuldade numeric)
returns numeric language sql immutable as $$
  select least(0.95, greatest(0.10, 0.5 + (p_poder - p_dificuldade) / p_dificuldade * 0.5))
$$;

-- Calor cai 5 por hora desde calor_em.
create or replace function public.calor_atual(p_calor numeric, p_em timestamptz)
returns numeric language sql stable as $$
  select greatest(0, p_calor - 5 * extract(epoch from (now() - p_em)) / 3600)
$$;

-- Quente (70+): dificuldade +10%. Operação policial (90+): +25%.
create or replace function public.fator_calor(p_calor numeric)
returns numeric language sql immutable as $$
  select case when p_calor >= 90 then 1.25 when p_calor >= 70 then 1.10 else 1 end
$$;

-- Sorteio isolado numa função: os testes trocam por um valor fixo.
create or replace function public.sorteio()
returns double precision language sql volatile as $$ select random() $$;

create or replace function public.atributo_de(p public.profiles, p_nome text)
returns int language sql immutable as $$
  select case p_nome
    when 'forca'   then p.forca
    when 'malicia' then p.malicia
    when 'labia'   then p.labia
    when 'volante' then p.volante
    when 'hacker'  then p.hacker
  end
$$;

-- ---------------------------------------------------------------------------
-- Ações do jogador
-- Erros saem como códigos curtos na mensagem; o cliente traduz.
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

  -- XP e nível (MVP vai até o 50). Cada nível dá 3 pontos de atributo.
  v_xp := p.xp + v_xp_ganho;
  v_nivel := p.nivel;
  v_pontos := p.pontos_livres;
  while v_nivel < 50 and v_xp >= public.xp_proximo(v_nivel) loop
    v_xp := v_xp - public.xp_proximo(v_nivel);
    v_nivel := v_nivel + 1;
    v_pontos := v_pontos + 3;
  end loop;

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
    'preso_ate', v_preso_ate
  );
end;
$$;

-- Uma tentativa de fuga por prisão. Rolagem de Malícia contra 5 × tier.
-- Deu certo: sai na hora. Deu ruim: o tempo que falta dobra.
create or replace function public.tentar_fuga()
returns jsonb
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid    uuid := auth.uid();
  p        public.profiles;
  v_chance numeric;
  v_ok     boolean;
  v_ate    timestamptz;
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  select * into p from public.profiles where id = v_uid for update;
  if p.preso_ate is null or p.preso_ate <= now() then raise exception 'nao_preso'; end if;
  if p.fuga_tentada then raise exception 'fuga_ja_tentada'; end if;

  v_chance := public.chance_etapa(p.malicia, 5 * coalesce(p.preso_tier, 1));
  v_ok := public.sorteio() < v_chance;
  v_ate := case when v_ok then null else now() + 2 * (p.preso_ate - now()) end;

  update public.profiles set preso_ate = v_ate, fuga_tentada = true where id = v_uid;
  return jsonb_build_object('sucesso', v_ok, 'chance', round(v_chance, 3), 'preso_ate', v_ate);
end;
$$;

create or replace function public.distribuir_pontos(p_atributo text, p_qtd int default 1)
returns void
language plpgsql
security definer set search_path = public
as $$
declare
  v_uid uuid := auth.uid();
begin
  if v_uid is null then raise exception 'nao_logado'; end if;
  if p_atributo not in ('forca', 'malicia', 'labia', 'volante', 'hacker') then
    raise exception 'atributo_invalido';
  end if;
  if p_qtd is null or p_qtd < 1 then raise exception 'quantidade_invalida'; end if;

  update public.profiles set
    pontos_livres = pontos_livres - p_qtd,
    forca   = forca   + case when p_atributo = 'forca'   then p_qtd else 0 end,
    malicia = malicia + case when p_atributo = 'malicia' then p_qtd else 0 end,
    labia   = labia   + case when p_atributo = 'labia'   then p_qtd else 0 end,
    volante = volante + case when p_atributo = 'volante' then p_qtd else 0 end,
    hacker  = hacker  + case when p_atributo = 'hacker'  then p_qtd else 0 end
  where id = v_uid and pontos_livres >= p_qtd;
  if not found then raise exception 'sem_pontos'; end if;
end;
$$;

-- No Supabase, funções novas ganham EXECUTE explícito para anon e authenticated;
-- tirar de public não basta.
revoke all on function public.sorteio() from public, anon, authenticated;
revoke all on function public.atributo_de(public.profiles, text) from public, anon, authenticated;
revoke all on function public.fazer_golpe(text) from public, anon;
revoke all on function public.tentar_fuga() from public, anon;
revoke all on function public.distribuir_pontos(text, int) from public, anon;
grant execute on function public.fazer_golpe(text) to authenticated;
grant execute on function public.tentar_fuga() to authenticated;
grant execute on function public.distribuir_pontos(text, int) to authenticated;
