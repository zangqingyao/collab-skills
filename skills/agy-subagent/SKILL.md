---
name: agy-subagent
description: Delegate focused frontend UI/UX design, visual polish/audit, product promo video, research, or second-opinion review tasks to the local Google Antigravity CLI (`agy`) as a subagent, with Windows PowerShell 5.1 safeguards. Use when the user asks to call Antigravity / AGY / Gemini as a helper or when an independent model perspective is helpful.
---

# Antigravity CLI (`agy`) Subagent Delegation

Delegate bounded subtasks to the local Google Antigravity CLI (`agy`).

The wrapper has been tested with Windows PowerShell 5.1. The macOS/Linux POSIX commands are reference examples and have not been tested on macOS or Linux.

## Environment Notes

- **Windows PowerShell 5.1 & UTF-8 Encoding**:
  - `agy` may write status messages to `stderr`. Run with `$ErrorActionPreference = 'Continue'` and check `$LASTEXITCODE` explicitly rather than letting stderr abort the command.
  - When capturing `stdout` directly in PowerShell 5.1, set `[Console]::OutputEncoding = [System.Text.UTF8Encoding]::new($false)` so UTF-8 output is not decoded with the system ANSI code page.
  - Prefer the bundled [`scripts/invoke-agy.ps1`](scripts/invoke-agy.ps1) on Windows for multi-line prompts or prompts with quotes and backslashes. It launches `agy.exe` using `.NET ProcessStartInfo` and Win32 `CommandLineToArgvW` quoting, adds missing entries from the user `PATH`, and validates `-Timeout` and `-AddDir` before launch. It reads `-PromptFile` as UTF-8 and writes `-OutFile` as UTF-8 without BOM only for usable output from an exit code `0`. Empty output or `jetski: no output produced` returns `1`. The hard timeout adds 30 seconds to `-Timeout`, uses `taskkill /T /F` on the process tree, and returns `124`.
- **Shared design workspace (`.collab/`) vs. CLI routing**:
  - If the project already has an active `.collab/design.md` or `.collab/<track>/design.md`, keep ongoing design sync, reading feedback, and handoff preparation in `design-collab` (and handle direct in-session reviews yourself) instead of spawning a separate CLI session. Invoke `agy` CLI only when the user explicitly asks to run AGY CLI, requests a cross-vendor blind independent review from AGY, or delegates a bounded AGY-specific task. Treat `已拍板` items as confirmed user decisions unless a fatal flaw is found, and pass relevant `.collab/` paths instead of pasting entire chat histories.
- **Command-line length limit**:
  - Because `agy` receives the prompt via `-p`, Windows total command-line length is bounded (~32 KB). For very large briefs or code dumps, save the context to a file and instruct `agy` to read that file.
- **Execution Modes, Sandbox & Auth Boundaries**:
  - **Mode 1 (`-Mode plan`, default)**: Review, research, and planning. Non-strict read-only (an agent mode, not an OS-level read-only sandbox; `agy` still accesses user auth/config and CLI logs under `~/.gemini/antigravity-cli`).
  - **Mode 2 (`-Mode accept-edits`)**: Auto-approves workspace file edits/creations only; terminal commands still follow tool permission rules (in headless mode, unapproved commands may be skipped while exiting `0`, so inspect `stderr` and let the parent agent run follow-up tests).
  - **Mode 3 (`-Mode auto`, conditional)**: Auto-approves workspace edits and evaluated commands **only** when a supported terminal sandbox and account are available; otherwise `agy` warns and downgrades to `default`. Never use `--dangerously-skip-permissions` as a fallback, and always check `stderr` plus actual file/test outcomes.
  - **Cross-directory file reads in headless mode**: Under `plan` / `accept-edits`, headless `agy` cannot prompt for non-workspace file-read permission and auto-denies reads outside `-WorkDir` (note: `auto` permits outside reads from 1.5.14+ when active). Always pass external directories via `-AddDir "<dir1>;<dir2>"` (or `--add-dir <dir>`), or inline the needed text.
  - `--sandbox` / `-Sandbox` requests AGY's terminal sandbox when supported, but on Windows `agy --sandbox` can log that the terminal sandbox is unavailable while still exiting `0`.
  - Running `agy` inside another agent's restricted `read-only` sandbox can fail auth/log access (`Please sign in to view available models`). Run routine read-only reviews with `--mode plan` in a user context that can reach `~/.gemini/antigravity-cli`, and inspect `git --no-optional-locks status --short` afterward. Reserve Git Worktrees for scoped file edits.

## How to Invoke

### Recommended on Windows: Local Wrapper (`invoke-agy.ps1`)
Write the prompt to a **unique** UTF-8 file and invoke `scripts/invoke-agy.ps1` from the installed skill directory. Replace `<agy-subagent-dir>` with the directory containing this `SKILL.md`. Remote callers using Desktop Commander `start_process` should poll `read_process_output` until the process exits. Deep reviews typically take **1.5–3 minutes**.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File "<agy-subagent-dir>/scripts/invoke-agy.ps1" `
  -PromptFile "<unique-utf8-prompt.txt>" `
  -WorkDir "<project-dir>" `
  -Mode plan `
  -Sandbox `
  -Timeout 180s `
  -OutFile "<unique-utf8-out.md>"
```
Optional parameters: `-Mode accept-edits`, `-Model <id>`, `-Effort <level>`, `-OutputFormat json`, `-AddDir "<dir1>;<dir2>"`, `-ExePath "<path-to-agy.exe>"`, or inline `-Prompt "<short text>"`. Avoid `-Timeout 0s` (disables the outer hard timeout).

### Direct Invocation (macOS / Linux POSIX Reference)
Always place `-p "<prompt>"` at the **end** so flags after `-p` are never misparsed as part of the prompt:

```bash
# Read-only review / planning
agy --mode plan --sandbox --output-format text --print-timeout 180s -p "<task brief>" </dev/null

# Auto-approve workspace file edits (isolated worktree or subfolder only)
agy --mode accept-edits --output-format text --print-timeout 300s -p "<task brief>" </dev/null
```

### Useful Flags
- `--model <id>`: pin a specific model (only when explicitly requested by the user; run `agy models` to list IDs).
- `--effort <low|medium|high|xhigh|max>`: control reasoning effort.
- `--output-format json`: return structured JSON metadata + final response.
- `--sandbox`: request AGY's terminal sandbox (do not rely on it alone on Windows).
- `--add-dir <path>`: grant access to an additional directory outside cwd.

## Delegation Rules & Return Contract
1. **Restraint & scope boundary**: Handle small or ambiguous tasks yourself. Delegate bounded frontend/design/video/research tasks or cross-vendor second opinions.
2. **No concurrent writes**: Never let the parent agent and `agy` modify the same files simultaneously. Run routine reviews with `--mode plan` (and verify via `git --no-optional-locks status --short`), and give `agy` its own Git Worktree or isolated subfolder for any file edits.
3. **Review modes**
   - **Independent review (blind check)**. Give observed facts, symptoms, and exact file paths. Withhold your own conclusions so the reviewer can form an independent judgment.
   - **Cross-critique**. Share the positions and evidence. Independently check assumptions and trade-offs, raise substantive concerns, and give your own reasons when you agree.
4. **Post-run verification & user control**: Confirm exit code `0` and that output is non-empty and actually completes the task (watch for permission-denial messages). In Git repos, inspect `git --no-optional-locks status --short`: if unexpected or out-of-scope edits appear, report the diffs and file ownership to the user before reverting. Do **not** automatically switch models or escalate effort—if the result falls short, report the exact gaps and let the user decide.
5. **Structured hand-back**: Instruct AGY to finish with:
   - Summary of findings or changes
   - Exact files read/modified
   - Verification run (or what still needs verification)
   - Open risks or decisions for the parent agent
