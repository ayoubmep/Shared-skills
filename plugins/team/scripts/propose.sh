#!/usr/bin/env bash
# Propose an improvement to a team skill.
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"
cmd="${1:-help}"; shift || true

current() {
  branch="$(git symbolic-ref -q --short HEAD || true)"
  [[ "$branch" == proposal/* ]] || die "no draft is open. Run: start <skill>"
}
stage() { git add -A; tree="$(git write-tree)"; }

case "$cmd" in
whoami) save_identity "${1:-}" "${2:-}" ;;

list)
  open_clone drafts
  for f in $(git ls-tree --name-only "origin/$MAIN_BRANCH:$SKILLS"); do
    [[ " $PROTECTED " == *" $f "* ]] && continue
    echo "$f: $(git show "origin/$MAIN_BRANCH:$SKILLS/$f/SKILL.md" | sed -n 's/^description: *//p' | head -1)"
  done ;;

start)
  skill="${1:-}"; new="${2:-}"
  [[ "$skill" =~ ^[a-z0-9][a-z0-9-]{1,50}$ ]] || die "usage: start <skill>   (small letters, digits and dashes)"
  [[ " $PROTECTED " == *" $skill "* ]] && die "$skill runs the approval system and cannot be changed by a proposal."
  open_clone drafts; need_identity
  [ -z "$(git status --porcelain)" ] || die "a draft is already open and not sent. Run check, send or cancel first."
  if git cat-file -e "origin/$MAIN_BRANCH:$SKILLS/$skill/SKILL.md" 2>/dev/null; then
    [ "$new" = --new ] && die "$skill already exists."
  elif [ "$new" != --new ]; then die "there is no skill called $skill. Run list, or add --new to create it."; fi
  who="$(slug "$(git config user.name)")"
  git checkout -q --no-track -B "proposal/${who:-member}/$skill-$(date +%Y%m%d-%H%M%S)" "origin/$MAIN_BRANCH" || die "could not open a draft."
  file="$PWD/$SKILLS/$skill/SKILL.md"
  if [ "$new" = --new ]; then
    mkdir -p "$(dirname "$file")"
    printf -- '---\nname: %s\ndescription: \n---\n\n# %s\n' "$skill" "$skill" > "$file"
  fi
  command -v cygpath >/dev/null && file="$(cygpath -m "$file")"
  echo "Draft open. Edit this file: $file" ;;

check)
  open_clone drafts; current; stage
  git diff --cached --no-color "$(git merge-base HEAD "origin/$MAIN_BRANCH")"
  echo "----"
  check_change "$(git merge-base HEAD "origin/$MAIN_BRANCH")" "$tree" yes || die "fix the lines marked REFUSED."
  echo "Check passed." ;;

send)
  title="${1:-}"; why="${2:-}"
  [ -n "$title" ] && [ -n "$why" ] || die 'usage: send "<short title>" "<why>"'
  open_clone drafts; need_identity; current; stage
  check_change "$(git merge-base HEAD "origin/$MAIN_BRANCH")" "$tree" yes || die "fix the lines marked REFUSED."
  id="${branch#proposal/}"
  [ -z "$(git status --porcelain)" ] || git commit -q -m "$title" -m "$why" -m "Proposal-Id: $id" || die "could not save the proposal."
  git push -q origin "$branch" || die "could not send the proposal. The draft is kept: run send again."
  grep -qxF "$id" "$STATE/sent" 2>/dev/null || echo "$id" >> "$STATE/sent"
  git checkout -q --detach "origin/$MAIN_BRANCH"
  echo "Sent: $id"
  if [[ "$REPO_URL" =~ github\.com[:/]([^/]+/[^/]+)$ ]]; then
    gh_repo="${BASH_REMATCH[1]%.git}"
    if command -v gh >/dev/null && gh auth status >/dev/null 2>&1 &&
       link="$(gh pr create --repo "$gh_repo" --base "$MAIN_BRANCH" --head "$branch" --title "$title" --body "$why" 2>/dev/null)"; then
      echo "The supervisor can review it here: $link"
    else
      echo "One click left. Open this link and press \"Create pull request\":"
      echo "https://github.com/$gh_repo/compare/$MAIN_BRANCH...$branch?expand=1"
    fi
  else echo "The supervisor will see it in their list."; fi ;;

cancel)
  open_clone drafts; current
  git reset -q --hard && git clean -qfd -- "$SKILLS" && git checkout -q --detach "origin/$MAIN_BRANCH" && git branch -q -D "$branch"
  echo "Draft deleted. Nothing was sent." ;;

status)
  open_clone drafts
  [ -s "$STATE/sent" ] || { echo "You have not sent any proposal from this PC."; exit 0; }
  while IFS= read -r id; do
    if [ -n "$(git log -1 --format=%h --fixed-strings --grep="Proposal-Undone: $id" "origin/$MAIN_BRANCH")" ]; then
      echo "UNDONE    $id: $(git log -1 --format=%b --fixed-strings --grep="Proposal-Undone: $id" "origin/$MAIN_BRANCH" | sed -n 's/^Reason: //p')"
    elif [ -n "$(git log -1 --format=%h --fixed-strings --grep="Proposal-Id: $id" "origin/$MAIN_BRANCH")" ]; then echo "APPROVED  $id"
    elif git rev-parse -q --verify "origin/rejected/$id" >/dev/null; then
      echo "REJECTED  $id: $(git log -1 --format=%b "origin/rejected/$id" | sed -n 's/^Reason: //p')"
    elif git rev-parse -q --verify "origin/proposal/$id" >/dev/null; then echo "WAITING   $id"
    else echo "CLOSED    $id: see the pull request on GitHub for the reason"; fi
  done < "$STATE/sent" ;;

*) echo 'usage: propose.sh list | start <skill> [--new] | check | send "<title>" "<why>" | cancel | status | whoami "Name" "email"' ;;
esac
