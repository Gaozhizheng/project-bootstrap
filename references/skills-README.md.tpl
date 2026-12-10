# Skills 管理规范

> 项目：{{PROJECT_NAME}}
> 规范版本：{{VERSION}} · 生成日期：{{DATE}}

## 1. 核心原则

- 实体统一放项目根 `skills/<skill-name>/`，训练素材放 `skill训练/`，两者不混
- 需要被调用时，在对应工具的技能目录（`.workbuddy/skills/`、`.agents/skills/`、`.claude/skills/`）建 Junction 指回实体，不复制文件
- 项目专用 skill 进本项目；跨项目通用 skill 归 `global-skill-hub`（`~/.global-skill-hub/`）管理

## 2. 目录与命名

```
{{PROJECT_NAME}}/
├── skills/                    ← 成品实体（唯一来源）
│   ├── README.md              ← 本规范
│   └── <skill-name>/
├── skill训练/                 ← 训练素材
├── skill分享包/               ← 分发 ZIP
├── .agents/
│   ├── skills/<skill-name>    ← Junction → ../../skills/<skill-name>（Codex / Cursor / Copilot）
│   └── skills.json            ← Antigravity 声明清单，直指真实 skills/ 目录（绕开 Windows Junction 限制）
├── .claude/
│   └── skills/<skill-name>    ← Junction → ../../skills/<skill-name>（Claude Code）
└── .workbuddy/
    ├── skills/<skill-name>    ← Junction → ../../skills/<skill-name>（WorkBuddy）
    └── memory/                ← 项目记忆与日志
```

| 项 | 规则 |
|---|---|
| 目录名 | 与 `SKILL.md` frontmatter 的 `name` 完全一致 |
| 字符集 | 小写字母 + 数字 + 连字符（kebab-case），禁大写、下划线、空格、中文 |
| 安装层级 | 项目专用＝项目；跨项目通用＝全局总库 `~/.global-skill-hub/` |

## 3. Junction 映射（Windows）

可手动创建，或用 `project-bootstrap` 的 `-SyncSkills -Apply` 一次补齐三个入口目录：

```powershell
pwsh "$HOME/.global-skill-hub/skills/project-bootstrap/scripts/init.ps1" -Path "{{PROJECT_PATH}}" -SyncSkills -Apply
```

手动示例：

```powershell
$root = "{{PROJECT_PATH}}"
foreach ($entry in @('.workbuddy/skills', '.agents/skills', '.claude/skills')) {
  New-Item -ItemType Junction `
    -Path   "$root\$entry\<skill-name>" `
    -Target "$root\skills\<skill-name>"
}
```

验证：

```powershell
Get-Item "$root\.workbuddy\skills\<skill-name>" | Select-Object LinkType, Target
```

应返回 `Junction` 与实体绝对路径。

- 不用目录符号链接（需管理员或开发者模式）
- Junction 不支持网络路径
- 永远在实体目录改文件，不在 Junction 路径下改

## 4. 安全审计（新装必做）

四项：有无捆绑脚本、联网请求、凭据或环境变量读取、提示注入语句。纯文档型也要过一遍。

## 5. 维护规则

- 删除 skill：先删 Junction，再删实体
- 新增 skill：本文件 §6 登记一行 + 当日记忆日志记一笔
- 实体升级：同轮重打分享包 ZIP，并同步线上仓库
- 新链接建好后，需新开会话或重启客户端才会被扫描到

## 6. 已安装清单

| Skill | 中文名 | 类型 | 来源 | 日期 | 审计 | 映射 |
|---|---|---|---|---|---|---|
| — | — | — | — | — | — | — |

## 7. 多工具入口

| 工具 | 项目级入口 | 是否读 AGENTS.md |
|---|---|---|
| Antigravity | `.agents/skills.json`（直指 `skills/`）及 `AGENTS.md` | 是 |
| OpenAI Codex | `.agents/skills/`（及 `AGENTS.md`） | 是 |
| Claude Code | `.claude/skills/`；`CLAUDE.md` 优先，无则回退 `AGENTS.md` | 仅在无 CLAUDE.md 时 |
| WorkBuddy | `.workbuddy/skills/` 与 `.workbuddy/memory/MEMORY.md` | 否 |
| Cursor / VS Code Copilot | `.agents/skills/`（及 `AGENTS.md`） | 是 |

`CLAUDE.md` 只写一行 `@AGENTS.md`，不复制正文，保证二者永远一致。

不读本地文件的工具（如千问办公）只能把规范手动贴进其自定义指令，属单点适配。
