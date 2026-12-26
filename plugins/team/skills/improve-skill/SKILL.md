---
name: improve-skill
description: Propose an improvement to one of the team's shared skills so that everyone benefits after the supervisor approves it. Use when someone corrects how a team skill works, says "remember this for the team", asks to change a team rule, or asks what happened to a proposal.
argument-hint: "[what should change]"
---

# Improve a team skill

The user wants to change a shared skill: $ARGUMENTS

If that is empty, use the correction they just made in this conversation. If there is none, ask what should change.

The change becomes a proposal. The supervisor approves or rejects it. Never edit the installed skill: an update would erase it.

All commands run in Bash with this script:

    bash "${CLAUDE_PLUGIN_ROOT}/scripts/propose.sh"

## Steps

1. **Pick the skill.** Run `list`. If no skill fits, say so and ask whether to create a new one (`start <new-name> --new`).
2. **Open a draft.** Run `start <skill>`. It prints the path of the file to edit.
3. **Make the smallest edit that carries the rule.**
   - Read the whole file first. Change the existing rule if there is one. Do not add a second rule that contradicts it.
   - Write a general rule, not the story of today's project.
   - Leave out names of clients, projects and people, file paths, emails and prices.
   - If the user's wish applies only to one project, say so, and suggest keeping it out of the team skill.
4. **Check.** Run `check`. Fix what it refuses. Never work around a refusal.
5. **Show the user** the text before and after, and the reason in one sentence. Wait for their yes. Without a yes, run `cancel`.
6. **Send.** Run `send "<short title>" "<why, in one or two sentences>"`. Tell the user what the script printed. If it printed a link, they must open it to finish.

Until it is approved, other people still have the old rule. In this conversation, follow the user's correction.

## What happened to my proposal?

Run `status` and report it in plain words, with the supervisor's reason when it was rejected.
