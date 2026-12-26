# 18. Répercussion du gabarit

Comment une correction faite dans alm-forge arrive dans les projets.
Décision : ADR-0024 du gabarit.

## Dans un projet

`tools/gabarit.txt` liste les fichiers repris du gabarit :

- `=` : copie identique. **Ne pas la modifier ici** : corriger dans alm-forge,
  puis aligner. Seules les lignes de trace (étiquette de couverture,
  « Exigence servie : … »), en tête de fichier, appartiennent au projet.
- `~` : copie adaptée, avec la raison de l'adaptation.
- `-` : fichier du gabarit que le projet ne reprend pas (`*` : tout ce qui
  n'est pas déclaré).

La porte `sh tools/gabarit.sh` refuse une copie `=` modifiée. Si l'adaptation
est voulue, remplacer dans le manifeste `=` par `~` et l'empreinte par la
raison ; la version, elle, ne change pas.

## Depuis alm-forge

1. Corriger ici, fusionner.
2. `sh tools/aligner.sh etat` : les écarts de chaque projet.
3. `sh tools/aligner.sh preparer` : une branche `chore/aligner-gabarit` par
   projet en retard, dans un worktree à part, sans commit.
4. Dans chaque projet : relire, jouer sa porte complète, traiter les nouveaux
   constats, committer selon ses règles, fusionner, retirer le worktree.

| Écart annoncé | Que faire |
| --- | --- |
| à jour possible | rien : `preparer` reprend la nouvelle version |
| à relire | `preparer` a fusionné la correction dans la copie adaptée : relire |
| nouveau | `preparer` l'a ajouté ; si le projet n'en veut pas, le retirer et le déclarer `-` |
| conflit | reporter à la main, puis mettre la version du manifeste à jour |
| modifié sur place | porter la retouche dans alm-forge, ou déclarer la copie adaptée |
| traces hors en-tête | reporter à la main : la place des lignes de trace ne se devine pas |
| retiré du gabarit, absent du projet | retirer la ligne du manifeste |
| version d'origine inconnue | reporter à la main ; l'historique du gabarit n'a plus ce contenu |

La version à inscrire après un report à la main est celle que donne, dans
alm-forge, `git rev-parse origin/main:<chemin>`.

La liste des projets vit sur le poste, dans `~/.config/alm-forge/avals` : une
ligne par projet, `<référence git> <dossier>`. Pour ne reprendre que certains fichiers
dans un dossier de travail : `sh tools/aligner.sh aligner <dossier> <chemin>…`.

## Inscrire un projet

L'instanciation dresse le manifeste. Pour un projet antérieur, ou qui n'a
repris que quelques fichiers :

```sh
sh tools/aligner.sh inscrire <dossier>            # tous les fichiers communs
sh tools/aligner.sh inscrire <dossier> <chemin>…  # ceux-là seulement
```

Puis ajouter `sh tools/gabarit.sh` à la porte du projet, et préciser la raison
des copies adaptées.
