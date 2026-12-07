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
- **Read-Only vs Write Boundaries**:
  - `-s read-only` restricts Codex's tool execution inside the target workspace. Default templates write the clean final reply via `-o` to a temp file outside the target repo and read it as UTF-8, avoiding stdout truncation/mojibake while leaving the repo untouched.
  - Local `.rules` remain active by default. Note that `--ignore-rules` skips **all** local `.rules` files (including deny/restriction rules, not just allowlists), so only pass it when you explicitly intend to ignore local `.rules`.
  - `--ephemeral` prevents persisting Codex subagent session files to disk.
  - `--worktree` creates a managed Git worktree directory for isolated edits.

## How to Invoke

### 1. Read-only Code Review / Architecture Second Opinion (Windows PowerShell)
```powershell
$ErrorActionPreference = 'Continue'
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$outFile = Join-Path $env:TEMP "codex-reply-$([guid]::NewGuid().ToString('N')).md"
try {
  @'
<clear task brief, target files, and expected output>
'@ | codex.cmd exec - -C "<project-dir>" -s read-only --ephemeral --skip-git-repo-check -o $outFile
  if ($LASTEXITCODE -ne 0) { throw "codex exec failed with exit code $LASTEXITCODE" }
  Get-Content -LiteralPath $outFile -Raw -Encoding UTF8
} finally {
  Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
}
```

For Git repository diff reviews, place `codex exec` options (`-C`, `-s`) **before** `review`:
```powershell
$ErrorActionPreference = 'Continue'
[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$out = "" | codex.cmd exec -C "<repo-dir>" -s read-only review --uncommitted --ephemeral
if ($LASTEXITCODE -ne 0) { throw "codex exec review failed with exit code $LASTEXITCODE" }
$out
```

*(macOS / Linux POSIX reference: `codex exec -C "<project-dir>" -s read-only --ephemeral -o "$OUT" "<prompt>" </dev/null`.)*

### 2. Scoped Implementation / File Edits
Use only on an isolated directory or a dedicated Git Worktree so the parent agent and Codex never modify the same files concurrently:
```powershell
$ErrorActionPreference = 'Continue'
$OutputEncoding = [System.Text.UTF8Encoding]::new($false)
$outFile = Join-Path $env:TEMP "codex-reply-$([guid]::NewGuid().ToString('N')).md"
try {
  @'
<task brief, exact scope, and verification command>
'@ | codex.cmd exec - -C "<workdir>" -s workspace-write --worktree -o $outFile
  if ($LASTEXITCODE -ne 0) { throw "codex exec failed with exit code $LASTEXITCODE" }
  Get-Content -LiteralPath $outFile -Raw -Encoding UTF8
} finally {
  Remove-Item -LiteralPath $outFile -Force -ErrorAction SilentlyContinue
}
```
*(Omit `--worktree` if `<workdir>` is already an isolated worktree or non-Git subfolder; add `--skip-git-repo-check` when running outside a Git repository.)*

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
