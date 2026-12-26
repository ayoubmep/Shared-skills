# Shared skills

One set of AI skills for a whole team, in Claude Code. Everyone improves them while working. One supervisor approves or rejects each change.

```
someone corrects Claude  ->  proposal  ->  supervisor decides  ->  everyone gets the new rule
```

This public repository is only the starting template and the installers. Each company keeps its own skills and proposals in **its own private repository**.

| | This repository | The company's repository |
|---|---|---|
| Visible to | Everyone | The team only |
| Holds | The template, with example rules | The company's real rules |
| Used for | Installing | Proposals, approvals, updates |

## 1. The supervisor, once

1. Create an **empty private** repository on GitHub, for example `shared-skills`. No README, no license.
2. In PowerShell:

```powershell
irm https://raw.githubusercontent.com/ayoubmep/Shared-skills/main/new-company.ps1 | iex
```

It asks for the address, the company and the supervisor, then fills the repository. It stops if the repository is public or not empty.

3. On GitHub, invite each team member with write access (Settings, Collaborators).

## 2. Each computer, once

Needs [Git](https://git-scm.com) (`winget install Git.Git`), Claude Code or the Claude desktop app with its Code tab, and a GitHub account invited to the company's repository.

```powershell
irm https://raw.githubusercontent.com/ayoubmep/Shared-skills/main/install.ps1 | iex
```

Give the address of the company's repository. Then open a new session in Claude Code.

## 3. Every day

- **Improve a skill:** correct Claude and say it is for the team, or type `/team:improve-skill`.
- **Review:** the supervisor types `/team:review-proposals`.
- **Always the latest:** Claude checks the company's repository when a conversation starts and each time a team skill is used.

The company's repository has its own guide with the details.

The first skill, `view-sheet-naming`, holds example rules. The first good exercise is to replace them with the company's own.

## Try it alone first

Download this repository, then in PowerShell, from its folder:

```powershell
powershell -ExecutionPolicy Bypass -File .\demo\try-it.ps1
```

It builds a pretend team in `team-skills-demo`, in your home folder, with two proposals waiting. Nothing goes on the internet. To take it out, add `-Uninstall`, then delete that folder.

## Test

`bash tests/test-cycle.sh` plays the whole cycle in a temporary folder with pretend people. One to two minutes.
