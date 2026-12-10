# {{PROJECT_NAME}}

> 项目索引 · 更新于 {{DATE}}

## 这是什么

（一句话：项目做什么、面向谁、交付什么）

## 目录地图

| 路径 | 用途 |
|---|---|
| `skills/` | skill 实体，唯一来源 |
| `skill训练/` | 训练素材与过程记录 |
| `skill分享包/` | 对外分发 ZIP |
| `output/` | 成品与可预览交付物，按需自建 |
| `归档/` | 过期版本与废弃内容 |
| `.agents/` | Antigravity / Codex / Cursor 技能入口 |
| `.claude/` | Claude Code 技能入口 |
| `.workbuddy/` | WorkBuddy 记忆与技能入口 |
| （其他目录） | （按项目补充） |

## 当前进度

- 阶段：
- 下一步：

## 常用入口

| 内容 | 位置 |
|---|---|
| 跨工具规范 | `AGENTS.md` |
| Skill 管理细则 | `skills/README.md` |
| 分发包规范 | `skill分享包/README.md` |

## 常用命令

```powershell
# 结构体检，只读不写盘
pwsh "~/.global-skill-hub/skills/project-bootstrap/scripts/init.ps1" -Path "<项目路径>" -Check

# 补缺，幂等，不覆盖已有文件
pwsh "~/.global-skill-hub/skills/project-bootstrap/scripts/init.ps1" -Path "<项目路径>" -Apply

# 同步项目级 skill 的多端 Junction 入口
pwsh "~/.global-skill-hub/skills/project-bootstrap/scripts/init.ps1" -Path "<项目路径>" -SyncSkills -Apply
```

## 维护约定

只在三种情况更新本文件：目录结构变化、阶段推进、常用命令变化。日常干活不用碰。
