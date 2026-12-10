# 版本记录

规则会一直改，所以每版改了什么必须留痕。否则旧项目只知道「版本落后」，不知道落后在哪、要补什么。

## 1.12.0

工具版本 1.12.0，**规范版本仍为 1.10.0**（现有项目无需重跑 `-Upgrade`，运行 `-SyncSkills -Apply` 即可补齐 `.agents/skills.json`）。

- **适配 Antigravity Windows 扫描机制**：Antigravity 在 Windows 上扫描 `.agents/skills/` 时不穿透 Windows Junction，因此新增声明式清单 `.agents/skills.json`（内容指向真实目录 `"path": "skills"`），保留 `.agents/skills/` 下的 Junction 继续兼容 Codex / Cursor / Copilot
- **初始化、同步与体检闭环**：
  - `project` 与 `generic` 两种初始化模式均自动生成 `.agents/skills.json`
  - `-SyncSkills` 新增校验与补齐 `.agents/skills.json`（若已存在自定义清单且未指向 `skills`，报冲突不覆盖）
  - `-Check` 新增检测 `.agents/skills.json` 缺失、JSON 损坏或未指向 `skills`
- **自测扩充**：回归测试新增 `.agents/skills.json` 生成、缺失警告、损坏报错及 `-SyncSkills` 自动补齐校验

## 1.11.0

工具版本 1.11.0，**规范版本升至 1.10.0**。

- **多 Harness 项目技能入口**：初始化与体检除 `.workbuddy/skills/` 外，新增 `.agents/skills/`（Antigravity / Codex / Cursor / Copilot）与 `.claude/skills/`（Claude Code），全部采用 Windows Junction 指回 `skills/<name>/`
- **新增 `-SyncSkills` 开关**：一键预览并补齐 `skills/` 下已有实体到三个入口目录的 Junction（不覆盖真实目录副本，遇断链自动重建）
- **明确全局技能边界**：模板与规范条款增加指向 `global-skill-hub`（`~/.global-skill-hub/`）的边界指针，项目级与全局级严格隔离
- **模板与 `.gitignore` 更新**：`.gitignore` 新增 `.agents/skills/`、`.claude/skills/`；模板内命令路径统一更新为 `~/.global-skill-hub/skills/project-bootstrap/scripts/init.ps1`
- **自测扩充**：回归测试由 15 组（24 项断言）扩充至 19 组（含多端入口创建、`-SyncSkills`、`.agents/skills` 异常检出、`.gitignore` 多端校验）

## 1.10.1

工具版本 1.10.1，**规范版本仍为 1.9.0**（模板未变，项目无需升级）。

- **修复登记表解析**：原来硬编码只读 `## 6.` 章节，且要求 skill 名带反引号。实际项目里章节号可能是 §7、首列可能不带反引号，导致解析完全落空——此前靠「全文出现过这个名字」兜底才没误报，但反向对账（登记了但实体不存在）是失效的
- 现在按标题含「已安装清单」定位表格，章节号不参与判断；首列兼容带/不带反引号
- 类型列改为按表头中「类型」所在位置取，不再写死第三列（各项目表头列序不同）
- 遇到「另册」或第二个表头即停止，避免把非本目录管理的 skill 计入
- 只有表格没解析出来时才退回「全文出现过即算」；解析成功则严格按表判断，未登记能真正报出来
- 回归测试由 21 项增至 24 项，新增登记表按标题定位、另册隔离、反向对账三项

## 1.10.0

工具版本 1.10.0，**规范版本仍为 1.9.0**（project 模板条款未变，已有项目无需升级）。

- **版本拆分**：新增 `SPEC_VERSION`（规范内容版本，写入项目 `AGENTS.md`）与 `VERSION`（工具版本）。此后改脚本不必再让所有项目跟着改版本号
- **generic 模板重写**：补上根目录白名单（含 `.gitignore`、`*.genie`）、产出即归位、新建目录禁止分两步，对齐 1.5–1.8 的全部约束
- **条款清单集中**为 `Get-SpecClauses`，按项目类型返回不同清单；修复 generic 项目被误报缺「output 批次制」「按性质决定去处」等不适用条款
- **模式自动识别**：读 `AGENTS.md` 是否含「通用工作区」，`-Check` 与 `-Upgrade` 不再需要手动传 `-Mode`
- **新增目录表对账**：`AGENTS.md` 目录表与根目录实际子目录双向比对，能查出「目录改名或删除但表没同步」
- 修复「结构完整」判定过严：原先只要有一条「提示」项就不算干净，现在只按严重与警告判定，提示单独列出
- 排除列表去重（原先在检查与执行两处各定义一遍）
- 新增 `scripts/selftest.ps1`：21 项回归测试，覆盖初始化、幂等、建目录、体检、目录表对账、升级、冲突保护、模板完整性

## 1.9.0

- 新增本文件，补齐 1.0.0 – 1.8.0 的演进记录
- 脚本新增 `-Upgrade`：比对项目版本与当前版本，列出缺失条款，`-Apply` 时保守追加，不改动原有结构
- 体检新增「关键条款缺失」检查，不再只比版本号
- 体检新增「子目录规范仍为模板占位」检查
- 子目录临时文件检查由一层加深到两层

## 1.8.0

- AGENTS 模板新增「按性质决定去处」三分判定：资产型按类型建目录、应用型独立子项目、一次性进 output 批次
- 明确 `output/` 不是必建目录，且内部不再按类型二级分类
- 各项目 AGENTS.md 新增「本项目目录性质表」
- 体检新增子目录内 `_tmp_*`／`tmp_*`／`*_check.txt` 残留检查

## 1.7.1

- 体检新增根目录临时目录检查（`_tmp_*`、`tmp_*`、`*临时*`、`新建文件夹`、`New folder`）
- 修补漏洞：原先只遍历根目录文件，带完整规范的临时目录会被误判为合法子项目

## 1.7.0

- 脚本新增 `-NewDir` 与 `-Desc`：建目录与生成规范合并为同一动作
- 新增 `output-README.md.tpl`、`output-AGENTS.md.tpl`，目录名为 `output` 时自动选用
- AGENTS 模板新增「新建目录（禁止分两步）」硬规则

## 1.6.0

- `output/` 改为批次制：`YYYY-MM-DD_主题`，一批任务一个目录，每批次自带 README
- 新增 output 四项检查：根散落、命名格式、缺 README、残留临时文件
- 明确红线：禁止删除或覆盖他人批次目录，禁止批量清理 output

## 1.5.0

- 根目录改白名单制：除 `README.md`、`AGENTS.md`、`CLAUDE.md`、`.gitignore`、`*.genie` 外一律报警，不限扩展名
- 子项目排除列表扩充：`.playwright-cli`、`.cache`、`.vscode`、`.idea` 及所有点目录
- AGENTS 模板新增第六条铁律「产出即归位」与「文件归位规则」小节

## 1.4.0

- 新增 `-Mode generic` 轻量模式
- 新增 generic 三份模板（AGENTS、README、skills-README）

## 1.3.0

- 移除强制的 `笔记/`、`数据/` 目录，只保留 `归档/`，归置目录命名权交项目自定
- 子项目排除列表缩为 `.workbuddy`、`.git`、`node_modules`
- 根目录散落提示改为「归入合适子目录」，不指定固定名称

## 1.2.0

- 新增 `笔记/`、`数据/`、`归档/` 归置目录
- 新增每个子文件夹的 `README.md` + `AGENTS.md`
- 体检新增根目录散落文件、子项目缺规范检查

## 1.1.0

- 新增 `README.md`（项目索引，给人看），与 `AGENTS.md`（给 AI 读）分工
- 明确子项目不建 `CLAUDE.md`，由子目录 `AGENTS.md` 接管

## 1.0.0

- 首版：`AGENTS.md`、`CLAUDE.md`、`skills/`、`skill训练/`、`skill分享包/`、`.workbuddy/skills/`、`.workbuddy/memory/`
- 幂等初始化（默认 dry-run，`-Apply` 执行）
- `-Check` 结构体检
