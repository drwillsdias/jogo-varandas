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

-- O Supabase dá permissão total por padrão; tiramos e damos só o necessário.
revoke all on public.varandas_scores, public.varandas_aprov, public.varandas_admins from anon, authenticated;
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

-- Moradores: cada conta (e-mail) informa o apartamento; o síndico confirma.
create table if not exists public.varandas_moradores (
  id uuid primary key default auth.uid() references auth.users on delete cascade,
  apto text not null check (char_length(apto) between 1 and 10),
  nick text not null default '' check (char_length(nick) <= 18),
  status text not null default 'pendente' check (status in ('pendente', 'ok', 'no')),
  criado timestamptz not null default now()
);
alter table public.varandas_moradores enable row level security;
revoke all on public.varandas_moradores from anon, authenticated;
grant select on public.varandas_moradores to anon, authenticated;
-- O morador só mexe em apartamento e apelido; o status quem muda é o síndico.
grant insert (id, apto, nick), update (id, apto, nick) on public.varandas_moradores to authenticated;

drop policy if exists "varandas: moradores visiveis" on public.varandas_moradores;
drop policy if exists "varandas: morador se cadastra" on public.varandas_moradores;
drop policy if exists "varandas: morador corrige o seu" on public.varandas_moradores;
create policy "varandas: moradores visiveis" on public.varandas_moradores for select to anon, authenticated using (true);
create policy "varandas: morador se cadastra" on public.varandas_moradores for insert to authenticated with check (id = auth.uid());
create policy "varandas: morador corrige o seu" on public.varandas_moradores for update to authenticated using (id = auth.uid()) with check (id = auth.uid());

-- Trocou de apartamento: volta a aguardar a confirmação do síndico.
create or replace function public.varandas_reavaliar() returns trigger language plpgsql as
$$ begin
  if new.apto is distinct from old.apto then new.status := 'pendente'; end if;
  return new;
end $$;
drop trigger if exists varandas_reavaliar on public.varandas_moradores;
create trigger varandas_reavaliar before update on public.varandas_moradores
for each row execute function public.varandas_reavaliar();

-- Lista para o síndico, com o e-mail de cada conta.
create or replace function public.varandas_moradores_admin()
returns table (id uuid, apto text, nick text, status text, email text, criado timestamptz)
language sql stable security definer set search_path = public as
$$ select m.id, m.apto, m.nick, m.status, u.email::text, m.criado
   from public.varandas_moradores m join auth.users u on u.id = m.id
   where public.varandas_sou_admin()
   order by m.criado desc $$;

create or replace function public.varandas_definir_status(p_id uuid, p_status text) returns void
language plpgsql security definer set search_path = public as
$$ begin
  if not public.varandas_sou_admin() then raise exception 'sem permissão'; end if;
  if p_status not in ('pendente', 'ok', 'no') then raise exception 'status inválido'; end if;
  update public.varandas_moradores set status = p_status where id = p_id;
end $$;

revoke execute on function public.varandas_moradores_admin(), public.varandas_definir_status(uuid, text) from public, anon;
grant execute on function public.varandas_moradores_admin(), public.varandas_definir_status(uuid, text) to authenticated;

-- Contas criadas pelo jogo do condomínio não ganham perfil no Simulador da faculdade.
drop trigger if exists ao_criar_usuario on auth.users;
create trigger ao_criar_usuario after insert on auth.users
for each row when (coalesce(new.raw_user_meta_data ->> 'app', '') <> 'varandas')
execute function public.ao_criar_usuario();

-- Fotos das missões: até 3 MB, só imagens, cada morador grava na própria pasta.
insert into storage.buckets (id, name, public, file_size_limit, allowed_mime_types)
values ('varandas-fotos', 'varandas-fotos', true, 3145728, array['image/jpeg','image/png','image/webp'])
on conflict (id) do nothing;

drop policy if exists "varandas: morador envia foto" on storage.objects;
create policy "varandas: morador envia foto" on storage.objects for insert to authenticated
with check (bucket_id = 'varandas-fotos' and (storage.foldername(name))[1] = auth.uid()::text);

-- PASSO FINAL: entre uma vez no jogo com o seu e-mail (recebendo o código),
-- depois troque o e-mail abaixo pelo seu e rode só esta linha.
-- insert into public.varandas_admins (id) select id from auth.users where email = 'seu-email@exemplo.com' on conflict do nothing;
