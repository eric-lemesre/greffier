#!/bin/sh
# Exigence servie : req~journal-du-service~2 — test de la porte reprise du gabarit alm-forge.
# Test de la porte de journalisation, sur ses cas d'échec (R3) et de
# passage, règle par règle : dépôt sans Cargo ; abonné installé dans une
# bibliothèque (chaîne d'appels sur plusieurs lignes, set_global_default,
# env_logger) mais admis dans main.rs, src/bin/ et un paquet sans lib.rs ;
# #[instrument] nu, sans skip_all, sur plusieurs lignes, avec skip_all ;
# secret en String dans un type Debug (champ, Option, nouveau type) ou dans
# un type sans Debug ; println!/dbg! dans une bibliothèque, dans main.rs ;
# commentaire et module de tests ignorés ; dérogation avec et sans raison ;
# mots de secret réglables ; message qui nomme le fichier et la ligne ;
# erreur enregistrée par son Debug (forme courte, champ nommé, macro sur
# plusieurs lignes, texte du message, binaire compris) ou par son affichage ;
# attributs sur plusieurs lignes, secret sous un conteneur, nom anodin ;
# code après un #[cfg(test)] ; chaînes et commentaires ; lecture perdue.
# POSIX sh strict.
set -eu

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
TMP="$(mktemp -d)"
trap 'rm -rf "${TMP}"' EXIT INT TERM
fail=0

D="${TMP}/depot"
prepare() {  # dépôt jetable : un paquet bibliothèque + binaire, sain
    rm -rf "${D}"
    mkdir -p "${D}/tools" "${D}/src"
    cp "${ROOT}/tools/journalisation.sh" "${D}/tools/"
    printf '[package]\nname = "x"\nversion = "0.1.0"\n' > "${D}/Cargo.toml"
    printf '//! x\npub fn f() {}\n' > "${D}/src/lib.rs"
    printf 'fn main() {}\n' > "${D}/src/main.rs"
}
porte() { (cd "${D}" && sh tools/journalisation.sh >/dev/null 2>&1); }
sortie() { (cd "${D}" && sh tools/journalisation.sh 2>&1 || true); }
attend_echec() {  # $1 libellé, $2 motif attendu dans la sortie
    if porte; then echo "ÉCHEC [$1] : la porte passe" >&2 ; fail=1
    elif ! sortie | grep -qE "$2"; then echo "ÉCHEC [$1] : le message ne dit pas « $2 »" >&2 ; fail=1 ; fi
}
attend_passage() { if ! porte; then echo "ÉCHEC [$1] : la porte échoue — $(sortie | grep ÉCHEC | head -1)" >&2 ; fail=1 ; fi ; }

echo "journalisation-test — [0] sans manifeste Cargo : rien à juger, la porte passe et le dit"
prepare ; rm "${D}/Cargo.toml"
attend_passage 0
if ! sortie | grep -q "rien à vérifier"; then echo "ÉCHEC [0] : la porte ne dit pas qu'elle n'a rien à juger" >&2 ; fail=1 ; fi

echo "journalisation-test — [0b] paquet sain : passe"
prepare
attend_passage 0b

echo "journalisation-test — [A] abonné installé dans une bibliothèque : échoue en nommant fichier et ligne"
prepare ; printf 'pub fn journal() {\n    tracing_subscriber::registry()\n        .with(fmt::layer())\n        .init();\n}\n' > "${D}/src/journal.rs"
attend_echec A 'src/journal.rs:4 — bibliothèque qui installe'
prepare ; printf 'pub fn j() { tracing::subscriber::set_global_default(s).ok(); }\n' > "${D}/src/journal.rs"
attend_echec A2 'src/journal.rs:1'
prepare ; printf 'pub fn j() { env_logger::init(); }\n' >> "${D}/src/lib.rs"
attend_echec A3 'src/lib.rs:3'

echo "journalisation-test — [A4] .init() sans abonné tracing (autre usage) : passe"
prepare ; printf 'pub fn j() { cache.init(); }\n' >> "${D}/src/lib.rs"
attend_passage A4

echo "journalisation-test — [A5] abonné dans main.rs, src/bin/, ou un paquet sans lib.rs : passe"
prepare ; printf 'fn main() {\n    tracing_subscriber::fmt().init();\n}\n' > "${D}/src/main.rs"
attend_passage A5
prepare ; mkdir -p "${D}/src/bin" ; printf 'fn main() { tracing_subscriber::fmt().init(); }\n' > "${D}/src/bin/outil.rs"
attend_passage A5b
prepare ; rm "${D}/src/lib.rs" ; printf 'pub fn j() { tracing_subscriber::fmt().init(); println!("ok"); }\n' > "${D}/src/journal.rs"
attend_passage A5c

echo "journalisation-test — [A6] paquet de l'espace de travail (crates/…) : examiné"
prepare ; mkdir -p "${D}/crates/y/src"
printf '[package]\nname = "y"\nversion = "0.1.0"\n' > "${D}/crates/y/Cargo.toml"
printf 'pub fn j() { tracing_subscriber::fmt().init(); }\n' > "${D}/crates/y/src/lib.rs"
attend_echec A6 'crates/y/src/lib.rs:1'

echo "journalisation-test — [B] #[instrument] sans skip_all : échoue"
for attr in '#[instrument]' '#[tracing::instrument]' '#[instrument(skip(self))]' '#[instrument(fields(depot = %d))]'; do
    prepare ; printf '%s\npub fn g(jeton: &str) {}\n' "${attr}" >> "${D}/src/lib.rs"
    attend_echec "B ${attr}" 'src/lib.rs:3 — #\[instrument\] sans skip_all'
done
prepare ; printf '#[instrument(\n    level = "debug",\n    fields(depot = %%d)\n)]\npub fn g() {}\n' >> "${D}/src/lib.rs"
attend_echec B2 'src/lib.rs:3'

echo "journalisation-test — [B3] #[instrument(skip_all…)] sur une ou plusieurs lignes, et dans main.rs : passe"
prepare ; printf '#[instrument(skip_all, fields(depot = %%d))]\npub fn g(jeton: &str) {}\n' >> "${D}/src/lib.rs"
attend_passage B3
prepare ; printf '#[instrument(\n    skip_all,\n    fields(depot = %%d)\n)]\npub fn g() {}\n' >> "${D}/src/lib.rs"
attend_passage B3b
prepare ; printf '#[instrument]\nfn main() {}\n' > "${D}/src/main.rs"
attend_echec B3c 'src/main.rs:1'

echo "journalisation-test — [C] secret en String dans un type qui dérive Debug : échoue"
prepare ; printf '#[derive(Debug, Clone)]\npub struct Reglages {\n    pub ecoute: String,\n    pub jeton: Option<String>,\n}\n' >> "${D}/src/lib.rs"
attend_echec C 'src/lib.rs:6 — secret en String'
prepare ; printf '#[derive(Debug)]\n#[serde(rename_all = "snake_case")]\npub struct Acces {\n    api_key: String,\n}\n' >> "${D}/src/lib.rs"
attend_echec C2 'src/lib.rs:6'
prepare ; printf '#[derive(Debug)]\npub struct JetonPorteur(pub String);\n' >> "${D}/src/lib.rs"
attend_echec C3 'src/lib.rs:4'
prepare ; printf '#[derive(Debug)]\npub struct Client {\n    password: std::string::String,\n}\n' > "${D}/src/main.rs"
attend_echec C4 'src/main.rs:3'

echo "journalisation-test — [C5] secret masqué par son type, type sans Debug, champ anodin : passe"
prepare ; printf '#[derive(Debug)]\npub struct Reglages {\n    pub jeton: Option<SecretString>,\n    pub nom: String,\n}\n#[derive(Clone)]\npub struct Brut {\n    pub token: String,\n}\n' >> "${D}/src/lib.rs"
attend_passage C5

echo "journalisation-test — [C6] mots de secret réglables (JOURNAL_MOTS_SECRETS)"
prepare ; printf '#[derive(Debug)]\npub struct R {\n    pub sesame: String,\n}\n' >> "${D}/src/lib.rs"
attend_passage C6
if (cd "${D}" && JOURNAL_MOTS_SECRETS='sesame' sh tools/journalisation.sh >/dev/null 2>&1); then
    echo "ÉCHEC [C6] : le mot réglé n'est pas reconnu" >&2 ; fail=1
fi

echo "journalisation-test — [D] diagnostic hors journal dans une bibliothèque : échoue"
for m in 'println!("x")' 'eprintln!("x")' 'dbg!(x)' 'print!("x")'; do
    prepare ; printf 'pub fn h() { %s; }\n' "${m}" >> "${D}/src/lib.rs"
    attend_echec "D ${m}" 'src/lib.rs:3 — diagnostic hors journal'
done

echo "journalisation-test — [D2] println! dans main.rs (sortie de commande) : passe"
prepare ; printf 'fn main() { println!("résultat"); }\n' > "${D}/src/main.rs"
attend_passage D2

echo "journalisation-test — [E1] erreur enregistrée par son Debug dans un événement : échoue"
for ev in 'tracing::warn!(?error, "x")' 'error!(?e, "x")' 'tracing::info!(cause = ?c, "x")' 'log::warn!(erreur_base = ?err, "x")'; do
    prepare ; printf 'pub fn h() { %s; }\n' "${ev}" >> "${D}/src/lib.rs"
    attend_echec "E1 ${ev}" 'src/lib.rs:3 — erreur enregistrée par son Debug'
done
prepare ; printf 'pub fn h() {\n    tracing::warn!(\n        %%id,\n        ?error,\n        "x"\n    );\n}\n' >> "${D}/src/lib.rs"
attend_echec E1b 'src/lib.rs:6'
prepare ; printf 'fn main() { tracing::error!(?error, "fin"); }\n' > "${D}/src/main.rs"
attend_echec E1c 'src/main.rs:1'

echo "journalisation-test — [E2] erreur par son affichage, Debug d'autre chose, hors événement, dérogation : passe"
prepare ; printf 'pub fn h() { tracing::warn!(error = %%error, ?etat, "x"); }\npub fn g() { let r = f()?; let e = x?; }\n' >> "${D}/src/lib.rs"
attend_passage E2
prepare ; printf '// journal: admis — erreur de configuration, sans donnée\npub fn h() { tracing::warn!(?error, "x"); }\n' >> "${D}/src/lib.rs"
attend_passage E2b

echo "journalisation-test — [E] commentaires et module de tests ignorés"
prepare ; printf '// println!("x") et #[instrument] en commentaire\n/// ex. : tracing_subscriber::fmt().init();\n#[cfg(test)]\nmod tests {\n    #[test]\n    fn t() { tracing_subscriber::fmt().init(); println!("x"); dbg!(1); }\n}\n' >> "${D}/src/lib.rs"
attend_passage E

echo "journalisation-test — [F] dérogation : admise avec raison, refusée sans"
prepare ; printf '// journal: admis — sortie de la commande, consommée par un script\npub fn h() { println!("x"); }\n' >> "${D}/src/lib.rs"
attend_passage F
prepare ; printf 'pub fn h() { println!("x"); } // journal: admis — sortie de la commande\n' >> "${D}/src/lib.rs"
attend_passage F2
prepare ; printf '// journal: admis\npub fn h() { println!("x"); }\n' >> "${D}/src/lib.rs"
attend_echec F3 'src/lib.rs:4'

ajoute() { cat >> "${D}/src/lib.rs" ; }  # extrait Rust sur l'entrée standard

echo "journalisation-test — [H] attributs sur plusieurs lignes, cfg_attr : lus en entier"
prepare ; ajoute <<'RS'
#[derive(
    Clone,
    Debug,
)]
#[serde(
    rename_all = "camelCase"
)]
pub struct R {
    pub password: String,
}
RS
attend_echec H 'src/lib.rs:11 — secret en String'
prepare ; ajoute <<'RS'
#[cfg_attr(feature = "trace", tracing::instrument)]
pub fn g(jeton: &str) {}
RS
attend_echec H2 'src/lib.rs:3 — #\[instrument\] sans skip_all'
prepare ; ajoute <<'RS'
#[cfg_attr(feature = "trace", tracing::instrument(skip_all))]
pub fn g(jeton: &str) {}
#[cfg_attr(test, derive(Debug))]
pub struct R { pub token: String }
RS
attend_passage H3

echo "journalisation-test — [I] secret sous un conteneur qui le montre : échoue"
for t in 'Vec<String>' '&'"'"'static str' 'Box<str>' 'Option<Arc<str>>' 'HashMap<Uuid, String>' 'std::borrow::Cow<'"'"'static, str>'; do
    prepare ; printf '#[derive(Debug)]\npub struct R {\n    pub nom: u8,\n    pub tokens: %s,\n}\n' "${t}" >> "${D}/src/lib.rs"
    attend_echec "I ${t}" 'src/lib.rs:6 — secret en String'
done
prepare ; printf '#[derive(Debug)]\npub struct R { pub nom: String, pub password: String }\n' >> "${D}/src/lib.rs"
attend_echec I2 'src/lib.rs:4'
prepare ; printf '#[derive(Debug)]\npub enum R {\n    Ouvert,\n    Connexion {\n        password: String,\n    },\n}\n' >> "${D}/src/lib.rs"
attend_echec I3 'src/lib.rs:7'
prepare ; printf '#[derive(Debug)]\npub struct R<T: Into<String>> where T: Clone {\n    pub a: Vec<Vec<T>>,\n    pub database_url: String,\n}\n' >> "${D}/src/lib.rs"
attend_echec I4 'src/lib.rs:6'

echo "journalisation-test — [I5] conteneur masquant, nom anodin, champ voisin : passe"
prepare ; ajoute <<'RS'
#[derive(Debug)]
pub struct R {
    pub password: SecretBox<String>,
    pub cles: secrecy::Secret<String>,
    pub token_type: String,
    pub max_tokens: u32,
    pub secret: SecretString, pub nom: String,
}
#[derive(Debug)]
pub struct JetonPorteur(Secret<String>);
impl R { pub fn f(&self, password: String) {} }
RS
attend_passage I5
if (cd "${D}" && JOURNAL_NOMS_ANODINS='rien' sh tools/journalisation.sh >/dev/null 2>&1); then
    echo "ÉCHEC [I6] : la liste des noms anodins n'est pas réglable" >&2 ; fail=1
fi

echo "journalisation-test — [J] erreur par son Debug dans le texte du message : échoue"
for ev in 'error!("échec {e:?}")' 'warn!("échec {err:#?}")' 'tracing::error!("échec {:?}", err)' 'info!("{} : {:?}", nom, &self.erreur)' 'error!("{1:?} {0}", nom, e)' 'error!(target: "x", id = 3, "échec {cause:?}", cause = err)' 'log::error!(r#"« échec » {e:?}"#)' 'warn!(?self.erreur, "x")'; do
    prepare ; printf 'pub fn h() { %s; }\n' "${ev}" >> "${D}/src/lib.rs"
    attend_echec "J ${ev}" 'src/lib.rs:3 — erreur enregistrée par son Debug'
done
prepare ; ajoute <<'RS'
pub fn h() {
    tracing::error!(
        id = %id,
        "échec : \
         {:?}",
        err
    );
}
RS
attend_echec J2 'src/lib.rs:6'

echo "journalisation-test — [J3] affichage, Debug d'autre chose, accolades littérales, format! hors événement : passe"
prepare ; ajoute <<'RS'
pub fn h() {
    error!("échec {e} {err}");
    error!("{:?} : {}", etat, err);
    error!("littéral {{e:?}}");
    let m = format!("{e:?}");
    // journal: admis — erreur de configuration, sans donnée
    error!("échec {e:?}");
}
RS
attend_passage J3

echo "journalisation-test — [K] #[cfg(test)] : seul l'élément visé est sauté, la suite est jugée"
for el in 'use x::{a, b};' 'mod tests;' 'mod tests { fn t() { println!("{}", "}"); } }' 'fn t<A, B>(a: A, b: B) -> Vec<A> { dbg!(1); }' 'const N: [u8; 2] = [1, 2];'; do
    prepare ; printf '#[cfg(test)]\n%s\npub fn h() { println!("x"); }\n' "${el}" >> "${D}/src/lib.rs"
    attend_echec "K ${el}" 'src/lib.rs:5 — diagnostic'
    if [ "$(sortie | grep -c '^ÉCHEC')" != 1 ]; then echo "ÉCHEC [K ${el}] : l'élément de test est jugé" >&2 ; fail=1 ; fi
done
prepare ; printf '#[derive(Debug)]\npub struct R {\n    #[cfg(test)]\n    pub token: String,\n    pub password: String,\n}\n' >> "${D}/src/lib.rs"
attend_echec K2 'src/lib.rs:7'
prepare ; printf '#![cfg(test)]\nfn t() { println!("x"); }\n' > "${D}/src/essais.rs"
attend_passage K3
prepare ; printf 'mod essais {\n    #![cfg(test)]\n    fn t() { println!("x"); }\n    fn u() { dbg!(1); }\n}\n' >> "${D}/src/lib.rs"
attend_passage K5
echo 'pub fn h() { println!("x"); }' >> "${D}/src/lib.rs"
attend_echec K6 'src/lib.rs:8 — diagnostic'

echo "journalisation-test — [L] chaînes, commentaires et caractères littéraux : leur contenu ne compte pas"
prepare ; ajoute <<'RS'
pub fn h<'a>(x: &'a str) {
    let a = "println!(x)"; // println!("x")
    let b = r#"dbg!("x") #[instrument]"#;
    let c = ['"', '\'', '\\', 'é', '\u{1F}'];
    /* println!("x") /* imbriqué */ dbg!(1) */
    let d = "première ligne \" \
        println!(x)
        dbg!(x)";
}
RS
attend_passage L
prepare ; ajoute <<'RS'
pub fn h<'a>(x: &'a str) { let c = ['"', '\'', '\\']; let r = r"\"; println!("x"); }
RS
attend_echec L2 'src/lib.rs:3 — diagnostic'

echo "journalisation-test — [M] lecture perdue : la porte échoue au lieu de se taire"
prepare ; printf 'pub fn h() {\n    error!("x"\n}\npub fn g() { println!("x"); }\n' >> "${D}/src/lib.rs"
attend_echec M 'src/lib.rs:4 — lecture perdue'

echo "journalisation-test — [G] hors git : un dossier caché (worktree d'agent) n'est pas examiné"
prepare ; mkdir -p "${D}/.claude/worktrees/w/src"
printf '[package]\nname = "w"\nversion = "0.1.0"\n' > "${D}/.claude/worktrees/w/Cargo.toml"
printf 'pub fn j() { println!("x"); }\n' > "${D}/.claude/worktrees/w/src/lib.rs"
attend_passage G

echo "journalisation-test — [G2] dans git : seuls les fichiers suivis comptent, chemins sans « ./ »"
prepare ; printf 'pub fn h() { println!("x"); }\n' > "${D}/src/brouillon.rs"
( cd "${D}" && git init -q && git add Cargo.toml src/lib.rs src/main.rs tools \
    && git -c user.name=t -c user.email=t@t commit -q -m init )
attend_passage G2
( cd "${D}" && git add src/brouillon.rs )
attend_echec G2b '^ÉCHEC : src/brouillon.rs:1'

if [ "${fail}" -ne 0 ]; then
    echo "journalisation-test : ÉCHEC." >&2
    exit 1
fi
echo "journalisation-test : OK."
