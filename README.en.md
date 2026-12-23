# Collab Skills

[中文](./README.md) · **English**

A skill for asynchronous design collaboration between your primary agent window and Web ChatGPT, with two optional skills for delegating tasks to the local Antigravity (`agy`) and Codex (`codex exec`) CLIs.

## Why This Exists

Keep your design discussions and previews in each app's own window. Share decisions, questions, and assets through the project's `.collab/` folder. Use CLI subagents for blind checks, cross-critiques, or bounded implementation tasks.

## Choose What to Install

| Goal | Install | Prerequisite |
|---|---|---|
| Two-window design collaboration only | [`skills/design-collab`](./skills/design-collab/SKILL.md) | Web ChatGPT needs a tool that can access local files on the same host, such as Desktop Commander |
| Delegate to a Codex subagent | [`skills/codex-subagent`](./skills/codex-subagent/SKILL.md) | A working, signed-in Codex CLI |
| Delegate to an AGY subagent | [`skills/agy-subagent`](./skills/agy-subagent/SKILL.md), including [`scripts/invoke-agy.ps1`](./skills/agy-subagent/scripts/invoke-agy.ps1) | A working, signed-in Antigravity CLI |

## Quick Install

```bash
npx skills@latest add zangqingyao/collab-skills -g
```

Or clone manually and copy or link each selected folder under `skills/` in full into your agent's global skills directory (`~/.gemini/config/skills/`, `~/.codex/skills/`, `~/.claude/skills/`, `~/.agents/skills/`).

### Connect Web ChatGPT

Connect your local file tool and paste the [Custom Instructions template](./templates/chatgpt-custom-instructions.md) into ChatGPT under **Settings → Personalization → Custom Instructions**. Set `<SKILLS_DIR>` to the absolute path of the directory containing your installed skills.

**Web ChatGPT cannot read your host's environment variables.** Set `<POINTER_FILE>` to the absolute path of the pointer file your primary agent uses. Use the file configured by `COLLAB_POINTER_FILE`, or the expanded absolute path of `~/.collab-recent.txt` by default.

### A Four-Turn Example

1. Primary window, “Sync to GPT.” The primary agent writes `.collab/design.md` and updates the pointer.
2. ChatGPT, “Read progress.” ChatGPT identifies the design track and gives feedback.
3. ChatGPT, “Sync back.” ChatGPT re-reads the session's document and merges this round's feedback.
4. Primary window, “Read feedback.” The primary agent picks up the comments. Once the design is ready, “Write handoff plan” creates `.collab/plan.md`.

Example `.collab/design.md` with fictional content:

```markdown
# Reading List Design

## Confirmed Decisions
- Sort the list by most recently added by default.
## Rejected Options
- Large cover images leave room for too few books on a phone.
## Open Questions
- On phones, should the filter sit by search or by the list title?
## Discussion Log
### 2026-01-01 10:00 · ChatGPT
- Put the filter by search so readers can narrow their results there.
```

### Shared-File Rules

The pointer keeps the five most recent aliases and paths. A read uses an explicit path or unique alias first, then the session's bound `design.md`, and then the first valid pointer entry. Write-back uses the document the session last read and discussed. Each long-running design track can have its own `.collab/<track>/`. Users confirm decisions before they are added to the confirmed section.

Session binding, shared-file rules, and re-reading before merging are **agent conventions** that reduce misdirected writes and overwrites. They provide no OS-level file lock or atomic transaction. Coordinate writes if two agents may update the same file at the same time.

## Windows AGY Wrapper

[`skills/agy-subagent/scripts/invoke-agy.ps1`](./skills/agy-subagent/scripts/invoke-agy.ps1) resolves `agy` via `-ExePath`, `AGY_EXE`, then `PATH`. It applies Win32 argument quoting and validates `-Timeout` and `-AddDir`. On hard timeout it calls `taskkill /T /F` for the process tree and returns `124`. Cleanup requires permission to terminate those processes. Blank output or `jetski: no output produced` returns `1` without creating `-OutFile`.

## Verification

Run both commands from the repository root. The repository check validates skill metadata, relative links in the READMEs, templates and skills, and known privacy patterns in the text files it scans.

```bash
python3 scripts/check.py
```

The local mock verified invalid arguments, complex argument quoting, three forms of unusable output, and the hard-timeout exit code on **Windows PowerShell 5.1**. The process-tree cleanup check expects the processes to exit after about 31 seconds and needs a Windows session that allows `taskkill /T /F`. The test uses the Windows .NET compiler and needs no network, CLI sign-in, or model quota.

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/test-invoke-agy.ps1
```

The macOS/Linux POSIX commands are reference examples and have not been tested on macOS or Linux.

## License

[MIT + NO CLAUDE (MITNC-1.0)](./LICENSE)
