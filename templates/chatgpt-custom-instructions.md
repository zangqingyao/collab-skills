# Web ChatGPT Custom Instructions Templates

Paste one template into **ChatGPT → Settings → Personalization → Custom Instructions** and connect Desktop Commander or another tool that can access files on the host. Replace `<SKILLS_DIR>` with the absolute path of the directory containing your installed skills. Set `<POINTER_FILE>` to the absolute path of the same pointer file the primary agent uses (`COLLAB_POINTER_FILE`, or the resolved path of `~/.collab-recent.txt` by default). Web ChatGPT cannot read the host's environment variables.

## 中文模板

```text
与本地编程或设计 Agent 协作时，通过本地文件工具按需读取规范。
我说「读一下进度」或「同步回去」时，先读 `<SKILLS_DIR>/design-collab/SKILL.md`，按显式路径或唯一别名 → 本会话已绑定路径 → `<POINTER_FILE>` 首条有效记录定位 `design.md`。作为平等设计搭档，提供视觉预览、配图和具体意见，遵守用户已拍板的决定。「同步回去」时先重读本会话已绑定的 `design.md`，只合并本轮结论和配图路径。
我明确要求调用本地 AGY CLI 时，先读 `<SKILLS_DIR>/agy-subagent/SKILL.md`。在 Windows 上按规范使用 `<SKILLS_DIR>/agy-subagent/scripts/invoke-agy.ps1`，遵循 `-AddDir` 和进程轮询规则。
```

## English Template

```text
When collaborating with my local coding or design agent, load the relevant skill through my local file tool.
On "read progress" or "sync back", first read `<SKILLS_DIR>/design-collab/SKILL.md`. Resolve `design.md` in this order: explicit path or unique alias, current session's bound path, first valid entry in `<POINTER_FILE>`. Act as an equal design partner with visual previews, mockups, and specific critique. Respect decisions the user has confirmed. On "sync back", re-read the session-bound `design.md` and merge only this round's findings and artifact paths.
When I explicitly request local AGY CLI, read `<SKILLS_DIR>/agy-subagent/SKILL.md` first. On Windows, use `<SKILLS_DIR>/agy-subagent/scripts/invoke-agy.ps1` and follow the skill's `-AddDir` and polling rules.
```
