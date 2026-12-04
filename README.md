# Carnet de match

Application web pour noter et suivre les statistiques d'un match de football en direct :
composition, chrono, actions par joueur, remplacements, bilans collectif et individuel, export PDF et CSV.

Les données sont stockées dans **Supabase**, et chaque entraîneur se connecte avec son adresse e-mail.
L'application est hébergée gratuitement sur **GitHub Pages**. Elle garde aussi une copie sur l'appareil :
sans réseau au bord du terrain, tout continue de fonctionner et part en ligne dès le retour de la connexion.

## Fichiers

| Fichier | Rôle |
|---|---|
| `index.html` | L'application complète |
| `config.js` | Adresse et clé publique de votre projet Supabase (à remplir) |
| `supabase/schema.sql` | Tables de base à créer dans Supabase |
| `supabase/002_equipes_partagees.sql` | Équipes partagées entre plusieurs comptes (à exécuter ensuite) |
| `supabase/003_zones_details.sql` | Zones du terrain, issue des frappes et centres, dispositif adverse (à exécuter ensuite) |
| `manifest.webmanifest`, `sw.js`, `icons/` | Installation sur l'écran d'accueil et fonctionnement hors ligne |

## Mise en place (environ 15 minutes)

### 1. Créer le projet Supabase
1. Créez un compte sur [supabase.com](https://supabase.com), puis **New project**.
2. Choisissez une région en Europe (par exemple *West EU (Paris)*), un nom et un mot de passe de base de données. Gardez ce mot de passe pour vous, l'application n'en a pas besoin.
3. Attendez environ une minute que le projet soit prêt.

### 2. Créer les tables
1. Dans le menu de gauche : **SQL Editor**, puis **New query**.
2. Collez tout le contenu de `supabase/schema.sql`, puis cliquez sur **Run**.
3. Vous devez voir *Success*. Les tables `teams`, `players`, `matches` et `events` apparaissent dans **Table Editor**.
4. Recommencez avec le contenu de `supabase/002_equipes_partagees.sql` (table `team_members` et règles des équipes partagées), puis avec `supabase/003_zones_details.sql`.
5. Dans **Authentication**, puis **Sign In / Providers**, rubrique *User Signups*, désactivez **Confirm email** : un compte est alors utilisable dès sa création.

### 3. Relier l'application
1. **Project Settings** puis **API** (ou bouton **Connect**) : copiez la **Project URL** et la clé **anon public**.
2. Collez-les dans `config.js` à la place de `VOTRE-PROJET` et `VOTRE-CLE-ANON-PUBLIQUE`.
3. La clé *anon* peut être publique, c'est prévu ainsi : ce sont les règles du fichier SQL qui protègent les données.
   **Ne collez jamais la clé `service_role`.**

### 4. Mettre en ligne sur GitHub Pages
1. Créez un compte sur [github.com](https://github.com), puis un dépôt **public** nommé par exemple `carnet-de-match`.
2. Envoyez-y les fichiers de ce dossier : `index.html`, `config.js`, `README.md` et le dossier `supabase`.
3. Dans le dépôt : **Settings**, puis **Pages**. Dans *Branch*, choisissez `main` et `/ (root)`, puis **Save**.
4. Après une minute environ, l'adresse s'affiche, du type `https://votre-pseudo.github.io/carnet-de-match/`.

### 5. Autoriser cette adresse pour la connexion
1. Dans Supabase : **Authentication**, puis **URL Configuration**.
2. Dans **Site URL**, mettez l'adresse GitHub Pages. Ajoutez-la aussi dans **Redirect URLs**.
3. Sans cette étape, les liens reçus par e-mail (lien de connexion) renvoient vers une mauvaise adresse.

### 6. Utiliser l'application
Ouvrez l'adresse GitHub Pages sur la tablette ou le téléphone, puis touchez **Créer un compte**.
Ensuite, créez votre équipe, ou cherchez-la par son nom dans **Équipes** et demandez à la rejoindre.
Le créateur de l'équipe accepte les demandes dans l'onglet **Équipe**. Les membres acceptés voient et modifient l'effectif et les matchs.
Dans **Réglages**, le bouton **Charger des données d'exemple** permet de découvrir l'application.

## Ce que fait l'application
- **Match** : tableau de score (chrono, mi-temps), boutons But (buteur, passeur, minute), But adverse, Carton (jaune ou rouge, minute), remplacements. Tout est repris dans « Faits du match ».
- **Stats individuelles** : touchez un joueur sur le terrain, puis ses actions. « Statistiques à noter » permet de créer vos propres statistiques, d'en retirer, et de noter la zone du terrain (récupérations, pertes…).
- **Stats collectives** : frappes (cadrées : marquées, arrêtées, contrées ; hors cadre : au-dessus, à côté, barre ou poteau), centres et fautes placés d'un toucher sur le terrain ; sorties de balle (ressorties) pour les deux équipes ; dispositif adverse en phase offensive et défensive.
- **Bilans** : par match ou bilan global sur tous les matchs, cartes du terrain, export PDF et CSV. Chaque joueur a sa fiche (onglet Effectif ou Bilans).
- **Installer** : Réglages > Installer l'application (sur iPhone : Safari, Partager, « Sur l'écran d'accueil »).

## Bon à savoir
- **E-mails** : le plan gratuit de Supabase envoie peu d'e-mails par heure (lien magique). Pour un usage à plusieurs, branchez votre propre service d'envoi dans *Authentication > Emails > SMTP Settings*.
- **Mise en veille** : un projet Supabase gratuit sans activité pendant une semaine est mis en pause. On le relance d'un clic depuis le tableau de bord.
- **Sauvegarde** : *Réglages > Sauvegarder (fichier JSON)* télécharge une copie complète de vos données.
