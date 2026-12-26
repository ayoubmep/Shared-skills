# Shared by propose.sh and review.sh. Needs only git and bash.
set -uo pipefail
export LC_ALL=C.UTF-8 GIT_TERMINAL_PROMPT=0 GIT_MERGE_AUTOEDIT=no
HERE="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
REPO_URL="" MAIN_BRANCH="main" SUPERVISORS="" STATE_DIR=""
. "$HERE/../team.conf"
REPO_URL="${TEAM_SKILLS_REPO:-$REPO_URL}"
STATE="${TEAM_SKILLS_HOME:-${STATE_DIR:-$HOME/.team-skills}}"
SKILLS="plugins/team/skills"
PROTECTED="improve-skill review-proposals"

die() { echo "STOP: $*" >&2; exit 1; }
slug() { printf '%s' "$1" | iconv -f UTF-8 -t ASCII//TRANSLIT 2>/dev/null | tr 'A-Z' 'a-z' | tr -cs 'a-z0-9' '-' | sed 's/^-*//;s/-*$//' | cut -c1-40; }

# A private copy of the repo, separate from the installed plugin.
open_clone() { # name
  [ -n "$REPO_URL" ] || die "team.conf has no REPO_URL. The person who set up the repo must fill it in."
  CLONE="$STATE/$1"
  mkdir -p "$STATE"
  if [ ! -d "$CLONE/.git" ]; then
    git clone -q -c core.autocrlf=false -c core.symlinks=false "$REPO_URL" "$CLONE" ||
      die "cannot open $REPO_URL. Check your internet connection and that you have access to the repo."
  fi
  cd "$CLONE" || die "cannot open $CLONE"
  git remote set-url origin "$REPO_URL"
  git config core.quotepath false
  git fetch -q --prune origin || die "cannot reach $REPO_URL. Check your internet connection and your access."
  if [ -f "$STATE/identity" ]; then
    git config user.name "$(sed -n 1p "$STATE/identity")"
    git config user.email "$(sed -n 2p "$STATE/identity")"
  fi
}

need_identity() {
  [ -n "$(git config user.name)" ] && [ -n "$(git config user.email)" ] ||
    die "git does not know who you are. Ask the user for their name and email, then run: whoami \"Name\" \"email\""
}

save_identity() { # name email
  [ -n "${1:-}" ] && [[ "${2:-}" == *@*.* ]] || die 'usage: whoami "Name" "email"'
  mkdir -p "$STATE"; printf '%s\n%s\n' "$1" "$2" > "$STATE/identity"
  echo "Saved: $1 <$2>"
}

# check_change <base> <head> <strict: yes|no>
# REFUSED stops a proposal. ATTENTION is for the supervisor to read.
check_change() {
  local base="$1" head="$2" strict="$3" bad=0 f mode s added words w hits
  local files; files="$(git diff --no-renames --name-only "$base" "$head")"
  [ -n "$files" ] || { echo "REFUSED: nothing changed."; return 1; }
  local touched=""
  while IFS= read -r f; do
    if [[ "$f" != "$SKILLS"/*/* ]]; then
      if [ "$strict" = yes ]; then echo "REFUSED: $f is not part of a skill."; bad=1
      else echo "ATTENTION: changes $f, which is not a skill"; fi
      continue
    fi
    s="${f#"$SKILLS"/}"; s="${s%%/*}"; touched="$touched $s"
    if [[ " $PROTECTED " == *" $s "* ]]; then
      if [ "$strict" = yes ]; then echo "REFUSED: $s runs the approval system and cannot be changed by a proposal."; bad=1
      else echo "ATTENTION: changes $s, part of the approval system"; fi
    fi
    mode="$(git ls-tree "$head" -- "$f" | cut -d' ' -f1)"
    [ "$mode" = 120000 ] && { echo "REFUSED: $f is a link."; bad=1; }
    [ -n "$mode" ] && [[ "$f" != *.md ]] && echo "ATTENTION: adds or changes a file that is not text for Claude: $f"
    if [ "$(git diff --numstat "$base" "$head" -- "$f" | cut -f1)" = "-" ]; then echo "REFUSED: $f is not a text file."; bad=1; fi
  done <<< "$files"

  for s in $(printf '%s\n' $touched | sort -u); do
    if ! git cat-file -e "$head:$SKILLS/$s/SKILL.md" 2>/dev/null; then
      if [ -z "$(git ls-tree -r --name-only "$head" -- "$SKILLS/$s")" ]; then echo "ATTENTION: deletes the whole skill $s"
      else echo "REFUSED: $s has no SKILL.md."; bad=1; fi
      continue
    fi
    local text front; text="$(git show "$head:$SKILLS/$s/SKILL.md")"
    front="$(printf '%s\n' "$text" | awk 'NR==1&&$0!="---"{exit} NR>1&&$0=="---"{ok=1;exit} NR>1{l=l $0 "\n"} END{if(ok)printf "%s",l}')"
    grep -qE "^name: *$s *$" <<< "$front" || { echo "REFUSED: the top of $s/SKILL.md must say \"name: $s\"."; bad=1; }
    grep -qE '^description: *[^ ].{20,}' <<< "$front" || { echo "REFUSED: $s/SKILL.md needs a description that says when to use it."; bad=1; }
    [ "$(printf '%s\n' "$text" | wc -l)" -le 400 ] || { echo "REFUSED: $s/SKILL.md is over 400 lines. Shorten it."; bad=1; }
  done

  added="$(git diff --no-renames -U0 "$base" "$head" | grep -E '^\+' | grep -vE '^\+\+\+ ' | cut -c2-)"
  words="$(git show "origin/$MAIN_BRANCH:blocked-words.txt" 2>/dev/null | tr -d '\r' | grep -vE '^[[:space:]]*(#|$)')"
  while IFS= read -r w; do
    [ -n "$w" ] && grep -qiF -- "$w" <<< "$added$files" && { echo "REFUSED: contains the blocked name \"$w\"."; bad=1; }
  done <<< "$words"
  hits="$(grep -oE '[A-Za-z0-9._%+-]+@[A-Za-z0-9-]+\.[A-Za-z]{2,}' <<< "$added" | head -1)"
  [ -n "$hits" ] && { echo "REFUSED: contains an email address: $hits"; bad=1; }
  hits="$(grep -oiE '([a-z]:\\Users\\|/Users/|/home/)[^ \\/]+' <<< "$added" | head -1)"
  [ -n "$hits" ] && { echo "REFUSED: contains a personal folder: $hits"; bad=1; }
  hits="$(grep -E '!`|^(allowed-tools|hooks|context|model):|https?://|(^|[^a-z])(curl|wget|irm|iwr|iex|sudo|rm|del|Remove-Item|Invoke-Expression|powershell|cmd)([^a-z]|$)' <<< "$added" | head -5)"
  [ -n "$hits" ] && while IFS= read -r w; do echo "ATTENTION: can run a command or open a link: $w"; done <<< "$hits"
  return $bad
}
