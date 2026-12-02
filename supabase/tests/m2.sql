-- Testes do M2 (negócios idle, cofre, calor dos negócios, batida).
-- Rodar depois de bootstrap.sql e de todas as migrations. O tempo é simulado
-- recuando liquidado_em/batida_em; now() é fixo dentro da transação.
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

create table public._fila (i serial primary key, v double precision);
create or replace function public.sorteio() returns double precision language plpgsql as $$
declare r double precision;
begin
  delete from public._fila where i = (select min(i) from public._fila) returning v into r;
  return coalesce(r, 0.99); -- fila vazia = nada acontece
end $$;
create function pg_temp.fila(vs double precision[]) returns void language sql as $$
  delete from public._fila; insert into public._fila (v) select unnest(vs);
$$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000b1', 'dono@crim.test', '{"apelido":"Dono"}'),
  ('00000000-0000-0000-0000-0000000000b2', 'vizinho@crim.test', '{"apelido":"Vizinho"}');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000b1","role":"authenticated"}', true);
create temp table r (j jsonb);
-- Sem horas cheias no meio, por padrão (nenhuma batida rola).
create function pg_temp.relogio(atras interval) returns void language sql as $$
  update profiles set liquidado_em = now() - atras, calor_em = now() - atras, batida_em = now() - interval '30 minutes'
  where id = auth.uid();
$$;

-- Catálogo e fórmulas -------------------------------------------------------------
select pg_temp.assert((select string_agg(id, ',' order by ordem) from negocios) = 'gatonet,desmanche,banca', 'catálogo do M2');
select pg_temp.assert(custo_negocio(50, 0, 1) = 50, 'Gatonet nível 1 custa 50');
select pg_temp.assert(custo_negocio(50, 1, 1) = 59, 'nível 2 custa 50 × 1,18 = 59 (0008: +18% por nível)');
select pg_temp.assert(custo_negocio(50, 0, 2) = 109, 'comprar 2 níveis de uma vez = 50 + 59 = 109');
select pg_temp.assert(producao_negocio(0.5, 10) = 5, 'produção 0,5 × nível 10 = 5 GS/s');
select pg_temp.assert(producao_negocio(0.5, 10, 1, 50, 10) = 0.5 * 10 * 2 * 1.5 * 1.2, 'fórmula com marcos, gerente e respeito');
select pg_temp.assert(chance_batida(39) = 0 and chance_batida(40) = 0.02 and chance_batida(70) = 0.06 and chance_batida(90) = 0.15,
  'chance de batida por faixa de calor');

-- Compra -----------------------------------------------------------------------
select pg_temp.relogio('0 seconds');
insert into r select subir_negocio('gatonet');
select pg_temp.assert((select (j->>'nivel')::int from r) = 1, 'comprou o Gatonet');
select pg_temp.assert((select suja from wallets where user_id = auth.uid()) = 50, 'pagou 50 (sobrou 50 do bônus)');
select pg_temp.assert((select count(*) from ledger where user_id = auth.uid() and motivo = 'negocio' and delta = -50) = 1,
  'compra registrada no ledger');
select pg_temp.assert(pg_temp.erro($$select subir_negocio('gatonet', 10)$$) = 'sem_grana', 'sem grana não sobe');
select pg_temp.assert((select count(*) from ledger where user_id = auth.uid() and motivo = 'negocio') = 1,
  'compra recusada não deixa rastro');
select pg_temp.assert(pg_temp.erro($$select subir_negocio('desmanche')$$) = 'nivel_insuficiente', 'Desmanche só no nível 5');
select pg_temp.assert(pg_temp.erro($$select subir_negocio('cassino')$$) = 'negocio_inexistente', 'negócio inventado');
select pg_temp.assert(pg_temp.erro($$select subir_negocio('gatonet', 0)$$) = 'quantidade_invalida', 'quantidade zero');

update wallets set suja = 100000 where user_id = auth.uid();
select subir_negocio('gatonet', 9);
select pg_temp.assert((select nivel from negocios_jogador where user_id = auth.uid() and negocio_id = 'gatonet') = 10,
  'subiu 9 níveis de uma vez (nível 10)');
select pg_temp.assert((select suja from wallets where user_id = auth.uid()) = 100000 - custo_negocio(50, 1, 9),
  'cobrou a soma dos 9 níveis');

-- Produção e cofre --------------------------------------------------------------
select pg_temp.relogio('1 hour');
select sincronizar();
select pg_temp.assert((select cofre from negocios_jogador where user_id = auth.uid()) = 1800, '1 h de Gatonet nível 10 = 1.800 GS (0008: produção ÷10)');
select pg_temp.assert((select liquidado_em = now() from profiles where id = auth.uid()), 'relógio de liquidação andou até agora');

select pg_temp.relogio('20 hours');
select sincronizar();
select pg_temp.assert((select cofre from negocios_jogador where user_id = auth.uid()) = 14400, 'cofre para em 8 h de produção');

truncate r; insert into r select coletar();
select pg_temp.assert((select (j->>'total')::numeric from r) = 14400, 'coletou 14.400');
select pg_temp.assert((select cofre from negocios_jogador where user_id = auth.uid()) = 0, 'cofre zerado');
select pg_temp.assert((select count(*) from ledger where user_id = auth.uid() and motivo = 'coleta' and delta = 14400) = 1,
  'coleta no ledger');
truncate r; insert into r select coletar();
select pg_temp.assert((select (j->>'total')::numeric from r) = 0, 'coletar de novo não dá nada');

-- Calor dos negócios ------------------------------------------------------------
update profiles set calor = 50 where id = auth.uid();
select pg_temp.relogio('2 hours');
select sincronizar();
select pg_temp.assert((select calor from profiles where id = auth.uid()) = 41, '1 negócio aberto: calor cai 4,5/h (50 → 41 em 2 h)');

-- Batida --------------------------------------------------------------------------
update profiles set calor = 80, liquidado_em = now() - interval '1 hour', calor_em = now() - interval '1 hour',
  batida_em = now() - interval '1 hour' where id = auth.uid();
update negocios_jogador set cofre = 1000 where user_id = auth.uid();
select pg_temp.fila(array[0.0, 0.0]); -- rola a batida e sorteia o alvo
select sincronizar();
select pg_temp.assert((select cofre from negocios_jogador where user_id = auth.uid()) = 2240,
  'batida confisca 20% (1.000 + 1.800 = 2.800 → 2.240)');
select pg_temp.assert((select fechado_ate = now() + interval '2 hours' from negocios_jogador where user_id = auth.uid()),
  'negócio fechado por 2 h');
select pg_temp.assert((select (dados->>'confiscado')::numeric from eventos where user_id = auth.uid() and tipo = 'batida') = 560,
  'evento da batida com o valor confiscado');
select pg_temp.assert((select batida_em = now() from profiles where id = auth.uid()), 'hora da batida registrada');

select pg_temp.relogio('1 hour');
select sincronizar();
select pg_temp.assert((select cofre from negocios_jogador where user_id = auth.uid()) = 2240, 'fechado não produz');

update negocios_jogador set fechado_ate = now() - interval '30 minutes' where user_id = auth.uid();
select pg_temp.relogio('1 hour');
select sincronizar();
select pg_temp.assert((select cofre from negocios_jogador where user_id = auth.uid()) = 3140,
  'reabriu no meio: produz só os 30 min abertos (+900)');

update profiles set calor = 10, liquidado_em = now() - interval '1 hour', calor_em = now() - interval '1 hour',
  batida_em = now() - interval '1 hour' where id = auth.uid();
select pg_temp.fila(array[0.0]);
select sincronizar();
select pg_temp.assert((select fechado_ate < now() from negocios_jogador where user_id = auth.uid()), 'calor baixo: sem batida');

-- Muito tempo fora: só 48 h rolam batida.
update profiles set calor = 95, liquidado_em = now() - interval '100 hours', calor_em = now() - interval '100 hours',
  batida_em = now() - interval '100 hours' where id = auth.uid();
select pg_temp.fila(array_fill(0.99::double precision, array[50]));
select sincronizar();
select pg_temp.assert((select count(*) from public._fila) = 2, '100 h fora: rolou 48 batidas, não 100');
select pg_temp.assert((select batida_em = now() from profiles where id = auth.uid()), 'relógio de batida em dia');
select pg_temp.assert((select calor from profiles where id = auth.uid()) = 0, '100 h depois, calor zerado');

-- Golpe liquida antes ----------------------------------------------------------------
truncate r; insert into r select coletar();
update negocios_jogador set fechado_ate = null where user_id = auth.uid();
select pg_temp.relogio('1 hour');
update profiles set disposicao = 100, disposicao_em = now() where id = auth.uid();
select pg_temp.fila(array[0.0, 0.5, 0.5]);
select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select cofre from negocios_jogador where user_id = auth.uid()) = 1800, 'fazer golpe também liquida os negócios');
select pg_temp.assert((select calor from profiles where id = auth.uid()) = 1, 'calor do golpe soma ao calor liquidado (0 + 1)');

-- Eventos ------------------------------------------------------------------------
insert into eventos (user_id, tipo) values (auth.uid(), 'batida');
select marcar_eventos_vistos();
select pg_temp.assert((select count(*) from eventos where user_id = auth.uid() and not visto) = 0, 'eventos marcados como vistos');

-- Permissões ------------------------------------------------------------------------
insert into eventos (user_id, tipo) values ('00000000-0000-0000-0000-0000000000b2', 'batida');
set local role authenticated;
select pg_temp.assert((select count(*) from eventos where user_id <> auth.uid()) = 0, 'não vê eventos dos outros');
select pg_temp.assert((select count(*) from negocios) = 3, 'jogador logado lê o catálogo');
reset role;
select pg_temp.assert(pg_temp.recusado('authenticated', $$select public.liquidar(auth.uid())$$), 'jogador não chama liquidar direto');
select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.negocios_jogador set cofre = 1e12$$), 'jogador não mexe no cofre');
select pg_temp.assert(pg_temp.recusado('authenticated', $$insert into public.negocios_jogador values (auth.uid(), 'banca', 99)$$),
  'jogador não se dá negócio');
select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.negocios set producao_base = 1e9$$), 'jogador não mexe no catálogo');
select pg_temp.assert(pg_temp.recusado('anon', $$select public.subir_negocio('gatonet')$$), 'visitante não compra');
select pg_temp.assert(pg_temp.recusado('anon', $$select public.coletar()$$), 'visitante não coleta');
select pg_temp.assert(not pg_temp.recusado('authenticated', $$select public.coletar()$$), 'jogador logado coleta');

rollback;
