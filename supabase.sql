-- Jogo Condomínio em Dia: contas (apartamento + apelido + senha), pontos, fotos e painel do síndico.
-- Tudo usa o prefixo varandas_ e não mexe no login (Authentication) do projeto.
-- Cole tudo no SQL Editor do Supabase e clique em Run. Pode rodar de novo sem perder dados.

create extension if not exists pgcrypto with schema extensions;

create table if not exists public.varandas_jogadores (
  id uuid primary key default gen_random_uuid(),
  apto text not null check (char_length(apto) between 1 and 10),
  apelido text not null check (char_length(apelido) between 1 and 18),
  senha text not null,
  status text not null default 'pendente' check (status in ('pendente', 'ok', 'no')),
  admin boolean not null default false,
  falhas int not null default 0,
  bloqueado_ate timestamptz,
  criado timestamptz not null default now()
);
-- Chave única: o mesmo apelido não se repete no mesmo apartamento.
create unique index if not exists varandas_jogadores_chave on public.varandas_jogadores (upper(apto), lower(apelido));

create table if not exists public.varandas_sessoes (
  token uuid primary key default gen_random_uuid(),
  jogador uuid not null references public.varandas_jogadores on delete cascade,
  criado timestamptz not null default now()
);

create table if not exists public.varandas_pontos (
  jogador uuid not null references public.varandas_jogadores on delete cascade,
  mes text not null,
  dados jsonb not null default '{}'::jsonb check (octet_length(dados::text) < 20000),
  atualizado timestamptz not null default now(),
  primary key (jogador, mes)
);

create table if not exists public.varandas_fotos (
  id uuid primary key default gen_random_uuid(),
  jogador uuid not null references public.varandas_jogadores on delete cascade,
  mes text not null,
  missao text not null check (char_length(missao) <= 20),
  dia text not null check (char_length(dia) <= 10),
  img text not null check (char_length(img) < 600000),
  status text not null default 'pendente' check (status in ('pendente', 'ok', 'no')),
  pts int not null default 0 check (pts between 0 and 100),
  criado timestamptz not null default now()
);
create index if not exists varandas_fotos_mes on public.varandas_fotos (mes, status);

-- Ninguém acessa as tabelas direto: só pelas funções abaixo.
alter table public.varandas_jogadores enable row level security;
alter table public.varandas_sessoes enable row level security;
alter table public.varandas_pontos enable row level security;
alter table public.varandas_fotos enable row level security;
revoke all on public.varandas_jogadores, public.varandas_sessoes, public.varandas_pontos, public.varandas_fotos from anon, authenticated;

-- Sessão -> jogador (uso interno).
create or replace function public.varandas_quem(p_token uuid) returns public.varandas_jogadores
language plpgsql stable security definer set search_path = public as
$$ declare j public.varandas_jogadores;
begin
  select g.* into j from public.varandas_sessoes s join public.varandas_jogadores g on g.id = s.jogador where s.token = p_token;
  if j.id is null then raise exception 'sessao'; end if;
  return j;
end $$;

create or replace function public.varandas_admin(p_token uuid) returns public.varandas_jogadores
language plpgsql stable security definer set search_path = public as
$$ declare j public.varandas_jogadores := public.varandas_quem(p_token);
begin
  if not j.admin then raise exception 'sem_permissao'; end if;
  return j;
end $$;

create or replace function public.varandas_cadastrar(p_apto text, p_apelido text, p_senha text) returns uuid
language plpgsql security definer set search_path = public, extensions as
$$ declare j uuid; t uuid;
begin
  p_apto := upper(btrim(p_apto)); p_apelido := btrim(p_apelido);
  if p_apto !~ '\d' or char_length(p_apto) > 10 then raise exception 'apto_invalido'; end if;
  if char_length(p_apelido) not between 1 and 18 then raise exception 'apelido_invalido'; end if;
  if char_length(coalesce(p_senha, '')) < 4 then raise exception 'senha_curta'; end if;
  begin
    insert into public.varandas_jogadores (apto, apelido, senha)
    values (p_apto, p_apelido, crypt(p_senha, gen_salt('bf'))) returning id into j;
  exception when unique_violation then raise exception 'ja_existe';
  end;
  insert into public.varandas_sessoes (jogador) values (j) returning token into t;
  return t;
end $$;

create or replace function public.varandas_entrar(p_apto text, p_apelido text, p_senha text) returns uuid
language plpgsql security definer set search_path = public, extensions as
$$ declare g public.varandas_jogadores; t uuid;
begin
  select * into g from public.varandas_jogadores
   where upper(apto) = upper(btrim(p_apto)) and lower(apelido) = lower(btrim(p_apelido));
  if g.id is null then raise exception 'senha'; end if;
  if g.bloqueado_ate > now() then raise exception 'bloqueado'; end if;
  if g.senha <> crypt(coalesce(p_senha, ''), g.senha) then
    update public.varandas_jogadores
       set falhas = case when falhas >= 7 then 0 else falhas + 1 end,
           bloqueado_ate = case when falhas >= 7 then now() + interval '15 minutes' else bloqueado_ate end
     where id = g.id;
    return null;
  end if;
  update public.varandas_jogadores set falhas = 0, bloqueado_ate = null where id = g.id;
  insert into public.varandas_sessoes (jogador) values (g.id) returning token into t;
  return t;
end $$;

create or replace function public.varandas_sair(p_token uuid) returns void
language sql security definer set search_path = public as
$$ delete from public.varandas_sessoes where token = p_token $$;

-- Meus dados do mês: conta, pontos e envios de fotos (sem as imagens).
create or replace function public.varandas_eu(p_token uuid, p_mes text) returns jsonb
language plpgsql stable security definer set search_path = public as
$$ declare j public.varandas_jogadores := public.varandas_quem(p_token);
begin
  return jsonb_build_object(
    'id', j.id, 'apto', j.apto, 'apelido', j.apelido, 'status', j.status, 'admin', j.admin,
    'dados', (select dados from public.varandas_pontos where jogador = j.id and mes = p_mes),
    'envios', coalesce((select jsonb_agg(jsonb_build_object('id', id, 'missao', missao, 'dia', dia, 'status', status, 'pts', pts) order by criado)
                        from public.varandas_fotos where jogador = j.id and mes = p_mes), '[]'::jsonb));
end $$;

create or replace function public.varandas_salvar(p_token uuid, p_mes text, p_dados jsonb) returns void
language plpgsql security definer set search_path = public as
$$ declare j public.varandas_jogadores := public.varandas_quem(p_token);
begin
  insert into public.varandas_pontos (jogador, mes, dados, atualizado) values (j.id, p_mes, p_dados, now())
  on conflict (jogador, mes) do update set dados = excluded.dados, atualizado = now();
end $$;

-- Ranking público: média por apartamento, contando só os moradores confirmados que pontuaram no mês.
drop function if exists public.varandas_ranking(text);
create function public.varandas_ranking(p_mes text)
returns table (apto text, apelidos text, jogadores bigint, jogo int, quiz int, missoes int, total int)
language sql stable security definer set search_path = public as
$$ with t as (
     select g.apto, g.apelido,
            coalesce((p.dados ->> 'jogo')::int, 0) as jogo,
            coalesce((p.dados ->> 'quiz')::int, 0) as quiz,
            coalesce((select sum(f.pts) from public.varandas_fotos f
                      where f.jogador = g.id and f.mes = p_mes and f.status = 'ok'), 0)::int as missoes
     from public.varandas_jogadores g
     left join public.varandas_pontos p on p.jogador = g.id and p.mes = p_mes
     where g.status = 'ok')
   select apto, string_agg(apelido, ', ' order by apelido), count(*),
          round(avg(jogo))::int, round(avg(quiz))::int, round(avg(missoes))::int, round(avg(jogo + quiz + missoes))::int
   from t where jogo + quiz + missoes > 0
   group by apto $$;

create or replace function public.varandas_enviar_foto(p_token uuid, p_mes text, p_missao text, p_dia text, p_img text) returns uuid
language plpgsql security definer set search_path = public as
$$ declare j public.varandas_jogadores := public.varandas_quem(p_token); i uuid;
begin
  if p_img !~ '^data:image/(jpeg|png|webp);base64,' then raise exception 'imagem_invalida'; end if;
  if (select count(*) from public.varandas_fotos where jogador = j.id and dia = p_dia) >= 3
     or exists (select 1 from public.varandas_fotos where jogador = j.id and dia = p_dia and missao = p_missao)
  then raise exception 'limite'; end if;
  insert into public.varandas_fotos (jogador, mes, missao, dia, img) values (j.id, p_mes, p_missao, p_dia, p_img) returning id into i;
  return i;
end $$;

create or replace function public.varandas_foto(p_token uuid, p_id uuid) returns text
language plpgsql stable security definer set search_path = public as
$$ declare j public.varandas_jogadores := public.varandas_quem(p_token);
begin
  return (select img from public.varandas_fotos where id = p_id and (jogador = j.id or j.admin));
end $$;

-- Painel do síndico.
create or replace function public.varandas_admin_jogadores(p_token uuid)
returns table (id uuid, apto text, apelido text, status text, admin boolean, criado timestamptz)
language plpgsql stable security definer set search_path = public as
$$ begin
  perform public.varandas_admin(p_token);
  return query select g.id, g.apto, g.apelido, g.status, g.admin, g.criado from public.varandas_jogadores g order by g.criado desc;
end $$;

create or replace function public.varandas_admin_status(p_token uuid, p_id uuid, p_status text) returns void
language plpgsql security definer set search_path = public as
$$ begin
  perform public.varandas_admin(p_token);
  if p_status not in ('pendente', 'ok', 'no') then raise exception 'status_invalido'; end if;
  update public.varandas_jogadores set status = p_status where id = p_id;
end $$;

create or replace function public.varandas_admin_senha(p_token uuid, p_id uuid, p_nova text) returns void
language plpgsql security definer set search_path = public, extensions as
$$ begin
  perform public.varandas_admin(p_token);
  if char_length(coalesce(p_nova, '')) < 4 then raise exception 'senha_curta'; end if;
  update public.varandas_jogadores set senha = crypt(p_nova, gen_salt('bf')), falhas = 0, bloqueado_ate = null where id = p_id;
  delete from public.varandas_sessoes where jogador = p_id;
end $$;

create or replace function public.varandas_admin_fotos(p_token uuid)
returns table (id uuid, apto text, apelido text, missao text, dia text, status text)
language plpgsql stable security definer set search_path = public as
$$ begin
  perform public.varandas_admin(p_token);
  return query select f.id, g.apto, g.apelido, f.missao, f.dia, f.status
    from public.varandas_fotos f join public.varandas_jogadores g on g.id = f.jogador
    where f.status = 'pendente' order by f.criado;
end $$;

create or replace function public.varandas_admin_aprovar(p_token uuid, p_id uuid, p_status text, p_pts int) returns void
language plpgsql security definer set search_path = public as
$$ begin
  perform public.varandas_admin(p_token);
  if p_status not in ('ok', 'no') then raise exception 'status_invalido'; end if;
  update public.varandas_fotos set status = p_status, pts = case when p_status = 'ok' then least(greatest(p_pts, 0), 100) else 0 end
   where id = p_id;
end $$;

-- Só as funções públicas podem ser chamadas pelo site.
revoke execute on function public.varandas_quem(uuid), public.varandas_admin(uuid) from public, anon, authenticated;
revoke execute on function
  public.varandas_cadastrar(text, text, text), public.varandas_entrar(text, text, text), public.varandas_sair(uuid),
  public.varandas_eu(uuid, text), public.varandas_salvar(uuid, text, jsonb), public.varandas_ranking(text),
  public.varandas_enviar_foto(uuid, text, text, text, text), public.varandas_foto(uuid, uuid),
  public.varandas_admin_jogadores(uuid), public.varandas_admin_status(uuid, uuid, text), public.varandas_admin_senha(uuid, uuid, text),
  public.varandas_admin_fotos(uuid), public.varandas_admin_aprovar(uuid, uuid, text, int)
from public;
grant execute on function
  public.varandas_cadastrar(text, text, text), public.varandas_entrar(text, text, text), public.varandas_sair(uuid),
  public.varandas_eu(uuid, text), public.varandas_salvar(uuid, text, jsonb), public.varandas_ranking(text),
  public.varandas_enviar_foto(uuid, text, text, text, text), public.varandas_foto(uuid, uuid),
  public.varandas_admin_jogadores(uuid), public.varandas_admin_status(uuid, uuid, text), public.varandas_admin_senha(uuid, uuid, text),
  public.varandas_admin_fotos(uuid), public.varandas_admin_aprovar(uuid, uuid, text, int)
to anon, authenticated;

-- PASSO FINAL: crie sua conta no jogo (apartamento + apelido + senha) e rode esta linha
-- com os seus dados, sem o "--" do início. Ela te torna síndico e já confirma seu apartamento.
-- update public.varandas_jogadores set admin = true, status = 'ok' where upper(apto) = '302' and lower(apelido) = 'william';
