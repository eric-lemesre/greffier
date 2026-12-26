#!/bin/sh
# Porte des fichiers repris du gabarit : une copie déclarée identique au
# gabarit ne se corrige pas sur place. On corrige dans alm-forge, puis
# tools/aligner.sh y répercute la correction (ADR-0024).
#
# Le manifeste tools/gabarit.txt déclare chaque fichier repris, une ligne par
# fichier, champs séparés par une tabulation :
#   =	chemin	version	empreinte   copie identique, aux lignes de trace près
#   ~	chemin	version	raison      copie adaptée au projet, et pourquoi
#   -	chemin	-	raison      fichier du gabarit que le projet ne reprend pas
#                                 (chemin * : tout ce qui n'est pas déclaré)
# « version » est l'identifiant git du contenu repris, tel que le gabarit le
# porte (git rev-parse <commit>:<chemin>) : il survit à une fusion qui réécrit
# les commits. L'empreinte est celle du contenu sans ses lignes de trace, que
# chaque projet écrit pour ses propres exigences.
#
#   sh tools/gabarit.sh                    # contrôle, sans réseau ni gabarit
#   sh tools/gabarit.sh --racine <dossier> # même contrôle, sur un autre projet
#   sh tools/gabarit.sh --denuder <f>      # contenu sans ses lignes de trace
#   sh tools/gabarit.sh --empreinte <f>    # empreinte de ce contenu
#   sh tools/gabarit.sh --perimetre        # filtre : chemins répercutables
#
# POSIX sh strict ; git, sed, grep, awk.
set -eu

denuder() {
    sed -e '/^# \[[a-z][a-z]*->/d' -e '/^\/\/ \[[a-z][a-z]*->/d' \
        -e '/^<!-- \[[a-z][a-z]*->/d' \
        -e '/^# Exigences\{0,1\} servies\{0,1\} : /d' \
        -e '/^\/\/ Exigences\{0,1\} servies\{0,1\} : /d' < "$1"
}
empreinte() { denuder "$1" | git hash-object --stdin; }

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
case "${1:-}" in
    '') ;;
    --racine)    ROOT="$2" ;;
    --denuder)   denuder "$2" ; exit 0 ;;
    --empreinte) empreinte "$2" ; exit 0 ;;
    --perimetre)
        # Hors périmètre : l'outillage propre au gabarit et les listes que
        # chaque projet tient lui-même.
        grep -E '^(tools|\.githooks|templates|docs/methode)/' \
            | grep -vE '^tools/(init|aligner)(-test)?\.sh$|^tools/(gabarit|rattachement-herites|journaux-revisions-editoriales)\.txt$' || true
        exit 0 ;;
    *) echo "Usage : sh tools/gabarit.sh [--racine <dossier> | --denuder <f> | --empreinte <f> | --perimetre]" >&2 ; exit 2 ;;
esac

cd "${ROOT}"
MANIFESTE="tools/gabarit.txt"

if [ ! -f "${MANIFESTE}" ]; then
    echo "fichiers du gabarit : aucun manifeste (${MANIFESTE}), rien à vérifier."
    exit 0
fi

TAB="$(printf '\t')"
fail=0 ; identiques=0 ; adaptes=0
echec() { echo "ÉCHEC : $*" >&2 ; fail=1 ; }

doublons="$(awk -F '\t' '!/^#/ && NF && vu[$2]++ == 1 { print $2 }' "${MANIFESTE}")"
[ -z "${doublons}" ] || echec "${MANIFESTE} — déclaré deux fois : ${doublons}"

while IFS="${TAB}" read -r genre chemin version reste || [ -n "${genre}" ]; do
    case "${genre}" in ''|'#'*) continue ;; esac
    if [ -z "${chemin}" ] || [ -z "${version}" ] || [ -z "${reste}" ]; then
        echec "${MANIFESTE} — ligne incomplète (genre, chemin, version, empreinte ou raison) : ${genre} ${chemin}"
        continue
    fi
    case "/${chemin}/" in //*|*/../*|/-*)
        echec "${MANIFESTE} — chemin refusé : ${chemin}" ; continue ;;
    esac
    [ "${genre}" != "-" ] || continue
    if [ ! -f "${chemin}" ]; then
        echec "${chemin} — déclaré repris du gabarit, mais absent : retirer sa ligne de ${MANIFESTE}"
        continue
    fi
    case "${genre}" in
        '=')
            identiques=$((identiques + 1))
            [ "$(empreinte "${chemin}")" = "${reste}" ] \
                || echec "${chemin} — copie du gabarit modifiée sur place : corriger dans alm-forge puis aligner, ou la déclarer adaptée (« ~ ») avec sa raison dans ${MANIFESTE}" ;;
        '~') adaptes=$((adaptes + 1)) ;;
        *) echec "${MANIFESTE} — genre inconnu « ${genre} » pour ${chemin} (attendu : =, ~ ou -)" ;;
    esac
done < "${MANIFESTE}"

[ $((identiques + adaptes)) -gt 0 ] || [ "${fail}" -ne 0 ] || echec "${MANIFESTE} — manifeste vide : rien n'est vérifié"
if [ "${fail}" -ne 0 ]; then
    echo "fichiers du gabarit : ÉCHEC." >&2
    exit 1
fi
echo "fichiers du gabarit : OK (${identiques} identique(s), ${adaptes} adapté(s))."
