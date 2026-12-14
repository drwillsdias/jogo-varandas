-- Jogo Condomínio em Dia: tabelas, regras de acesso e fotos.
-- Cole tudo no SQL Editor do Supabase e clique em Run. Pode rodar de novo sem problema.

create table if not exists public.scores (
  id uuid primary key default auth.uid() references auth.users on delete cascade,
  mes text not null,
  dados jsonb not null default '{}'::jsonb check (octet_length(dados::text) < 20000),
  atualizado timestamptz not null default now()
);
create index if not exists scores_mes on public.scores (mes);

create table if not exists public.aprov (
  id uuid primary key,
  mes text not null,
  dados jsonb not null default '{}'::jsonb
);

create table if not exists public.admins (
  id uuid primary key references auth.users on delete cascade
);

alter table public.scores enable row level security;
alter table public.aprov  enable row level security;
alter table public.admins enable row level security;

create or replace function public.sou_admin() returns boolean
language sql stable security definer set search_path = public as
$$ select exists (select 1 from public.admins where id = auth.uid()) $$;

grant select on public.scores, public.aprov to anon, authenticated;
grant insert, update on public.scores, public.aprov to authenticated;
grant execute on function public.sou_admin() to anon, authenticated;

drop policy if exists "ranking visivel" on public.scores;
drop policy if exists "cada um grava o seu" on public.scores;
drop policy if exists "cada um atualiza o seu" on public.scores;
create policy "ranking visivel" on public.scores for select to anon, authenticated using (true);
create policy "cada um grava o seu" on public.scores for insert to authenticated with check (id = auth.uid());
create policy "cada um atualiza o seu" on public.scores for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

drop policy if exists "aprovacoes visiveis" on public.aprov;
drop policy if exists "sindico aprova" on public.aprov;
drop policy if exists "sindico altera" on public.aprov;
create policy "aprovacoes visiveis" on public.aprov for select to anon, authenticated using (true);
create policy "sindico aprova" on public.aprov for insert to authenticated with check (public.sou_admin());
create policy "sindico altera" on public.aprov for update to authenticated using (public.sou_admin()) with check (public.sou_admin());

-- Fotos das missões: até 3 MB, só imagens, cada morador grava na própria pasta.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('fotos', 'fotos', true, 3145728, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

drop policy if exists "morador envia foto" on storage.objects;
create policy "morador envia foto" on storage.objects for insert to authenticated
with check (bucket_id = 'fotos' and (storage.foldername(name))[1] = auth.uid()::text);

-- PASSO FINAL (depois de criar seu usuário em Authentication > Users > Add user):
-- troque o e-mail abaixo pelo seu e rode só esta linha.
-- insert into public.admins (id) select id from auth.users where email = 'seu-email@exemplo.com' on conflict do nothing;
