-- Carnet de match : zones du terrain, détail des actions, dispositif adverse
-- À exécuter APRÈS 002_equipes_partagees.sql (Supabase > SQL Editor > Run).

-- Zone ou position de l'action : 1 à 9 = zone du terrain (3 x 3),
-- 1000 + x*100 + y = point précis (x et y de 0 à 99, l'équipe attaque vers la droite)
alter table public.events add column if not exists z smallint;
-- Détail : issue d'une frappe (but, arret, contre, dessus, cote, poteau), d'un centre (ok, ko),
-- ou identifiant du but pour une passe décisive
alter table public.events add column if not exists d text;
-- Informations du match : dispositif adverse en phase offensive / défensive, remarques
alter table public.matches add column if not exists extra jsonb not null default '{}'::jsonb;
