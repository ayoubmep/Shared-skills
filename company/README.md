# Shared skills of {{COMPANY}}

One set of AI skills for the whole team, in Claude Code. Everyone improves them while working. The supervisor approves or rejects each change.

Keep this repository **private**: it holds the company's own methods.

## Install, once per computer

Accept the GitHub invitation first. Then, in PowerShell:

```powershell
irm https://raw.githubusercontent.com/ayoubmep/Shared-skills/main/install.ps1 | iex
```

When it asks for the address, give: `{{REPO}}`

Then open a new session in Claude Code.

## Always the latest version

Claude checks this repository each time a conversation starts and each time a team skill is used. It takes a few seconds. An approved change is used at once, by everyone, without restarting. If the check fails, Claude says that the skills may not be the latest: check the connection, or your access to this repository.

A skill already read in a conversation is checked again the next time it is used, not between two messages.

## For everyone

| You want to | Do this |
|---|---|
| Use the skills | Nothing. Claude picks the right one. |
| Improve one | Correct Claude and say it is for the team, or type `/team:improve-skill` |
| Know what happened | Ask "what happened to my proposal?" |

Claude shows the text before and after, and sends nothing without your yes. Email addresses, personal folders and the names in `blocked-words.txt` are refused.

## For the supervisor

Type `/team:review-proposals`. For each proposal, Claude shows who, why, before and after, and gives an opinion. You decide. An approved change can be undone: "undo the last approved change".

You can also decide on the pull request page on GitHub. If you close one there, write your reason and delete the branch.

- **Another supervisor:** add their email to `SUPERVISORS` in `plugins/team/team.conf`, separated by a space.
- **Client names:** add them to `blocked-words.txt`.
- **A lock on GitHub:** `SUPERVISORS` is a reminder. Anyone with write access could go around it. To enforce it, put the supervisor in `.github/CODEOWNERS` and protect `main` (pull request, approval from code owners, check called `check`). GitHub sells this for private repositories with its paid plans. With `main` protected, approve on the pull request page.

Do not add a `version` to `plugin.json`: without it, every approved change counts as an update.
