# {{PROJECT_NAME}} · 通用工作区规范

> 规范版本：{{VERSION}} · 生成日期：{{DATE}}
> 本目录用于日常测试、临时任务与无项目归属的对话，不是正式项目。
> 项目索引见 `README.md`。

## 定位

临时性、通用性的工作区。没有固定主题，按需生长；可以只做轻活，也可能承载多步的重任务。

## 目录约定

| 路径 | 用途 |
|---|---|
| `skills/` | 试验或本区专用的 skill 实体 |
| `归档/` | 过期测试与临时产物 |
| `output/` | 一次性成品，按需自建，批次目录 `YYYY-MM-DD_主题` |
| （按需自建） | 测试或临时目录，名字随用途定 |

新建目录后同步在本表补一行，注明用途。

## 根目录白名单

`README.md`、`AGENTS.md`、`CLAUDE.md`、`.gitignore`、`*.genie`（应用配置）。除这五类，任何文件都不该出现在根目录。

## 产出即归位

运行中产生的文件一律先建子目录再写入，根目录只放入口文件与文件夹。

| 产出 | 去处 |
|---|---|
| 一次性成品（单文件网页、Demo） | `output/YYYY-MM-DD_主题/` |
| 验收截图 | 该批次的 `shots/` |
| 临时脚本、日志 | 用完即删 |
| 过期内容 | `归档/` |

## 新建目录（禁止分两步）

建目录与带规范是**同一个动作**，不许先建空目录、之后再补文档。

1. 建目录
2. 同一步内生成该目录的 `README.md` 与 `AGENTS.md`
3. 若该目录用于产出，同时在 `output/README.md` 的作品清单登记

一条命令完成：

```powershell
pwsh "$HOME/.global-skill-hub/skills/project-bootstrap/scripts/init.ps1" -Path "<项目路径>" -NewDir "素材" -Desc "用途一句话" -Apply
```

## 多 Harness 技能入口与全局边界

- 项目内试验或本区专用 skill 实体放 `skills/<name>/`，并用 Junction 挂载到 `.workbuddy/skills/`、`.agents/skills/`、`.claude/skills/`，同时通过 `.agents/skills.json` 供 Antigravity 直指 `skills/`（可用 `init.ps1 -Path "<项目路径>" -SyncSkills -Apply` 一键补齐）
- 跨项目通用 skill 统一归 `global-skill-hub`（`~/.global-skill-hub/`）管理，不在这里建

## 与正式项目的区别

- 不建 `skill训练/`、`skill分享包/`，不做分发流程
- 某件事开始变长期、有稳定产出时，另建正式项目目录，不在这里长
