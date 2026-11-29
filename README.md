# Pomo

![Pomo pendant une session FOCUS](docs/screenshot.png)

Un minuteur pomodoro pour Omarchy : un grand nom, un grand chrono, un anneau
qui se vide. Quand une session se termine, un carillon sonne, une notification
s'affiche et la fenêtre se remplit de la couleur de la session suivante.

Tout reste en local, sans compte ni réseau.

## Raccourcis

| Touche  | Action                                          |
|---------|-------------------------------------------------|
| `Space` | Démarrer, mettre en pause, lancer la suite      |
| `R`     | Recommencer la session                          |
| `S`     | Passer à la session suivante                    |
| `1`–`9` | Choisir un preset                               |
| `,`     | Réglages                                        |
| `F`     | Plein écran                                     |
| `Esc`   | Fermer                                          |
| `?`     | Raccourcis                                      |
| `Q`     | Quitter                                         |

## Le cycle

Chaque preset de travail indique la pause qui le suit (FOCUS → PAUSE,
DEEP WORK → RESPIRE), et toutes les N sessions c'est la grande pause. Les
pauses peuvent démarrer seules, et le travail peut reprendre seul après une
pause. Les deux options se règlent séparément.

## Fichiers

| Fichier                          | Contenu                               |
|----------------------------------|---------------------------------------|
| `~/.config/pomo/config.json`     | Presets et réglages                   |
| `~/.local/share/pomo/history.json` | Sessions de travail terminées       |
| `~/.local/share/pomo/sounds/`    | `work-end.wav`, `break-end.wav` perso |

## Développement

```sh
bin/build     # build/pomo
bin/test      # tests hors écran
bin/install   # paquet Arch, visible dans le lanceur (Super + Space)
```
