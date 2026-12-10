# Skill 分享包

项目对外分发 skill 的统一出口。实体升级后，这里的 ZIP 必须同轮重新生成。

## 一、目录内容

| 文件 | 说明 |
|---|---|
| `<skill-name>.zip` | 可分享压缩包，升级时覆盖，文件名固定 |
| `README.md` | 本说明，不打进 ZIP，不对外分发 |

## 二、ZIP 格式规范

- 文件名 = `<skill-name>.zip`，与目录名、`SKILL.md` frontmatter 的 `name` 三者一致
- 包内根目录就是 skill 文件夹，`SKILL.md` 必须在这一层
- 路径分隔符用 `/`，压缩方式 `ZIP_DEFLATED`
- 只装 skill 实体，不带 Junction、训练素材、临时文件、版本记录
- 打包前先跑官方校验，校验不通过不生成包

## 三、打包

```bash
python "<skill-creator>/scripts/package_skill.py" \
  "{{PROJECT_PATH}}/skills/<skill-name>" \
  "{{PROJECT_PATH}}/skill分享包"
```

确认输出 `Skill is valid!` 才算成功。

## 四、升级后同步（每次必做）

`skills/<name>/` 任一文件改动，或 `SKILL.md` 版本号变更，同一轮完成三处：

1. 重打本地 ZIP
2. 更新线上仓库的展开目录
3. 更新仓库 README 的版本号与徽章

缺一处即版本不一致。

**检查依据**：`skills/<name>/SKILL.md` 标题里的版本号，与本文件版本表最后一行是否一致。

## 五、版本记录

| 日期 | Skill 版本 | 压缩包 | 官方校验 | 包内文件 | 备注 |
|---|---|---|---|---|---|
| — | — | — | — | — | — |

## 六、别人怎么安装

1. 解压得到整个 skill 文件夹，不要只取里面的文件
2. 放进目标客户端的技能目录：用户级 `~/.workbuddy/skills/`，或项目级 `<项目根>/.workbuddy/skills/`
3. 新建会话或重启客户端，技能列表在启动时扫描
4. 说一句该 skill 的触发语验证
