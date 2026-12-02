-- Testes das reformas (migration 0009).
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
  ('00000000-0000-0000-0000-0000000000e1', 'obra@crim.test', '{"apelido":"Empreiteiro"}');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000e1","role":"authenticated"}', true);
create temp table r (j jsonb);
create function pg_temp.relogio(atras interval) returns void language sql as $$
  update profiles set liquidado_em = now() - atras, calor_em = now() - atras, batida_em = now() - interval '30 minutes'
  where id = auth.uid();
$$;

select pg_temp.assert((select string_agg(nivel::text, ',' order by indice) from marcos) = '10,25,50,100,150,200', 'marcos do GDD');
select pg_temp.assert(custo_reforma(50, 10, 5) = 1109, '1ª reforma do Gatonet: 5 × custo do nível 10 (50 × 1,18⁹) = 1.109 GL');

select pg_temp.relogio('0 seconds');
select pg_temp.assert(pg_temp.erro($$select iniciar_reforma('gatonet')$$) = 'negocio_nao_tem', 'reforma só de negócio que tem');
update wallets set suja = 100000 where user_id = auth.uid();
select subir_negocio('gatonet', 9);
select pg_temp.assert(pg_temp.erro($$select iniciar_reforma('gatonet')$$) = 'nivel_insuficiente', 'nível 9 ainda não reforma');
select subir_negocio('gatonet', 1);
select pg_temp.assert(pg_temp.erro($$select iniciar_reforma('gatonet')$$) = 'sem_grana_limpa', 'reforma sem GL');
update wallets set limpa = 2000 where user_id = auth.uid();
insert into r select iniciar_reforma('gatonet');
select pg_temp.assert((select (j->>'custo')::numeric from r) = 1109, 'pagou 1.109 GL');
select pg_temp.assert((select limpa from wallets where user_id = auth.uid()) = 891, 'GL descontada');
select pg_temp.assert((select obra_ate = now() + interval '5 minutes' from negocios_jogador where user_id = auth.uid()), 'obra de 5 min');
select pg_temp.assert((select count(*) from ledger where user_id = auth.uid() and motivo = 'reforma') = 1, 'reforma no ledger');
select pg_temp.assert(pg_temp.erro($$select subir_negocio('gatonet')$$) = 'em_obra', 'em obra não sobe de nível');

update profiles set nivel = 5 where id = auth.uid();
select subir_negocio('desmanche', 10);
update wallets set limpa = 1e9 where user_id = auth.uid();
select pg_temp.assert(pg_temp.erro($$select iniciar_reforma('desmanche')$$) = 'obra_em_andamento', 'uma obra por vez');

-- Obra terminou há 30 min: vira marco; produção dobra a partir daí.
update negocios_jogador set cofre = 0, obra_ate = now() - interval '30 minutes' where user_id = auth.uid() and negocio_id = 'gatonet';
update negocios_jogador set cofre = 0 where user_id = auth.uid();
select pg_temp.relogio('1 hour');
select sincronizar();
select pg_temp.assert((select marcos || '/' || (obra_ate is null) from negocios_jogador where user_id = auth.uid() and negocio_id = 'gatonet') = '1/true',
  'obra concluída vira o 1º marco');
select pg_temp.assert(taxa_negocio(auth.uid(), 'gatonet') = 1.0, 'Gatonet nível 10 com 1 marco: 0,5 × 2 = 1 GS/s');
update negocios_jogador set cofre = 0 where user_id = auth.uid();
select pg_temp.relogio('1 hour');
select sincronizar();
select pg_temp.assert((select cofre from negocios_jogador where user_id = auth.uid() and negocio_id = 'gatonet') = 3600, '1 h com marco = 3.600 (dobro)');
select pg_temp.assert(pg_temp.erro($$select subir_negocio('gatonet')$$) is null, 'depois da obra volta a subir de nível');
select pg_temp.assert(pg_temp.erro($$select iniciar_reforma('gatonet')$$) = 'nivel_insuficiente', '2º marco só no nível 25');

update negocios_jogador set marcos = 6, nivel = 300 where user_id = auth.uid() and negocio_id = 'gatonet';
select pg_temp.assert(pg_temp.erro($$select iniciar_reforma('gatonet')$$) = 'sem_marco', 'depois do 6º marco não tem mais');

select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.negocios_jogador set marcos = 9$$), 'jogador não se dá marco');
select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.marcos set mult_custo = 0$$), 'jogador não mexe nos marcos');
select pg_temp.assert(pg_temp.recusado('anon', $$select public.iniciar_reforma('gatonet')$$), 'visitante não reforma');
select pg_temp.assert(pg_temp.recusado('authenticated', $$select public.concluir_obras(auth.uid(), now() + interval '1 year')$$),
  'jogador não conclui obra na marra');

rollback;
