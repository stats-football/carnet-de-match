-- Carnet de match : équipes partagées entre plusieurs utilisateurs
-- À exécuter APRÈS schema.sql (Supabase > SQL Editor > Run).
-- Principe : chaque équipe a un créateur (role 'owner'). Les autres utilisateurs trouvent l'équipe
-- par son nom, envoient une demande (status 'pending') et le créateur l'accepte (status 'approved').
-- Tous les membres acceptés lisent et modifient les joueurs, matchs et actions de l'équipe.

create table if not exists public.team_members (
  team_id    text not null references public.teams(id) on delete cascade,
  user_id    uuid not null default auth.uid() references auth.users(id) on delete cascade,
  email      text,                                   -- rempli automatiquement
  team_name  text,                                   -- rempli automatiquement (visible même en attente)
  role       text not null default 'member' check (role in ('owner','member')),
  status     text not null default 'pending' check (status in ('pending','approved')),
  created_at timestamptz not null default now(),
  primary key (team_id, user_id)
);
create index if not exists team_members_user_idx on public.team_members(user_id);
grant select, insert, update, delete on public.team_members to authenticated;
alter table public.team_members enable row level security;

-- Les actions portent l'équipe, pour des règles simples et rapides
alter table public.events add column if not exists team_id text references public.teams(id) on delete cascade;
update public.events e set team_id = m.team_id from public.matches m where m.id = e.match_id and e.team_id is null;
create index if not exists events_team_idx on public.events(team_id);

-- Fonctions d'aide (security definer : évitent la récursion des règles sur team_members)
create or replace function public.is_team_member(t text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.team_members
                 where team_id = t and user_id = (select auth.uid()) and status = 'approved');
$$;
create or replace function public.is_team_owner(t text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.team_members
                 where team_id = t and user_id = (select auth.uid()) and status = 'approved' and role = 'owner');
$$;
revoke execute on function public.is_team_member(text) from public, anon;
revoke execute on function public.is_team_owner(text)  from public, anon;
grant  execute on function public.is_team_member(text) to authenticated;
grant  execute on function public.is_team_owner(text)  to authenticated;

-- Le créateur devient automatiquement membre « owner » de l'équipe qu'il crée
create or replace function public.add_team_owner() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.team_members (team_id, user_id, email, team_name, role, status)
  values (new.id, new.owner, (select email from auth.users where id = new.owner), new.name, 'owner', 'approved')
  on conflict (team_id, user_id) do update set role = 'owner', status = 'approved';
  return new;
end $$;
drop trigger if exists teams_add_owner on public.teams;
create trigger teams_add_owner after insert on public.teams
  for each row execute function public.add_team_owner();

-- E-mail et nom d'équipe remplis côté serveur à chaque demande (impossible à falsifier)
create or replace function public.fill_member_info() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.email := (select email from auth.users where id = new.user_id);
  new.team_name := (select name from public.teams where id = new.team_id);
  return new;
end $$;
drop trigger if exists team_members_fill on public.team_members;
create trigger team_members_fill before insert on public.team_members
  for each row execute function public.fill_member_info();

-- Garder le nom d'équipe à jour chez les membres quand l'équipe est renommée
create or replace function public.sync_team_name() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  if new.name is distinct from old.name then
    update public.team_members set team_name = new.name where team_id = new.id;
  end if;
  return new;
end $$;
drop trigger if exists teams_sync_name on public.teams;
create trigger teams_sync_name after update on public.teams
  for each row execute function public.sync_team_name();

-- Recherche d'équipes par nom : renvoie seulement l'identifiant, le nom et le nombre de membres
create or replace function public.search_teams(q text)
returns table (id text, name text, members int)
language sql stable security definer set search_path = '' as $$
  select t.id, t.name,
         (select count(*)::int from public.team_members m where m.team_id = t.id and m.status = 'approved')
  from public.teams t
  where length(trim(q)) >= 2 and t.name ilike '%' || trim(q) || '%'
  order by t.name
  limit 20;
$$;
revoke execute on function public.search_teams(text) from public, anon;
grant  execute on function public.search_teams(text) to authenticated;

-- Équipes existantes : leur créateur en devient owner
insert into public.team_members (team_id, user_id, role, status)
select id, owner, 'owner', 'approved' from public.teams
on conflict (team_id, user_id) do nothing;

-- Nouvelles règles RLS
drop policy if exists "teams_owner"   on public.teams;
drop policy if exists "players_owner" on public.players;
drop policy if exists "matches_owner" on public.matches;
drop policy if exists "events_owner"  on public.events;
drop policy if exists "teams_select"  on public.teams;
drop policy if exists "teams_insert"  on public.teams;
drop policy if exists "teams_update"  on public.teams;
drop policy if exists "teams_delete"  on public.teams;

create policy "teams_select" on public.teams for select to authenticated
  using (public.is_team_member(id) or owner = (select auth.uid()));
create policy "teams_insert" on public.teams for insert to authenticated
  with check (owner = (select auth.uid()));
create policy "teams_update" on public.teams for update to authenticated
  using (public.is_team_member(id)) with check (public.is_team_member(id));
create policy "teams_delete" on public.teams for delete to authenticated
  using (public.is_team_owner(id));

do $$
declare t text;
begin
  foreach t in array array['players','matches','events'] loop
    execute format('drop policy if exists "%1$s_team" on public.%1$I', t);
    execute format(
      'create policy "%1$s_team" on public.%1$I for all to authenticated
         using (public.is_team_member(team_id)) with check (public.is_team_member(team_id))', t);
  end loop;
end $$;

drop policy if exists "members_select" on public.team_members;
drop policy if exists "members_insert" on public.team_members;
drop policy if exists "members_update" on public.team_members;
drop policy if exists "members_delete" on public.team_members;
-- Voir : sa propre demande, ou les membres des équipes dont on fait partie
create policy "members_select" on public.team_members for select to authenticated
  using (user_id = (select auth.uid()) or public.is_team_member(team_id));
-- Demander à rejoindre : uniquement pour soi, en attente, comme simple membre
create policy "members_insert" on public.team_members for insert to authenticated
  with check (user_id = (select auth.uid()) and status = 'pending' and role = 'member');
-- Accepter une demande : réservé au créateur de l'équipe
create policy "members_update" on public.team_members for update to authenticated
  using (public.is_team_owner(team_id)) with check (public.is_team_owner(team_id));
-- Refuser / retirer un membre (créateur) ou quitter l'équipe (soi-même)
create policy "members_delete" on public.team_members for delete to authenticated
  using (public.is_team_owner(team_id) or (user_id = (select auth.uid()) and role <> 'owner'));
