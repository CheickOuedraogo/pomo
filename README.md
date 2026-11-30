<p align="center"><img src="pkgbuild/pomo.svg" width="96" alt="Logo de Pomo"></p>

# Pomo

![Pomo pendant une session FOCUS](docs/screenshot.png)

Un minuteur pomodoro pour Omarchy : un grand nom, un grand chrono, un anneau
qui se vide. Quand une session se termine, un carillon sonne, une notification
s'affiche et la fenêtre se remplit de la couleur de la session suivante.

Tout reste en local, sans compte ni réseau.

## Installation

Sur Arch Linux ou Omarchy (x86_64), télécharger le paquet `.pkg.tar.zst` de la
[dernière version](https://github.com/CheickOuedraogo/pomo/releases/latest),
puis l'installer :

```sh
sudo pacman -U pomo-*-x86_64.pkg.tar.zst
```

Pour compiler depuis les sources, voir [Développement](#développement).

## Raccourcis

| Touche  | Action                                          |
|---------|-------------------------------------------------|
| `Space` | Démarrer, mettre en pause, lancer la suite      |
| `R`     | Recommencer l'étape en cours                    |
| `S`     | Passer à l'étape suivante                       |
| `1`–`9` | Choisir une routine                             |
| `H`     | Historique                                      |
| `,`     | Réglages                                        |
| `F`     | Plein écran                                     |
| `Esc`   | Fermer                                          |
| `?`     | Raccourcis                                      |
| `Q`     | Quitter                                         |

## Routines

Une routine, c'est un cycle complet : une durée de travail, une pause, une
grande pause et un nombre de sessions. Avec FOCUS (25 / 5 / 15, ×4) :

travail 1 → pause → travail 2 → pause → travail 3 → pause → travail 4 → grande pause

La frise en bas de la fenêtre montre ce cycle, chaque bloc aussi large que sa
durée. Le menu de la routine (ou `1`–`9`) en change, et les réglages (`,`) les
modifient. Les pauses peuvent démarrer seules, et le travail peut reprendre
seul après une pause.

## Historique

`H` ouvre les 7 derniers jours en barres, puis chaque session de travail
terminée des 30 derniers jours, avec ses heures de début et de fin.

## Fichiers

| Fichier                          | Contenu                               |
|----------------------------------|---------------------------------------|
| `~/.config/pomo/config.json`     | Routines et réglages                  |
| `~/.local/share/pomo/history.json` | Sessions de travail terminées       |
| `~/.local/share/pomo/sounds/`    | `work-end.wav`, `break-end.wav` perso |

## Développement

```sh
bin/build     # build/pomo
bin/test      # tests hors écran
bin/install   # paquet Arch, visible dans le lanceur (Super + Space)
```
