-- Defesa em profundidade: além da RLS (que só tem políticas de SELECT), tira
-- dos papéis da API qualquer permissão de escrita nas tabelas de jogo.
-- No Supabase, o padrão é conceder ALL em tabelas novas a anon/authenticated;
-- sem isto, uma política de escrita criada por engano já abriria a carteira.
-- Escrita só por funções SECURITY DEFINER (rodam como o dono das tabelas).

revoke all on table public.profiles, public.wallets, public.ledger from anon, authenticated;
revoke all on sequence public.ledger_id_seq from anon, authenticated;

-- Leitura continua passando pela RLS: perfis visíveis a logados, carteira e
-- extrato só do dono. Visitante (anon) não lê nada.
grant select on table public.profiles, public.wallets, public.ledger to authenticated;
