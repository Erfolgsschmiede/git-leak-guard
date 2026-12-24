#!/bin/bash
# Selbsttest in einem frischen temporären HOME. Die echte Git-Konfiguration wird
# weder gelesen noch geändert, es gibt keinen Netzzugriff (gh ist eine Attrappe).
# Alle Geheimnisse sind erfunden und werden erst zur Laufzeit zusammengesetzt,
# damit Scanner nicht auf diese Datei anschlagen.
SRC="$(cd "$(dirname "$0")/.." && pwd)"
GITLEAKS="${GITLEAKS:-$(command -v gitleaks)}"
[ -x "$GITLEAKS" ] || { echo "gitleaks fehlt (PATH oder \$GITLEAKS)"; exit 1; }
export GITLEAKS

T=$(mktemp -d) || exit 1
trap 'rm -rf "$T"' EXIT
for v in $(env | sed -n 's/^\(GIT_[A-Za-z0-9_]*\)=.*/\1/p') XDG_CONFIG_HOME; do unset "$v"; done
export HOME="$T/home" GIT_CONFIG_NOSYSTEM=1
CONF="$HOME/.config/git-leak-guard"
mkdir -p "$HOME" "$T/bin"
cd "$T" || exit 1

fehler=0
# pruefe NAME ERWARTUNG BEFEHL...   ERWARTUNG: "durch" oder ein Text der Sperrmeldung
pruefe() {
  local name="$1" soll="$2" aus rc; shift 2
  aus=$("$@" 2>&1); rc=$?
  if [ "$soll" = durch ] && [ $rc -eq 0 ]; then echo "OK     $name"
  elif [ "$soll" != durch ] && [ $rc -ne 0 ] && grep -qF -- "$soll" <<< "$aus"; then echo "OK     $name"
  else echo "FEHLER $name (erwartet: $soll, Exit $rc)"; echo "$aus" | sed 's/^/         /'; fehler=1; fi
}
# datei NAME ERWARTUNG DATEI INHALT: Datei schreiben, Commit versuchen, bei Sperre aufräumen
datei() {
  printf '%s\n' "$4" > "$3"; git add -f "$3"
  pruefe "$1" "$2" git commit -qm test
  git reset -q --hard
}

# ---- Installation ----
pruefe "Installation" durch bash "$SRC/install.sh"
echo "Eigenerbegriff" >> "$CONF/private-terms.txt"
pruefe "zweite Installation" durch bash "$SRC/install.sh"
pruefe "eigene Begriffe bleiben erhalten" durch grep -q Eigenerbegriff "$CONF/private-terms.txt"
git config --global core.hooksPath /anderswo
pruefe "fremder hooksPath wird nicht überschrieben" "schon gesetzt" bash "$SRC/install.sh"
git config --global core.hooksPath "$CONF/hooks"
git config --global user.name Test; git config --global user.email test@example.com
git config --global init.defaultBranch main

# Eigener Benutzerordner je Fall, damit die Installation oben unberührt bleibt
anderes_home() { local h="$T/$1"; shift; HOME="$h" GIT_CONFIG_NOSYSTEM=0 "$@"; }
mkdir -p "$T/h1" "$T/h2" "$T/h3" "$T/h4/.config"
printf '[core]\n\thooksPath = /anderswo\n' > "$T/hooks.inc"
printf '[core]\n\texcludesFile = /anderswo/ignore\n' > "$T/ignore.inc"
printf '[include]\n\tpath = %s\n' "$T/hooks.inc" > "$T/h1/.gitconfig"
printf '[include]\n\tpath = %s\n' "$T/ignore.inc" > "$T/h3/.gitconfig"
export GIT_CONFIG_SYSTEM=/dev/null
pruefe "hooksPath aus eingebundener Datei wird erkannt" "schon gesetzt" anderes_home h1 bash "$SRC/install.sh"
GIT_CONFIG_SYSTEM="$T/hooks.inc" pruefe "systemweiter hooksPath wird erkannt" "schon gesetzt" anderes_home h2 bash "$SRC/install.sh"
pruefe "excludesFile aus eingebundener Datei bleibt aktiv" durch anderes_home h3 bash "$SRC/install.sh"
pruefe "  und wird nicht überstimmt" durch test "$(HOME="$T/h3" git -C / config --get core.excludesFile)" = /anderswo/ignore
cp -r "$SRC" "$T/h4/.config/git-leak-guard"
pruefe "Klon im Zielordner" "selbst das Installationsziel" anderes_home h4 bash "$T/h4/.config/git-leak-guard/install.sh"

# ---- Commit ----
git init -q "$T/repo"; cd "$T/repo" || exit 1
stripe="sk_""live_51AbCdEfGhIjKlMnOpQrStUv"
telegram="123456789"":$(printf 'Ab3%.0s' {1..11})xy"
wort="Geheim""-Wort-2026"
dollar='Abc$'"defGhi12345"

datei "sauberer Code geht durch" durch sauber.py 'print("hallo")'
datei "Stripe-Key" "gitleaks hat" s.py "STRIPE = \"$stripe\""
datei "Telegram-Token" "gitleaks hat" t.py "BOT = \"$telegram\""
datei "deutsches Passwort" "gitleaks hat" p.md "passwort = \"$wort\""
datei "URL mit Zugangsdaten" "gitleaks hat" u.py "url = \"ftp://nutzer:$wort@ftp.example.org/\""
datei "Passwort mit Dollarzeichen" "gitleaks hat" d.py "password = \"$dollar\""
datei "deutsches Passwort mit Dollarzeichen" "gitleaks hat" d.md "Passwort: $dollar"
datei "URL mit Dollarzeichen im Passwort" "gitleaks hat" d.py "url = \"ftp://nutzer:$dollar@ftp.example.org/\""
datei "Passwort mit Dollarzeichen am Anfang" "gitleaks hat" d.py "password = \"\$${dollar/\$/}\""
datei "Variablen gehen durch" durch var.sh 'password=''"$APP_PASSWORD"
password="${APP_PASSWORD_2}"
pass=$DB_PASS2;
passwort=$eingabe
$pass = $conf->dbPass;
$pass = $zeile["pass"];
url="ftp://nutzer:$FTP_PASS@ftp.example.org/"'
datei "Platzhalter und Parameter gehen durch" durch tpl.py 'text = f"""Passwort:      {pw}
"""
def f(passwort: str): pass
pw = passwort()
const USER = conf.APP_USER, PASS = conf.APP_PASS;'
datei "Umgebungsvariable geht durch" durch ok.py 'token = os.environ["APP_TOKEN"]'
datei "PDF, auch mit add -f" "dürfen nie ins Repo" kunde.pdf x
mkdir Bücher
datei "PDF mit Umlaut im Namen" "dürfen nie ins Repo" Müller.pdf x
datei "Schlüssel in Ordner mit Umlaut" "dürfen nie ins Repo" Bücher/k.pem x
datei "PDF mit Anführungszeichen im Namen" "dürfen nie ins Repo" 'a"b.pdf' x
datei "PDF mit Latin-1-Namen" "dürfen nie ins Repo" $'M\xfcller.pdf' x
datei "erlaubte Datei mit Umlaut geht durch" durch Übersicht.md x
datei ".env, auch mit add -f" "dürfen nie ins Repo" .env x
datei ".env.example geht durch" durch .env.example 'NAME='
echo x > .env
pruefe ".env wird von der Sperrliste ignoriert" durch git check-ignore -q .env
datei "privater Begriff im Inhalt" "Private Begriffe" e.py 'x = "Unterlagen projekt nachtigall"'
datei "privater Begriff im Dateinamen" "Private Begriffe" musterkunde.md x
datei "freigegebene Formulierung geht durch" durch w.md 'Musterkunde ist ein Platzhalter.'
datei "anderer Satz mit dem Begriff" "Private Begriffe" n.md 'Musterkunde anrufen'

for w in "$stripe" "$wort"; do
  echo "password = \"$w\"" > r.py; git add r.py
  aus=$(git commit -qm test 2>&1)
  if grep -qF 'r.py' <<< "$aus" && ! grep -qF -- "${w: -9}" <<< "$aus"; then echo "OK     Meldung nennt die Datei, aber nicht den Wert"
  else echo "FEHLER Meldung nennt den Wert oder nicht die Datei"; fehler=1; fi
  git reset -q --hard
done

head -c 22000000 /dev/zero > gross.dat; git add gross.dat
pruefe "Datei über 20 MB" "über 20 MB" git commit -qm test; git reset -q --hard

printf '\n' >> "$CONF/private-exceptions.txt"
datei "Leerzeile in den Ausnahmen schaltet nichts ab" "Private Begriffe" n.md 'Musterkunde anrufen'
cp "$CONF/private-terms.txt" "$T/terms"
echo '(' > "$CONF/private-terms.txt"
datei "kaputter regulärer Ausdruck sperrt" "ungültigen" n.md x
rm "$CONF/private-terms.txt"
datei "fehlende Begriffsliste sperrt" "fehlt oder ist leer" n.md x
cp "$T/terms" "$CONF/private-terms.txt"
GITLEAKS=/gibt/es/nicht datei "fehlendes gitleaks sperrt" "gitleaks fehlt" n.md x

# ---- Push (lokales Wegwerf-Ziel) ----
git init -q --bare "$T/ziel.git"; git remote add ziel "$T/ziel.git"
push() { git push -q ziel HEAD:main; }
heimlich() { git add -f "$@"; git commit -q --no-verify -m test; }   # am Commit-Hook vorbei
printf '#!/bin/bash\ncat > "%s"\n' "$T/eingabe" > .git/hooks/pre-push; chmod +x .git/hooks/pre-push
pruefe "sauberer Push geht durch" durch push
pruefe "repo-eigener pre-push läuft mit Eingabe" durch grep -q refs/heads/main "$T/eingabe"

echo "KEY = \"$stripe\"" > b.py; heimlich b.py
pruefe "Geheimnis nach --no-verify" "gitleaks-Fund" push; git reset -q --hard HEAD~1

head -c 3000 /dev/urandom > aaa.bin; echo 'Projekt-Nachtigall' > zzz.py; heimlich aaa.bin zzz.py
pruefe "privater Begriff hinter Binärdatei" "Private Begriffe" push
git rm -q zzz.py; git commit -qm weg
pruefe "Begriff nur im Zwischenstand" "Private Begriffe" push; git reset -q --hard HEAD~2

echo x > kd-12345.md; heimlich kd-12345.md
pruefe "privater Begriff nur im Dateinamen" "Private Begriffe" push; git reset -q --hard HEAD~1

# ---- Sichtbarkeit: Hook direkt aufrufen, gh ist eine Attrappe ----
printf '#!/bin/bash\n[ -n "$SICHT" ] && echo "$SICHT"\n' > "$T/bin/gh"; chmod +x "$T/bin/gh"
PATH="$T/bin:$PATH"
null=0000000000000000000000000000000000000000
hook() { export SICHT="$1"; echo "refs/heads/main ${3:-$(git rev-parse HEAD)} refs/heads/main ${4:-$null}" | "$CONF/hooks/pre-push" ziel "$2"; }
pruefe "privates Repo geht durch" durch hook PRIVATE git@github.com:example-org/internal.git
pruefe "öffentliches Repo ohne Freigabe" "steht nicht in" hook PUBLIC https://github.com/example-org/other.git
pruefe "GitHub.com in anderer Schreibweise" "steht nicht in" hook PUBLIC https://GitHub.com/example-org/other.git
pruefe "öffentliches Repo mit Freigabe geht durch" durch hook PUBLIC https://github.com/example-org/public-demo.git
pruefe "Sichtbarkeit unbekannt" "nicht prüfbar" hook "" https://github.com/example-org/public-demo.git
pruefe "Löschen eines Zweigs geht durch" durch hook PRIVATE git@github.com:example-org/internal.git "$null"
echo 'Musterkunde' > c.py; heimlich c.py
pruefe "unbekannter Stand am Ziel: ganze Historie geprüft" "Private Begriffe" hook PRIVATE git@github.com:example-org/internal.git "" "${null//0/1}"

# ---- Historienprüfung ----
mkdir -p Bücher; echo x > Müller.pdf; echo x > Bücher/k.pem; heimlich Müller.pdf Bücher/k.pem
aus=$(bash "$SRC/history-check.sh" "$T/repo" 2>&1)
if grep -q 'gitleaks: sauber' <<< "$aus" && grep -q '+Musterkunde$' <<< "$aus" \
  && grep -qx Müller.pdf <<< "$aus" && grep -qx Bücher/k.pem <<< "$aus"; then echo "OK     history-check"
else echo "FEHLER history-check"; echo "$aus"; fehler=1; fi

[ $fehler -eq 0 ] && echo "Alle Tests bestanden" || echo "Es gab Fehler"
exit $fehler
