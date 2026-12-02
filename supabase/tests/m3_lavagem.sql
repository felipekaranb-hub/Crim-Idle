-- Testes da lavagem, fiança e arrego (migration 0008, com o rebalanceamento).
\set ON_ERROR_STOP 1
\o /dev/null

create function pg_temp.assert(cond boolean, msg text) returns void language plpgsql as $$
begin
  if cond is not true then raise exception 'FALHOU: %', msg; end if;
  raise notice 'PASSOU: %', msg;
end $$;
create function pg_temp.erro(cmd text) returns text language plpgsql as $$
begin execute cmd; return null; exception when others then return sqlerrm; end $$;
create function pg_temp.recusado(papel text, cmd text) returns boolean language plpgsql as $$
begin
  execute format('set local role %I', papel);
  begin
    execute cmd;
  exception
    when insufficient_privilege then reset role; return true;
    when others then reset role; return false;
  end;
  reset role; return false;
end $$;

begin;
create or replace function public.sorteio() returns double precision language sql as 'select 0.99';

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000d1', 'lavador@crim.test', '{"apelido":"Lavador"}');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000d1","role":"authenticated"}', true);
create temp table r (j jsonb);
create function pg_temp.relogio(atras interval) returns void language sql as $$
  update profiles set liquidado_em = now() - atras, calor_em = now() - atras, batida_em = now() - interval '30 minutes'
  where id = auth.uid();
$$;
create function pg_temp.carteira() returns text language sql as $$
  select round(suja) || '/' || round(limpa, 2) from wallets where user_id = auth.uid()
$$;

-- Rebalanceamento ------------------------------------------------------------------
select pg_temp.assert((select producao_base from negocios where id = 'gatonet') = 0.05, 'Gatonet produz 0,05 GS/s por nível (180/h)');
select pg_temp.assert((select producao_base from negocios where id = 'banca') = 4, 'Banca produz 4 GS/s por nível');
select pg_temp.assert(custo_negocio(1000, 1, 1) = 1180, 'negócio: +18% por nível');

-- Fórmulas da fachada ------------------------------------------------------------------
select pg_temp.assert(custo_fachada(10000, 0, 1) = 10000 and custo_fachada(10000, 1, 1) = 13000, 'Lava-jato: 10 mil, depois +30% por nível');
select pg_temp.assert(capacidade_fachada(500, 1) = 500 and capacidade_fachada(500, 3) = 1500, 'capacidade +500 GS/h por nível');
select pg_temp.assert(perda_fachada(0.30, 1) = 0.30 and perda_fachada(0.30, 21) = 0.20 and perda_fachada(0.30, 100) = 0.10,
  'perda 30%, −0,5 ponto por nível, piso de 10%');
select pg_temp.assert(custo_fianca(1, 300) = 50 and custo_fianca(4, 600) = 400, 'fiança: 10 GL por minuto × tier');
select pg_temp.assert(custo_arrego(8) = 400, 'arrego: 50 GL × nível');

-- Compra ------------------------------------------------------------------------
select pg_temp.relogio('0 seconds');
update wallets set suja = 100000 where user_id = auth.uid();
select pg_temp.assert(pg_temp.erro($$select subir_fachada('lava_jato')$$) = 'nivel_insuficiente', 'Lava-jato só no nível 8');
update profiles set nivel = 8 where id = auth.uid();
insert into r select subir_fachada('lava_jato');
select pg_temp.assert((select (j->>'nivel')::int from r) = 1 and pg_temp.carteira() = '90000/0.00', 'comprou o Lava-jato por 10 mil');
select pg_temp.assert((select count(*) from ledger where user_id = auth.uid() and motivo = 'fachada') = 1, 'compra no ledger');
select pg_temp.assert(pg_temp.erro($$select subir_fachada('posto')$$) = 'fachada_inexistente', 'fachada que não existe');

-- Lavagem --------------------------------------------------------------------------
select pg_temp.relogio('1 hour');
select sincronizar();
select pg_temp.assert(pg_temp.carteira() = '89500/350.00', '1 h: lavou 500 GS e saíram 350 GL (perda 30%)');
select pg_temp.assert((select count(*) from ledger where user_id = auth.uid() and motivo = 'lavagem') = 2, 'lavagem no ledger (sai GS, entra GL)');

update wallets set suja = 100, limpa = 0 where user_id = auth.uid();
select pg_temp.relogio('1 hour');
select sincronizar();
select pg_temp.assert(pg_temp.carteira() = '0/70.00', 'só lava o que tem na carteira (100 GS → 70 GL)');

update wallets set suja = 10000, limpa = 0 where user_id = auth.uid();
select alternar_fachada('lava_jato', false);
select pg_temp.relogio('1 hour');
select sincronizar();
select pg_temp.assert(pg_temp.carteira() = '10000/0.00', 'fachada desligada não lava');
select pg_temp.assert(pg_temp.erro($$select alternar_fachada('posto', true)$$) = 'fachada_nao_tem', 'não liga fachada que não tem');
select alternar_fachada('lava_jato', true);

-- Calor da fachada: −5/h + 0,5/h
update profiles set calor = 50 where id = auth.uid();
select pg_temp.relogio('2 hours');
select sincronizar();
select pg_temp.assert((select calor from profiles where id = auth.uid()) = 41, 'fachada ativa esquenta 0,5/h (50 → 41 em 2 h)');

-- Fiança ---------------------------------------------------------------------------
select pg_temp.assert(pg_temp.erro('select pagar_fianca()') = 'nao_preso', 'fiança só para quem está preso');
update wallets set limpa = 0 where user_id = auth.uid();
update profiles set preso_ate = now() + interval '5 minutes', preso_tier = 1 where id = auth.uid();
select pg_temp.assert(pg_temp.erro('select pagar_fianca()') = 'sem_grana_limpa', 'fiança sem GL');
update wallets set limpa = 100 where user_id = auth.uid();
truncate r; insert into r select pagar_fianca();
select pg_temp.assert((select (j->>'custo')::numeric from r) = 50, 'fiança de 5 min no tier 1 = 50 GL');
select pg_temp.assert((select preso_ate from profiles where id = auth.uid()) is null and pg_temp.carteira() like '%/50.00',
  'saiu da cadeia e pagou');

-- Doutor Habeas: uma fiança grátis por dia
insert into bando_jogador (user_id, personagem_id, escalado) values (auth.uid(), 'doutor_habeas', true);
update profiles set preso_ate = now() + interval '20 minutes', preso_tier = 4 where id = auth.uid();
truncate r; insert into r select pagar_fianca();
select pg_temp.assert((select (j->>'gratis')::boolean and (j->>'custo')::numeric = 0 from r), 'Doutor Habeas: fiança grátis');
update profiles set preso_ate = now() + interval '1 minute', preso_tier = 1 where id = auth.uid();
truncate r; insert into r select pagar_fianca();
select pg_temp.assert((select (j->>'custo')::numeric from r) = 10, 'segunda no mesmo dia é paga');

-- Arrego ---------------------------------------------------------------------------
update wallets set suja = 1000, limpa = 0 where user_id = auth.uid();
select subir_negocio('gatonet');
update negocios_jogador set fechado_ate = now() + interval '1 hour' where user_id = auth.uid();
update profiles set calor = 80 where id = auth.uid();
select pg_temp.assert(pg_temp.erro($$select pagar_arrego('gatonet')$$) = 'sem_grana_limpa', 'arrego sem GL');
update wallets set limpa = 1000 where user_id = auth.uid();
truncate r; insert into r select pagar_arrego('gatonet');
select pg_temp.assert((select (j->>'custo')::numeric from r) = 400, 'arrego no nível 8 = 400 GL');
select pg_temp.assert((select fechado_ate <= now() from negocios_jogador where user_id = auth.uid()), 'arrego reabre o negócio');
select pg_temp.assert((select calor from profiles where id = auth.uid()) = 50, 'arrego baixa 30 de calor (80 → 50)');
select pg_temp.assert(pg_temp.erro($$select pagar_arrego('gatonet')$$) = 'negocio_aberto', 'arrego para reabrir só negócio fechado');
select pagar_arrego(null);
select pg_temp.assert((select calor from profiles where id = auth.uid()) = 20, 'arrego sem negócio só baixa o calor');

-- Permissões -----------------------------------------------------------------------
select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.fachadas_jogador set nivel = 99$$), 'jogador não mexe na fachada');
select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.fachadas set capacidade_base = 1e9$$), 'jogador não mexe no catálogo');
select pg_temp.assert(pg_temp.recusado('anon', 'select public.pagar_fianca()'), 'visitante não paga fiança');
select pg_temp.assert(pg_temp.recusado('anon', $$select public.subir_fachada('lava_jato')$$), 'visitante não compra fachada');
select pg_temp.assert(not pg_temp.recusado('authenticated', 'select public.pagar_arrego(null)'), 'jogador logado paga arrego');

rollback;
