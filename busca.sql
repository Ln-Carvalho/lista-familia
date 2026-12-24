-- Busca de precos ao vivo (Serper / Google Shopping). A chave fica no Vault com o nome serper.
create extension if not exists http with schema extensions;
create table if not exists public.buscas (chave text primary key, dados jsonb not null, em timestamptz not null default now());
alter table public.buscas enable row level security;
revoke all on table public.buscas from anon, authenticated;
create or replace function public.buscar_precos(termo text, pais text)
returns jsonb language plpgsql security definer set search_path = '' as $$
declare k text; c text; t text; r extensions.http_response; d jsonb;
begin
  if (auth.jwt() ->> 'email') is distinct from 'familia@example.com' then raise exception 'sem acesso'; end if;
  if pais not in ('br','hk') then raise exception 'pais invalido'; end if;
  t := left(trim(lower(termo)), 100);
  if length(t) < 2 then return '[]'::jsonb; end if;
  k := pais || '|' || t;
  select b.dados into d from public.buscas b where b.chave = k and b.em > now() - interval '7 days';
  if found then return d; end if;
  select s.decrypted_secret into c from vault.decrypted_secrets s where s.name = 'serper' limit 1;
  if c is null then raise exception 'falta a chave serper'; end if;
  perform extensions.http_set_curlopt('CURLOPT_TIMEOUT_MS', '7000');
  r := extensions.http(row('POST', 'https://google.serper.dev/shopping',
    array[extensions.http_header('X-API-KEY', trim(c))], 'application/json',
    jsonb_build_object('q', t, 'gl', pais, 'hl', case pais when 'br' then 'pt-br' else 'en' end, 'num', 20)::text)::extensions.http_request);
  if r.status <> 200 then raise exception 'busca falhou %', r.status; end if;
  select coalesce(jsonb_agg(jsonb_build_object('t', left(x->>'title',140), 'l', left(x->>'source',60), 'p', x->>'price',
    'u', x->>'link', 'i', case when length(x->>'imageUrl') < 600 then x->>'imageUrl' end)), '[]'::jsonb) into d
    from (select e.x from jsonb_array_elements(coalesce(r.content::jsonb -> 'shopping', '[]'::jsonb)) as e(x) limit 20) s;
  insert into public.buscas(chave, dados) values (k, d) on conflict (chave) do update set dados = excluded.dados, em = now();
  return d;
end $$;
revoke all on function public.buscar_precos(text, text) from public, anon;
grant execute on function public.buscar_precos(text, text) to authenticated;
