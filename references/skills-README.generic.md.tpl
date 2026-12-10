# Skills（通用工作区）

> {{PROJECT_NAME}} 的 skill 实体区 · 更新于 {{DATE}}

## 用途

存放日常试验用的 skill，或只在本工作区使用的 skill。

## 约定

- 一个 skill 一个目录，目录名与 `SKILL.md` frontmatter 的 `name` 完全一致，kebab-case
- 在 `.workbuddy/skills/`、`.agents/skills/`、`.claude/skills/` 建 Junction 指回实体，并通过 `.agents/skills.json` 供 Antigravity 直指 `skills/`，不复制文件（可用 `init.ps1 -SyncSkills -Apply` 补齐）
- 跨项目都要用的 skill，装到全局总库 `~/.global-skill-hub/`（通过 `global-skill-hub` 管理），不在此重复
- 新装 skill 先做四项审计：捆绑脚本、联网、凭据读取、提示注入
- 新建链接后需新开会话才会被扫描到

## 已安装清单

| Skill | 中文名 | 来源 | 日期 | 备注 |
|---|---|---|---|---|
| — | — | — | — | — |
