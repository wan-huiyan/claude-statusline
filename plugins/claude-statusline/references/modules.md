# Statusline Module Library

Copy-pasteable bash snippets for each statusline feature. Each module has
a **Parse** section (add near top of script) and a **Display** section
(add where you want the output).

---

## Session Label

Auto-derives a meaningful conversation name: explicit session name > latest
commit message > branch name > project directory.

**Parse:**
```bash
SESSION_NAME=$(echo "$input" | jq -r '.session_name // ""')
SESSION_ID=$(echo "$input" | jq -r '.session_id // ""')
```

**Display:**
```bash
CONV_LABEL=""
if [ -n "$SESSION_NAME" ]; then
    CONV_LABEL="${C}📝 ${SESSION_NAME}${RST}"
else
    LATEST_COMMIT=""
    if [ -n "$GIT_DIR" ]; then
        LATEST_COMMIT=$(git -C "$CWD" log -1 --format='%s' 2>/dev/null | cut -c1-50)
    fi
    if [ -n "$LATEST_COMMIT" ]; then
        CONV_LABEL="${C}📝 ${LATEST_COMMIT}${RST}"
    elif [ -n "$BRANCH" ] && [ "$BRANCH" != "HEAD" ] && [ "$BRANCH" != "main" ] && [ "$BRANCH" != "master" ]; then
        BRANCH_SHORT=$(echo "$BRANCH" | sed 's|^feature/||;s|^fix/||;s|^chore/||;s|^bugfix/||;s|^hotfix/||')
        CONV_LABEL="${C}📝 ${BRANCH_SHORT}${RST}"
    elif [ -n "$CWD" ]; then
        CONV_LABEL="${C}📝 $(basename "$CWD")${RST}"
    fi
fi
```

**Depends on:** Git Branch module (for `$GIT_DIR`, `$BRANCH`, `$CWD`)

---

## Git Branch & Worktree

Shows current branch, worktree indicator, or detached HEAD state.

**Never print the worktree name and its branch unconditionally.**
`claude --worktree foo` creates its branch as `worktree-foo`, so the obvious
`wt:${WT_NAME} (${BRANCH})` renders:

```
⎇ wt:remaining-fafsa-correction (worktree-remaining-fafsa-correction)
```

— the same string twice, 55+ columns for one fact. Claude Code clips the row
from the *right*, so what falls off is the model and the cost: the two fields
you cannot re-derive from anything else on screen. Compare the two refs and
keep the branch only when it says something new. It often does — a worktree
opened as `foo` is frequently moved onto a real branch later, and *that* rename
is exactly what you want to see.

**Parse:**
```bash
CWD=$(echo "$input" | jq -r '.workspace.current_dir // ""')
WT_NAME=$(echo "$input" | jq -r '.worktree.name // ""')
WT_BRANCH=$(echo "$input" | jq -r '.worktree.branch // ""')
```

**Display:**
```bash
# Do two refs name the same thing? Normalise separators and case, and strip the
# "worktree-"/"wt-" prefix Claude Code prepends when it creates the branch.
shopt -s nocasematch          # fold case without forking `tr`
same_ref() {
    [ -z "$1" ] || [ -z "$2" ] && return 1
    local a="${1//_/-}" b="${2//_/-}"
    a="${a//\//-}"; b="${b//\//-}"
    # Strip the prefix via [[ ]] + offset, NOT ${a#worktree-}: parameter
    # expansion is always case-sensitive and nocasematch does not reach it, so
    # `${a#worktree-}` leaves "WORKTREE-Fix" untouched and the compare fails.
    [[ $a == worktree-* ]] && a="${a:9}"; [[ $a == wt-* ]] && a="${a:3}"
    [[ $b == worktree-* ]] && b="${b:9}"; [[ $b == wt-* ]] && b="${b:3}"
    [[ $a == "$b" ]]
}

GIT_DIR=""
[ -n "$CWD" ] && GIT_DIR=$(git -C "$CWD" rev-parse --git-dir 2>/dev/null)

if [ -n "$GIT_DIR" ]; then
    if [ -n "$WT_BRANCH" ]; then
        BRANCH="$WT_BRANCH"
    else
        BRANCH=$(git -C "$CWD" rev-parse --abbrev-ref HEAD 2>/dev/null)
    fi
    if [ -n "$WT_NAME" ]; then
        WT_LABEL="${M}⎇ wt:${WT_NAME}${RST}"
        same_ref "$BRANCH" "$WT_NAME" || WT_LABEL="${WT_LABEL} ${DIM}(${BRANCH})${RST}"
    elif [ -n "$BRANCH" ] && [ "$BRANCH" != "HEAD" ]; then
        WT_LABEL="${M}⎇ ${BRANCH}${RST}"
    else
        WT_LABEL="${M}⎇ (detached)${RST}"
    fi
else
    WT_LABEL="${DIM}(no git)${RST}"
fi
```

| `worktree.name` | branch | Renders |
|-----------------|--------|---------|
| `fix-login` | `worktree-fix-login` | `⎇ wt:fix-login` |
| `fix-login` | `wt/fix_login` | `⎇ wt:fix-login` |
| `fix-login` | `s385-real-branch` | `⎇ wt:fix-login (s385-real-branch)` |
| *(absent)* | `docs/readme` | `⎇ docs/readme` |

Deduplication alone is not sufficient — see [Row Width Budget](#row-width-budget)
for the other half of this failure.

---

## Project Name

The repository the session belongs to — stable across subdirectories and,
critically, identical from inside a linked worktree.

**Use `--git-common-dir`, NOT `--show-toplevel`.** Inside a worktree,
`--show-toplevel` returns the *worktree's own* directory, so a worktree at
`DoodleRun/.claude/worktrees/rung12-backpin` on branch `claude/rung12-backpin`
renders `📁 rung12-backpin │ ⎇ claude/rung12-backpin` — the project name
uselessly echoing the branch. `--git-common-dir` always points at the main
repo's `.git`, so `dirname` + `basename` yields `DoodleRun` from both a
worktree and a plain checkout, with no worktree special-case.

`workspace.project_dir` alone is also wrong whenever Claude Code is launched
from a parent directory (e.g. `~/Documents`) and you work in a repo beneath it —
every project then renders as `Documents`.

**Parse:**
```bash
PROJ_DIR=$(echo "$input" | jq -r '.workspace.project_dir // ""')
```

**Display** (requires Git Branch module for `$GIT_DIR` and `$CWD`):
```bash
PROJ_NAME=""
if [ -n "$GIT_DIR" ]; then
    COMMON_DIR=$(git -C "$CWD" rev-parse --path-format=absolute --git-common-dir 2>/dev/null)
    # --path-format needs git 2.31+; resolve a relative result on older git
    [ -z "$COMMON_DIR" ] && COMMON_DIR=$(cd "$CWD" 2>/dev/null && cd "$(git rev-parse --git-common-dir 2>/dev/null)" 2>/dev/null && pwd)
    [ -n "$COMMON_DIR" ] && PROJ_NAME=$(basename "$(dirname "$COMMON_DIR")")
    # Bare repos: .git IS the toplevel, so dirname overshoots to the parent
    [ "$PROJ_NAME" = "$(basename "$COMMON_DIR")" ] && PROJ_NAME=""
    [ -z "$PROJ_NAME" ] && PROJ_NAME=$(basename "$(git -C "$CWD" rev-parse --show-toplevel 2>/dev/null)" 2>/dev/null)
fi
[ -z "$PROJ_NAME" ] && [ -n "$PROJ_DIR" ] && PROJ_NAME=$(basename "$PROJ_DIR")
[ -z "$PROJ_NAME" ] && [ -n "$CWD" ] && PROJ_NAME=$(basename "$CWD")
[ -z "$PROJ_NAME" ] && PROJ_NAME="—"
PROJ_LABEL="${C}📁 ${PROJ_NAME}${RST}"
```

Fallback chain: main repo name → launch dir → cwd → `—`.

**Depends on:** Git Branch module (for `$GIT_DIR`, `$CWD`)

---

## Git Dirty Status

Counts changed and untracked files, shows green check or yellow dot.

**Display** (requires Git Branch module):
```bash
if [ -n "$GIT_DIR" ]; then
    GIT_STATUS=$(git -C "$CWD" status --porcelain 2>/dev/null)
    DIRTY_COUNT=$(echo "$GIT_STATUS" | grep -v '^??' | grep -c . 2>/dev/null)
    UNTRACKED=$(echo "$GIT_STATUS" | grep -c '^??' 2>/dev/null)
    if [ "$DIRTY_COUNT" -gt 0 ]; then DIRTY_CLR="$Y"; DIRTY_SYM="●"
    else                               DIRTY_CLR="$G"; DIRTY_SYM="✓"; fi
    DIRTY_LABEL="${DIRTY_CLR}${DIRTY_SYM} ${DIRTY_COUNT} changed${RST}"
    [ "$UNTRACKED" -gt 0 ] && DIRTY_LABEL="${DIRTY_LABEL} ${DIM}+${UNTRACKED} new${RST}"
else
    DIRTY_LABEL=""
fi
```

---

## Model Info

Shows model name and version number.

**Parse:**
```bash
MODEL_ID=$(echo "$input" | jq -r '.model.id // ""')
MODEL_NAME=$(echo "$input" | jq -r '.model.display_name // "Claude"')
```

**Display:**
```bash
MODEL_SHORT="$MODEL_NAME"
if echo "$MODEL_ID" | grep -qi "opus";   then MODEL_SHORT="Opus";   fi
if echo "$MODEL_ID" | grep -qi "sonnet"; then MODEL_SHORT="Sonnet"; fi
if echo "$MODEL_ID" | grep -qi "haiku";  then MODEL_SHORT="Haiku";  fi
if echo "$MODEL_ID" | grep -qi "fable";  then MODEL_SHORT="Fable";  fi
# The minor part MUST be optional: model IDs ship as both "4-6" (major-minor)
# and a bare major like the "5" in claude-opus-5. Requiring major-minor drops
# the version entirely for the whole Claude 5 family.
VER=$(echo "$MODEL_ID" | grep -oE '[0-9]+([-._][0-9]+)?' | head -1 | tr '-' '.')
[ -n "$VER" ] && MODEL_LABEL="${MODEL_SHORT} ${VER}" || MODEL_LABEL="$MODEL_SHORT"
# Extended-context variants share a percentage scale with the 200K default, so
# flag them — "ctx:42%" means something very different against 1M.
echo "$MODEL_ID" | grep -q '1m' && MODEL_LABEL="${MODEL_LABEL} 1M"

MODEL_OUT="${BLD}${MODEL_LABEL}${RST}"
```

**Version parsing reference:**

| `model.id` | `VER` | Renders |
|-----------|-------|---------|
| `claude-opus-5` | `5` | `Opus 5` |
| `claude-opus-5[1m]` | `5` | `Opus 5 1M` |
| `claude-sonnet-5` | `5` | `Sonnet 5` |
| `claude-opus-4-6` | `4.6` | `Opus 4.6` |
| `claude-haiku-4-5-20251001` | `4.5` | `Haiku 4.5` |

---

## Effort Level

Reads the effort level from the **payload** (`.effort.level`), not from
`settings.json`.

**`settings.json` is the wrong source, and fails silently.** `effortLevel`
there holds only your *persisted default*; `/effort` is a per-session override
that is never written to disk. A session started at `medium` and switched to
`xhigh` keeps rendering `[medium]` for its entire life — a plausible-looking
label that is simply false, which is worse than showing nothing. Claude Code
has shipped `.effort.level` in the payload since ~2.1; keep the `settings.json`
read only as a fallback for older builds.

`ultracode` never appears here: it is `xhigh` plus workflow orchestration, and
the payload reports the underlying reasoning level, so it renders `[xhigh]`.
There is no separate flag to distinguish it. Keep `ultracode` in the `case`
anyway — the `settings.json` fallback path can still produce it.

Any level missing from the `case` falls through to `$W` (white), which is
indistinguishable from "no effort set" — exactly backwards for the most
expensive modes. Keep the list in sync with `/effort`.

**Parse:**
```bash
EFFORT_LEVEL=$(echo "$input" | jq -r '.effort.level // ""')
```

**Display:**
```bash
# Fallback for Claude Code builds predating .effort.level in the payload
if [ -z "$EFFORT_LEVEL" ]; then
    EFFORT_LEVEL=$(jq -r '.effortLevel // ""' "${HOME}/.claude/settings.json" 2>/dev/null | tr -d '[:space:]')
fi

RE_CLR="$W"
case "$EFFORT_LEVEL" in
    low)       RE_CLR="$G" ;;
    medium)    RE_CLR="$Y" ;;
    high)      RE_CLR="$R" ;;
    xhigh|max) RE_CLR="$R" ;;
    ultracode) RE_CLR="$M" ;;
esac

EFFORT_LABEL=""
[ -n "$EFFORT_LEVEL" ] && EFFORT_LABEL="${RE_CLR}[${EFFORT_LEVEL}]${RST}"
```

---

## Cost

Session cost in USD, formatted to 4 decimal places.

**Parse:**
```bash
COST_RAW=$(echo "$input" | jq -r '.cost.total_cost_usd // 0')
```

**Display:**
```bash
COST_FMT=$(printf '$%.4f' "$COST_RAW")
COST_LABEL="${Y}${COST_FMT}${RST}"
```

---

## Duration

Total API wall-clock time in minutes and seconds.

**Parse:**
```bash
DURATION_MS=$(echo "$input" | jq -r '.cost.total_duration_ms // 0')
```

**Display:**
```bash
DURATION_SEC=$(( ${DURATION_MS:-0} / 1000 ))
MINS=$(( DURATION_SEC / 60 ))
SECS=$(( DURATION_SEC % 60 ))
DUR_LABEL="${DIM}${MINS}m${SECS}s${RST}"
```

---

## Lines Changed

Lines added/removed this session (proxy for session productivity).

**Parse:**
```bash
LINES_ADDED=$(echo "$input" | jq -r '.cost.total_lines_added // 0')
LINES_REMOVED=$(echo "$input" | jq -r '.cost.total_lines_removed // 0')
```

**Display:**
```bash
PLAN_LABEL=""
if [ "${LINES_ADDED:-0}" -gt 0 ] 2>/dev/null || [ "${LINES_REMOVED:-0}" -gt 0 ] 2>/dev/null; then
    PLAN_LABEL="${G}+${LINES_ADDED}${RST}/${R}-${LINES_REMOVED}${RST} lines"
fi
```

---

## Context Bar

Visual 10-block progress bar showing context window usage with compaction warning.

**Parse:**
```bash
CTX_USED=$(echo "$input" | jq -r '.context_window.used_percentage // 0' | cut -d. -f1)
CTX_REM=$(echo "$input" | jq -r '.context_window.remaining_percentage // 100' | cut -d. -f1)
```

**Display:**
```bash
CTX_BAR=""
for i in 1 2 3 4 5 6 7 8 9 10; do
    filled=$(( i * 10 ))
    if [ "${CTX_USED:-0}" -ge "$filled" ] 2>/dev/null; then
        CTX_BAR="${CTX_BAR}█"
    else
        CTX_BAR="${CTX_BAR}░"
    fi
done
if   [ "${CTX_REM:-100}" -le 5 ] 2>/dev/null;  then CTX_CLR="$R"
elif [ "${CTX_REM:-100}" -le 10 ] 2>/dev/null;  then CTX_CLR="$Y"
else CTX_CLR="$G"; fi

COMPACT_WARN=""
if [ "${CTX_REM:-100}" -le 10 ] 2>/dev/null; then
    COMPACT_WARN=" ${R}⚡compact ~${CTX_REM}%${RST}"
fi
CTX_LABEL="${CTX_CLR}ctx:${CTX_USED}%${RST} ${CTX_BAR} ${DIM}${CTX_REM}% left${RST}${COMPACT_WARN}"
```

---

## Token Counts

Cumulative input and output tokens, formatted as K (thousands).

**Parse:**
```bash
IN_TOKENS=$(echo "$input" | jq -r '.context_window.total_input_tokens // 0')
OUT_TOKENS=$(echo "$input" | jq -r '.context_window.total_output_tokens // 0')
```

**Display:**
```bash
IN_K=$(( ${IN_TOKENS:-0} / 1000 ))
OUT_K=$(( ${OUT_TOKENS:-0} / 1000 ))
TOKEN_LABEL="${DIM}in:${RST}${W}${IN_K}K${RST} ${DIM}out:${RST}${W}${OUT_K}K${RST}"
```

---

## Cache Ratio

Shows cache hit percentage from the last API call — indicates how effectively
prompt caching is being used.

**Parse:**
```bash
CACHE_CREATE=$(echo "$input" | jq -r '.context_window.current_usage.cache_creation_input_tokens // 0')
CACHE_READ=$(echo "$input" | jq -r '.context_window.current_usage.cache_read_input_tokens // 0')
```

**Display:**
```bash
CACHE_LABEL=""
CACHE_TOTAL=$(( ${CACHE_CREATE:-0} + ${CACHE_READ:-0} ))
if [ "$CACHE_TOTAL" -gt 0 ] 2>/dev/null; then
    CACHE_PCT=$(( ${CACHE_READ:-0} * 100 / CACHE_TOTAL ))
    if   [ "$CACHE_PCT" -ge 70 ]; then CACHE_CLR="$G"
    elif [ "$CACHE_PCT" -ge 30 ]; then CACHE_CLR="$Y"
    else                                CACHE_CLR="$R"; fi
    CACHE_LABEL="${CACHE_CLR}cache:${CACHE_PCT}%${RST}"
fi
```

---

## Rate Limits (Claude.ai Pro/Max only)

Shows 5-hour and 7-day rate limit usage with time until reset.

**Parse:**
```bash
RL_5H=$(echo "$input" | jq -r '.rate_limits.five_hour.used_percentage // ""')
RL_5H_RESET=$(echo "$input" | jq -r '.rate_limits.five_hour.resets_at // ""')
RL_7D=$(echo "$input" | jq -r '.rate_limits.seven_day.used_percentage // ""')
RL_7D_RESET=$(echo "$input" | jq -r '.rate_limits.seven_day.resets_at // ""')
```

**Display:**
```bash
fmt_reset() {  # epoch -> "3d16h" / "2h15m" / "45m" / "" if already past
    local secs=$(( ${1:-0} - $(date +%s) ))
    [ "$secs" -le 0 ] 2>/dev/null && { printf ''; return; }
    local d=$(( secs / 86400 )) h=$(( (secs % 86400) / 3600 )) m=$(( (secs % 3600) / 60 ))
    if   [ "$d" -gt 0 ]; then printf '%dd%dh' "$d" "$h"
    elif [ "$h" -gt 0 ]; then printf '%dh%dm' "$h" "$m"
    else                      printf '%dm' "$m"; fi
}
rl_color() {   # usage pct -> green/yellow/red
    if   [ "${1:-0}" -ge 80 ] 2>/dev/null; then printf '%b' "$R"
    elif [ "${1:-0}" -ge 50 ] 2>/dev/null; then printf '%b' "$Y"
    else                                        printf '%b' "$G"; fi
}

RL_LABEL=""
if [ -n "$RL_5H" ]; then
    RL_5H_INT=$(echo "$RL_5H" | cut -d. -f1)
    RL_LABEL="$(rl_color "$RL_5H_INT")5h:${RL_5H_INT}%${RST}"
    RESET_5H=$(fmt_reset "$RL_5H_RESET")
    [ -n "$RESET_5H" ] && RL_LABEL="${RL_LABEL}${DIM}(${RESET_5H})${RST}"
fi
if [ -n "$RL_7D" ]; then
    RL_7D_INT=$(echo "$RL_7D" | cut -d. -f1)
    RL_7D_LABEL="$(rl_color "$RL_7D_INT")7d:${RL_7D_INT}%${RST}"
    RESET_7D=$(fmt_reset "$RL_7D_RESET")
    [ -n "$RESET_7D" ] && RL_7D_LABEL="${RL_7D_LABEL}${DIM}(${RESET_7D})${RST}"
    [ -n "$RL_LABEL" ] && RL_LABEL="${RL_LABEL} ${RL_7D_LABEL}" || RL_LABEL="$RL_7D_LABEL"
fi
```

Renders as `5h:12%(2h14m) 7d:31%(3d16h)`.

Three deliberate choices:

- **Both windows are color-coded.** Rendering 7d permanently dim buries the
  number that governs weekly pacing.
- **The countdown always shows**, not only above 50% used. "Resets in 20m" is
  most actionable *before* you are near the cap, when you might simply wait.
- **Days at the weekly scale.** A 7-day window formatted in hours reads
  `88h53m`; `3d16h` is legible at a glance.

Each window renders independently, so a payload carrying only one still works.

---

## Memory Freshness

Age of global lessons.md and nearest project memory — helps spot stale context.

**Display:**
```bash
now_epoch=$(date +%s)
fmt_age() {
    local path="$1"
    [ ! -f "$path" ] && echo "n/a" && return
    local mod_epoch
    mod_epoch=$(stat -f %m "$path" 2>/dev/null) || mod_epoch=$(stat -c %Y "$path" 2>/dev/null)
    [ -z "$mod_epoch" ] && echo "?" && return
    local diff=$(( now_epoch - mod_epoch ))
    if   [ "$diff" -lt 60 ];    then echo "${diff}s"
    elif [ "$diff" -lt 3600 ];  then echo "$(( diff / 60 ))m"
    elif [ "$diff" -lt 86400 ]; then echo "$(( diff / 3600 ))h"
    else                             echo "$(( diff / 86400 ))d"
    fi
}

LESSONS_AGE=$(fmt_age "${HOME}/.claude/lessons.md")

PROJ_MEMORY_AGE="n/a"
if [ -n "$CWD" ]; then
    CHECK_PATH="$CWD"
    while [ "$CHECK_PATH" != "/" ] && [ -n "$CHECK_PATH" ]; do
        PROJ_KEY=$(echo "$CHECK_PATH" | sed 's|/|-|g')
        PROJ_MEM_DIR="${HOME}/.claude/projects/${PROJ_KEY}/memory"
        if [ -d "$PROJ_MEM_DIR" ]; then
            NEWEST_MEM=$(find "$PROJ_MEM_DIR" -name "*.md" -type f -exec stat -f '%m %N' {} + 2>/dev/null | sort -rn | head -1 | cut -d' ' -f2-)
            [ -n "$NEWEST_MEM" ] && PROJ_MEMORY_AGE=$(fmt_age "$NEWEST_MEM")
            break
        fi
        CHECK_PATH=$(dirname "$CHECK_PATH")
    done
fi
MEM_LABEL="${DIM}lessons:${RST}${W}${LESSONS_AGE}${RST}  ${DIM}proj-mem:${RST}${W}${PROJ_MEMORY_AGE}${RST}"
```

---

## Agent / Vim / Worktree Flags

Shows active agent name, vim mode, and worktree indicator.

**Parse:**
```bash
AGENT_NAME=$(echo "$input" | jq -r '.agent.name // ""')
VIM_MODE=$(echo "$input" | jq -r '.vim.mode // ""')
```

**Display:**
```bash
FLAGS=""
[ -n "$AGENT_NAME" ] && FLAGS="${C}⚙ agent:${AGENT_NAME}${RST}"
[ -n "$VIM_MODE" ]   && FLAGS="${FLAGS:+${FLAGS} }${B}vim:${VIM_MODE}${RST}"
[ -n "$WT_NAME" ]    && FLAGS="${FLAGS:+${FLAGS} }${M}worktree${RST}"
```

---

## Version

Claude Code version number.

**Parse:**
```bash
CC_VERSION=$(echo "$input" | jq -r '.version // ""')
```

**Display:**
```bash
VER_LABEL=""
[ -n "$CC_VERSION" ] && VER_LABEL="${DIM}v${CC_VERSION}${RST}"
```

---

## Row Width Budget

**Claude Code cuts off a too-long row.** Whatever you put last is what
disappears — usually the model and the
cost, the two fields nothing else on the row implies. An unbudgeted row does
not degrade, it silently amputates.

Budget instead: reserve the fixed tail first, then spend what is *left* on the
variable-length names.

Claude Code puts the terminal width in the `COLUMNS` environment variable and
updates it each time it runs your script
([docs](https://code.claude.com/docs/en/statusline#size-output-to-the-terminal)).
Read that. `tput cols` and `stty size` can fail here, because the script is not
connected to the terminal. Keep them out, or only as a last resort, and fall
back to a conservative constant when there is no width at all (hooks, CI).

```bash
# Truncate to <max> columns. PLAIN text only — run before colours are added, or
# escape bytes get counted as width and the sequence is sliced mid-escape.
shorten() {
    local s="$1" max="${2:-0}"
    [ "$max" -lt 1 ] 2>/dev/null && return
    [ "${#s}" -le "$max" ] && { printf '%s' "$s"; return; }
    [ "$max" -eq 1 ] && { printf '…'; return; }
    printf '%s…' "${s:0:$((max - 1))}"
}

STATUS_COLS="${CLAUDE_STATUSLINE_WIDTH:-${COLUMNS:-}}"
if [ -z "$STATUS_COLS" ]; then
    # Redirect the subshell as a GROUP: with no controlling terminal it is the
    # SHELL that fails to open /dev/tty, and it prints that on its own stderr
    # before `stty`'s 2>/dev/null ever applies.
    read -r _ STATUS_COLS < <( (stty size </dev/tty) 2>/dev/null )
fi
case "$STATUS_COLS" in ''|*[!0-9]*) STATUS_COLS=0 ;; esac
[ "$STATUS_COLS" -lt 40 ] && STATUS_COLS=96
ROW1_BUDGET=$(( STATUS_COLS - 6 ))   # padding Claude Code draws around the row

# Everything that is NOT a truncatable name. Count DISPLAY columns: an emoji
# like 📁 is two columns wide but ${#} counts it as one, so add the difference.
FIXED=$(( 3 + 9 + ${#DIRTY_PLAIN} + ${#MODEL_LABEL} + ${#COST_FMT} ))
AVAIL=$(( ROW1_BUDGET - FIXED ))
[ "$AVAIL" -lt 6 ] && AVAIL=6

# Water-fill: shave a column off whichever name is longest until the row fits.
# Shrinking the longest, rather than scaling everything proportionally, leaves
# already-short names untouched.
p=${#PROJ_NAME}; n=${#GIT_NAME}
while [ $(( p + n )) -gt "$AVAIL" ]; do
    if [ "$n" -ge "$p" ] && [ "$n" -gt 3 ]; then n=$(( n - 1 ))
    elif [ "$p" -gt 3 ]; then p=$(( p - 1 ))
    else break; fi
done
PROJ_NAME=$(shorten "$PROJ_NAME" "$p")
GIT_NAME=$(shorten "$GIT_NAME" "$n")
```

Build each module's plain text and its coloured form separately — the budget
must measure the plain one. A branch clipped below ~8 columns tells you nothing
and still costs 3 columns of parentheses; drop it entirely and return the space.

---

## Parsing the Payload Efficiently

**Use one `jq` call, not one per field.** Every module above shows its own
`jq -r` line for clarity, but a script that keeps them all spawns `jq` a dozen
times per render, re-parsing the same document each time. A statusline
re-renders constantly, so this is the difference between a snappy and a laggy
prompt. Measured on an M-series Mac: **596ms → 243ms** by collapsing the
subprocess count.

```bash
# One jq. Values come back one per line into an array.
_F=()
while IFS= read -r _line; do _F+=("$_line"); done < <(jq -r '
    def s: if . == null then "" else (tostring | gsub("[\n\r]"; " ")) end;
    def n: if . == null then "" else (floor | tostring) end;
    (.workspace.current_dir | s),
    (.model.id | s),
    ((.cost.total_cost_usd // 0) | s),
    ((.context_window.used_percentage // 0) | n),
    (.effort.level | s)
' <<< "$input" 2>/dev/null)
CWD="${_F[0]}"; MODEL_ID="${_F[1]}"; COST_RAW="${_F[2]}"
CTX_USED="${_F[3]}"; EFFORT_LEVEL="${_F[4]}"
```

**Do not use `@tsv` for this.** TAB is IFS whitespace, so `IFS=$'\t' read`
collapses runs of it — two adjacent empty fields (routine: `.worktree` is
absent outside worktree sessions) would silently shift every later value into
the wrong variable. The `gsub` above guarantees exactly one line per field.

`git` is usually the *larger* cost — each spawn runs 60–80ms. Ask it once:

```bash
# The ORDER of the arguments matters. rev-parse streams each answer as it walks
# the list, so paths must come BEFORE --abbrev-ref: in a repo with no commits yet
# HEAD is unresolvable and aborts the rest. --path-format applies only to path
# outputs that follow it, and needs git 2.31+.
_gi=$(git -C "$CWD" --no-optional-locks rev-parse \
          --path-format=absolute --git-dir --git-common-dir \
          --abbrev-ref HEAD 2>/dev/null)
{ read -r GIT_DIR; read -r COMMON_DIR; read -r BRANCH; } <<< "$_gi"
```

Add `--no-optional-locks` to `git status` too: without it, `status` takes the
index lock to write back a refreshed index, and a statusline re-rendering
constantly will collide with real git commands in the same worktree.

Prefer bash builtins over forks for the rest — `shopt -s nocasematch` with
`[[ ]]` instead of `grep -qi`, `${x%/*}`/`${x##*/}` instead of
`dirname`/`basename`, and `floor` inside `jq` instead of piping to `cut`.

---

## ANSI Color Palette

Standard palette used by all modules. Add at top of script.

```bash
R='\033[0;31m'   # Red    — errors, high thresholds
G='\033[0;32m'   # Green  — success, low thresholds
Y='\033[0;33m'   # Yellow — warnings, medium thresholds
B='\033[0;34m'   # Blue   — vim mode, info
M='\033[0;35m'   # Magenta — git branch, worktree
C='\033[0;36m'   # Cyan   — session label, agent
W='\033[0;37m'   # White  — neutral values
BLD='\033[1m'    # Bold   — model name
DIM='\033[2m'    # Dim    — labels, secondary info
RST='\033[0m'    # Reset
```
