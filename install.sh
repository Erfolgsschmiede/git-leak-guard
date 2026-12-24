#!/bin/bash
# Richtet die Hooks für alle Git-Repos des angemeldeten Benutzers ein.
set -e
SRC="$(cd "$(dirname "$0")" && pwd)"
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/git-leak-guard"

if [ "$SRC" -ef "$CONF" ]; then
  echo "STOPP: Dieser Ordner ist selbst das Installationsziel. Bitte an einen anderen Ort legen. Nichts geändert."; exit 1
fi

# Außerhalb eines Repos lesen: systemweite, globale und per include eingebundene Werte
alt=$(git -C / config --get core.hooksPath || true)
if [ -n "$alt" ] && [ "$alt" != "$CONF/hooks" ]; then
  echo "STOPP: core.hooksPath ist schon gesetzt ($alt). Nichts geändert."; exit 1
fi

mkdir -p "$CONF/hooks"
cp "$SRC/lib.sh" "$CONF/"
cp "$SRC/hooks/pre-commit" "$SRC/hooks/pre-push" "$CONF/hooks/"
chmod +x "$CONF/hooks/pre-commit" "$CONF/hooks/pre-push"

# Eigene Anpassungen bleiben bei erneutem Lauf erhalten
[ -e "$CONF/gitleaks.toml" ] || cp "$SRC/gitleaks.toml" "$CONF/"
[ -e "$CONF/ignore" ] || cp "$SRC/ignore" "$CONF/"
for n in private-terms private-exceptions public-repos; do
  [ -e "$CONF/$n.txt" ] || cp "$SRC/$n.example.txt" "$CONF/$n.txt"
done

git config --global core.hooksPath "$CONF/hooks"

alt=$(git -C / config --get core.excludesFile || true)
if [ -z "$alt" ] && [ -e "${XDG_CONFIG_HOME:-$HOME/.config}/git/ignore" ]; then
  alt="${XDG_CONFIG_HOME:-$HOME/.config}/git/ignore"
fi
if [ -z "$alt" ] || [ "$alt" = "$CONF/ignore" ]; then
  git config --global core.excludesFile "$CONF/ignore"
else
  echo "Hinweis: Globale Sperrliste $alt bleibt aktiv. Bei Bedarf Zeilen aus $CONF/ignore übernehmen."
fi

echo "Installiert in $CONF"
echo "Jetzt $CONF/private-terms.txt mit eigenen Begriffen füllen, die Beispiele sind erfunden."
