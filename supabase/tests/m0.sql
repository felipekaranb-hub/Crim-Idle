-- Testes do M0. Rodar depois de bootstrap.sql e de todas as migrations:
--   psql -v ON_ERROR_STOP=1 -f supabase/tests/m0.sql
-- Cada bloco levanta exceção se a regra quebrar.
\set ON_ERROR_STOP 1
\o /dev/null

-- Funções auxiliares (temporárias) ------------------------------------------
create function pg_temp.assert(cond boolean, msg text) returns void language plpgsql as $$
begin
  if cond is not true then raise exception 'FALHOU: %', msg; end if;
  raise notice 'PASSOU: %', msg;
end $$;

-- Tenta um comando como jogador logado; retorna true se o banco recusou.
create function pg_temp.recusado_como(uid uuid, cmd text) returns boolean language plpgsql as $$
begin
  perform set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true);
  set local role authenticated;
  begin
    execute cmd;
  exception when insufficient_privilege then
    reset role; return true;
  end;
  reset role;
  return false;
end $$;

begin;

-- Cadastro -------------------------------------------------------------------
insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-00000000000a', 'ze@crim.test', '{"apelido":"  Zé Pivete "}'),
  ('00000000-0000-0000-0000-00000000000b', 'bia@crim.test', '{"apelido":"Bia"}'),
  ('00000000-0000-0000-0000-00000000000c', 'semnome@crim.test', '{}');

select pg_temp.assert((select apelido from profiles where id = '00000000-0000-0000-0000-00000000000a') = 'Zé Pivete',
  'apelido chega aparado');
select pg_temp.assert((select apelido from profiles where id = '00000000-0000-0000-0000-00000000000c') like 'pivete_%',
  'sem apelido no metadata vira pivete_xxxx');
select pg_temp.assert((select suja from wallets where user_id = '00000000-0000-0000-0000-00000000000a') = 100,
  'carteira nasce com 100 de grana suja');
select pg_temp.assert((select count(*) from ledger where user_id = '00000000-0000-0000-0000-00000000000a' and motivo = 'bonus_inicial') = 1,
  'bônus inicial registrado no ledger');

-- Apelido --------------------------------------------------------------------
select pg_temp.assert(not apelido_disponivel('ZÉ PIVETE'), 'apelido_disponivel ignora maiúsculas');
select pg_temp.assert(not apelido_disponivel('  zé pivete  '), 'apelido_disponivel ignora espaços nas pontas');
select pg_temp.assert(apelido_disponivel('Novato'), 'apelido livre aparece como disponível');
set local role anon;
select pg_temp.assert(apelido_disponivel('Novato'), 'visitante (anon) pode checar apelido');
reset role;

do $$ begin
  insert into auth.users (email, raw_user_meta_data) values ('copia@crim.test', '{"apelido":"zé pivete"}');
  raise exception 'FALHOU: apelido repetido foi aceito';
exception when unique_violation then raise notice 'PASSOU: apelido repetido derruba o cadastro';
end $$;
do $$ begin
  insert into auth.users (email, raw_user_meta_data) values ('curto@crim.test', '{"apelido":"ab"}');
  raise exception 'FALHOU: apelido de 2 caracteres foi aceito';
exception when check_violation then raise notice 'PASSOU: apelido com menos de 3 caracteres é barrado';
end $$;
do $$ begin
  insert into auth.users (email, raw_user_meta_data) values ('longo@crim.test', '{"apelido":"xxxxxxxxxxxxxxxxxxxxx"}');
  raise exception 'FALHOU: apelido de 21 caracteres foi aceito';
exception when check_violation then raise notice 'PASSOU: apelido com mais de 20 caracteres é barrado';
end $$;

-- Cliente nunca escreve moeda nem stats --------------------------------------
select pg_temp.assert(pg_temp.recusado_como('00000000-0000-0000-0000-00000000000a',
  $q$update wallets set suja = 1e9 where user_id = auth.uid()$q$), 'jogador não altera a própria carteira');
select pg_temp.assert(pg_temp.recusado_como('00000000-0000-0000-0000-00000000000a',
  $q$insert into ledger (user_id, moeda, delta, motivo) values (auth.uid(), 'ficha', 500, 'hack')$q$), 'jogador não escreve no ledger');
select pg_temp.assert(pg_temp.recusado_como('00000000-0000-0000-0000-00000000000a',
  $q$update profiles set nivel = 99 where id = auth.uid()$q$), 'jogador não altera o próprio perfil');
select pg_temp.assert(pg_temp.recusado_como('00000000-0000-0000-0000-00000000000a',
  $q$delete from profiles where id = auth.uid()$q$), 'jogador não apaga o próprio perfil');
select pg_temp.assert(pg_temp.recusado_como('00000000-0000-0000-0000-00000000000a',
  $q$insert into wallets (user_id) values (gen_random_uuid())$q$), 'jogador não cria carteira');

-- Leitura (RLS) --------------------------------------------------------------
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-00000000000a","role":"authenticated"}', true);
set local role authenticated;
select pg_temp.assert((select count(*) from wallets) = 1, 'jogador só vê a própria carteira');
select pg_temp.assert((select count(*) from ledger where user_id <> auth.uid()) = 0, 'jogador só vê o próprio extrato');
select pg_temp.assert((select count(*) from profiles) = 3, 'jogador logado vê os perfis dos outros (ranking/PvP)');
reset role;

select pg_temp.assert(pg_temp.recusado_como(null, 'select 1') = false, 'sanidade do helper');
set local role anon;
do $$ begin
  perform 1 from wallets;
  raise exception 'FALHOU: visitante leu carteiras';
exception when insufficient_privilege then raise notice 'PASSOU: visitante (anon) não lê carteiras';
end $$;
do $$ begin
  perform 1 from profiles;
  raise exception 'FALHOU: visitante leu perfis';
exception when insufficient_privilege then raise notice 'PASSOU: visitante (anon) não lê perfis';
end $$;
reset role;

-- Disposição (espelha web/src/game/formulas.ts) -------------------------------
select pg_temp.assert(disposicao_atual(40, now() - interval '7 min') = 42, 'disposição: 40 + 7 min = 42');
select pg_temp.assert(disposicao_atual(40, now() - interval '2 min 59 s') = 40, 'disposição: menos de 3 min não ganha ponto');
select pg_temp.assert(disposicao_atual(95, now() - interval '1 hour') = 100, 'disposição não passa de 100');
select pg_temp.assert(disposicao_atual(0, now() - interval '5 hours') = 100, 'disposição enche de 0 a 100 em 5 h');

-- Relógio do servidor --------------------------------------------------------
set local role anon;
select pg_temp.assert(abs(extract(epoch from get_server_time() - now())) < 1, 'get_server_time acessível e correto');
reset role;

rollback;
