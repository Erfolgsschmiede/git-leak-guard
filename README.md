# git-leak-guard

Global Git hooks that check every commit and push of one user account for secrets, private terms and unwanted files. They also stop pushes to public GitHub repositories that you have not approved.

## What it does

**pre-commit** stops a commit if it contains

1. forbidden files (`.env`, keys, databases, PDFs, mail files and similar), even when added with `git add -f`
2. files larger than 20 MB
3. a term from your private list, in file names or content
4. a finding from [gitleaks](https://github.com/gitleaks/gitleaks), using its default rules plus rules for German spellings such as `Passwort:`

**pre-push** repeats checks 3 and 4 on all outgoing commits, including intermediate states. For GitHub remotes it asks `gh` for the visibility of the target. Any repository that is not private must be on your approval list. If the visibility cannot be determined, the push stops.

Missing tools or lists stop the commit or push. If a repository has its own executable `pre-commit` or `pre-push` in `.git/hooks`, it runs afterwards.

## Installation

You need Bash, Git, gitleaks (tested with 8.30.1), and the GitHub CLI `gh` (logged in) for pushes to GitHub.

Clone or download this repository to a folder of its own, not to `~/.config/git-leak-guard`, which is the installation target. Then run in that folder:

```sh
bash install.sh
```

The script copies everything to `~/.config/git-leak-guard` (or below `$XDG_CONFIG_HOME`) and sets `core.hooksPath` in your global Git configuration. It stops if `core.hooksPath` already points elsewhere, including values from system-wide or included configuration files. It sets `core.excludesFile` to the supplied `ignore` file only if you have no global ignore file yet. That list is strict and also covers images, CSV files and archives, so adjust it to your needs.

Then edit these files in `~/.config/git-leak-guard`. The installed entries are invented examples. Do not commit your own versions.

| File | Content |
|---|---|
| `private-terms.txt` | one extended regular expression per line, case-insensitive |
| `private-exceptions.txt` | fixed text; a line containing it is not checked for private terms |
| `public-repos.txt` | approved public repositories as `owner/name` |

If gitleaks is not in your `PATH`, set `GITLEAKS` to the full path of the program.

Running `install.sh` again updates the hooks and keeps your lists, `gitleaks.toml` and `ignore`. To get corrected rules as well, copy the new `gitleaks.toml` over the installed one or merge your changes.

To uninstall (skip the second line if you kept your own ignore file):

```sh
git config --global --unset core.hooksPath
git config --global --unset core.excludesFile
rm -r ~/.config/git-leak-guard
```

## Example

With the term `Projekt[ -]Nachtigall` in `private-terms.txt`:

```console
$ echo "Notes on Projekt Nachtigall" > notes.md
$ git add notes.md && git commit -m "Add notes"
STOPP: Private Begriffe (Liste /home/user/.config/git-leak-guard/private-terms.txt) in:
  notes.md
Datei lokal lassen (.gitignore) oder die Stelle neutral formulieren.
```

Messages are in German. `STOPP` means that nothing was committed or pushed.

To check the existing history of a repository (report only, after installation):

```sh
bash history-check.sh /path/to/repo
```

## Tests

```sh
bash tests/run.sh
```

The tests run in a temporary `HOME` with a stub for `gh`. They do not touch your Git configuration and need no network.

## Limits

- `git commit --no-verify` and `git push --no-verify` skip the hooks. They protect against mistakes, not against intent, and do not replace checks on the server.
- Patterns do not find everything. Unknown key formats, encoded values, UTF-16 text files and private terms missing from your list pass. False alarms also occur.
- A value that starts with `$` and looks like a variable name (`$name`, `$NAME_2`, `${name}`) counts as a variable, not as a password.
- Commit messages, author names and mail addresses are not checked.
- The push check does not look inside binary files. Text files marked `-diff` or `binary` in `.gitattributes` count as binary there, and gitleaks skips them at commit as well. gitleaks does not scan merge commits.
- gitleaks accepts exceptions made in a repository, such as `gitleaks:allow` comments and `.gitleaksignore`.
- Visibility is checked only if the remote URL contains `github.com` (in any letter case). Other hosts and SSH host aliases are not recognized. A repository that becomes public later is not noticed.
- A repository with its own `core.hooksPath` (some hook managers set this) does not use these hooks. Conversely, the global setting disables hooks other than `pre-commit` and `pre-push` in `.git/hooks`.
- For a new branch the whole history is checked, which can take time in large repositories.
- Tested on Linux only.

## Deutsch

Globale Git-Hooks für alle Repos eines Benutzerkontos. Der Commit-Hook sperrt verbotene Dateien, Dateien über 20 MB, Begriffe aus einer eigenen privaten Liste und Funde von gitleaks. Der Push-Hook prüft alle ausgehenden Commits erneut und lässt Pushes in öffentliche GitHub-Repos nur zu, wenn das Repo auf der Freigabeliste steht.

Einrichtung mit `bash install.sh`, danach die Listen in `~/.config/git-leak-guard` mit eigenen Einträgen füllen. Die Hooks lassen sich mit `--no-verify` umgehen, und Muster finden nicht alles. Eine Prüfung auf dem Server ersetzen sie nicht.

## License

MIT, see [LICENSE](LICENSE).
