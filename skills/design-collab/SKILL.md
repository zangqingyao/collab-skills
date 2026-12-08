---
name: design-collab
description: Lightweight asynchronous design collaboration across native agent windows (Antigravity/Gemini, Claude Code, ChatGPT, Codex, Cursor) using project-local `.collab/design.md`, `.collab/artifacts/`, and `.collab/plan.md`. Use when the user asks to sync progress ("同步进度", "同步给 GPT", "同步给 Gemini", "同步给 Claude", "sync progress", "sync to GPT/Gemini/Claude"), read shared progress ("读一下进度", "读一下 <project> 进度", "read progress"), sync feedback back ("同步回去", "同步回 <project>", "同步 <project>", "sync back"), read peer feedback ("读一下意见", "读一下 GPT 的意见", "read feedback"), or write a handoff plan ("整理交给 Codex", "出实现方案", "write handoff plan").
---

# Design Collaboration Workflow (`.collab/`)

Share design updates through a project-local `.collab/` folder while the user keeps their native agent windows (Antigravity/Gemini, Claude Code, ChatGPT, Codex, Cursor) open. `.collab/design.md` is **project-scoped, not agent-scoped**: whichever agent is actively working on a project initiates sync to that project's `.collab/design.md`, and any peer agent reviewing it reads and syncs feedback back to that same project file under its own agent signature.

## When to Create `.collab/`

- Do **not** create `.collab/` for quick Q&A or trivial single-turn tasks.
- Create `.collab/` in the project root only when a design spans multiple rounds with peer agents or is being prepared for implementation handoff.

## Directory Layout (Minimal: 1 Living Doc + 1 Assets Folder + 1 Handoff Doc)

```text
<project-root>/
└── .collab/
    ├── design.md        # Single living doc for design discussions
    ├── artifacts/       # Shared screenshots, GPT visual previews, mockups, prototypes
    └── plan.md          # Clean implementation plan created only when ready to hand off
```

*(For multiple parallel design tracks inside the **same** project root or mixed workspace, isolate each long-term track in its own subfolder such as `.collab/classic/` and `.collab/art/`, each with its own `design.md`, `artifacts/`, and `plan.md` resolved as siblings of that track's `design.md`. **Auto-routing**: inspect both root `.collab/design.md` and existing `.collab/<track>/design.md` goals first and reuse the matching track—split tracks by **long-term design goal**, never by version number, single component, or temporary experiment. Only create a new track subfolder for a genuinely distinct long-term goal, and ask briefly if ownership is unclear.)*

## `.collab/design.md` Format

Choose the Chinese or English headings based on the user's language. Keep the same set throughout each `design.md`, including later updates. Section names in the rules below refer to the corresponding heading in the chosen language.

```markdown
# <Project / Feature> 设计协作记录

## 已拍板
- <仅记录用户已明确确认的决定；双方默认遵守，不反复推翻>

## 已否决（防绕圈）
- <方案>：<一句话原因>

## 当前待讨论 / 瓶颈
- <本轮希望对方聚焦的具体问题、精确文件路径与 `.collab/artifacts/` 素材路径>

## 讨论记录（最新在上，只保留最近 2–3 轮；清理旧轮次前先把仍有效的结论/否决项/未解问题归入上方章节）
### <YYYY-MM-DD HH:MM> · <Agent Name>（如 Gemini / Claude Code / ChatGPT / Codex）
- 核心观点与依据：
- 关键前提与隐性代价（有实质问题直指，不为凑数制造分歧）：
- 关联产物：`.collab/artifacts/...`
```

```markdown
# <Project / Feature> Design Collaboration

## Confirmed Decisions
- <Decisions explicitly confirmed by the user>

## Rejected Options
- <Option and a one-sentence reason>

## Open Questions
- <What to focus on this round, with precise file and `.collab/artifacts/` paths>

## Discussion Log
### <YYYY-MM-DD HH:MM> · <Agent Name> (e.g., Gemini / Claude Code / ChatGPT / Codex)
- <Position and evidence>
- <Key assumptions and substantive trade-offs>
- <Related artifacts under `.collab/artifacts/`>
```

Keep the latest entries first and retain only the last 2–3 rounds in the log. Move still-relevant decisions, rejected options, and open questions into their sections before trimming older rounds.

## Active Project Pointer and Session Binding

Maintain a compact recent list (at most **5 valid entries**, UTF-8, blank lines ignored) at the pointer file path configured by `COLLAB_POINTER_FILE` (default: `~/.collab-recent.txt`). Each line uses `<stable-alias> | <absolute-path-to-design.md>` (split on the first `|` and trim both sides; prefer `<project>-<track>` aliases like `App-Classic` / `App-Art` to avoid cross-project collisions). Legacy single-line raw absolute paths remain readable and upgrade to `<alias> | <path>` on the next update.

Web ChatGPT cannot read the host's environment variables. Use a local file tool and set `<POINTER_FILE>` in its Custom Instructions to the absolute path of the same pointer file used by the primary agent.

- **On Project-Owning Agent "同步进度" / "同步给 GPT / Gemini / Claude" / "sync progress"**: Normalize the absolute path and deduplicate (case-insensitively on Windows, preserving its existing stable alias when re-syncing), move/insert it as the **first valid entry**, keep remaining entries in relative order, and trim to at most 5 entries.
- **On Reviewing Agent "读一下进度" / "读一下 <project> 进度" / "read progress"** (strict lookup priority):
  1. **Explicit path or uniquely matched alias**: If the user specifies a path or names a project/track, use that path or match against aliases in the pointer file. If a named alias has **no match** or matches **multiple distinct paths**, report it and ask to verify—**never silently fall back**.
  2. **Current session's bound track**: If no project is named and this reviewing session is already bound to a `design.md`, continue reading **that bound `design.md`** rather than jumping to another project's update. (If the user explicitly switches tracks while unsynced feedback for the previous track exists, confirm which track receives the feedback.)
  3. **First valid entry in the pointer file**: Used only when no project is named and the session is not yet bound. If that file cannot be opened, report the broken path—**never silently fall through to entry 2**.
  - On first read and on any explicit track switch, clearly state the project/track name and absolute path in the reply.
- **On Reviewing Agent "同步回去" / "同步回 <project>" / "sync back"** (shared-file write-back):
  - Always resolve sync-back phrases carrying a project/track alias through the pointer file to a shared `.collab/.../design.md`—never treat the alias as another chat window title or route it to another chat thread.
  - **Without naming a project**: Write back to the **absolute `design.md` path most recently read and discussed in the current session**, keeping this target even if another project refreshed the pointer. If this session is not yet bound to a `design.md`, verify with the user before writing.
  - **When explicitly naming a path or alias**: If it uniquely matches **1 valid existing `design.md`** (and does not conflict with the session's bound track), re-read that file and merge/write back directly even if the session was not previously bound, reporting the exact target path in the confirmation. If the alias is **not found**, matches **multiple distinct paths**, is **ambiguous/typo-uncertain**, or **conflicts with the session's bound path**, list candidates and confirm with the user before writing. Only change confirmed decisions with explicit user confirmation.

## Operating Rules

Session binding, shared-file rules, and re-reading before merging are agent conventions that reduce the risk of writing to the wrong file or overwriting intervening edits. They provide no OS-level file lock or atomic transaction. Coordinate writes when two agents may update the same file at the same time.

1. **Syncing Progress ("同步进度" / "同步给 GPT / Gemini / Claude" / "sync progress") & Safe Merge**:
   - In a single-topic project, use `.collab/design.md`. In a multi-track/mixed workspace, automatically infer and reuse the matching `.collab/<track>/design.md` from the current session's topic and files (creating a new track subfolder only for a distinct long-term design goal; ask briefly if unsure).
   - **Re-read before writing**. Every participating agent must re-read the target `design.md` immediately before writing, preserving existing edits and merging only this round's updates. Sign discussion entries with the actual agent name (e.g., `Gemini`, `Claude Code`, `ChatGPT`, `Codex`). If the open question has changed, record the feedback in the discussion log and name the question it addresses. Verify material conflicts with the user.
   - Update the pointer file (move/insert `<stable-alias> | <absolute-path>` as the first valid entry, dedupe by normalized path, max 5 entries).
   - Give the user a 1-line confirmation stating the resolved project/track alias and absolute path so they can tell any peer agent **"读一下进度"** (or **"读一下 <alias> 进度"** when multiple projects are active).
2. **Reading Peer Feedback ("读一下意见" / "读一下 GPT/Gemini/Claude 的意见" / "接着改" / "read feedback")**:
   - Trigger `"接着改"` as a feedback read only when context clearly refers to peer review feedback.
   - Continue the track already bound to the current project session. In a single-topic project, read `.collab/design.md`. In a fresh session inside a multi-track workspace with no clear topic, inspect root `.collab/design.md` and `.collab/<track>/design.md`: if **only 1 reasonable candidate** exists, read it and announce the path; if **multiple candidates** exist, list their short aliases and ask the user which track to read. Inspect any new images/files referenced in sibling `artifacts/`.
   - Distinguish **recording opinions** from **locking decisions**: on a user sync request, any participating agent may directly append proposals, dissents, open questions, and authorized sibling `artifacts/` paths to `## 讨论记录`; **only explicit user confirmation may add or change items in `## 已拍板`**.
3. **Handing off to Implementation ("整理交给 Codex" / "出实现方案" / "write handoff plan")**:
   - Resolve `plan.md` and `artifacts/` in the same directory as the active track's `design.md`, and return the absolute `plan.md` path in the confirmation.
   - Synthesize confirmed decisions, **explicit target code repository / working directory**, target files, visual references in sibling `artifacts/`, constraints, and verification criteria into a clean, self-contained `plan.md` (include its generation timestamp; do not dump raw chat history).
   - Treat "整理交给 Codex / 出实现方案" as preparing handoff documentation only; actual subagent invocation or code edits follow explicit user authorization. Before implementing, the coding agent should cross-check sibling `design.md` and verify with the user if `## 已拍板`, target files, or visual references materially changed after `plan.md` was generated.
4. **Review modes**
   - **Independent review (blind check)**. Give observed facts, symptoms, and exact file paths. Withhold your own conclusions so the reviewer can form an independent judgment.
   - **Cross-critique**. Share the positions and evidence. Independently check assumptions and trade-offs, raise substantive concerns, and give your own reasons when you agree.
5. **User gates & model sovereignty**:
   - Never switch models or reasoning effort automatically.
   - Pause for user confirmation before: locking major design decisions, handing off to coding, writing business code outside approved scope, or continuing beyond 2–3 rounds on an unresolved disagreement.
