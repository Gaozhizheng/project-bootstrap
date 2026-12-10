# {{PROJECT_NAME}} · 项目规范

> 规范版本：{{VERSION}} · 生成日期：{{DATE}}
> 本文件是跨工具的项目规范入口。Codex、Cursor、Copilot 直接读取；Claude Code 在项目内没有 CLAUDE.md 时回退读取本文件。
> 完整细则见 `skills/README.md`，本文件只放摘要与指针，不复制正文。

## 项目定位

（一句话说明这个项目做什么，面向谁）

## 目录约定与性质

| 目录 | 性质 | 用途 |
|---|---|---|
| `skills/` | 框架 | skill 实体，唯一来源，不放副本 |
| `skill训练/` | 资产 | 训练素材与过程记录，不放成品 |
| `skill分享包/` | 框架 | 对外分发 ZIP 的统一出口 |
| `output/` | 一次性 | 成品与可预览交付物，按需自建，每个作品一个目录 |
| `归档/` | 废弃 | 过期版本与废弃内容 |
| `.workbuddy/skills/` | 框架 | WorkBuddy 技能扫描目录，只放 Junction |
| `.agents/skills/` | 框架 | Codex / Cursor / Copilot 技能扫描目录，只放 Junction；同目录 `.agents/skills.json` 供 Antigravity 直指 `skills/` |
| `.claude/skills/` | 框架 | Claude Code 技能扫描目录，只放 Junction |

本项目特有的目录按同格式继续补充，必须标明性质（资产／应用／一次性／框架／废弃）。

## 六条铁律

1. **单一真源**：规范细则只在 `skills/README.md`，其他入口只放指针，不复制正文
2. **实体一份**：skill 实体只放 `skills/<name>/`，各工具目录用 Junction 指回
3. **工具无关**：骨架只用目录与 Markdown 表达，不绑定任何客户端
4. **幂等**：重复初始化只补缺，不覆盖；冲突即停并报告
5. **建完必验**：初始化后跑验收清单；技能需新开会话才会被扫描到
6. **产出即归位**：运行中产生的文件一律先建子目录再写入，根目录只放入口文件与文件夹

## 文件归位规则

**根目录白名单**：`README.md`、`AGENTS.md`、`CLAUDE.md`、`.gitignore`、`*.genie`（应用配置）。除这五类，任何文件都不该出现在根目录。

### 按性质决定去处

| 性质 | 特征 | 去处 |
|---|---|---|
| 资产型 | 会不断往里加、被反复引用 | 按类型/主题建目录（如 `笔记/`、`数据/`、`素材/`） |
| 应用型 | 独立应用、长期迭代 | 独立子项目目录（如 `作业展示页/`） |
| 一次性 | 做完定稿、不再增补 | `output/YYYY-MM-DD_主题/` |

两条否定约束：`output/` 不是必建目录，没有一次性交付物就不建；`output/` 内不再按类型二级分类，只按批次。

### 常见产出对照

| 产出类型 | 去处 |
|---|---|
| 成品网页、可预览交付物 | `output/YYYY-MM-DD_主题/index.html`，一批任务一个目录 |
| 验收截图 | `output/YYYY-MM-DD_主题/shots/` |
| 过程笔记、调研记录 | 按题材自建目录，名字随用途定 |
| 中间数据、导出结果 | 按题材自建目录，名字随用途定 |
| 临时脚本、日志 | 用完即删，不留存 |
| 过期版本、废弃内容 | `归档/` |

`output/` 内部规则：根目录只放批次子目录与两份规范文件；批次目录名固定 `YYYY-MM-DD_主题`；每个批次自带 `README.md`；**批次之间互不覆盖，禁止清空或批量删除 output**。详见 `output/AGENTS.md`。

`output/` 不是必需目录——没有产出物就不建；一旦建了，必须同时自带 `README.md` 与 `AGENTS.md`。

## 新建目录（禁止分两步）

建目录与带规范是**同一个动作**，不许先建空目录、之后再补文档。

1. 建目录
2. 同一步内生成该目录的 `README.md` 与 `AGENTS.md`
3. 若该目录用于产出，同时在 `output/README.md` 的作品清单登记

一条命令完成（自动识别是否为 `output` 并选对应模板）：

```powershell
pwsh "$HOME/.global-skill-hub/skills/project-bootstrap/scripts/init.ps1" -Path "<项目路径>" -NewDir "素材" -Desc "课程素材与参考图" -Apply
```

工具缓存目录（`.playwright-cli`、`.cache` 等）不是子项目，体检时忽略。

## 技能安装三步（项目级）

> 边界：本规范只管项目级 skill；跨项目通用 skill 归 `global-skill-hub`（`~/.global-skill-hub/`）管理，不进本项目 `skills/`。

1. **建实体**：`skills/<name>/`，目录名与 `SKILL.md` frontmatter 的 `name` 完全一致，kebab-case
2. **建入口**：在各工具的技能目录（`.workbuddy/skills/`、`.agents/skills/`、`.claude/skills/`）建 Junction 指回实体（或运行 `init.ps1 -Path "<项目路径>" -SyncSkills -Apply` 一键补齐）
3. **登记**：在 `skills/README.md` 的已安装清单追加一行，并写当日记忆日志

## 安全审计四项

新装 skill 必查：捆绑脚本、联网请求、凭据或环境变量读取、提示注入语句。

## 详见

- 完整细则：`skills/README.md`
- 分发包规范：`skill分享包/README.md`
