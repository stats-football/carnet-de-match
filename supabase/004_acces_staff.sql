-- Carnet de match : identité des membres et niveaux d'accès
-- À exécuter APRÈS 003_zones_details.sql (Supabase > SQL Editor > Run).
-- Chaque demande indique le prénom, le nom et la fonction (Entraîneur, Entraîneur adjoint, Dirigeant).
-- Le créateur accepte la demande avec l'accès « staff » (tout) ou « membre » (saisir les stats, voir les bilans).

alter table public.team_members
  add column if not exists prenom   text,
  add column if not exists nom      text,
  add column if not exists fonction text,
  add column if not exists phone    text,
  add column if not exists acces    text not null default 'membre';

do $$ begin
  alter table public.team_members add constraint team_members_fonction_chk
    check (fonction is null or fonction in ('Entraîneur','Entraîneur adjoint','Dirigeant'));
exception when duplicate_object then null; end $$;
do $$ begin
  alter table public.team_members add constraint team_members_acces_chk check (acces in ('staff','membre'));
exception when duplicate_object then null; end $$;

-- Les membres déjà acceptés gardent l'accès complet qu'ils avaient
update public.team_members set acces = 'staff' where role = 'owner' or status = 'approved';

-- Staff = créateur ou membre accepté avec l'accès staff
create or replace function public.is_team_staff(t text) returns boolean
language sql stable security definer set search_path = '' as $$
  select exists (select 1 from public.team_members
                 where team_id = t and user_id = (select auth.uid()) and status = 'approved'
                   and (role = 'owner' or acces = 'staff'));
$$;
revoke execute on function public.is_team_staff(text) from public, anon;
grant  execute on function public.is_team_staff(text) to authenticated;

-- À chaque demande : e-mail, téléphone et nom d'équipe remplis côté serveur ;
-- l'accès est imposé (staff pour le créateur, membre pour une demande) : impossible à falsifier
create or replace function public.fill_member_info() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  new.email     := (select email from auth.users where id = new.user_id);
  new.phone     := (select phone from auth.users where id = new.user_id);
  new.team_name := (select name from public.teams where id = new.team_id);
  new.acces     := case when new.role = 'owner' then 'staff' else 'membre' end;
  return new;
end $$;

-- Le créateur : prénom et nom repris de son compte
create or replace function public.add_team_owner() returns trigger
language plpgsql security definer set search_path = '' as $$
begin
  insert into public.team_members (team_id, user_id, email, team_name, role, status, prenom, nom)
  values (new.id, new.owner, (select email from auth.users where id = new.owner), new.name, 'owner', 'approved',
          (select raw_user_meta_data->>'prenom' from auth.users where id = new.owner),
          (select raw_user_meta_data->>'nom'    from auth.users where id = new.owner))
  on conflict (team_id, user_id) do update set role = 'owner', status = 'approved', acces = 'staff';
  return new;
end $$;

-- Règles : l'équipe et l'effectif sont modifiables par le staff ; les matchs sont créés et supprimés
-- par le staff, mis à jour par tous les membres (chrono, faits du match) ; les actions par tous les membres.
drop policy if exists "teams_update" on public.teams;
create policy "teams_update" on public.teams for update to authenticated
  using (public.is_team_staff(id)) with check (public.is_team_staff(id));

drop policy if exists "players_team"   on public.players;
drop policy if exists "players_select" on public.players;
drop policy if exists "players_write"  on public.players;
create policy "players_select" on public.players for select to authenticated using (public.is_team_member(team_id));
create policy "players_write"  on public.players for all    to authenticated
  using (public.is_team_staff(team_id)) with check (public.is_team_staff(team_id));

drop policy if exists "matches_team"   on public.matches;
drop policy if exists "matches_select" on public.matches;
drop policy if exists "matches_update" on public.matches;
drop policy if exists "matches_insert" on public.matches;
drop policy if exists "matches_delete" on public.matches;
create policy "matches_select" on public.matches for select to authenticated using (public.is_team_member(team_id));
create policy "matches_update" on public.matches for update to authenticated
  using (public.is_team_member(team_id)) with check (public.is_team_member(team_id));
create policy "matches_insert" on public.matches for insert to authenticated with check (public.is_team_staff(team_id));
create policy "matches_delete" on public.matches for delete to authenticated using (public.is_team_staff(team_id));
