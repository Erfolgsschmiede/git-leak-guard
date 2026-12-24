# Gemeinsamer Teil der Hooks. Wird eingelesen, nicht direkt gestartet.
# Erwartet: CONF = Ordner mit gitleaks.toml und den Listen.
GL="${GITLEAKS:-$(command -v gitleaks)}"
CFG="$CONF/gitleaks.toml"
TERMS="$CONF/private-terms.txt"
EXCEPTIONS="$CONF/private-exceptions.txt"
APPROVED="$CONF/public-repos.txt"

stopp() { echo "STOPP: $1"; exit 1; }

# Liste ohne Leerzeilen, Kommentare und Windows-Zeilenenden ausgeben.
# Wichtig: Eine Leerzeile würde bei grep -f auf jede Zeile passen.
liste() { [ -f "$1" ] && tr -d '\r' < "$1" | grep -vE '^[[:space:]]*(#|$)'; }

# Filter: Zeilen mit privaten Begriffen, ohne die Zeilen mit freigegebenen Formulierungen
private_zeilen() { grep -avFf <(liste "$EXCEPTIONS") | grep -aiEf <(liste "$TERMS"); }

[ -x "$GL" ] || stopp "gitleaks fehlt (weder im PATH noch in \$GITLEAKS). Ohne Prüfung geht nichts durch."
[ -f "$CFG" ] || stopp "$CFG fehlt."
[ -n "$(liste "$TERMS")" ] || stopp "$TERMS fehlt oder ist leer."
grep -qiEf <(liste "$TERMS") /dev/null
[ $? -le 1 ] || stopp "$TERMS enthält einen ungültigen regulären Ausdruck."
