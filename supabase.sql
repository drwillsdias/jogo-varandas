-- Jogo Condomínio em Dia: tabelas, regras de acesso e fotos.
-- Tudo usa o prefixo varandas_ para conviver com outros jogos no mesmo projeto.
-- Cole tudo no SQL Editor do Supabase e clique em Run. Pode rodar de novo sem problema.

create table if not exists public.varandas_scores (
  id uuid primary key default auth.uid() references auth.users on delete cascade,
  mes text not null,
  dados jsonb not null default '{}'::jsonb check (octet_length(dados::text) < 20000),
  atualizado timestamptz not null default now()
);
create index if not exists varandas_scores_mes on public.varandas_scores (mes);

create table if not exists public.varandas_aprov (
  id uuid primary key,
  mes text not null,
  dados jsonb not null default '{}'::jsonb
);

create table if not exists public.varandas_admins (
  id uuid primary key references auth.users on delete cascade
);

alter table public.varandas_scores enable row level security;
alter table public.varandas_aprov  enable row level security;
alter table public.varandas_admins enable row level security;

create or replace function public.varandas_sou_admin() returns boolean
language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.varandas_admins where id = auth.uid()) $$;

grant select on public.varandas_scores, public.varandas_aprov to anon, authenticated;
grant insert, update on public.varandas_scores, public.varandas_aprov to authenticated;
grant execute on function public.varandas_sou_admin() to anon, authenticated;

drop policy if exists "varandas: ranking visivel" on public.varandas_scores;
drop policy if exists "varandas: cada um grava o seu" on public.varandas_scores;
drop policy if exists "varandas: cada um atualiza o seu" on public.varandas_scores;
create policy "varandas: ranking visivel" on public.varandas_scores for select to anon, authenticated using (true);
create policy "varandas: cada um grava o seu" on public.varandas_scores for insert to authenticated with check (id = auth.uid());
create policy "varandas: cada um atualiza o seu" on public.varandas_scores for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "varandas: aprovacoes visiveis" on public.varandas_aprov;
drop policy if exists "varandas: sindico aprova" on public.varandas_aprov;
drop policy if exists "varandas: sindico altera" on public.varandas_aprov;
create policy "varandas: aprovacoes visiveis" on public.varandas_aprov for select to anon, authenticated using (true);
create policy "varandas: sindico aprova" on public.varandas_aprov for insert to authenticated with check (public.varandas_sou_admin());
create policy "varandas: sindico altera" on public.varandas_aprov for update to authenticated using (public.varandas_sou_admin()) with check (public.varandas_sou_admin());

-- Fotos das missões: até 3 MB, só imagens, cada morador grava na própria pasta.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('varandas-fotos', 'varandas-fotos', true, 3145728, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

drop policy if exists "varandas: morador envia foto" on storage.objects;
create policy "varandas: morador envia foto" on storage.objects for insert to authenticated
with check (bucket_id = 'varandas-fotos' and (storage.foldername(name))[1] = auth.uid()::text);

-- PASSO FINAL (depois de criar seu usuário em Authentication > Users > Add user):
-- troque o e-mail abaixo pelo seu e rode só esta linha.
-- insert into public.varandas_admins (id) select id from auth.users where email = 'seu-email@exemplo.com' on conflict do nothing;
