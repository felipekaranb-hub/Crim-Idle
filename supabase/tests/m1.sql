-- Testes do M1 (golpes, XP, nível, pontos, disposição, calor, cadeia).
-- Rodar depois de bootstrap.sql e de todas as migrations.
-- O sorteio é trocado por uma fila de valores fixos (tudo dentro da transação,
-- desfeito no rollback): 0.0 = sempre acerta, 0.99 = sempre erra.
\set ON_ERROR_STOP 1
\o /dev/null

create function pg_temp.assert(cond boolean, msg text) returns void language plpgsql as $$
begin
  if cond is not true then raise exception 'FALHOU: %', msg; end if;
  raise notice 'PASSOU: %', msg;
end $$;

-- Executa e devolve a mensagem de erro (ou null se não deu erro).
create function pg_temp.erro(cmd text) returns text language plpgsql as $$
begin
  execute cmd;
  return null;
exception when others then
  return sqlerrm;
end $$;

create function pg_temp.como(uid uuid) returns void language sql as $$
  select set_config('request.jwt.claims', json_build_object('sub', uid, 'role', 'authenticated')::text, true)
$$;

-- Tenta um comando num papel da API; true se o banco recusou por permissão.
create function pg_temp.recusado(papel text, cmd text) returns boolean language plpgsql as $$
begin
  execute format('set local role %I', papel);
  begin
    execute cmd;
  exception
    when insufficient_privilege then reset role; return true;
    when others then reset role; return false; -- erro de regra do jogo, não de permissão
  end;
  reset role;
  return false;
end $$;

begin;

-- Fila de sorteios: cada chamada consome o próximo valor; vazia = 0.0.
create table public._fila (i serial primary key, v double precision);
create or replace function public.sorteio() returns double precision language plpgsql as $$
declare r double precision;
begin
  delete from public._fila where i = (select min(i) from public._fila) returning v into r;
  return coalesce(r, 0.0);
end $$;
create function pg_temp.fila(vs double precision[]) returns void language sql as $$
  delete from public._fila; insert into public._fila (v) select unnest(vs);
$$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000a1', 'a@crim.test', '{"apelido":"Golpista"}');
select pg_temp.como('00000000-0000-0000-0000-0000000000a1');
create temp table r (j jsonb);

-- Catálogo ---------------------------------------------------------------------
select pg_temp.assert((select count(*) from golpes) = 6, 'catálogo tem os golpes 1 a 6');
select pg_temp.assert((select string_agg(id, ',' order by tier) from golpes)
  = 'roubar_velhinha,celular_busao,golpe_pix,roubar_carro,saidinha_banco,falso_sequestro', 'golpes na ordem do GDD');

-- Golpe bem-sucedido -----------------------------------------------------------
select pg_temp.fila(array[0.0, 0.0, 0.0]); -- etapa, valor (mínimo), drop de ficha
insert into r select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select (j->>'sucesso')::boolean from r), 'roubar velhinha: sucesso');
select pg_temp.assert((select (j->>'grana')::int from r) = 20, 'recompensa mínima 20 GS');
select pg_temp.assert((select (j->>'xp')::int from r) = 10, 'ganha 10 XP');
select pg_temp.assert((select (j->>'ficha')::int from r) = 1, 'drop de ficha quando o sorteio deixa');
select pg_temp.assert((select (j->'etapas'->0->>'chance')::numeric from r) = 0.833, 'chance com Malícia 5 contra D 3 = 83,3%');
select pg_temp.assert((select suja from wallets where user_id = auth.uid()) = 120, 'carteira 100 + 20');
select pg_temp.assert((select ficha from wallets where user_id = auth.uid()) = 11, 'ficha na carteira (10 de boas-vindas + 1)');
select pg_temp.assert((select count(*) from ledger where user_id = auth.uid() and motivo in ('golpe', 'drop_golpe')) = 2,
  'grana e ficha registradas no ledger');
select pg_temp.assert((select xp from profiles where id = auth.uid()) = 10, 'XP gravado');
select pg_temp.assert((select disposicao from profiles where id = auth.uid()) = 95, 'gastou 5 de disposição');
select pg_temp.assert((select calor from profiles where id = auth.uid()) = 1, 'calor +1');
select pg_temp.assert((select tentativas || '/' || sucessos from golpes_jogador where user_id = auth.uid()) = '1/1',
  'contagem de maestria 1/1');

-- Requisitos -------------------------------------------------------------------
select pg_temp.assert(pg_temp.erro($$select fazer_golpe('celular_busao')$$) = 'nivel_insuficiente', 'nível baixo barra o golpe');
update profiles set nivel = 3 where id = auth.uid();
select pg_temp.assert(pg_temp.erro($$select fazer_golpe('celular_busao')$$) = 'requisito_insuficiente', 'atributo baixo barra o golpe');
select pg_temp.assert(pg_temp.erro($$select fazer_golpe('nao_existe')$$) = 'golpe_inexistente', 'golpe inexistente');
update profiles set nivel = 1 where id = auth.uid();

-- Disposição -------------------------------------------------------------------
update profiles set disposicao = 2, disposicao_em = now() where id = auth.uid();
select pg_temp.assert(pg_temp.erro($$select fazer_golpe('roubar_velhinha')$$) = 'sem_disposicao', 'sem disposição não golpeia');

update profiles set xp = 0, disposicao = 50, disposicao_em = now() - interval '7 minutes' where id = auth.uid();
select pg_temp.fila(array[0.0, 0.0, 0.5]);
select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select disposicao from profiles where id = auth.uid()) = 47, 'disposição 50 + 2 (7 min) - 5 = 47');
select pg_temp.assert((select disposicao_atual(disposicao, disposicao_em) from profiles where id = auth.uid()) = 47,
  'leitura logo depois continua 47');
select pg_temp.assert((select now() - disposicao_em from profiles where id = auth.uid()) = interval '1 minute',
  'o minuto parcial rumo ao próximo ponto é preservado');

update profiles set xp = 0, disposicao = 100, disposicao_em = now() - interval '2 hours' where id = auth.uid();
select pg_temp.fila(array[0.0, 0.0, 0.5]);
select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select disposicao || '|' || (disposicao_em = now()) from profiles where id = auth.uid()) = '95|true',
  'disposição cheia: o relógio recomeça do gasto');

-- XP e nível (0005: 15·n², pontos 5/4/3, subir enche a disposição) -------------
select pg_temp.assert(xp_proximo(1) = 15 and xp_proximo(10) = 1500 and xp_proximo(49) = 36015, 'curva de XP 15·n²');
select pg_temp.assert(pontos_por_nivel(2) = 5 and pontos_por_nivel(10) = 5 and pontos_por_nivel(11) = 4
  and pontos_por_nivel(20) = 4 and pontos_por_nivel(21) = 3, 'pontos por nível: 5 até o 10, 4 até o 20, 3 depois');

update profiles set xp = 10, nivel = 1, pontos_livres = 0, disposicao = 40, disposicao_em = now() - interval '1 hour' where id = auth.uid();
select pg_temp.fila(array[0.0, 0.0, 0.5]);
truncate r; insert into r select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select nivel || '/' || xp || '/' || pontos_livres from profiles where id = auth.uid()) = '2/5/5',
  'sobe para o nível 2 com 5 XP de sobra e 5 pontos');
select pg_temp.assert((select (j->>'subiu')::int || '/' || (j->>'pontos')::int from r) = '1/5', 'resultado avisa: subiu 1 nível, 5 pontos');
select pg_temp.assert((select disposicao || '|' || (disposicao_em = now()) from profiles where id = auth.uid()) = '100|true',
  'subir de nível enche a disposição');

update profiles set xp = 1000, nivel = 1, pontos_livres = 0 where id = auth.uid();
select pg_temp.fila(array[0.0, 0.0, 0.5]);
select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select nivel || '/' || xp || '/' || pontos_livres from profiles where id = auth.uid()) = '6/185/25',
  '1010 XP no nível 1 = nível 6 com 185 (15 + 60 + 135 + 240 + 375 gastos) e 25 pontos');

update profiles set xp = 1490, nivel = 10, pontos_livres = 0 where id = auth.uid();
select pg_temp.fila(array[0.0, 0.0, 0.5]);
select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select nivel || '/' || pontos_livres from profiles where id = auth.uid()) = '11/4', 'chegar no 11 dá 4 pontos');
update profiles set xp = 5990, nivel = 20, pontos_livres = 0 where id = auth.uid();
select pg_temp.fila(array[0.0, 0.0, 0.5]);
select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select nivel || '/' || pontos_livres from profiles where id = auth.uid()) = '21/3', 'chegar no 21 dá 3 pontos');

update profiles set xp = 0, nivel = 50 where id = auth.uid();
select pg_temp.fila(array[0.0, 0.0, 0.5]);
select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select nivel from profiles where id = auth.uid()) = 50, 'nível 50 é o teto do MVP');
update profiles set xp = 0, nivel = 1, pontos_livres = 0 where id = auth.uid();

-- Falhou = preso ---------------------------------------------------------------
update profiles set calor = 0, calor_em = now() where id = auth.uid();
select pg_temp.fila(array[0.99]);
truncate r; insert into r select fazer_golpe('roubar_velhinha');
select pg_temp.assert(not (select (j->>'sucesso')::boolean from r), 'falha no golpe');
select pg_temp.assert((select (j->>'grana')::int + (j->>'xp')::int from r) = 0, 'falha sem grana e sem XP');
select pg_temp.assert((select preso_ate - now() from profiles where id = auth.uid()) = interval '5 minutes',
  'tier 1: 5 min de cadeia');
select pg_temp.assert(pg_temp.erro($$select fazer_golpe('roubar_velhinha')$$) = 'preso', 'preso não golpeia');

-- Fuga: falhou dobra o tempo que falta; só uma tentativa.
select pg_temp.fila(array[0.99]);
truncate r; insert into r select tentar_fuga();
select pg_temp.assert((select (j->>'chance')::numeric from r) = 0.5, 'fuga com Malícia 5 contra D 5 = 50%');
select pg_temp.assert((select preso_ate - now() from profiles where id = auth.uid()) = interval '10 minutes',
  'fuga falhou: 5 min viram 10');
select pg_temp.assert(pg_temp.erro($$select tentar_fuga()$$) = 'fuga_ja_tentada', 'só uma fuga por prisão');

-- Calor acima de 70: cadeia +50% e dificuldade +10%.
update profiles set preso_ate = null, calor = 80, calor_em = now() where id = auth.uid();
select pg_temp.fila(array[0.99]);
truncate r; insert into r select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select preso_ate - now() from profiles where id = auth.uid()) = interval '7 minutes 30 seconds',
  'calor 80: cadeia 7,5 min');
select pg_temp.assert((select (j->'etapas'->0->>'chance')::numeric from r) = 0.758, 'calor 80: D 3 vira 3,3 (75,8%)');

-- Nova prisão zera a fuga; fuga certa solta na hora.
select pg_temp.fila(array[0.0]);
truncate r; insert into r select tentar_fuga();
select pg_temp.assert((select (j->>'sucesso')::boolean from r), 'fuga deu certo');
select pg_temp.assert((select preso_ate from profiles where id = auth.uid()) is null, 'saiu da cadeia');
select pg_temp.assert(pg_temp.erro($$select tentar_fuga()$$) = 'nao_preso', 'não foge de onde não está');

-- Calor ------------------------------------------------------------------------
update profiles set calor = 50, calor_em = now() - interval '2 hours' where id = auth.uid();
select pg_temp.fila(array[0.0, 0.0, 0.5]);
select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select calor from profiles where id = auth.uid()) = 41, 'calor 50 - 10 (2 h) + 1 = 41');
update profiles set calor = 95, calor_em = now() where id = auth.uid();
select pg_temp.fila(array[0.0, 0.0, 0.5]);
truncate r; insert into r select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select (j->'etapas'->0->>'chance')::numeric from r) = 0.667, 'calor 95: D +25% (66,7%)');
select pg_temp.assert((select calor from profiles where id = auth.uid()) = 96, 'calor nunca passa de 100 (95 + 1)');
update profiles set calor = 0, calor_em = now() where id = auth.uid();

-- Golpe com etapas: recompensa por etapa concluída ------------------------------
update profiles set nivel = 8, volante = 15, forca = 10, disposicao = 100, disposicao_em = now() where id = auth.uid();
select pg_temp.fila(array[0.0, 0.99, 0.0]); -- etapa 1 ok, fuga falha, valor mínimo
truncate r; insert into r select fazer_golpe('roubar_carro');
select pg_temp.assert((select jsonb_array_length(j->'etapas') from r) = 2, 'roubar carro rolou as 2 etapas');
select pg_temp.assert((select (j->>'grana')::int from r) = 200, 'metade da recompensa (400 / 2) pela etapa feita');
select pg_temp.assert((select (j->>'xp')::int from r) = 30, 'metade do XP (60 / 2)');
select pg_temp.assert((select preso_ate - now() from profiles where id = auth.uid()) = interval '20 minutes',
  'tier 4: 20 min de cadeia');
select pg_temp.assert((select (j->'etapas'->0->>'chance')::numeric from r) = 0.694, 'ligação direta: poder 25 contra D 18');
update profiles set preso_ate = null where id = auth.uid();

-- Maestria ---------------------------------------------------------------------
update golpes_jogador set sucessos = 10 where user_id = auth.uid() and golpe_id = 'roubar_velhinha';
select pg_temp.fila(array[0.0, 0.0, 0.5]);
truncate r; insert into r select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select (j->>'grana')::int from r) = 22, '1 estrela: +10% (20 vira 22)');

-- Pontos de atributo -----------------------------------------------------------
update profiles set pontos_livres = 3, malicia = 5 where id = auth.uid();
select distribuir_pontos('malicia', 2);
select pg_temp.assert((select malicia || '/' || pontos_livres from profiles where id = auth.uid()) = '7/1', 'distribui 2 em Malícia');
select pg_temp.assert(pg_temp.erro($$select distribuir_pontos('labia', 5)$$) = 'sem_pontos', 'não gasta ponto que não tem');
select pg_temp.assert(pg_temp.erro($$select distribuir_pontos('sorte', 1)$$) = 'atributo_invalido', 'atributo inventado');
select pg_temp.assert(pg_temp.erro($$select distribuir_pontos('labia', 0)$$) = 'quantidade_invalida', 'quantidade zero');
select pg_temp.assert(pg_temp.erro($$select distribuir_pontos('labia', -3)$$) = 'quantidade_invalida', 'quantidade negativa');

-- Sem login --------------------------------------------------------------------
select set_config('request.jwt.claims', '', true);
select pg_temp.assert(pg_temp.erro($$select fazer_golpe('roubar_velhinha')$$) = 'nao_logado', 'sem login não golpeia');
select pg_temp.como('00000000-0000-0000-0000-0000000000a1');

-- Permissões -------------------------------------------------------------------
select pg_temp.assert(pg_temp.recusado('authenticated', 'select public.sorteio()'), 'jogador não chama o sorteio');
select pg_temp.assert(pg_temp.recusado('anon', $$select public.fazer_golpe('roubar_velhinha')$$), 'visitante não golpeia');
select pg_temp.assert(pg_temp.recusado('anon', 'select public.tentar_fuga()'), 'visitante não foge');
select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.golpes set recompensa_max = 1e9$$),
  'jogador não mexe no catálogo');
select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.golpes_jogador set sucessos = 999$$),
  'jogador não mexe na maestria');
select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.profiles set preso_ate = null$$),
  'jogador não se solta da cadeia');
select pg_temp.assert(not pg_temp.recusado('authenticated', $$select public.fazer_golpe('roubar_velhinha')$$),
  'jogador logado pode chamar fazer_golpe');

rollback;
