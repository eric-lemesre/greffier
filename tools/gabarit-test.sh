#!/bin/sh
# Test de la porte des fichiers du gabarit, sur ses cas d'échec (R3) et de
# passage : sans manifeste ; copie intacte, dont seules les lignes de trace
# changent, ou modifiée sur place ; copie adaptée ; ligne incomplète, genre
# inconnu, doublon, fichier absent, manifeste vide. POSIX sh strict.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT INT TERM
fail=0
# Les étiquettes d'exemple se composent à l'exécution (%s) : écrites ici,
# elles passeraient pour des traces de ce fichier.
D="${TMP}/projet"

prepare() {
    rm -rf "${D}" ; mkdir -p "${D}/tools"
    cp "${ROOT}/tools/gabarit.sh" "${D}/tools/"
    printf '#!/bin/sh\n# [impl->%s]\necho a\n' 'req~a~1' > "${D}/tools/a.sh"
    printf '=\ttools/a.sh\tv1\t%s\n' "$(sh "${D}/tools/gabarit.sh" --empreinte "${D}/tools/a.sh")" > "${D}/tools/gabarit.txt"
}
porte() { sh "${D}/tools/gabarit.sh" 2>&1 ; }
passe() { if ! s="$(porte)"; then echo "ÉCHEC [$1] : la porte échoue — ${s}" >&2 ; fail=1 ; elif ! printf '%s' "${s}" | grep -q "$2"; then echo "ÉCHEC [$1] : ne dit pas « $2 »" >&2 ; fail=1 ; fi ; }
echoue() { if s="$(porte)"; then echo "ÉCHEC [$1] : la porte passe" >&2 ; fail=1 ; elif ! printf '%s' "${s}" | grep -q "$2"; then echo "ÉCHEC [$1] : ne dit pas « $2 »" >&2 ; fail=1 ; fi ; }

echo "gabarit-test — [A] sans manifeste, copie intacte, traces propres au projet"
prepare ; rm "${D}/tools/gabarit.txt" ; passe A1 'rien à vérifier'
prepare ; passe A2 '1 identique'
printf '#!/bin/sh\n# Exigence servie : EXG-1.\n# [impl->%s]\necho a\n' 'req~b~2' > "${D}/tools/a.sh" ; passe A3 '1 identique'

echo "gabarit-test — [B] copie modifiée sur place : refusée, sauf déclarée adaptée"
prepare ; echo 'echo b' >> "${D}/tools/a.sh" ; echoue B1 'tools/a.sh — copie du gabarit modifiée sur place'
printf '~\ttools/a.sh\tv1\tréglage du projet\n' > "${D}/tools/gabarit.txt" ; passe B2 '1 adapté'
printf -- '-\ttools/z.sh\t-\tsans objet ici\n' >> "${D}/tools/gabarit.txt" ; passe B3 '1 adapté'

echo "gabarit-test — [C] manifeste fautif"
printf '~\ttools/a.sh\tv1\t\n' > "${D}/tools/gabarit.txt" ; echoue C1 'ligne incomplète'
printf '?\ttools/a.sh\tv1\tx\n' > "${D}/tools/gabarit.txt" ; echoue C2 'genre inconnu'
printf '# vide\n' > "${D}/tools/gabarit.txt" ; echoue C3 'manifeste vide'
prepare ; cat "${D}/tools/gabarit.txt" "${D}/tools/gabarit.txt" > "${TMP}/m" ; cp "${TMP}/m" "${D}/tools/gabarit.txt" ; echoue C4 'déclaré deux fois'
for c in '-es/a/b/w x' /etc/passwd tools/../../x; do printf '=\t%s\tv1\tx\n' "${c}" > "${D}/tools/gabarit.txt" ; echoue "C6 ${c}" 'chemin refusé' ; done
prepare ; rm "${D}/tools/a.sh" ; echoue C5 'tools/a.sh — déclaré repris du gabarit, mais absent'

if [ "${fail}" -ne 0 ]; then echo "gabarit-test : ÉCHEC." >&2 ; exit 1 ; fi
echo "gabarit-test : OK."
