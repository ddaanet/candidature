#!/usr/bin/env bash
# Hook SessionStart, lancé en arrière-plan : installe la dépendance npm du
# harnais LinkedIn (playwright-core) dans tools/linkedin-harness/ de l'arbre
# du plugin, par `npm ci --omit=dev` depuis package-lock.json. L'arbre est un
# répertoire de cache par version, une mise à jour du plugin repart donc d'une
# installation neuve, sans migration.
#
# Une installation faite par ce hook laisse un marqueur dans node_modules/, et
# les sessions suivantes ne font rien. Un node_modules/ sans marqueur qui porte
# déjà playwright-core est celui d'une copie de développement, laissé tel quel.
# Sans node ni npm, le hook le dit en une ligne sur systemMessage. Un échec
# garde son journal et le nomme, une réussite le supprime.
#
# Plusieurs sessions peuvent démarrer ensemble dans le même arbre, d'où le
# verrou par répertoire. Un verrou de plus de dix minutes est celui d'une
# installation morte, repris. Une session qui trouve le verrou tenu sort sans
# rien dire, celle qui le tient rendra compte.
set -uo pipefail

root="$(CDPATH='' cd -P -- "${0%/*}/../.." && pwd)"
harness="$root/tools/linkedin-harness"
modules="$harness/node_modules"
marker="$modules/.installe-par-le-plugin-candidature"
lock="$harness/.npm-ci.lock"
log="$harness/.npm-ci.log"

main() {
  [[ -e $marker ]] && exit 0
  # Copie de développement, installée à la main.
  [[ -e "$modules/playwright-core/package.json" ]] && exit 0
  if ! command -v node >/dev/null 2>&1 || ! command -v npm >/dev/null 2>&1; then
    say "candidature : node ou npm introuvable, le harnais LinkedIn ne peut pas s'installer. Installer Node.js puis relancer Claude Code."
    exit 0
  fi
  find "$lock" -maxdepth 0 -mmin +10 -exec rmdir {} + 2>/dev/null
  mkdir "$lock" 2>/dev/null || exit 0
  trap 'rmdir "$lock" 2>/dev/null' EXIT
  # Une autre session a pu finir pendant qu'on vérifiait.
  [[ -e $marker ]] && exit 0
  if (cd "$harness" && npm ci --omit=dev --no-audit --no-fund) >"$log" 2>&1 &&
    [[ -e "$modules/playwright-core/package.json" ]]; then
    touch "$marker"
    rm -f "$log"
    say "candidature : harnais LinkedIn installé dans $harness"
  else
    say "candidature : échec de l'installation du harnais LinkedIn (journal : $log)."
  fi
}

# say <texte> : le JSON sur stdout, construit par printf faute de mieux
# garanti. Le texte porte des chemins, la barre oblique inverse et le
# guillemet sont échappés. Un chemin contenant un saut de ligne n'est pas géré.
say() {
  local msg="${1//\\/\\\\}"
  msg="${msg//\"/\\\"}"
  printf '{"systemMessage": "%s"}\n' "$msg"
}

main "$@"
