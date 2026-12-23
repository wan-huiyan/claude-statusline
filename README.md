# claude-statusline

> [!NOTE]
> **Retired. Use the built-in [`/statusline` command](https://code.claude.com/docs/en/statusline#use-the-%2Fstatusline-command):** type `/statusline show model name and context percentage with a progress bar` and Claude Code writes the script and the setting for you. For a ready-made configurable one, see [ccstatusline](https://github.com/sirmalloc/ccstatusline): `npx -y ccstatusline@latest`.
>
> **Correction:** this repo used to say that Claude Code passes no terminal width to the script. It does: the width is in the `COLUMNS` environment variable and the height in `LINES` ([docs](https://code.claude.com/docs/en/statusline#size-output-to-the-terminal)). Leave at least four columns free.

Build and customize the Claude Code status line (bottom info bar) and session name banner.

[![license](https://img.shields.io/github/license/wan-huiyan/claude-statusline)](LICENSE)
[![Claude Code](https://img.shields.io/badge/Claude_Code-skill-orange)](https://claude.com/claude-code)

## Quick Start

```
You: set up my statusline with git branch, cost, model info, and context usage
Claude: [reads SKILL.md, generates ~/.claude/statusline.sh with 4 modules, configures settings.json]

You: add cache hit ratio to my status bar
Claude: [reads existing script, surgically adds cache module to Row 2]

You: I want a minimal one-row statusline with just model and context
Claude: [generates a 5-line script with single printf output]
```

## Installation

**Claude Code (plugin install — recommended):**
```bash
# Add the marketplace, then install the plugin
claude plugin marketplace add wan-huiyan/claude-statusline
claude plugin install claude-statusline@wan-huiyan-claude-statusline
```

**Claude Code (copy install):**
```bash
git clone --depth 1 https://github.com/wan-huiyan/claude-statusline.git /tmp/claude-statusline
mkdir -p ~/.claude/skills && cp -R /tmp/claude-statusline/plugins/claude-statusline ~/.claude/skills/claude-statusline
```

**Cursor** (2.4+):
```bash
# Per-project rule (most reliable)
mkdir -p .cursor/rules
# Copy plugins/claude-statusline/SKILL.md content into .cursor/rules/claude-statusline.mdc with alwaysApply: true

# Or via npx skills CLI
npx skills add wan-huiyan/claude-statusline --global
```

## What You Get

**14 composable statusline modules** — pick what you want, arrange into rows:

| Module | Example Output |
|--------|---------------|
| Session Label | `📝 fix auth token refresh` |
| Git Branch | `⎇ feature/new-api` |
| Git Dirty | `● 3 changed +2 new` |
| Model Info | `Opus 4.6` |
| Effort Level | `[medium]` |
| Cost | `$0.4231` |
| Duration | `12m34s` |
| Lines Changed | `+142/-37 lines` |
| Context Bar | `ctx:42% ████░░░░░░ 58% left` |
| Token Counts | `in:84K out:12K` |
| Cache Ratio | `cache:73%` |
| Rate Limits | `5h:45% 7d:12%` |
| Memory Freshness | `lessons:2h proj-mem:15m` |
| Agent/Vim/Worktree | `⚙ agent:review vim:NORMAL` |

**Session name banner** with auto-naming:

- `/rename my-feature` — set a custom name
- `/rename` (no args) — auto-generate from conversation history
- `/color red` — color the banner
- Shell wrapper to auto-name every session from git branch

**Complete JSON field reference** — all 30+ fields Claude Code passes to statusline scripts.

## Typical Ad-Hoc vs With Skill

| | Ad-hoc | With claude-statusline |
|---|---|---|
| JSON field names | Guess or search docs | Complete reference with types and examples |
| Modules | Write from scratch each time | Copy-paste from 14 pre-built modules |
| Session naming | Manual `/rename` | Auto-derived from git branch / commit message |
| Pitfalls | Hit `grep -c \|\| echo 0` newline bug | Documented with fix and debug command |
| Cross-platform | Forget `stat` differs on macOS/Linux | Fallback patterns included |

## How It Works

Claude Code runs `~/.claude/statusline.sh` after every assistant response, piping session data as JSON to stdin. The script parses it with `jq`, formats with ANSI colors, and prints rows via `printf "%b\n"`.

The skill teaches Claude how to:
1. **Generate** a new statusline from user preferences (minimal to full)
2. **Modify** an existing statusline surgically (add/remove modules)
3. **Debug** common issues (newline bugs, ANSI rendering, stale data)
4. **Configure** the session name banner and auto-naming

## Key Design Decisions

- **Modular architecture** — each feature is a self-contained bash snippet with Parse + Display sections, so they compose without dependencies
- **Smart session label** — fallback chain (explicit name > commit message > branch > project dir) ensures something meaningful always shows
- **Color-coded thresholds** — green/yellow/red at consistent breakpoints across all modules for at-a-glance scanning
- **`grep -c` warning** — the skill explicitly warns against `grep -c ... || echo 0`, a pattern that injects newlines into variables and silently breaks line rendering
- **Width is budgeted, not hoped for** — Claude Code cuts off a row that is too long and puts the width in `COLUMNS`. The fields that fall off are the ones you appended last. The fixed tail (model, effort, cost) is reserved first and the variable-length names are truncated into what remains
- **The payload is the source of truth** — never read session state from `settings.json`, which holds persisted defaults rather than what this session is actually doing. Verify against a dumped payload, not the docs

## Limitations

- Requires `jq` for JSON parsing (no pure-bash alternative provided)
- statusline.sh only runs after Claude responds (or on `refreshInterval` timer) — no real-time updates
- Session naming requires a shell wrapper; no native Claude Code setting for auto-naming
- Rate limit fields only available on Claude.ai Pro/Max plans, not API
- No support for multi-line module output (each module contributes to a single row)

<details>
<summary>Quality Checklist</summary>

- [x] All 30+ JSON fields documented with types, examples, and absence conditions
- [x] 14 modules with complete, tested bash code
- [x] Cross-platform stat fallback (macOS + Linux)
- [x] `grep -c || echo 0` pitfall documented with root cause and fix
- [x] Session banner section with `/rename`, `/color`, and auto-naming wrapper
- [x] Troubleshooting section for 5 common issues
- [x] Test instructions with mock JSON payload

</details>

## Version History

- **v1.3.2** (2026-12-23) — Retired in favour of `/statusline`. Corrected the width rule: Claude Code passes the terminal width in `COLUMNS`, and the Row Width Budget snippet now reads it. Fixed the copy-install line.
- **v1.3.1** (2026-08-06) — Wording only: replace an internal shorthand in the payload-parsing module's comments with a plain sentence. No behaviour or guidance change.
- **v1.3.0** (2026-08-06) — Three shipped-bug fixes, all found on a live statusline:
  - **Worktree name no longer printed twice.** `claude --worktree foo` names its branch `worktree-foo`, so `wt:foo (worktree-foo)` burned 55+ columns on one fact and pushed the model and cost off the clipped right edge. The branch now shows only when it differs from the worktree name.
  - **New Row Width Budget module.** Claude Code clips from the right, so any over-long row silently lost the model and cost. *(This entry also said no terminal width is passed. That was wrong; see v1.3.2.)* The fixed tail is now reserved first and the variable-length names water-filled into what remains.
  - **Effort level read from the payload (`.effort.level`), not `settings.json`.** That key holds only the persisted default, so a session using `/effort` rendered a stale label for its entire life.
  - Also: `effort`, `thinking`, `fast_mode` and `prompt_id` documented in the field reference (verified against Claude Code 2.1.223); new *Parsing the Payload Efficiently* module (one `jq` call and one `git rev-parse` instead of a dozen — measured 596ms → 243ms per render); repo structure validation + release-on-version-bump automation.
- **v1.2.0** (2026-08-05) — Fix model version parsing for the Claude 5 family (a bare major like the `5` in `claude-opus-5` was dropped entirely); add Project Name module using `--git-common-dir` so worktrees show the repo, not the worktree; harden the banner wrapper
- **v1.1.0** (2026-04-10) — Fix effort level: read from `settings.json` `effortLevel` instead of hardcoding by model name *(superseded in v1.3.0 — the payload is the correct source)*
- **v1.0.0** (2026-04-09) — Initial release: 14 modules, session banner, `grep -c` pitfall fix, complete JSON field reference

## License

MIT
