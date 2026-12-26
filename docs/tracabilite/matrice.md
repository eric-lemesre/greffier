# Matrice de traçabilité

<!-- GÉNÉRÉ par tools/matrice.sh — ne pas éditer à la main (R8). -->

Vue de synthèse, informative : elle n'ajoute aucun contrôle à `task trace` (OpenFastTrace) ni à `task ci` (`tools/classification.sh`) et ne peut jamais faire échouer une porte. Section 1 : chaque exigence des spécifications, avec ses couvertures RÉELLEMENT trouvées par balayage du dépôt (pas seulement les `Needs:` déclarés). Section 2 : son inverse, les fichiers d'outillage sans aucune trace de traçabilité — une liste de revue, pas un verdict.

## 1. Exigences → couvertures

### spec/02-exigences/01-ancrage.md

#### `req~citation-ancree~2`

- Niveau normatif : DOIT
- Needs: dsn, impl, utest
- Couvertures réelles (7) :
  - `impl` — src/banc.rs:10
  - `utest` — src/banc.rs:254
  - `impl` — src/recherche.rs:18
  - `utest` — src/recherche.rs:764
  - `utest` — src/recherche.rs:783
  - `utest` — src/recherche.rs:802
  - `utest` — src/recherche.rs:822

#### `req~textes-authentiques-versionnes~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, utest, itest
- Couvertures réelles (6) :
  - `impl` — src/couche.rs:13
  - `utest` — src/couche.rs:285
  - `utest` — src/couche.rs:317
  - `utest` — src/couche.rs:349
  - `impl` — src/recherche.rs:19
  - `utest` — src/recherche.rs:840

#### `req~capture-des-sources-officielles~2`

- Niveau normatif : DOIT
- Needs: dsn, impl, utest, itest
- Couvertures réelles (8) :
  - `utest` — src/couche.rs:407
  - `impl` — src/judilibre.rs:125
  - `utest` — src/judilibre.rs:197
  - `utest` — src/judilibre.rs:210
  - `utest` — src/judilibre.rs:220
  - `impl` — src/legifrance.rs:90
  - `utest` — src/legifrance.rs:377
  - `utest` — src/legifrance.rs:456

#### `req~detection-des-versions~1`

- Niveau normatif : DOIT
- Needs: impl, utest, itest
- Couvertures réelles (4) :
  - `impl` — src/versions.rs:8
  - `utest` — src/versions.rs:66
  - `utest` — src/versions.rs:78
  - `utest` — src/versions.rs:85

#### `req~chaine-de-verification-du-moteur~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, utest
- Couvertures réelles (5) :
  - `impl` — .github/workflows/release.yml:7
  - `impl` — tools/bootstrap.d/50-rust.sh:2
  - `impl` — tools/rust.sh:2
  - `utest` — tools/spdx-test.sh:2
  - `impl` — tools/spdx.sh:2

#### `req~moteur-separe-du-savoir~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, utest, itest
- Couvertures réelles (5) :
  - `impl` — src/verifier.rs:17
  - `utest` — src/verifier.rs:678
  - `utest` — src/verifier.rs:687
  - `utest` — src/verifier.rs:706
  - `utest` — src/verifier.rs:723

#### `req~peremption-par-version~1`

- Niveau normatif : DOIT
- Needs: impl, utest
- Couvertures réelles : — À COUVRIR

#### `req~cloisonnement-du-savoir~1`

- Niveau normatif : DOIT
- Needs: impl, utest
- Couvertures réelles : — À COUVRIR

### spec/02-exigences/02-interfaces.md

#### `req~source-de-chaque-element~1`

- Niveau normatif : DOIT
- Needs: impl, utest
- Couvertures réelles (3) :
  - `impl` — src/recherche.rs:20
  - `utest` — src/recherche.rs:856
  - `utest` — src/recherche.rs:882

#### `req~outils-mcp~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, utest, itest
- Couvertures réelles (5) :
  - `impl` — src/mcp.rs:11
  - `impl` — src/service.rs:13
  - `utest` — src/service.rs:474
  - `utest` — src/service.rs:488
  - `utest` — src/service.rs:511

#### `req~api-http~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, itest
- Couvertures réelles (2) :
  - `impl` — src/http.rs:33
  - `impl` — src/service.rs:14

#### `req~acces-http-protege~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, utest, itest
- Couvertures réelles (3) :
  - `impl` — src/http.rs:34
  - `utest` — src/http.rs:585
  - `utest` — src/http.rs:602

#### `req~savoirs-multiples~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, utest, itest
- Couvertures réelles (5) :
  - `impl` — src/configuration.rs:38
  - `utest` — src/configuration.rs:462
  - `utest` — src/configuration.rs:474
  - `impl` — src/http.rs:36
  - `utest` — src/http.rs:611

#### `req~jetons-a-portee~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, utest, itest
- Couvertures réelles (5) :
  - `impl` — src/configuration.rs:37
  - `utest` — src/configuration.rs:485
  - `utest` — src/configuration.rs:520
  - `utest` — src/configuration.rs:543
  - `impl` — src/http.rs:37

### spec/02-exigences/03-distribution.md

#### `req~paquets-natifs~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, itest
- Couvertures réelles (6) :
  - `impl` — .github/workflows/paquets.yml:8
  - `itest` — .github/workflows/paquets.yml:94
  - `itest` — .github/workflows/paquets.yml:115
  - `itest` — .github/workflows/paquets.yml:167
  - `itest` — .github/workflows/paquets.yml:216
  - `impl` — .github/workflows/release.yml:8

#### `req~installation-sans-dependance~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, itest
- Couvertures réelles (2) :
  - `impl` — .github/workflows/paquets.yml:9
  - `itest` — .github/workflows/paquets.yml:74

#### `req~service-systeme-desactive~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, itest
- Couvertures réelles (3) :
  - `itest` — .github/workflows/paquets.yml:95
  - `itest` — .github/workflows/paquets.yml:116
  - `impl` — src/main.rs:141

### spec/02-exigences/04-exploitation.md

#### `req~configuration-environnement-et-fichier~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, utest, itest
- Couvertures réelles (7) :
  - `impl` — src/configuration.rs:36
  - `utest` — src/configuration.rs:427
  - `utest` — src/configuration.rs:435
  - `utest` — src/configuration.rs:456
  - `impl` — src/main.rs:16
  - `impl` — src/piste.rs:92
  - `utest` — src/piste.rs:281

#### `req~journal-du-service~2`

- Niveau normatif : DOIT
- Needs: dsn, impl, itest
- Couvertures réelles (2) :
  - `impl` — src/http.rs:39
  - `impl` — src/main.rs:13

#### `req~journal-en-fichier~1`

- Niveau normatif : DOIT
- Needs: dsn, impl, utest, itest
- Couvertures réelles (11) :
  - `impl` — src/journal.rs:11
  - `utest` — src/journal.rs:220
  - `utest` — src/journal.rs:229
  - `utest` — src/journal.rs:238
  - `utest` — src/journal.rs:248
  - `utest` — src/journal.rs:261
  - `utest` — src/journal.rs:270
  - `utest` — src/journal.rs:277
  - `utest` — src/journal.rs:293
  - `utest` — src/journal.rs:306
  - `impl` — src/main.rs:15

### Bilan (couvertures réelles)

18/20 exigence(s) testable(s) couverte(s) par au moins une trace réelle (90.0 %) — 2 à couvrir.

## 2. L'inverse — outillage sans exigence

Fichiers d'outillage (`tools/`, hooks git, gabarits de forge) qui ne portent AUCUN tag de traçabilité (`->req~…`). **Avertissement honnête** : l'absence de tag ne prouve PAS l'absence d'exigence — un fichier peut très bien servir une exigence couverte ailleurs. Cette liste est une liste DE REVUE, pas un verdict. `examples/` et `templates/` en sont exclus (spécification propre, ou identifiants d'exemple seulement — même exclusion qu'OpenFastTrace, `tools/oft.sh`).

### `.githooks` (2)

- `.githooks/commit-msg`
- `.githooks/pre-commit`

### `.github` (2)

- `.github/PULL_REQUEST_TEMPLATE.md`
- `.github/dependabot.yml`

### `.github/ISSUE_TEMPLATE` (4)

- `.github/ISSUE_TEMPLATE/amelioration.yml`
- `.github/ISSUE_TEMPLATE/anomalie.yml`
- `.github/ISSUE_TEMPLATE/config.yml`
- `.github/ISSUE_TEMPLATE/question-ouverte.yml`

### `.github/workflows` (2)

- `.github/workflows/ci.yml`
- `.github/workflows/security.yml`

### `tools` (55)

- `tools/adr-new.sh`
- `tools/audit.sh`
- `tools/automatismes-test.sh`
- `tools/badges.sh`
- `tools/bootstrap-test.sh`
- `tools/bootstrap.sh`
- `tools/bump.sh`
- `tools/checks-test.sh`
- `tools/checks.sh`
- `tools/ci-test.sh`
- `tools/ci.sh`
- `tools/classification.sh`
- `tools/clean-test.sh`
- `tools/clean.sh`
- `tools/derive-test.sh`
- `tools/derive.sh`
- `tools/donnees-test.sh`
- `tools/donnees.sh`
- `tools/gabarit-test.sh`
- `tools/gabarit.sh`
- `tools/gabarit.txt`
- `tools/hygiene-compilation-test.sh`
- `tools/hygiene-compilation.sh`
- `tools/install-git.ps1`
- `tools/install-git.sh`
- `tools/issues.sh`
- `tools/journalisation-test.sh`
- `tools/journalisation.sh`
- `tools/journaux-revisions-editoriales.txt`
- `tools/journaux.sh`
- `tools/lexique.sh`
- `tools/liens-test.sh`
- `tools/liens.sh`
- `tools/locale-test.sh`
- `tools/logrotate-test.sh`
- `tools/logrotate.sh`
- `tools/oft-doublons-test.sh`
- `tools/oft-test.sh`
- `tools/oft.sh`
- `tools/paralleles-test.sh`
- `tools/paralleles.sh`
- `tools/perimetre-test.sh`
- `tools/perimetre.sh`
- `tools/rattachement-herites.txt`
- `tools/rattachement-test.sh`
- `tools/releves.sh`
- `tools/revues.sh`
- `tools/rust-kit-test.sh`
- `tools/secrets-test.sh`
- `tools/secrets.sh`
- `tools/setup-test.sh`
- `tools/setup.sh`
- `tools/socle-test.sh`
- `tools/statuts-test.sh`
- `tools/todo.sh`

### `tools/bootstrap.d` (2)

- `tools/bootstrap.d/10-curl.sh`
- `tools/bootstrap.d/20-java.sh`

### `tools/hooks` (2)

- `tools/hooks/commit-msg.sh`
- `tools/hooks/pre-commit.sh`

**Total : 69/80 fichier(s) d'outillage sans trace de traçabilité.**

