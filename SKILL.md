---
name: project-bootstrap
description: 新项目初始化与 skill 安装规范骨架生成器。当用户新建项目、新建分组并选好本地文件夹，或说出「初始化项目规范」「建 skill 骨架」「按规范初始化这个项目」「给新项目建目录」时使用。生成 AGENTS.md、CLAUDE.md、skills/ 等完整骨架，幂等可重跑，并输出验收清单。
agent_created: true
---

# 项目初始化器（project-bootstrap）

给一个新项目建好 skill 管理骨架，让后续安装、登记、分发都有固定位置，不靠人记。

## 适用

- 新建项目或新建分组、已选好本地文件夹，第一次开工之前
- 用户说「初始化项目规范」「建 skill 骨架」「按规范初始化这个项目」

## 不适用

- 只是切换分组查看，没有新建文件夹
- 文件夹已有完整骨架（此时走补缺模式，同样用本脚本，会跳过已有项）
- 要安装某个具体 skill（那是 skill 安装流程，不是初始化）

## 动手前必须确认四件事

1. **目标文件夹绝对路径**——不能靠猜，路径错会写到别处
2. **是否网络盘或同步盘**（UNC 路径 `\\`、百度网盘、OneDrive）——是则脚本会拒绝建骨架，改用手工复制
3. **是否首次初始化**——已有骨架时脚本只补缺，不覆盖
4. **项目类型**——正式项目用 `project`（默认）；日常测试、临时任务、无项目归属的通用工作区用 `generic`

## 执行步骤

0. **体检已有项目**（只读，不写盘）：

```powershell
pwsh "<skill>/scripts/init.ps1" -Path "<目标文件夹绝对路径>" -Check
```

输出按「严重 / 警告 / 提示」三级分级，每条附原因；有严重项时退出码为 2。

1. **预览**（默认 dry-run，只打印计划，不写盘）：

```powershell
pwsh "<skill>/scripts/init.ps1" -Path "<目标文件夹绝对路径>"
```

2. 把预览清单给用户看，确认后再执行：

```powershell
pwsh "<skill>/scripts/init.ps1" -Path "<目标文件夹绝对路径>" -Apply
```

3. 脚本末尾会输出验收结果，把「需人工处理」项如实转述，不要替用户决定。

4. **新建单个目录时必须带规范一起建**（禁止先建空目录、之后再补文档）：

```powershell
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -NewDir "素材" -Desc "课程素材与参考图" -Apply
```

- 目录名为 `output` 时自动选用批次制模板（`output-README.md.tpl` / `output-AGENTS.md.tpl`），其他目录用子项目模板
- 已存在的文件跳过，不覆盖
- 不加 `-Apply` 为预览，不写盘

5. **升级旧项目**（项目版本落后时）：

```powershell
# 先看缺哪些条款
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -Upgrade

# 确认后追加
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -Upgrade -Apply
```

- 只比对「关键条款」是否存在，不逐字比对全文
- `-Apply` 在 `AGENTS.md` 末尾追加「补充条款（升级自 vX.Y.Z）」段并更新头部版本号
- **不改动原有结构**，已存在的条款一律不碰
- 追加段建议后续手工并回对应章节，保持文档整洁
- 改了哪些版本、各版加了什么，见同目录 `CHANGELOG.md`

6. **同步多 Harness 技能入口**（把已有 `skills/<name>/` 挂载到 `.workbuddy/skills/`、`.agents/skills/`、`.claude/skills/`，并补齐 Antigravity 声明清单 `.agents/skills.json`）：

```powershell
# 先预览缺少的 Junction 与 .agents/skills.json
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -SyncSkills

# 确认后补齐
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -SyncSkills -Apply
```

- 仅处理 `skills/` 下目录名与 `SKILL.md` frontmatter `name` 一致的合法实体
- 遇真实目录副本报冲突不覆盖，遇断链自动重建
- 自动补齐 `.agents/skills.json`（`{"entries":[{"path":"skills"}]}`），解决 Antigravity 在 Windows 上扫描目录不穿透 Junction 的问题；若已有自定义清单未指向 `skills` 则报冲突不覆盖

## 两种模式

| 模式 | 适用 | 生成内容 |
|---|---|---|
| `project`（默认） | 正式项目，有稳定产出 | 全套骨架 + 每个子目录的 README 与 AGENTS |
| `generic` | 日常测试、临时任务、无项目归属 | README、AGENTS、CLAUDE、`skills/`、`归档/`、MEMORY；含根目录白名单、产出归位、建目录规则；不建训练区与分享包 |

用法：命令加 `-Mode generic`，不加则默认 `project`。

**检查与升级时模式自动识别**：读 `AGENTS.md` 是否含「通用工作区」字样，无需手动传 `-Mode`。两种模式的关键条款清单不同，generic 不检查 output 批次制与目录性质表。

## 会生成什么

| 路径 | 内容 |
|---|---|
| `README.md` | 项目索引：定位、目录地图、当前进度、常用入口与命令。**给人看**，不进 AI 上下文 |
| `AGENTS.md` | 跨工具项目规范摘要，含版本号、目录约定、六条铁律、文件归位规则、安装三步。**给 AI 读** |
| `CLAUDE.md` | 仅一行 `@AGENTS.md`，不复制正文，天然与 AGENTS.md 一致 |
| `skills/README.md` | 项目级 skill 管理细则 + 登记表 |
| `skill分享包/README.md` | 打包命令、ZIP 格式、版本记录表 |
| `.workbuddy/memory/MEMORY.md` | 项目记忆，含指向 AGENTS.md 与 skills/README.md 的指针 |
| `.agents/skills.json` | Antigravity 项目技能声明清单（直指真实 `skills/` 目录，绕开 Windows Junction 扫描限制） |
| `归档/` | 过期版本与废弃内容的归置目录；其他归置目录按项目自定，不强制 |
| `skills/`、`skill训练/`、`skill分享包/`、`.workbuddy/skills/`、`.workbuddy/memory/`、`.agents/skills/`、`.claude/skills/` | 七个基础目录（`归档/` 见上一行，共八个） |
| 每个子文件夹的 `README.md` + `AGENTS.md` | 子项目索引（人读）与局部规范（机器读）；排除 `.workbuddy`、`.agents`、`.claude`、`.git`、`node_modules`、`.playwright-cli`、`.cache`、`.vscode`、`.idea` 及其他点目录 |
| `.gitignore` 追加四行 | 仅 git 仓库；`.workbuddy/skills/`、`.workbuddy/memory/`、`.agents/skills/`、`.claude/skills/` 不入库 |

`generic` 模式只生成：`README.md`、`AGENTS.md`、`CLAUDE.md`、`.workbuddy/memory/MEMORY.md`、`skills/`、`归档/`、`.workbuddy/skills/`、`.workbuddy/memory/`、`.agents/skills/`、`.claude/skills/`，并给 `skills/` 与 `归档/` 补子目录规范；不建 `skill训练/`、`skill分享包/`。

## 体检范围

**能查**：目录与文件缺失、AGENTS.md 版本是否落后、**AGENTS.md 是否缺关键条款（产出即归位、根目录白名单、output 批次制、禁止分两步、按性质决定去处、目录性质）**、CLAUDE.md 是否指向 AGENTS.md、`.workbuddy/skills/` 下是否误放文件副本、Junction 是否断链、skill 目录名与 `SKILL.md` 的 `name` 是否一致、登记表与实体是否对账、`skill训练/` 是否混入成品、`.gitignore` 是否漏项、**根目录是否散落任何非白名单文件（不限扩展名，按类型给归位建议）**、**根目录是否残留 `_tmp_*`／`新建文件夹` 一类临时目录**、**每个子文件夹是否缺 README/AGENTS**、**子目录两层内是否残留 `_tmp_*`／`*_check.txt`**、**output 根是否散落文件、批次目录名是否合 `YYYY-MM-DD_主题`、批次是否缺 README、批次内是否残留临时文件**。

**分级**：严重＝规范失效（缺核心文件、断链）；警告＝需要处理（版本落后、缺条款、临时文件残留）；提示＝待办（子目录用途仍是模板占位，不影响使用）。

**根目录白名单**：`README.md`、`AGENTS.md`、`CLAUDE.md`、`.gitignore`、`*.genie`。此外任何文件出现在根目录都报为警告。

**output 批次制**：一批任务一个目录 `YYYY-MM-DD_主题`，每个批次自带 `README.md`，批次之间互不覆盖。脚本只检查结构与命名，**不自动移动或删除任何文件**——往哪个批次归档属判断题，交人决定。

**登记表怎么定位**：按标题含「已安装清单」找表，不依赖章节编号（§6 或 §7 都行）；首列兼容带/不带反引号；类型列按表头中「类型」的位置取。遇到「另册」或第二个表头即停止，不把非本目录管理的 skill 算进来。表格解析成功时严格按表判断，只有解析不到表时才退回「全文出现过即算」。

**查不了**：规范内容是否正确、审计四项是否真的安全、skill 质量、云端工具的一致性、GitHub 是否同步。这是结构体检，不是内容审查。

## 自测

改完脚本或模板后，跑一遍回归测试：

```powershell
pwsh "<skill>/scripts/selftest.ps1"
```

在临时目录跑 19 组固定场景（初始化、幂等、建目录、体检、目录表对账、升级、冲突保护、模板完整性、登记表解析与反向对账、多 Harness 入口与 `-SyncSkills`），全通过退出码 0。加 `-KeepArtifacts` 保留沙箱便于排查。

**改动脚本或模板后必须跑一次**，不能只靠手工抽测。

## 边界

- 不建具体 skill 实体
- 不打 ZIP、不推 GitHub
- 不清理目标目录里已有的其他文件
- 不管跨项目全局技能（跨项目全局技能归 `global-skill-hub` 与 `~/.global-skill-hub/` 管理）
- 初始化本身不自动建 Junction；已有 `skills/<name>/` 时显式运行 `-SyncSkills -Apply` 才创建/补齐多端 Junction

## 版本

两个版本号，各管一件事：

| 文件 | 含义 | 什么时候升 |
|---|---|---|
| `SPEC_VERSION` | 规范内容版本 | 模板里的规则条款变了才升；它写入项目 `AGENTS.md` 头部，项目只在它变化时需要跟着升 |
| `VERSION` | 工具版本 | 脚本与文档的迭代；改检查逻辑、修 bug 不必惊动项目 |

这样避免「改一行脚本就要同步所有项目版本号」的无谓动作。各版改了什么见 `CHANGELOG.md`；项目落后时用 `-Upgrade` 列出并补齐缺失条款。
