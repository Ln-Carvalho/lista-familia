-- Rodar uma vez no SQL Editor do Supabase.
create table if not exists public.itens (
  id text primary key, de text not null, dados jsonb not null, em bigint not null
);
alter table public.itens enable row level security;
revoke all on table public.itens from anon, authenticated;
grant select, insert, update on table public.itens to authenticated;
-- Só o usuário único da família lê e grava, mesmo que alguém crie outra conta.
drop policy if exists familia on public.itens;
create policy familia on public.itens for all to authenticated
  using ((select auth.jwt() ->> 'email') = 'familia@example.com')
  with check ((select auth.jwt() ->> 'email') = 'familia@example.com');
