#!/bin/bash
# Prüft die gesamte Historie eines Repos: Geheimnisse, private Begriffe, verbotene Dateien, Größe.
# Nur Bericht, ändert nichts. Aufruf: bash history-check.sh /pfad/zum/repo
CONF="${XDG_CONFIG_HOME:-$HOME/.config}/git-leak-guard"
. "$CONF/lib.sh" || exit 1
cd "${1:?Pfad zum Repo fehlt}" || exit 1
git rev-parse --git-dir >/dev/null || exit 1
echo "== $1"
echo "Commits: $(git rev-list --all --count)   Größe .git: $(du -sh "$(git rev-parse --git-common-dir)" | cut -f1)"
echo "--- gitleaks über die gesamte Historie"
"$GL" git . --verbose --redact --no-banner --log-level warn -c "$CFG" && echo "gitleaks: sauber"
echo "--- private Begriffe in der Historie (Anzahl, Zeile)"
git -c core.quotepath=false log --all -p --no-textconv --no-ext-diff --no-color | private_zeilen | cut -c1-120 | sort | uniq -c | sort -rn | head -10
echo "--- Dateien in der Historie, die meist nicht ins Repo gehören"
git log --all -z --name-only --format= | sort -zu | LC_ALL=C grep -zaEi '\.(pdf|db|sqlite3?|env|pem|key|jpg|jpeg|png|webp|mp4|zip|csv|xlsx|docx)$|(^|/)(credentials|secrets|memory)/|MEMORY\.md|USER\.md' | tr '\0' '\n' | head -30
echo "--- größte Objekte (Bytes, Pfad)"
git rev-list --objects --all | git cat-file --batch-check='%(objecttype) %(objectsize) %(rest)' | sed -n 's/^blob //p' | sort -n | tail -5
