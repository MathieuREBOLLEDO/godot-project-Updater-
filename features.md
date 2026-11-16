# Features

Registre des fonctionnalités de l'outil : une fiche par fonction, avec son
but, ses interactions et les documents qui la décrivent. Lu par Project Hub
(onglet Features), au même format que le mecaniques.md d'un jeu. Tenu à
jour par Claude quand il crée, change ou coupe une fonction.

Format d'une fiche (garder les noms de champs, une ligne chacun) :
- `type` : famille de la fonction (mise à jour, installation).
- `parent` : titre de la fiche qui la regroupe (facultatif).
- `statut` : à définir, à faire, en cours, à retravailler, fait ou coupé.
- `but` : à quoi elle sert, en une phrase.
- `relations` : une sous-ligne par interaction, « ce qu'on touche → effet ».
- `liens` : autres fiches liées, par leur titre.
- `tests` : noms des fichiers de test, « ; » entre deux (facultatif).
- `projets` : projets pour lesquels la fonction est propre, « ; » entre
  deux. Sans ce champ, la fonction est commune à tous les projets.

## Mettre le projet à jour
- type : mise à jour
- statut : fait
- but : récupérer la dernière version d'un projet d'un double-clic (UpdateProject.bat), sans jamais perdre le travail local.
- relations :
  - Dépôt absent → cloné depuis l'adresse retenue
  - Branches → avancées seulement en fast-forward
  - Branches distantes manquantes → ajoutées
  - Sous-module absent ou détaché → remis en place, sinon laissé
- tests : run_tests

## Fenêtre de suivi
- type : mise à jour
- parent : Mettre le projet à jour
- statut : fait
- but : montrer chaque étape et son résultat dans une petite fenêtre.

## Mise à jour de l'outil
- type : mise à jour
- statut : fait
- but : l'outil se met à jour lui-même depuis son dépôt avant de mettre le projet à jour.
- relations :
  - version.cfg → source et commit installés

## Installation dans les projets
- type : installation
- statut : fait
- but : copier l'outil dans un ou plusieurs projets, en gardant leur réglage.
- relations :
  - install.ps1 <projets> → scripts copiés, updater.cfg gardé, adresse lue dans l'origin du projet
- projets : ProjetGringo ; BatEmUp ; DungeonTactics ; RoguePinball ; SwapGun ; godot-videodrome
