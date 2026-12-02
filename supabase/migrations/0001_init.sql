-- M0: perfil, carteira e relógio do servidor.
-- Regra de ouro: o cliente só LÊ. Toda escrita de moeda, XP, nível etc.
-- acontece em funções SECURITY DEFINER / Edge Functions.

create table public.profiles (
  id          uuid primary key references auth.users (id) on delete cascade,
  apelido     text unique not null check (char_length(apelido) between 3 and 20),
  nivel       int  not null default 1  check (nivel >= 1),
  xp          bigint not null default 0 check (xp >= 0),
  -- pontos de atributo (GDD > Progressão)
  forca       int  not null default 1,
  malicia     int  not null default 5,
  labia       int  not null default 1,
  volante     int  not null default 1,
  hacker      int  not null default 1,
  pontos_livres int not null default 0,
  -- disposição é guardada como valor + instante, e calculada na leitura
  disposicao        numeric not null default 100,
  disposicao_em     timestamptz not null default now(),
  calor             numeric not null default 0 check (calor between 0 and 100),
  calor_em          timestamptz not null default now(),
  preso_ate         timestamptz,
  hospital_ate      timestamptz,
  faccao            text check (faccao in ('SCC', 'CA', 'MILICIA', 'BICHEIROS')),
  criado_em         timestamptz not null default now()
);

create table public.wallets (
  user_id   uuid primary key references public.profiles (id) on delete cascade,
  suja      numeric not null default 0 check (suja >= 0),
  limpa     numeric not null default 0 check (limpa >= 0),
  ficha     int     not null default 0 check (ficha >= 0),
  diamante  int     not null default 0 check (diamante >= 0),
  atualizado_em timestamptz not null default now()
);

-- Log imutável de toda movimentação de moeda (auditoria, suporte, anti-fraude).
create table public.ledger (
  id         bigserial primary key,
  user_id    uuid not null references public.profiles (id) on delete cascade,
  moeda      text not null check (moeda in ('suja', 'limpa', 'ficha', 'diamante')),
  delta      numeric not null,
  motivo     text not null,
  ref        jsonb,
  criado_em  timestamptz not null default now()
);
create index ledger_user_idx on public.ledger (user_id, criado_em desc);

alter table public.profiles enable row level security;
alter table public.wallets  enable row level security;
alter table public.ledger   enable row level security;

-- Perfis: qualquer jogador logado vê perfis (ranking, PvP); ninguém escreve direto.
create policy "perfis visiveis" on public.profiles
  for select to authenticated using (true);

-- Carteira e extrato: só o dono lê.
create policy "carteira do dono" on public.wallets
  for select to authenticated using (auth.uid() = user_id);
create policy "extrato do dono" on public.ledger
  for select to authenticated using (auth.uid() = user_id);

-- Relógio do servidor (o cliente sincroniza o offset com isso).
create or replace function public.get_server_time()
returns timestamptz
language sql stable
as $$ select now() $$;

-- Cria perfil + carteira quando o usuário se cadastra.
-- O apelido vem do metadata do signup (options.data.apelido).
create or replace function public.handle_new_user()
returns trigger
language plpgsql
security definer set search_path = public
as $$
begin
  insert into public.profiles (id, apelido)
  values (new.id, coalesce(new.raw_user_meta_data ->> 'apelido', 'pivete_' || substr(new.id::text, 1, 8)));
  insert into public.wallets (user_id, suja) values (new.id, 100);
  insert into public.ledger (user_id, moeda, delta, motivo) values (new.id, 'suja', 100, 'bonus_inicial');
  return new;
end;
$$;

create trigger on_auth_user_created
  after insert on auth.users
  for each row execute function public.handle_new_user();
