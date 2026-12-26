#!/usr/bin/env bash
# Supervisor: read, approve, reject or undo proposals.
. "$(dirname "${BASH_SOURCE[0]}")/common.sh"
cmd="${1:-help}"; shift || true

pick() { # sets id, ref, sha
  id="${1#proposal/}"; [ -n "$id" ] || die "which proposal? Run list."
  ref="origin/proposal/$id"
  sha="$(git rev-parse -q --verify "$ref")" || die "no waiting proposal called $id. Run list."
}
# A reminder, not a lock: the real lock is the branch rule on GitHub.
need_supervisor() {
  need_identity
  [ -n "$SUPERVISORS" ] || die "team.conf has no SUPERVISORS."
  local me; me="$(git config user.email | tr 'A-Z' 'a-z')"
  [[ " $(tr 'A-Z' 'a-z' <<< "$SUPERVISORS") " == *" $me "* ]] || die "$me is not a supervisor of these skills. If that is not your email, run: whoami \"Name\" \"email\""
}
need_read() {
  [ "$(cat "$STATE/read/${id//\//_}" 2>/dev/null)" = "$sha" ] ||
    die "read this version first: show $id   (it is new, or it changed since you read it)"
}
fresh_main() { git reset -q --hard && git checkout -q -B "$MAIN_BRANCH" "origin/$MAIN_BRANCH" || die "could not open the approved version."; }

case "$cmd" in
whoami) save_identity "${1:-}" "${2:-}" ;;

list)
  open_clone review; n=0
  for r in $(git for-each-ref --sort=committerdate --format='%(refname:lstrip=3)' refs/remotes/origin/proposal); do
    git merge-base --is-ancestor "origin/$r" "origin/$MAIN_BRANCH" && continue  # already merged on GitHub
    n=$((n+1)); echo "${r#proposal/}"; git log -1 --format='   %s%n   by %an, %ar' "origin/$r"
  done
  echo "$n waiting." ;;

show)
  open_clone review; pick "${1:-}"
  base="$(git merge-base "origin/$MAIN_BRANCH" "$ref")"
  git log --format='%s%nby %an <%ae>, %ar%n%n%b' "$base..$ref"
  git diff --no-color --no-renames "$base" "$ref"
  echo "----"
  check_change "$base" "$ref" no && echo "Check passed."
  git merge-tree --write-tree "origin/$MAIN_BRANCH" "$ref" >/dev/null 2>&1 || echo "ATTENTION: conflicts with a change approved in the meantime"
  mkdir -p "$STATE/read"; echo "$sha" > "$STATE/read/${id//\//_}" ;;

approve)
  open_clone review; need_supervisor; pick "${1:-}"; need_read
  [ "$(git log -1 --format=%ae "$ref" | tr 'A-Z' 'a-z')" != "$(git config user.email | tr 'A-Z' 'a-z')" ] || [ "${2:-}" = --own ] ||
    die "this is your own proposal. Ask another supervisor, or add --own to approve it yourself."
  check_change "$(git merge-base "origin/$MAIN_BRANCH" "$ref")" "$ref" no >/dev/null || die "the check refuses this proposal. Run show to see why."
  fresh_main
  if ! git merge -q --no-ff -m "Approved: $(git log -1 --format=%s "$ref")" -m "Approved by $(git config user.name)" -m "Proposal-Id: $id" "$sha" >/dev/null 2>&1; then
    git merge --abort 2>/dev/null; fresh_main
    die "conflict: another approved change touched the same lines. Nothing was changed. Reject it and ask the author to propose it again on the new version."
  fi
  git push -q --atomic origin "$MAIN_BRANCH" --force-with-lease="refs/heads/proposal/$id:$sha" ":refs/heads/proposal/$id" ||
    { git reset -q --hard "origin/$MAIN_BRANCH"; die "could not publish. Nothing was changed. If GitHub protects $MAIN_BRANCH, approve on the pull request page."; }
  echo "Approved: $id. Everyone gets it the next time they use the skill." ;;

reject)
  reason="$(tr '\n' ' ' <<< "${2:-}" | sed 's/ *$//')"; [ -n "$reason" ] || die 'usage: reject <proposal> "<reason>"'
  open_clone review; need_supervisor; pick "${1:-}"; need_read
  c="$(git commit-tree "$sha^{tree}" -p "$sha" -m "Rejected by $(git config user.name)" -m "Reason: $reason")" || die "could not save the reason."
  git push -q --atomic origin --force-with-lease="refs/heads/proposal/$id:$sha" "$c:refs/heads/rejected/$id" ":refs/heads/proposal/$id" ||
    die "could not reject it. Nothing was changed."
  echo "Rejected: $id. The author sees the reason with: status" ;;

history)
  open_clone review
  git log --first-parent --date=short --format='%ad  %s%n            %(trailers:key=Proposal-Id,valueonly)' "origin/$MAIN_BRANCH" | sed '/^ *$/d' | head -60 ;;

undo)
  reason="$(tr '\n' ' ' <<< "${2:-}" | sed 's/ *$//')"; id="${1#proposal/}"
  [ -n "$id" ] && [ -n "$reason" ] || die 'usage: undo <proposal> "<reason>"'
  open_clone review; need_supervisor
  c="$(git log --first-parent -1 --format=%H --fixed-strings --grep="Proposal-Id: $id" --grep="proposal/$id" "origin/$MAIN_BRANCH")"
  [ -n "$c" ] || die "no approved proposal called $id. Run history."
  fresh_main
  m=(); git rev-parse -q --verify "$c^2" >/dev/null && m=(-m 1)
  git revert --no-commit "${m[@]}" "$c" >/dev/null 2>&1 ||
    { git revert --abort 2>/dev/null; fresh_main; die "later changes depend on this one. Nothing was changed. Propose a correction instead."; }
  git commit -q -m "Undone: $id" -m "Reason: $reason" -m "Proposal-Undone: $id" || die "already undone."
  git push -q origin "$MAIN_BRANCH" || { git reset -q --hard "origin/$MAIN_BRANCH"; die "could not publish. Nothing was changed."; }
  echo "Undone: $id. Everyone goes back to the previous rule the next time they use the skill." ;;

*) echo 'usage: review.sh list | show <proposal> | approve <proposal> | reject <proposal> "<reason>" | history | undo <proposal> "<reason>" | whoami "Name" "email"' ;;
esac
