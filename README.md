# project-bootstrap · 项目初始化器

给项目建 skill 管理骨架、检查规范是否走样、把旧项目升级到新规范的工具。装一次，所有项目可用。

## 解决什么

新建项目或新建分组、选好本地文件夹后，需要一套固定骨架：技能实体放哪、入口怎么建、规范写在哪、产出怎么归置。手工做容易漏，也容易每个项目各写一套规范。这个 skill 把整套动作压成几条命令，并能反过来检查已有项目是否走样。

## 安装位置

全局总库：`~/.global-skill-hub/skills/project-bootstrap/`，由 `global-skill-hub` 通过 Junction 分发到各 Harness。装好后新开会话即可被扫描到。

## 六个用法

```powershell
# 1. 体检已有项目（只读，不写盘）
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -Check

# 2. 初始化新项目（先预览，加 -Apply 执行）
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>"
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -Apply

# 3. 同步项目级 skill 的多 Harness Junction 入口（先预览，加 -Apply 执行）
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -SyncSkills
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -SyncSkills -Apply

# 4. 新建单个目录，同时带规范（禁止只建空目录）
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -NewDir "素材" -Desc "用途一句话" -Apply

# 5. 升级旧项目：先看缺什么，再补齐
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -Upgrade
pwsh "<skill>/scripts/init.ps1" -Path "<项目路径>" -Upgrade -Apply

# 6. 改完脚本跑自测（19 组固定场景）
pwsh "<skill>/scripts/selftest.ps1"
```

在会话里也可以直接说「初始化项目规范」「体检一下这个项目」。

## 会建什么

| 路径 | 内容 |
|---|---|
| `AGENTS.md` | 跨工具规范：版本号、目录约定与性质、六条铁律、文件归位规则、三分判定、安装三步 |
| `CLAUDE.md` | 仅一行 `@AGENTS.md`，与 AGENTS.md 天然一致 |
| `README.md` | 项目索引，给人看：定位、目录地图、进度、常用命令 |
| `skills/README.md` | 项目级 skill 管理细则与登记表 |
| `skill分享包/README.md` | 打包命令、ZIP 格式、版本记录 |
| `.workbuddy/memory/MEMORY.md` | 项目记忆与规范指针 |
| 基础目录 | `skills/`、`skill训练/`、`skill分享包/`、`归档/`、`.workbuddy/skills/`、`.workbuddy/memory/`、`.agents/skills/`、`.claude/skills/` |
| 每个子目录 | `README.md`（人读）+ `AGENTS.md`（机器读），排除点目录与工具缓存 |

## 检查什么

| 类别 | 项 |
|---|---|
| 结构 | 目录与文件缺失、子目录缺 README/AGENTS |
| 版本 | 规范版本落后、缺关键条款（六项） |
| 归置 | 根目录散落非白名单文件、临时目录残留、子目录两层内临时文件残留 |
| 产出 | output 根散落、批次名不合 `YYYY-MM-DD_主题`、批次缺 README |
| 技能 | 实体与登记表对不上、目录名与 `name` 不一致、Junction 断链、误放文件副本 |

分级：严重＝规范失效；警告＝需要处理；提示＝待办（如子目录用途仍是占位）。

## 安全设计

- **默认 dry-run**：不加 `-Apply` 只打印计划，不写盘
- **幂等**：已存在的目录和文件一律跳过，不覆盖
- **只追加不重写**：`-Upgrade` 只在文件末尾追加补充条款，不动原有结构
- **冲突即停**：`AGENTS.md` 存在但无版本标记时只提醒，由人决定
- **前置拦截**：UNC 路径、网络驱动器、不可写目录直接拒绝
- **不联网、不读凭据、不删改他人文件**

## 目录结构

```
project-bootstrap/
├── SKILL.md
├── README.md
├── CHANGELOG.md            # 各版改了什么
├── SPEC_VERSION            # 规范内容版本（写入项目，1.10.0）
├── VERSION                 # 工具版本（脚本迭代，1.11.0）
├── references/             # 12 个模板
│   ├── AGENTS.md.tpl / AGENTS.generic.md.tpl
│   ├── README.md.tpl / README.generic.md.tpl
│   ├── skills-README.md.tpl / skills-README.generic.md.tpl
│   ├── share-README.md.tpl / MEMORY.md.tpl
│   ├── sub-README.md.tpl / sub-AGENTS.md.tpl
│   └── output-README.md.tpl / output-AGENTS.md.tpl
└── scripts/
    ├── init.ps1
    └── selftest.ps1        # 回归测试
```

## 边界

不安装具体 skill、不打 ZIP、不推 GitHub、不建 Junction、不自动移动或删除文件。Junction 属于 skill 安装环节；文件往哪归档属判断题，交人决定。

## 版本

两个号，各管一件事：

| 文件 | 含义 | 何时升 |
|---|---|---|
| `SPEC_VERSION` | 规范内容版本（写入项目 `AGENTS.md`） | 模板里的规则条款变了才升 |
| `VERSION` | 工具版本（脚本与文档） | 改检查逻辑、修 bug 时升，不必惊动项目 |

避免「改一行脚本就要同步所有项目版本号」。演进过程见 `CHANGELOG.md`。
