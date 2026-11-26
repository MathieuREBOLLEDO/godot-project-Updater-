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

## Alerte outils pas à jour
- type : mise à jour
- statut : fait
- but : dire dans Godot, sans bloquer, qu'un add-on n'est pas sur la version attendue par le projet sur GitHub (outil publié pas encore récupéré), avec un bouton pour le mettre à jour.
- relations :
  - Ouverture de l'éditeur, retour au premier plan → updater.ps1 -Check en arrière-plan (fetch, rien de modifié)
  - Add-on en retard ou absent → bouton orange « Tools out of date (n) » dans la barre d'outils, avertissement dans la sortie
  - Add-on sur une branche à lui (outil en cours de travail) → jamais signalé
  - Bouton « Update add-ons » → UpdateProject.bat addons dans sa propre fenêtre
  - updater.cfg → tools_check (false : coupé), tools_check_recheck_seconds, language
  - install.ps1, mise à jour de l'outil → plugin addons/tools_check copié et activé dans project.godot
- liens : Mettre les add-ons à jour ; Installation dans les projets
- tests : run_tests

## Mettre les add-ons à jour
- type : mise à jour
- parent : Mettre le projet à jour
- statut : fait
- but : mettre seulement les add-ons sur les commits que le projet attend sur GitHub, sans toucher aux fichiers ni aux branches du projet.
- relations :
  - UpdateProject.bat addons (ou updater.ps1 -AddonsOnly) → fetch, puis chaque sous-module en retard ou absent mis sur le commit attendu
  - Add-on sur une branche ou avec des changements locaux qui gênent → laissé tel quel, signalé
- liens : Alerte outils pas à jour
- tests : run_tests
