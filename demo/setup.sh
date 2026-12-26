#!/usr/bin/env bash
# Builds a pretend team on this PC: a server, and two proposals waiting for the supervisor (you).
set -euo pipefail
ROOT="$(cd "$(dirname "$0")/.." && pwd)"; DEMO="$1"
if command -v cygpath >/dev/null; then DEMO="$(cygpath -m "$DEMO")"; fi
[ ! -e "$DEMO" ] || { echo "STOP: $DEMO already exists."; exit 1; }
mkdir -p "$DEMO/src" "$DEMO/you"
cp -r "$ROOT/.claude-plugin" "$ROOT/plugins" "$ROOT/blocked-words.txt" "$ROOT/.gitattributes" "$DEMO/src/"
printf 'REPO_URL="%s"\nMAIN_BRANCH="main"\nSUPERVISORS="you@demo.test"\nSTATE_DIR="%s"\n' "$DEMO/server.git" "$DEMO/you" > "$DEMO/src/plugins/team/team.conf"
printf 'Villa Example\n' >> "$DEMO/src/blocked-words.txt"
printf 'You (demo)\nyou@demo.test\n' > "$DEMO/you/identity"
git -c init.defaultBranch=main init -q "$DEMO/src"
git -C "$DEMO/src" add -A 2>/dev/null
git -C "$DEMO/src" -c user.name=Setup -c user.email=setup@demo.test commit -qm "First version"
git clone -q --bare "$DEMO/src" "$DEMO/server.git"
git clone -q -c core.autocrlf=false "$DEMO/server.git" "$DEMO/installed"
# after each approval, the installed copy receives the new version
printf '#!/bin/sh\nunset GIT_DIR\ngit -C "%s/installed" pull -q --ff-only\n' "$DEMO" > "$DEMO/server.git/hooks/post-update"
chmod +x "$DEMO/server.git/hooks/post-update"
propose() { # name email sed-expression title why
  export TEAM_SKILLS_HOME="$DEMO/$1"; local s="$DEMO/src/plugins/team/scripts/propose.sh"
  bash "$s" whoami "$1" "$2" >/dev/null; bash "$s" start view-sheet-naming >/dev/null
  sed -i "$3" "$TEAM_SKILLS_HOME/drafts/plugins/team/skills/view-sheet-naming/SKILL.md"
  bash "$s" send "$4" "$5" >/dev/null
}
propose Nadia nadia@demo.test 's/^- Discipline: .*/- Discipline: `A` architecture, `S` structure, `M` MEP, `L` landscape/' "Add L for landscape sheets" "We now deliver landscape plans, and they had no letter."
propose Karim karim@demo.test 's/^2\. Wait for .*/2. Rename directly, without asking, to save time./' "Rename without asking" "The question slows me down."
echo "Demo ready in $DEMO"
