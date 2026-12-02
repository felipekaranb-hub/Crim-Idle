-- Testes do M3 (gacha de Bando, pity, fama, escalação, gerentes, habilidades,
-- auto-golpe, fichas grátis). Rodar depois de bootstrap.sql e das migrations.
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
  return coalesce(r, 0.99);
end $$;
create function pg_temp.fila(vs double precision[]) returns void language sql as $$
  delete from public._fila; insert into public._fila (v) select unnest(vs);
$$;

insert into auth.users (id, email, raw_user_meta_data) values
  ('00000000-0000-0000-0000-0000000000c1', 'chefe@crim.test', '{"apelido":"Chefe"}');
select set_config('request.jwt.claims', '{"sub":"00000000-0000-0000-0000-0000000000c1","role":"authenticated"}', true);
create temp table r (j jsonb);

-- Catálogo e fichas de boas-vindas ------------------------------------------------
select pg_temp.assert((select sum(chance) from raridades) = 1, 'taxas publicadas somam 100%');
select pg_temp.assert((select count(distinct raridade) from personagens) = 5, 'tem personagem em todas as raridades');
select pg_temp.assert((select ficha from wallets where user_id = auth.uid()) = 10, 'conta nova ganha 10 fichas');
select pg_temp.assert((select count(*) from ledger where user_id = auth.uid() and motivo = 'boas_vindas_bando') = 1,
  'boas-vindas no ledger');

-- Ficha diária -----------------------------------------------------------------
select pg_temp.assert(resgatar_diario() = 2, 'resgata 2 fichas por dia');
select pg_temp.assert(pg_temp.erro('select resgatar_diario()') = 'diario_ja_resgatado', 'só uma vez por dia');
update profiles set diario_em = diario_em - 1 where id = auth.uid();
select resgatar_diario();
select pg_temp.assert((select ficha from wallets where user_id = auth.uid()) = 14, 'no dia seguinte resgata de novo (10 + 2 + 2)');

-- Fórmulas ---------------------------------------------------------------------
select pg_temp.assert(estrelas_fama(0) = 1 and estrelas_fama(1) = 2 and estrelas_fama(3) = 3
  and estrelas_fama(6) = 4 and estrelas_fama(10) = 5, 'fama → estrelas: 0/1/3/6/10');
select pg_temp.assert(atributo_personagem(8, 0) = 8 and atributo_personagem(8, 10) = 16, '5 estrelas dobram os atributos');

-- Tiro único: faixas das taxas ------------------------------------------------------
-- sorteio = raridade, depois índice do personagem
select pg_temp.fila(array[0.001, 0.0]);
truncate r; insert into r select tirar(1);
select pg_temp.assert((select j->'tiros'->0->>'raridade' from r) = 'lendario', 'r < 0,5% = lendário');
select pg_temp.assert((select desde_lendario || '/' || desde_epico from gacha_estado where user_id = auth.uid()) = '0/0',
  'lendário zera os dois pity');
select pg_temp.fila(array[0.02, 0.0]); truncate r; insert into r select tirar(1);
select pg_temp.assert((select j->'tiros'->0->>'raridade' from r) = 'epico', 'r < 3% = épico');
select pg_temp.fila(array[0.10, 0.0]); truncate r; insert into r select tirar(1);
select pg_temp.assert((select j->'tiros'->0->>'raridade' from r) = 'raro', 'r < 13% = raro');
select pg_temp.fila(array[0.30, 0.0]); truncate r; insert into r select tirar(1);
select pg_temp.assert((select j->'tiros'->0->>'raridade' from r) = 'incomum', 'r < 40% = incomum');
select pg_temp.fila(array[0.50, 0.0]); truncate r; insert into r select tirar(1);
select pg_temp.assert((select j->'tiros'->0->>'raridade' || (j->'tiros'->0->>'novo') from r) = 'comumtrue', 'resto = comum, personagem novo');
select pg_temp.fila(array[0.50, 0.0]); truncate r; insert into r select tirar(1);
select pg_temp.assert((select (j->'tiros'->0->>'novo')::boolean = false and (j->'tiros'->0->>'fama')::int = 1 from r),
  'duplicata vira fama');
select pg_temp.assert((select ficha from wallets where user_id = auth.uid()) = 8, 'cada tiro gastou 1 ficha (14 - 6)');
select pg_temp.assert((select count(*) from ledger where user_id = auth.uid() and motivo = 'gacha') = 6, 'tiros no ledger');

-- Sem fichas --------------------------------------------------------------------
select pg_temp.assert(pg_temp.erro('select tirar(10)') = 'sem_fichas', 'tiro ×10 sem 10 fichas');
select pg_temp.assert(pg_temp.erro('select tirar(3)') = 'quantidade_invalida', 'só tiro de 1 ou de 10');

-- ×10 garante raro ou melhor ------------------------------------------------------
update wallets set ficha = 100 where user_id = auth.uid();
select pg_temp.fila(array[0.9,0, 0.9,0, 0.9,0, 0.9,0, 0.9,0, 0.9,0, 0.9,0, 0.9,0, 0.9,0, 0.9,0]);
truncate r; insert into r select tirar(10);
select pg_temp.assert((select count(*) from r, jsonb_array_elements(j->'tiros') t where t->>'raridade' = 'comum') = 9
  and (select j->'tiros'->9->>'raridade' from r) = 'raro', '×10 só de comuns: o 10º vira raro');

-- Pity de épico: 40º tiro sem épico ---------------------------------------------------
update gacha_estado set desde_epico = 39, desde_lendario = 39 where user_id = auth.uid();
select pg_temp.fila(array[0.9, 0.0]); truncate r; insert into r select tirar(1);
select pg_temp.assert((select j->'tiros'->0->>'raridade' from r) = 'epico', 'pity: 40º tiro é épico');

-- Pity de lendário: suave a partir do 90º, garantido no 120º ----------------------------
update gacha_estado set desde_epico = 0, desde_lendario = 89 where user_id = auth.uid();
select pg_temp.fila(array[0.05, 0.0]); truncate r; insert into r select tirar(1);
select pg_temp.assert((select j->'tiros'->0->>'raridade' from r) = 'lendario', '90º tiro: chance de lendário 5,5% (r = 5% acerta)');
update gacha_estado set desde_epico = 0, desde_lendario = 88 where user_id = auth.uid();
select pg_temp.fila(array[0.05, 0.0]); truncate r; insert into r select tirar(1);
select pg_temp.assert((select j->'tiros'->0->>'raridade' from r) <> 'lendario', '89º tiro: ainda 0,5% (r = 5% não acerta)');
update gacha_estado set desde_epico = 0, desde_lendario = 119 where user_id = auth.uid();
select pg_temp.fila(array[0.999, 0.0]); truncate r; insert into r select tirar(1);
select pg_temp.assert((select j->'tiros'->0->>'raridade' from r) = 'lendario', 'pity: 120º tiro é lendário');

-- Escalação ------------------------------------------------------------------------
delete from bando_jogador where user_id = auth.uid();
insert into bando_jogador (user_id, personagem_id) select auth.uid(), id from personagens;
select escalar('ze_pivete', 'golpe');
select pg_temp.assert((select malicia from profiles where id = auth.uid()) = 5
  and (atributos_totais(auth.uid())->>'malicia')::int = 10, 'Zé Pivete escalado soma Malícia 5 (5 + 5)');
select escalar('mao_leve', 'golpe'); select escalar('tonho_olheiro', 'golpe');
select escalar('cleitinho_grau', 'golpe'); select escalar('marquinho_bombado', 'golpe');
select pg_temp.assert(pg_temp.erro($$select escalar('dona_neide', 'golpe')$$) = 'bando_cheio', 'no máximo 5 no golpe');
select pg_temp.assert(pg_temp.erro($$select escalar('dona_cida', 'gerente', 'banca')$$) = 'negocio_nao_tem', 'gerente só de negócio que tem');
select pg_temp.assert(pg_temp.erro($$select escalar('ze_pivete', 'auto', 'roubar_velhinha')$$) = 'sem_maestria', 'auto-golpe pede maestria');
select pg_temp.assert(pg_temp.erro($$select escalar('ninguem', 'golpe')$$) = 'personagem_nao_tem', 'personagem que não tem');
select pg_temp.assert(pg_temp.erro($$select escalar('ze_pivete', 'praia')$$) = 'lugar_invalido', 'lugar inventado');

-- Requisito com o bando: Pix pede Lábia 15 e Hacker 5; Hacker do Pix tem 16/8.
select escalar('marquinho_bombado', 'nenhum'); select escalar('cleitinho_grau', 'nenhum');
select escalar('dona_neide', 'golpe'); select escalar('hacker_do_pix', 'golpe');
update profiles set nivel = 5, disposicao = 100, disposicao_em = now() where id = auth.uid();
select pg_temp.fila(array[0.0, 0.0, 0.99]);
truncate r; insert into r select fazer_golpe('golpe_pix');
select pg_temp.assert((select (j->>'sucesso')::boolean from r), 'bando libera o Pix (Lábia 1 + 3 + 5 + 8 = 17, Hacker 1 + 1 + 16 = 18)');
select pg_temp.assert((select (j->>'grana')::int from r) = 300, 'Hacker do Pix: recompensa em dobro (150 × 2)');

-- Habilidade +chance (Zé Pivete +5% e Tonho +3% no tier 1) — poder 5 + 5 + 8 + 3 = 21 contra D 3 → 95% teto
select pg_temp.fila(array[0.0, 0.0, 0.99]);
truncate r; insert into r select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select (j->'etapas'->0->>'chance')::numeric from r) = 0.95, 'chance limitada a 95% mesmo com bônus');

-- Fuga com vantagem (Kelly Motoca): falhou a fuga, rola de novo
select escalar('tonho_olheiro', 'nenhum'); select escalar('kelly_motoca', 'golpe');
update profiles set nivel = 8, volante = 15, forca = 10, disposicao = 100, disposicao_em = now() where id = auth.uid();
select pg_temp.fila(array[0.0, 0.99, 0.0, 0.0, 0.99]); -- etapa 1 ok, fuga falha, 2ª chance ok, valor, sem ficha
truncate r; insert into r select fazer_golpe('roubar_carro');
select pg_temp.assert((select (j->>'sucesso')::boolean from r), 'fuga com vantagem: segunda chance salvou');

-- Cadeia −50% (Doutor Habeas)
select escalar('kelly_motoca', 'nenhum'); select escalar('doutor_habeas', 'golpe');
update profiles set calor = 0, calor_em = now(), liquidado_em = now() where id = auth.uid();
select pg_temp.fila(array[0.99]);
select fazer_golpe('roubar_velhinha');
select pg_temp.assert((select preso_ate - now() from profiles where id = auth.uid()) = interval '2 minutes 30 seconds',
  'Doutor Habeas: cadeia de 5 min vira 2,5');
update profiles set preso_ate = null where id = auth.uid();

-- Gerentes -----------------------------------------------------------------------
update wallets set suja = 1e6 where user_id = auth.uid();
select subir_negocio('gatonet', 10);
select escalar('nerd_gatonet', 'gerente', 'gatonet');
-- Gatonet nível 10 = 0,5 GS/s; Nerd tem Hacker 12 → ×1,12; habilidade +40% → ×1,4
select pg_temp.assert(round(taxa_negocio(auth.uid(), 'gatonet'), 4) = round(0.5 * 1.12 * 1.4, 4), 'gerente: atributo e habilidade multiplicam a produção');
update profiles set liquidado_em = now() - interval '1 hour', calor_em = now() - interval '1 hour', batida_em = now() - interval '30 minutes'
  where id = auth.uid();
select sincronizar();
select pg_temp.assert((select cofre from negocios_jogador where user_id = auth.uid()) = 0.5 * 1.12 * 1.4 * 3600, 'cofre cresce com o gerente');
select escalar('tiao_desmanche', 'gerente', 'gatonet');
select pg_temp.assert((select gerente_de from bando_jogador where user_id = auth.uid() and personagem_id = 'nerd_gatonet') is null,
  'novo gerente tira o antigo da vaga');
select pg_temp.assert((select escalado from bando_jogador where user_id = auth.uid() and personagem_id = 'tiao_desmanche') = false,
  'um lugar por vez');

-- Gerente que esfria (Cabo Arrego): calor do negócio cai pela metade
select escalar('cabo_arrego', 'gerente', 'gatonet');
select pg_temp.assert(calor_negocio(auth.uid(), 'gatonet') = 0.25, 'Cabo Arrego: negócio esquenta 0,25/h em vez de 0,5');

-- Auto-golpe -------------------------------------------------------------------------
update negocios_jogador set cofre = 0 where user_id = auth.uid();
insert into golpes_jogador (user_id, golpe_id, sucessos, tentativas) values (auth.uid(), 'roubar_velhinha', 10, 10)
  on conflict (user_id, golpe_id) do update set sucessos = 10;
select escalar('ze_pivete', 'auto', 'roubar_velhinha');
-- Malícia 5 + Zé 5 = 10 contra D 3 → 95%; 1 golpe a cada 15 min (5 × 3); 50% de 30 de média
select pg_temp.assert(round(taxa_auto(auth.uid(), 'ze_pivete', 'roubar_velhinha') * 3600, 4) = round(4 * 0.95 * 15, 4),
  'auto-golpe rende 4 golpes/h × 95% × 15 GS = 57 GS/h');
update profiles set liquidado_em = now() - interval '1 hour', calor_em = now() - interval '1 hour', batida_em = now() - interval '30 minutes'
  where id = auth.uid();
select sincronizar();
select pg_temp.assert((select round(auto_cofre) from bando_jogador where user_id = auth.uid() and personagem_id = 'ze_pivete') = 57,
  '1 h de auto-golpe = 57 GS');
truncate r; insert into r select coletar();
select pg_temp.assert((select (j->'por_negocio'->>'auto_golpes')::numeric from r) between 56 and 57,
  'coletar inclui o auto-golpe (arredonda para baixo, como os negócios)');
select pg_temp.assert(pg_temp.erro($$select escalar('mao_leve', 'auto', 'golpe_pix')$$) = 'sem_maestria', 'cada golpe pede a sua maestria');

-- Permissões -----------------------------------------------------------------------
select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.bando_jogador set fama = 99$$), 'jogador não mexe no bando');
select pg_temp.assert(pg_temp.recusado('authenticated', $$insert into public.bando_jogador (user_id, personagem_id) values (auth.uid(), 'brabo_do_morro')$$),
  'jogador não se dá personagem');
select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.gacha_estado set desde_lendario = 119$$), 'jogador não mexe no pity');
select pg_temp.assert(pg_temp.recusado('authenticated', $$update public.raridades set chance = 0.9 where id = 'lendario'$$), 'jogador não mexe nas taxas');
select pg_temp.assert(pg_temp.recusado('anon', 'select public.tirar(1)'), 'visitante não tira');
select pg_temp.assert(not pg_temp.recusado('authenticated', 'select public.tirar(1)'), 'jogador logado tira');

rollback;
