# Collab Skills

**中文** · [English](./README.en.md)

一套让主设计窗口和网页版 ChatGPT 通过共享文件异步协作的 Skill。仓库也提供两个可选 Skill，用于调用本地 Antigravity (`agy`) 或 Codex (`codex exec`) 子代理。

## 为什么做这个？

在各自窗口里继续讨论和做预览，用项目里的 `.collab/` 交接决定、问题和素材。需要独立评审、交叉评议或派发明确的实现任务时，可以调用本地 CLI 子代理。

## 按需选装与前置依赖

| 要做的事 | 安装 | 前置依赖 |
|---|---|---|
| 仅双窗口设计协作 | [`skills/design-collab`](./skills/design-collab/SKILL.md) | 网页版 ChatGPT 需配合能访问同一主机本地文件的工具，如 Desktop Commander |
| 调用 Codex 子代理 | [`skills/codex-subagent`](./skills/codex-subagent/SKILL.md) | 已登录且可用的 Codex CLI |
| 调用 AGY 子代理 | [`skills/agy-subagent`](./skills/agy-subagent/SKILL.md)，内含 [`scripts/invoke-agy.ps1`](./skills/agy-subagent/scripts/invoke-agy.ps1) | 已登录且可用的 Antigravity CLI |

## 快速安装

### 方式 1：用 `skills` CLI 一键安装
```bash
npx skills@latest add zangqingyao/collab-skills -g
```

### 方式 2：手动克隆安装
```powershell
git clone https://github.com/zangqingyao/collab-skills.git
```
将 `skills/` 下选中的子目录整体复制或通过软链 / NTFS Junction 挂载到对应 Agent 的全局 skills 目录（如 `~/.gemini/config/skills/`、`~/.codex/skills/`、`~/.claude/skills/`、`~/.agents/skills/`）。

### 网页版 ChatGPT 接入

连接本地文件工具，在 ChatGPT 的「设置 → 个性化 → 自定义指令」中粘贴[自定义指令模板](./templates/chatgpt-custom-instructions.md)。把 `<SKILLS_DIR>` 换成已安装 Skill 的上级目录的绝对路径。

**网页版 ChatGPT 读不到本机环境变量。** 模板里的 `<POINTER_FILE>` 必须填主窗口实际使用的指针文件的绝对路径。设了 `COLLAB_POINTER_FILE` 就填它指向的文件，否则填 `~/.collab-recent.txt` 展开后的绝对路径。

### 最短对话示例

1. 主窗口：「同步给 GPT」。主 Agent 写入 `.collab/design.md`，更新指针文件。
2. ChatGPT：「读一下进度」。ChatGPT 读取文档，说明它正在看哪条设计线，并给出意见。
3. ChatGPT：「同步回去」。ChatGPT 重读本会话的文档，再合并本轮意见。
4. 主窗口：「读一下意见」。主 Agent 读回本轮反馈。定稿后，可以说「整理交给 Codex」，生成 `.collab/plan.md`。

脱敏的 `.collab/design.md` 示例：

```markdown
# 图书清单设计

## 已拍板
- 清单默认按最近添加排序。
## 已否决（防绕圈）
- 首屏铺满大图。手机上一屏能看到的书太少。
## 当前待讨论 / 瓶颈
- 手机上的筛选入口放在搜索框旁，还是清单标题旁？
## 讨论记录
### 2026-01-01 10:00 · ChatGPT
- 建议放在搜索框旁，方便搜完书名继续缩小结果。
```

### 多项目读写规则

指针文件保留最近 5 条 `<项目-设计线> | <绝对路径>`。读取顺序是显式路径或唯一别名、本会话已绑定的 `design.md`、指针首条有效记录。写回使用本会话最近读过并讨论的文档。多条长期设计线可以各自使用 `.collab/<track>/`。意见可直接记录，已拍板的决定由用户明确确认。

会话绑定、共享文件约束与写前重读合并属于 **Agent 行为规范**，用于降低误写和覆盖风险。这些规则不提供操作系统级文件锁或原子并发事务。同时写同一份文件时，需要协调写入顺序。

## Windows 上的 AGY 调用脚本

[`skills/agy-subagent/scripts/invoke-agy.ps1`](./skills/agy-subagent/scripts/invoke-agy.ps1) 按 `-ExePath`、`AGY_EXE`、`PATH` 的顺序查找 `agy`，并按 Win32 规则转义参数。脚本校验 `-Timeout` 和 `-AddDir`。超过外层硬超时时，它调用 `taskkill /T /F` 清理进程树并返回 `124`。清理需要 Windows 会话有权限终止这些进程。收到空白输出或 `jetski: no output produced` 时，它返回 `1`，且不生成新的 `-OutFile`。

## 验证

在仓库根目录运行。仓库检查覆盖 Skill 的开头元数据、两份 README、模板与 Skill 中的相对链接，以及所扫描文本里的已知隐私模式。

```bash
python3 scripts/check.py
```

AGY 封装在 **Windows PowerShell 5.1** 下用本地 Mock 实测了参数校验、复杂参数传递、三类无效输出和硬超时退出码。硬超时用例在约 31 秒后检查进程树清理结果，需要在允许 `taskkill /T /F` 的 Windows 会话中运行。Mock 由 Windows 自带的 .NET 工具编译，无需联网、登录或消耗模型额度。

```powershell
powershell.exe -NoProfile -ExecutionPolicy Bypass -File tests/test-invoke-agy.ps1
```

macOS/Linux 的 POSIX 命令是参考示例，尚未在 macOS 或 Linux 上实测。

## License

[MIT + NO CLAUDE (MITNC-1.0)](./LICENSE)
