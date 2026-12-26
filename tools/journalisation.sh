#!/bin/sh
# Exigence servie : req~journal-du-service~2 — porte reprise du gabarit alm-forge (ADR-0022 du gabarit, ADR-0007).
# Porte de journalisation des projets Rust (méthode, ch. 17). Elle constate
# les cinq règles du journal qu'un outil peut juger sans compiler ; les
# autres (corrélation, niveaux, journald, absence de contenu métier) relèvent
# de la revue et des tests du projet.
#
#   A. Une bibliothèque n'installe jamais l'abonné du journal
#      (`set_global_default`, `.init()` d'un abonné `tracing_subscriber`,
#      `env_logger::init`) : seul le binaire le fait — une crate embarquée
#      ne confisque pas le journal de son hôte.
#   B. Tout `#[instrument]` porte `skip_all` : par défaut il enregistre
#      TOUS les arguments par leur Debug, et une fonction qui reçoit un
#      jeton le fait fuir dans le journal.
#   C. Aucun type qui dérive `Debug` ne porte un secret en `String` nue
#      (champ ou nouveau type dont le nom évoque un jeton, un mot de passe,
#      un secret, une clé, une adresse de base), ni en `&str`, ni sous un
#      conteneur qui le montre (`Option`, `Vec`, `Box`…) : le secret vit dans
#      un type qui masque sa valeur.
#   D. Une bibliothèque n'écrit pas de diagnostic par `println!`,
#      `eprintln!`, `print!`, `eprint!` ou `dbg!` : elle émet par le journal.
#   E. Un événement du journal (`trace!` à `error!`) n'enregistre pas une
#      erreur par son Debug (`?error`, `?err`, `?e`, `?cause`, ou un champ
#      `error = ?…`), ni dans le texte du message (`{e:?}`, ou `{:?}` et son
#      argument) : le Debug d'une erreur de base ou de décodage cite les
#      valeurs en cause. L'erreur s'enregistre par son affichage (`%error`),
#      réduit au besoin à ce qui ne porte aucun contenu.
#
# Périmètre : les fichiers `src/**/*.rs` de chaque paquet du dépôt (manifeste
# portant `[package]`). Une « bibliothèque » est un paquet qui a un
# `src/lib.rs`, hors `src/main.rs` et `src/bin/` ; un paquet sans `lib.rs`
# est un binaire, libre de ses modules. Les commentaires et le contenu des
# chaînes ne comptent pas, ni l'élément placé sous un `#[cfg(test)]` — lui
# seul : la lecture reprend après lui.
#
# Limites assumées : la porte lit le texte, elle ne connaît ni les types ni
# les macros du projet. Un secret mal nommé, un alias, un `Debug` écrit à la
# main ou un conteneur inconnu lui échappent ; une donnée personnelle ou une
# valeur saisie aussi. Passer la porte ne prouve pas l'absence de fuite : les
# tests du projet le font (méthode, ch. 17, règle 8).
#
# Dérogation : un commentaire `journal: admis — <raison>` sur la ligne ou la
# ligne qui la précède (sur la première ligne de l'attribut pour B). La
# raison est obligatoire : sans elle, la dérogation ne compte pas.
#
# Les mots qui désignent un secret (règle C) se règlent par la variable
# JOURNAL_MOTS_SECRETS (alternative de motifs, en minuscules) ; les noms
# entiers qui en contiennent un sans rien cacher, par JOURNAL_NOMS_ANODINS.
#
# Sans manifeste Cargo à la racine, la porte n'a rien à juger et le dit.
#
#   sh tools/journalisation.sh
#
# POSIX sh strict ; find, grep, awk.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
cd "${ROOT}"

if [ ! -f Cargo.toml ]; then
    echo "journalisation : aucun manifeste Cargo à la racine, rien à vérifier."
    exit 0
fi

MOTS="${JOURNAL_MOTS_SECRETS:-jeton|token|password|passwd|mot_de_passe|motdepasse|secret|api_key|apikey|cle_api|private_key|cle_privee|database_url|db_url|connection_string|chaine_connexion}"
ANODINS="${JOURNAL_NOMS_ANODINS:-token_type|type_token|type_jeton|type_de_jeton}"

# Paquets : manifestes qui déclarent [package]. Dans un dépôt git, seuls les
# fichiers SUIVIS comptent : un worktree d'agent rangé sous un dossier caché,
# des artefacts ou des dépendances vendues ne sont pas le code du dépôt
# (constaté à la mise en place : 23 constats en double venus d'un worktree
# sous .claude/). Hors git, recherche par find, dossiers cachés exclus.
# Chaque commande est rendue non bloquante (porte muette sinon).
lister() {  # $1 : motif de nom de fichier
    if git rev-parse --is-inside-work-tree >/dev/null 2>&1; then
        git ls-files -- "$1" "*/$1" 2>/dev/null || true
    else
        find . -name "$1" -not -path '*/.*' -not -path '*/target/*' -not -path '*/vendor/*' \
            -not -path '*/node_modules/*' 2>/dev/null | sed 's|^\./||' || true
    fi
}
paquets="$(lister Cargo.toml | while read -r m; do
               grep -q '^\[package\]' "$m" 2>/dev/null && dirname "$m"
           done | sort -u)"
sources="$(lister '*.rs' | sort -u)"

fail=0
examines=0
IFS='
'
set -f
for p in ${paquets}; do
    if [ "${p}" = "." ]; then s="src" ; else s="${p}/src" ; fi
    [ -d "${s}" ] || continue
    lib=0
    [ -f "${s}/lib.rs" ] && lib=1
    for f in $(printf '%s\n' "${sources}" | grep -F "${s}/" | awk -v s="${s}/" 'index($0, s) == 1'); do
        [ -f "${f}" ] || continue
        examines=$((examines + 1))
        case "${f}" in
            "${s}/main.rs"|"${s}/bin/"*) estlib=0 ;;
            *) estlib="${lib}" ;;
        esac
        constats="$(awk -v estlib="${estlib}" -v mots="${MOTS}" -v anodins="${ANODINS}" '
            # --- constats et dérogations ---
            function admis(n) { return (brut[n] ~ RAISON || brut[n - 1] ~ RAISON) }
            function constat(regle, n) {
                if (((regle, n) in vus) || admis(n)) return
                vus[regle, n] = 1
                printf "%s:%d:%s\n", regle, n, brut[n]
            }

            # --- lecture : une ligne sans commentaire, chaînes numérotées ---
            # Le contenu des chaînes part dans texte[n] (ligne : ligneChaine[n]),
            # la ligne rendue ne garde que "n" ; chaînes brutes, chaînes et
            # commentaires sur plusieurs lignes compris.
            function code(l,    r, p, avant, jeton, d) {
                r = ""
                while (l != "") {
                    if (commentaire > 0) {
                        if (!match(l, /\*\/|\/\*/)) return r
                        if (substr(l, RSTART, 2) == "*/") commentaire-- ; else commentaire++
                        l = substr(l, RSTART + 2)
                    } else if (chaine == 1) {
                        if (!match(l, /["\\]/)) { texte[ns] = texte[ns] l " " ; return r }
                        texte[ns] = texte[ns] substr(l, 1, RSTART - 1)
                        if (substr(l, RSTART, 1) == "\\") { l = substr(l, RSTART + 2) ; continue }
                        l = substr(l, RSTART + 1) ; chaine = 0 ; r = r "\"" ns "\""
                    } else if (chaine == 2) {
                        p = index(l, finBrute)
                        if (p == 0) { texte[ns] = texte[ns] l " " ; return r }
                        texte[ns] = texte[ns] substr(l, 1, p - 1)
                        l = substr(l, p + length(finBrute)) ; chaine = 0 ; r = r "\"" ns "\""
                    } else {
                        if (!match(l, /"|\/\/|\/\*|\047/)) return r l
                        avant = substr(l, 1, RSTART - 1)
                        jeton = substr(l, RSTART, 1)
                        if (jeton == "/") {
                            if (substr(l, RSTART, 2) == "//") return r avant
                            commentaire = 1 ; r = r avant " " ; l = substr(l, RSTART + 2)
                        } else if (jeton == "\047") {
                            # caractère littéral, ou durée de vie
                            l = substr(l, RSTART) ; r = r avant
                            if (match(l, /^\047(\\[^\047]+|\\\047|[^\047\\]|[^ -~][^ -~]?[^ -~]?[^ -~]?)\047/)) {
                                l = substr(l, RLENGTH + 1) ; r = r " "
                            } else { l = substr(l, 2) ; r = r "\047" }
                        } else {
                            l = substr(l, RSTART + 1) ; ns++ ; texte[ns] = "" ; ligneChaine[ns] = NR
                            chaine = 1
                            if (match(avant, /(^|[^[:alnum:]_])[bc]?r#*$/)) {
                                d = avant ; sub(/^.*r/, "", d)
                                chaine = 2 ; finBrute = "\"" d
                                sub(/[bc]?r#*$/, "", avant)
                            }
                            r = r avant
                        }
                    }
                }
                return r
            }

            # --- répartition : attributs, événements du journal, reste ---
            function lire(c,    pa, pm, la, d) {
                while (c != "") {
                    if (saut) { c = sauter(c) ; continue }
                    if (enattr) { c = attribut(c) ; continue }
                    if (enmacro) { c = evenement(c) ; continue }
                    pa = match(c, /#!?\[/) ? RSTART : 0 ; la = RLENGTH
                    pm = 0
                    if (match(c, /(^|[^[:alnum:]_:])((tracing|log)::)?(trace|debug|info|warn|error)![[:space:]]*\(/)) pm = RSTART
                    if (pa && (!pm || pa < pm)) {
                        ordinaire(substr(c, 1, pa - 1))
                        interne = (substr(c, pa + 1, 1) == "!")
                        enattr = 1 ; attr = "" ; ligneattr = NR ; profattr = 1
                        c = substr(c, pa + la)
                    } else if (pm) {
                        d = RLENGTH
                        ordinaire(substr(c, 1, pm - 1))
                        enmacro = 1 ; evt = "" ; profm = 1 ; lignemacro = NR
                        c = substr(c, pm + d)
                    } else { ordinaire(c) ; c = "" }
                }
            }

            # Attribut entier, sur autant de lignes qu il faut.
            function attribut(c,    ch) {
                while (match(c, /[][]/)) {
                    ch = substr(c, RSTART, 1)
                    attr = attr substr(c, 1, RSTART - 1)
                    c = substr(c, RSTART + 1)
                    profattr += (ch == "[") ? 1 : -1
                    if (profattr == 0) { enattr = 0 ; finAttribut() ; return c }
                    attr = attr ch
                }
                attr = attr c " "
                return ""
            }
            function finAttribut() {
                if (attr ~ /^[[:space:]]*cfg_attr[[:space:]]*\([[:space:]]*test[[:space:]]*,/) return
                if (attr ~ /^[[:space:]]*cfg[[:space:]]*\([[:space:]]*(test[[:space:]]*\)|all[[:space:]]*\([[:space:]]*test[[:space:]]*[,)])/) {
                    if (interne && blocs == 0) { fichierTest = 1 ; exit }
                    saut = NR ; sautbloc = interne ; profs = 0 ; angles = 0 ; debug = 0
                    return
                }
                if (attr ~ /^[[:space:]]*(cfg_attr[[:space:]]*\(.*,[[:space:]]*)?(tracing::)?instrument([^[:alnum:]_]|$)/ && attr !~ /(^|[^[:alnum:]_])skip_all([^[:alnum:]_]|$)/)
                    constat("B", ligneattr)
                if (attr ~ /(^|[^[:alnum:]_])derive[[:space:]]*\(([^)]*[^[:alnum:]_])?Debug([^[:alnum:]_][^)]*)?\)/) debug = 1
            }

            # Élément sous #[cfg(test)] : sauté en entier, et lui seul. Il finit
            # à son « ; », à sa dernière accolade, à la virgule d un champ, ou à
            # l accolade fermante de ce qui le contient. Un #![cfg(test)] dans un
            # bloc (sautbloc) vise ce bloc : seule son accolade fermante y met fin.
            function sauter(c,    t) {
                gsub(/->|=>/, "  ", c)
                while (match(c, /[][(){}<>,;]/)) {
                    t = substr(c, RSTART, 1)
                    if (t == "<") angles++
                    else if (t == ">") { if (angles > 0) angles-- }
                    else if (t ~ /[[({]/) profs++
                    else if (t ~ /[])}]/) {
                        if (profs == 0) { saut = 0 ; return substr(c, RSTART) }
                        profs--
                        if (t == "}" && profs == 0 && !sautbloc) { saut = 0 ; return substr(c, RSTART + 1) }
                    } else if (!sautbloc && profs == 0 && (t == ";" || angles == 0)) { saut = 0 ; return substr(c, RSTART + 1) }
                    c = substr(c, RSTART + 1)
                }
                return ""
            }

            # --- E : événement du journal, entier ---
            function evenement(c,    ch, morceau, fini) {
                morceau = "" ; fini = 0
                while (match(c, /[()]/)) {
                    ch = substr(c, RSTART, 1)
                    profm += (ch == "(") ? 1 : -1
                    if (profm == 0) { morceau = morceau substr(c, 1, RSTART - 1) ; c = substr(c, RSTART + 1) ; fini = 1 ; break }
                    morceau = morceau substr(c, 1, RSTART) ; c = substr(c, RSTART + 1)
                }
                if (!fini) { morceau = morceau c ; c = "" }
                if (!admis(lignemacro) && (morceau ~ /(^|[^[:alnum:]_])\?([[:alnum:]_]+\.)*(error|err|e|erreur|cause)([^[:alnum:]_]|$)/ \
                     || morceau ~ /(^|[^[:alnum:]_])[[:alnum:]_]*(error|err|erreur|cause)[[:alnum:]_]*[[:space:]]*=[[:space:]]*\?/))
                    constat("E", NR)
                evt = evt morceau " "
                if (fini) { enmacro = 0 ; if (!admis(lignemacro)) message() }
                return c
            }
            function estErreur(v) {  # une variable, ou le champ d une variable, nommé d après l erreur
                gsub(/[[:space:]&]/, "", v)
                if (v !~ /^[[:alnum:]_.]+$/) return 0
                sub(/^.*\./, "", v)
                return (tolower(v) ~ /^e$|^err$|_err$|^err_|error|erreur|cause/)
            }
            # Le texte du message : {e:?}, ou {:?} rapproché de son argument.
            function message(    n, i, k, m, t, f, nomme, rang, v) {
                n = decouper(evt)
                for (m = 1; m <= n; m++) if (arg[m] ~ /^[[:space:]]*"[0-9]+"[[:space:]]*$/) break
                if (m > n) return
                k = arg[m] ; gsub(/[^0-9]/, "", k) ; k += 0
                t = texte[k] ; gsub(/\{\{|\}\}/, "", t)
                rang = 0
                while (match(t, /\{[^{}]*\}/)) {
                    f = substr(t, RSTART + 1, RLENGTH - 2) ; t = substr(t, RSTART + RLENGTH)
                    nomme = f ; sub(/:.*$/, "", nomme) ; gsub(/[[:space:]]/, "", nomme)
                    v = nomme
                    if (nomme == "") v = arg[m + ++rang]
                    else if (nomme ~ /^[0-9]+$/) v = arg[m + 1 + nomme]
                    else for (i = m + 1; i <= n; i++) if (arg[i] ~ ("^[[:space:]]*" nomme "[[:space:]]*=")) { v = arg[i] ; sub(/^[^=]*=/, "", v) }
                    if (f ~ /:[^:]*\?$/ && estErreur(v)) constat("E", ligneChaine[k])
                }
            }
            function decouper(s,    n, p, t) {  # arguments de premier niveau, dans arg[]
                for (n in arg) delete arg[n]
                n = 1 ; p = 0 ; arg[1] = ""
                while (match(s, /[][(){},]/)) {
                    t = substr(s, RSTART, 1)
                    arg[n] = arg[n] substr(s, 1, RSTART - 1)
                    s = substr(s, RSTART + 1)
                    if (t == "," && p == 0) { arg[++n] = "" ; continue }
                    if (t ~ /[[({]/) p++ ; else if (t != ",") p--
                    arg[n] = arg[n] t
                }
                arg[n] = arg[n] s
                return n
            }

            # --- A, D et repérage des types (C) ---
            function ordinaire(c) {
                blocs += gsub(/[{]/, "{", c) - gsub(/[}]/, "}", c)
                if (c ~ /^[[:space:]]*$/) return
                if (estlib == 1) {
                    if (c ~ /tracing_subscriber/) abonne = 1
                    if (c ~ /set_global_default|env_logger::(try_)?init|env_logger::Builder/) constat("A", NR)
                    else if (c ~ /\.(try_)?init\(\)/ && init == 0 && !admis(NR)) init = NR
                    if (c ~ /(^|[^[:alnum:]_])(println|eprintln|print|eprint|dbg)!/) constat("D", NR)
                }
                while (c !~ /^[[:space:]]*$/) {
                    if (entype) { c = type(c) ; continue }
                    if (!debug) return
                    debug = 0
                    if (!match(c, /^[[:space:]]*(pub[[:space:]]*(\([^)]*\))?[[:space:]]*)?(struct|enum|union)[[:space:]]+/)) return
                    c = substr(c, RSTART + RLENGTH)
                    match(c, /^[[:alnum:]_]*/) ; nomType = substr(c, 1, RLENGTH) ; c = substr(c, RLENGTH + 1)
                    entype = 1 ; tete = 1 ; tuple = 0 ; champ = "" ; ligneChamp = 0 ; prof = 0 ; corps = 0
                }
            }

            # --- C : corps d un type qui dérive Debug, champ par champ ---
            function type(c,    t, avant) {
                gsub(/->|=>|<</, " ", c)
                while (match(c, /[][(){}<>,;]/)) {
                    avant = substr(c, 1, RSTART - 1) ; t = substr(c, RSTART, 1) ; c = substr(c, RSTART + 1)
                    ajouter(avant)
                    if (tete) {  # génériques et clause where, avant le corps
                        if (t == "<") prof++
                        else if (t == ">") { if (prof > 0) prof-- }
                        else if (t == "{") { tete = 0 ; prof = 0 ; corps = 1 ; champ = "" }
                        else if (t == "(" && prof == 0 && champ !~ /(^|[^[:alnum:]_])where([^[:alnum:]_]|$)/) { tete = 0 ; tuple = 1 ; champ = "" }
                        else if (t == ";") { entype = 0 ; return c }
                        continue
                    }
                    if (prof == 0 && t == ",") { finChamp() ; continue }
                    if (prof == 0 && tuple && t == ")") { finChamp() ; entype = 0 ; return c }
                    if (t == "{") { champ = "" ; prof = 0 ; corps++ ; continue }
                    if (t == "}") { finChamp() ; prof = 0 ; if (--corps == 0) { entype = 0 ; return c } ; continue }
                    if (t ~ /[[(<]/) prof++ ; else if (t ~ /[])>]/ && prof > 0) prof--
                    ajouter(t)
                }
                ajouter(c " ")
                return ""
            }
            function ajouter(s) {
                if (champ ~ /^[[:space:]]*$/ && s !~ /^[[:space:]]*$/) { champ = "" ; ligneChamp = NR }
                champ = champ s
            }
            function finChamp(    c, n) {
                c = champ ; champ = ""
                sub(/^[[:space:]]*pub[[:space:]]*(\([^)]*\))?[[:space:]]*/, "", c)
                if (tuple) n = nomType
                else {
                    if (!match(c, /^[[:space:]]*[[:alnum:]_]+[[:space:]]*:/)) return
                    n = substr(c, 1, RLENGTH) ; c = substr(c, RLENGTH + 1) ; gsub(/[[:space:]:]/, "", n)
                }
                n = tolower(n)
                if (n ~ mots && n !~ ("^(" anodins ")$") && enClair(c)) constat("C", ligneChamp)
            }
            # Le type montre-t-il son texte par Debug ? Oui s il contient String
            # ou str, sauf sous un conteneur inconnu (type masquant présumé).
            function enClair(t,    e) {
                gsub(/[[:alnum:]_]+::/, "", t)
                if (t !~ /(^|[^[:alnum:]_])(String|str)([^[:alnum:]_]|$)/) return 0
                while (match(t, /[[:alnum:]_]+[[:space:]]*</)) {
                    e = substr(t, RSTART, RLENGTH) ; gsub(/[[:space:]<]/, "", e)
                    if (e !~ /^(Option|Vec|VecDeque|Box|Rc|Arc|Cow|HashMap|BTreeMap|HashSet|BTreeSet|IndexMap|IndexSet|Result|Zeroizing)$/) return 0
                    t = substr(t, RSTART + RLENGTH)
                }
                return 1
            }

            BEGIN { RAISON = "journal: admis —[[:space:]]*[^[:space:]]" }
            { brut[NR] = $0 ; lire(code($0) " ") }
            END {
                # Un élément jamais refermé : la suite du fichier n a pas été jugée.
                perdu = enattr ? ligneattr : enmacro ? lignemacro : saut ? saut : chaine ? ligneChaine[ns] : entype ? ligneChamp : 0
                if (!fichierTest && (perdu || commentaire)) printf "Z:%d:%s\n", perdu ? perdu : NR, brut[perdu ? perdu : NR]
                if (estlib == 1 && abonne == 1 && init > 0) constat("A", init)
            }
        ' "${f}")"
        [ -n "${constats}" ] || continue
        fail=1
        for c in ${constats}; do
            regle="${c%%:*}" ; reste="${c#*:}" ; ligne="${reste%%:*}" ; texte="${reste#*:}"
            case "${regle}" in
                A) motif="bibliothèque qui installe l'abonné du journal (seul le binaire le fait)" ;;
                B) motif="#[instrument] sans skip_all (les arguments partiraient au journal)" ;;
                C) motif="secret en String dans un type qui dérive Debug (le masquer par son type)" ;;
                D) motif="diagnostic hors journal dans une bibliothèque" ;;
                E) motif="erreur enregistrée par son Debug (l'enregistrer par son affichage, %error)" ;;
                Z) motif="lecture perdue (élément jamais refermé pour la porte) : la suite du fichier n'est pas jugée" ;;
            esac
            echo "ÉCHEC : ${f}:${ligne} — ${motif} :" >&2
            printf '    %s\n' "$(printf '%s' "${texte}" | sed 's/^[[:space:]]*//' | cut -c1-160)" >&2
        done
    done
done
set +f
unset IFS

if [ "${examines}" -eq 0 ]; then
    echo "note — aucun fichier src/**/*.rs dans les paquets du dépôt."
fi
if [ "${fail}" -ne 0 ]; then
    echo "journalisation : ÉCHEC (méthode, ch. 17 ; dérogation : « journal: admis — <raison> »)." >&2
    exit 1
fi
echo "journalisation : OK (${examines} fichier(s) Rust examiné(s))."
