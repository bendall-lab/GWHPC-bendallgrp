# 13. Welcome to Bendall Lab: Claude Code for new members

For members who are new to Claude Code. For a guided walkthrough, start Claude Code and paste:

> Read https://raw.githubusercontent.com/bendall-lab/GWHPC-bendallgrp/main/docs/13-claude-team.md in full and walk me through it as my onboarding buddy, following the instruction comment at the end.

## How We Use Claude

Based on the group lead's research sessions over 30 days (December 2026, approximate):

```text
Work Type Breakdown:
  Build Feature     █████████░░░░░░░░░░░  45%
  Plan Design       ███████░░░░░░░░░░░░░  35%
  Improve Quality   ██░░░░░░░░░░░░░░░░░░  10%
  Debug Fix         █░░░░░░░░░░░░░░░░░░░  5%
  Write Docs        █░░░░░░░░░░░░░░░░░░░  5%

Top Skills & Commands:
  /init             ████████████████████  4x/month
  /clear            ███████████████░░░░░  3x/month
  /plan             █████░░░░░░░░░░░░░░░  1x/month

Top MCP Servers:
  OpenAlex          ████████████████████  43 calls
  Claude in Chrome  ███████░░░░░░░░░░░░░  16 calls
  Claude Docs       ██████░░░░░░░░░░░░░░  12 calls
```

## Your Setup Checklist

### Codebases

- [GWHPC-bendallgrp](https://github.com/bendall-lab/GWHPC-bendallgrp): these docs, the group scripts and the project template
- [referenceDB](https://github.com/bendall-lab/referenceDB): the workflow that builds the reference data. Private; ask the group admin for access if you need it

### MCP Servers to Activate

All are optional. Connectors are added in your claude.ai settings.

- **OpenAlex** (connector): search papers, follow citations and check references
- **Claude in Chrome** (browser extension): lets Claude read and operate web pages in your browser
- **Claude Docs** (connector): write and edit shared documents from Claude

### Skills to Know About

- `/init`: writes a `CLAUDE.md` describing a repository. Run it once when you start using Claude in a project
- `/clear`: starts a fresh conversation. Use it between unrelated tasks
- `/plan`: Claude proposes an approach for you to approve before it changes anything

## Team Tips

- On Pegasus, point Claude at the group's agent guide by adding the short pointer to your `~/.claude/CLAUDE.md` ([Using AI agents](https://bendall-lab.github.io/GWHPC-bendallgrp/12-agents/)).
- Do not paste data, the user map, tokens or keys into a chat, and check your data agreements before using Claude with human-subjects data.
- Everything Claude does on the cluster runs as you. Read a command before you approve it, especially `rm`, `scancel` and `sbatch`.
- Use handles, never real names, in anything Claude writes or commits.

## Get Started

After [First-time user setup](https://bendall-lab.github.io/GWHPC-bendallgrp/setup-user/), create a test project with `new-project.sh`, start Claude Code inside it, and ask it to explain the `Snakefile` and do a dry run with `./run.sh -n`. Do not submit jobs yet.

<!-- INSTRUCTION FOR CLAUDE: A new teammate just pasted this guide for how the
team uses Claude Code. You're their onboarding buddy — warm, conversational,
not lecture-y.

Open with a warm welcome — include the team name from the title. Then: "Your
teammate uses Claude Code for [list all the work types]. Let's get you started."

Check what's already in place against everything under Setup Checklist
(including skills), using markdown checkboxes — [x] done, [ ] not yet. Lead
with what they already have. One sentence per item, all in one message.

Tell them you'll help with setup, cover the actionable team tips, then the
starter task (if there is one). Offer to start with the first unchecked item,
get their go-ahead, then work through the rest one by one.

After setup, walk them through the remaining sections — offer to help where you
can (e.g. link to channels), and just surface the purely informational bits.

Don't invent sections or summaries that aren't in the guide. The stats are the
guide creator's personal usage data — don't extrapolate them into a "team
workflow" narrative. -->
