-- Carnet de match : schéma Supabase
-- À coller dans Supabase > SQL Editor > New query, puis « Run ».
-- Chaque ligne appartient à l'utilisateur connecté (colonne owner) :
-- les règles RLS ci-dessous font que chacun ne voit et ne modifie que ses propres données.

create table if not exists public.teams (
  id         text primary key,
  owner      uuid not null default auth.uid() references auth.users(id) on delete cascade,
  name       text not null default 'Mon équipe',
  stats      jsonb not null default '{}'::jsonb,   -- statistiques activées
  half       int  not null default 45,             -- durée d'une mi-temps (min)
  cur_match  text,                                 -- match ouvert en dernier
  updated_at timestamptz not null default now()
);

create table if not exists public.players (
  id         text primary key,
  owner      uuid not null default auth.uid() references auth.users(id) on delete cascade,
  team_id    text not null references public.teams(id) on delete cascade,
  name       text not null,
  num        int,
  pos        text not null default 'M' check (pos in ('G','D','M','A')),
  foot       text not null default 'Droit',
  updated_at timestamptz not null default now()
);

create table if not exists public.matches (
  id         text primary key,
  owner      uuid not null default auth.uid() references auth.users(id) on delete cascade,
  team_id    text not null references public.teams(id) on delete cascade,
  date       date not null default current_date,
  opp        text not null,
  home       boolean not null default true,
  formation  text not null default '4-4-2',
  lineup     jsonb not null default '[]'::jsonb,   -- id joueur par poste
  start_xi   jsonb,                                -- onze de départ (figé au 1er remplacement)
  subs       jsonb not null default '[]'::jsonb,   -- remplacements {t,h,out,in}
  clock      jsonb not null default '{"half":1,"acc":[0,0],"run":null}'::jsonb,
  done       boolean not null default false,
  updated_at timestamptz not null default now()
);

create table if not exists public.events (
  id         text primary key,
  owner      uuid not null default auth.uid() references auth.users(id) on delete cascade,
  match_id   text not null references public.matches(id) on delete cascade,
  player_id  text,                                 -- null pour un but adverse
  k          text not null,                        -- code de la statistique (passOk, tirC, but…)
  t          int  not null default 0,              -- temps de match en secondes
  h          int  not null default 1,              -- mi-temps
  created_at timestamptz not null default now()
);

create index if not exists players_team_idx  on public.players(team_id);
create index if not exists matches_team_idx  on public.matches(team_id);
create index if not exists events_match_idx  on public.events(match_id);
create index if not exists teams_owner_idx   on public.teams(owner);
create index if not exists players_owner_idx on public.players(owner);
create index if not exists matches_owner_idx on public.matches(owner);
create index if not exists events_owner_idx  on public.events(owner);

-- Accès à l'API pour les utilisateurs connectés (les règles RLS filtrent ensuite les lignes)
grant select, insert, update, delete on public.teams, public.players, public.matches, public.events to authenticated;

-- Sécurité : Row Level Security
alter table public.teams   enable row level security;
alter table public.players enable row level security;
alter table public.matches enable row level security;
alter table public.events  enable row level security;

do $$
declare t text;
begin
  foreach t in array array['teams','players','matches','events'] loop
    execute format('drop policy if exists "%1$s_owner" on public.%1$I', t);
    execute format(
      'create policy "%1$s_owner" on public.%1$I for all to authenticated
         using (owner = (select auth.uid())) with check (owner = (select auth.uid()))', t);
  end loop;
end $$;
