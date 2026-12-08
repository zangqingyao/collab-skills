---
name: codex-subagent
description: Delegate focused coding, backend/algorithm implementation, debugging, independent code review, or cross-critique to the local OpenAI Codex CLI (`codex exec`) as a subagent. Use when the user asks to invoke Codex as a subagent/reviewer or when an independent engineering second opinion is helpful.
---

# OpenAI Codex CLI (`codex exec`) Subagent Delegation

Delegate bounded engineering subtasks to local `codex exec`. On Windows PowerShell, prefer `codex.cmd` to avoid the execution policy that applies to `codex.ps1`.

The CLI workflow has been tested with Windows PowerShell 5.1. The macOS/Linux POSIX command is a reference example and has not been tested on macOS or Linux.

## Environment Notes

- **Windows PowerShell 5.1, UTF-8 & Stdin (Important)**:
  - PowerShell 5.1 defaults `$OutputEncoding` to US-ASCII (outgoing pipe, corrupting non-ASCII prompts into `????`) and `[Console]::OutputEncoding` to the system ANSI code page (incoming stdout). Always set `$OutputEncoding = [System.Text.UTF8Encoding]::new($false)` before piping prompts, and `[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)` whenever capturing `stdout` directly.
  - `codex` writes progress/events to `stderr`. Run with `$ErrorActionPreference = 'Continue'` and check `$LASTEXITCODE` explicitly so PowerShell does not abort on stderr output.
  - Non-interactive agent shells leave `stdin` open as a pipe, which causes `codex exec "<prompt>"` to hang on `Reading additional input from stdin...`. **Always pipe the prompt via `stdin` using `-`** on PowerShell (or append `</dev/null` on POSIX bash).
- **Runtime / Timeout Budget**:
  - High-effort reasoning models commonly take **3–6 minutes** for thorough reviews. Give deep reviews a generous timeout budget (e.g. `420s`) and never silently downgrade model or effort without user consent.
- **Permission Tiers & Read-Only vs Write Boundaries**:
  - **Tier 1 (Read-only review / bug investigation, default)**: `-s read-only -c approval_policy=never`. Restricts Codex tool execution inside the workspace without interactive approval warnings. Default templates write the clean final reply via `-o` to a temp file outside the target repo and read it as UTF-8; omit `-o` if strict zero-file-write is required.
  - **Tier 2 (Routine autonomous coding + local tests)**: `-s workspace-write -c approval_policy=never` inside an isolated directory or `--worktree` (if already in a dedicated worktree/dir, point `-C` there directly). Avoid combining `--approve-for-me` with `-s workspace-write` (CLI flag conflict). Note that existing local `.rules` allowlists may still permit specific commands outside the sandbox.
  - **Tier 3 (Controlled exception — off by default, never auto-escalate)**: `-s danger-full-access -c approval_policy=never` (preferred over `--dangerously-bypass-approvals-and-sandbox` because it keeps the Git repo check). Use **only** with explicit per-task user approval on trusted code in an externally isolated environment after verifying why Tier 2 was blocked; when only a single test or install step is blocked, prefer having the parent agent run that single approved step instead.
  - Local `.rules` remain active by default (`--ignore-rules` skips **all** local `.rules`, including deny rules). `--ephemeral` prevents persisting session files; `--worktree` creates a managed Git worktree directory.

## How to Invoke

### 1. Read-only Code Review / Architecture Second Opinion (Tier 1, Default)
```powershell
$ErrorActionPreference = 'Continue'
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$outFile = Join-Path $env:TEMP "codex-reply-$([guid]::NewGuid().ToString('N')).md"
try {
  @'
<clear task brief, target files, and expected output>
'@ | codex.cmd exec - -C "<project-dir>" -s read-only -c approval_policy=never --ephemeral --skip-git-repo-check -o $outFile
  if ($LASTEXITCODE -ne 0) { throw "codex exec failed with exit code $LASTEXITCODE" }
  Get-Content -LiteralPath $outFile -Raw -Encoding UTF8
} finally {
  Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
}
```

For Git repository diff reviews, place `codex exec` options (`-C`, `-s`, `-c`) **before** `review`:
```powershell
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$out = "" | codex.cmd exec -C "<repo-dir>" -s read-only -c approval_policy=never review --uncommitted --ephemeral
if ($LASTEXITCODE -ne 0) { throw "codex exec review failed with exit code $LASTEXITCODE" }
$out
```

*(macOS / Linux POSIX reference: `codex exec -C "<project-dir>" -s read-only -c approval_policy=never --ephemeral -o "$OUT" "<prompt>" </dev/null`.)*

### 2. Scoped Implementation / Autonomous Coding & Local Tests (Tier 2)
Use only on an isolated directory or a dedicated Git Worktree so the parent agent and Codex never modify the same files concurrently:
```powershell
$ErrorActionPreference = 'Continue'
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$outFile = Join-Path $env:TEMP "codex-reply-$([guid]::NewGuid().ToString('N')).md"
try {
  @'
<task brief, exact scope, and verification command>
'@ | codex.cmd exec - -C "<workdir>" -s workspace-write -c approval_policy=never --worktree -o $outFile
  if ($LASTEXITCODE -ne 0) { throw "codex exec failed with exit code $LASTEXITCODE" }
  Get-Content -LiteralPath $outFile -Raw -Encoding UTF8
} finally {
  Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
}
```
*(Omit `--worktree` if `<workdir>` is already an isolated worktree or non-Git subfolder; add `--skip-git-repo-check` when running outside a Git repository. Always write bare `-c approval_policy=never` without quotes in PowerShell 5.1.)*

### 3. Multi-Turn Continuation (`resume`)
- Keep `--ephemeral` for **one-shot blind reviews or quick checks** so they do not clutter Codex's session list.
- For **multi-round investigations, cross-critiques, or iterative coding/test loops**, **omit `--ephemeral`** on the first call, capture the printed `session id`, and continue that exact thread with `resume` (place `-C`, `-s`, and `-c` **before** `resume`):
```powershell
$ErrorActionPreference = 'Continue'
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$outFile = Join-Path $env:TEMP "codex-reply-$([guid]::NewGuid().ToString('N')).md"
try {
  @'
<follow-up prompt>
'@ | codex.cmd exec -C "<workdir>" -s read-only -c approval_policy=never resume <SESSION_ID> - --skip-git-repo-check -o $outFile
  if ($LASTEXITCODE -ne 0) { throw "codex exec resume failed with exit code $LASTEXITCODE" }
  Get-Content -LiteralPath $outFile -Raw -Encoding UTF8
} finally {
  Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
}
```
*(Swap `-s read-only` to `-s workspace-write` for coding follow-ups; omit `--skip-git-repo-check` inside Git repos. Note: `resume` always appends to the recorded session file on disk, even if `-o` is omitted.)*

### Useful Flags
- `-m <MODEL>`: select a specific model (only when explicitly requested by the user).
- `-i <FILE>`: attach image(s) to the prompt.
- `--add-dir <DIR>`: grant access to an additional directory.
- `--ignore-rules`: skip loading all local user/project `.rules` files (skips deny rules as well as allowlists).
- `--json`: stream JSONL events to stdout.
- `--ephemeral`: do not persist subagent session files to disk.
- `-o, --output-last-message <FILE>`: write the final clean message to a file.

## Delegation Rules & Return Contract
1. **Restraint & scope boundary**: Handle small tasks and tasks with unclear file boundaries yourself. Delegate bounded subtasks or cross-vendor code reviews / second opinions.
2. **No concurrent writes**: Never let the parent agent and `codex` edit the same files simultaneously. Use `-s read-only` for reviews, or give `codex` a separate directory / `--worktree` and inspect diffs afterward.
3. **Review modes**
   - **Independent review (blind check)**. Give observed facts, symptoms, goals, and exact file paths. Withhold your own conclusions so the reviewer can form an independent judgment.
   - **Cross-critique**. Share the positions and evidence. Ask Codex to verify assumptions and trade-offs independently, raise substantive concerns, and give its own reasons when it agrees.
4. **Post-run verification & user control**: Confirm exit code (`$LASTEXITCODE -eq 0`) and that output is non-empty and actually answers the brief. In Git repos, inspect `git --no-optional-locks status --short` (read-only check): if unexpected or out-of-scope edits appear, report the diffs and file ownership to the user before reverting. Do **not** automatically switch models or escalate reasoning effort on your own—if output quality falls short, report the exact gaps and let the user decide.
5. **Structured hand-back**: Instruct Codex to finish with:
   - Summary of findings or changes
   - Exact files read/modified
   - Verification commands run and observed results
   - Open risks or decisions for the parent agent
