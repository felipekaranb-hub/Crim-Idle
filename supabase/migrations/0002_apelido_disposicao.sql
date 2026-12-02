-- M0: apelido único (sem diferenciar maiúsculas) e disposição calculada no servidor.

-- "Zé" e "zé" são o mesmo apelido.
create unique index profiles_apelido_lower_idx on public.profiles (lower(apelido));

-- Usado pela tela de cadastro antes do signUp (o usuário ainda é anon).
-- Só responde se o apelido está livre; não expõe mais nada do perfil.
create or replace function public.apelido_disponivel(p_apelido text)
returns boolean
language sql stable
security definer set search_path = public
as $$
  select not exists (
    select 1 from public.profiles where lower(apelido) = lower(trim(p_apelido))
  )
$$;

revoke all on function public.apelido_disponivel(text) from public;
grant execute on function public.apelido_disponivel(text) to anon, authenticated;

-- Disposição atual: máx. 100, +1 a cada 3 min desde disposicao_em (GDD > Progressão).
-- Espelha `disposicaoAtual` em web/src/game/formulas.ts. Os golpes (M1) gastam a
-- partir deste valor.
create or replace function public.disposicao_atual(p_disposicao numeric, p_em timestamptz)
returns numeric
language sql stable
as $$
  select least(100, p_disposicao + floor(extract(epoch from (now() - p_em)) / 180))
$$;

-- Novo usuário: apelido vem aparado. Se já existir, a unique index derruba o
-- signUp e o Auth devolve "Database error saving new user" (o cliente trata).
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
  insert into public.wallets (user_id, suja) values (new.id, 100);
  insert into public.ledger (user_id, moeda, delta, motivo) values (new.id, 'suja', 100, 'bonus_inicial');
  return new;
end;
$$;
