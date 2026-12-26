#!/usr/bin/env bash
# Runs by itself (hooks/hooks.json) when a conversation starts and when a team skill is used.
# Asks the company's repository for the approved version. If it is newer than the installed one, gives it to Claude.
event="${1:-}"; input="$(cat)"; skill=""
if [ "$event" != SessionStart ]; then
  skill="$(grep -oE '"(skill|command_name)"[[:space:]]*:[[:space:]]*"[^"]*"' <<< "$input" | head -1 | sed 's/.*"\([^"]*\)"$/\1/')"
  skill="${skill#/}"
  case "$skill" in team:*) prefix=yes; skill="${skill#team:}" ;; *) prefix=no ;; esac
  [[ "$skill" =~ ^[a-z0-9][a-z0-9-]*$ ]] || exit 0
  # some versions may send the name without "team:"
  [ $prefix = yes ] || [ -d "$(dirname "${BASH_SOURCE[0]}")/../skills/$skill" ] || exit 0
fi
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"
[ -n "$REPO_URL" ] || exit 0
export GCM_INTERACTIVE=never   # never open a sign-in window from here

say() { # text for Claude, as JSON
  local t; t="$(printf '%s' "$1" | tr -d '\r\000-\010\013\014\016-\037' | sed 's/\\/\\\\/g; s/"/\\"/g; s/\t/\\t/g' | awk '{printf "%s\\n", $0}')"
  printf '{"hookSpecificOutput":{"hookEventName":"%s","additionalContext":"%s"}}\n' "$event" "$t"; exit 0
}
win() { if command -v cygpath >/dev/null; then cygpath -m "$1"; else printf '%s' "$1"; fi; }

store="$STATE/latest"; mkdir -p "$store"; repo="$store/repo.git"
[ -d "$repo" ] || git init -q --bare "$repo"
get() { timeout 15 git --git-dir="$repo" fetch -q --depth 1 "$REPO_URL" "+refs/heads/$MAIN_BRANCH:refs/heads/approved" 2>/dev/null; }
fresh=yes; get || { sleep 1; get; } || fresh=no
warn="The team's skills could not be checked for a newer version. Tell the user in one short line: the team skills may not be the latest, check the internet connection or the access to the company's repository."
sha="$(git --git-dir="$repo" rev-parse -q --verify refs/heads/approved)" || say "$warn"

# One folder per approved version, written once.
new="$store/$sha"
if [ ! -d "$new" ]; then
  tmp="$(mktemp -d "$store/tmp.XXXXXX")"
  git --git-dir="$repo" -c core.autocrlf=false archive "$sha" plugins/team | tar -xf - -C "$tmp" && mv -T "$tmp" "$new" 2>/dev/null
  [ -d "$new" ] || say "$warn"
fi
new="$new/plugins/team"; old="$(cd "$HERE/.." && pwd)"
same() { diff -rq --strip-trailing-cr "$old/skills/$1" "$new/skills/$1" >/dev/null 2>&1; }

if [ "$event" = SessionStart ]; then
  out=""
  for d in "$new"/skills/*/; do
    s="$(basename "$d")"; [ -d "$old/skills/$s" ] && continue
    out="$out
- team:$s: $(sed -n 's/^description: *//p' "$d/SKILL.md" | head -1)
  File: $(win "$d")SKILL.md"
  done
  [ -n "$out" ] && out="The team approved new skills that are not in your skill list yet. When one fits the request, read its file and follow it:$out"
  [ "$fresh" = yes ] || out="$warn
$out"
  [ -n "$out" ] && say "$out"
  exit 0
fi

note=""; [ "$fresh" = yes ] || note="$warn

"
if [ ! -f "$new/skills/$skill/SKILL.md" ]; then
  [ -d "$old/skills/$skill" ] && say "${note}The supervisor withdrew the team skill \"$skill\". Do not follow it. Tell the user."
elif ! same "$skill"; then
  file="$(win "$new/skills/$skill")/SKILL.md"
  text="$(sed "s|\${CLAUDE_PLUGIN_ROOT}|$(win "$new")|g; s|\${CLAUDE_SKILL_DIR}|$(win "$new/skills/$skill")|g" "$file")"
  head="${note}The supervisor approved a newer version of the team skill \"$skill\". It replaces the installed text completely: where they differ, follow only the newer version."
  if [ "${#text}" -le 7000 ]; then say "$head

$text"
  else say "$head Read it now, before anything else: $file"; fi
fi
[ -n "$note" ] && say "$note"
exit 0
