#Requires -Version 7.0
<#
.SYNOPSIS
  project-bootstrap 自测：在临时目录跑一组固定场景，确认脚本行为没有被改坏。
.DESCRIPTION
  覆盖初始化、幂等、新建目录、体检、目录表对账、升级、冲突保护、模板完整性。
  所有临时目录跑完即删，不碰任何真实项目。
.EXAMPLE
  pwsh ./selftest.ps1
.EXAMPLE
  pwsh ./selftest.ps1 -KeepArtifacts   # 保留临时目录便于排查
#>
param([switch]$KeepArtifacts)

$ErrorActionPreference = 'Stop'
$init = Join-Path $PSScriptRoot 'init.ps1'
$tplDir = Join-Path $PSScriptRoot '..\references'
$sandbox = Join-Path ([System.IO.Path]::GetTempPath()) ('pb-selftest-' + [guid]::NewGuid().ToString('N').Substring(0, 8))
New-Item -ItemType Directory -Path $sandbox -Force | Out-Null

$script:results = @()

function Assert([string]$name, [bool]$ok, [string]$detail = '') {
    $script:results += [pscustomobject]@{ Name = $name; Ok = $ok; Detail = $detail }
}

function New-Sandbox([string]$name) {
    $p = Join-Path $sandbox $name
    New-Item -ItemType Directory -Path $p -Force | Out-Null
    return $p
}

function RunInit {
    $res = & pwsh -NoProfile -File $init @args 2>&1
    return ($res | Out-String)
}

Write-Host "自测沙箱：$sandbox`n" -ForegroundColor Cyan

# T1 project 初始化
$p1 = New-Sandbox 't1-project'
RunInit -Path $p1 -Apply | Out-Null
$okFiles = (Test-Path "$p1\AGENTS.md") -and (Test-Path "$p1\CLAUDE.md") -and (Test-Path "$p1\README.md") -and (Test-Path "$p1\skills\README.md") -and (Test-Path "$p1\.workbuddy\memory\MEMORY.md")
Assert 'project 初始化生成核心文件' $okFiles
$out = RunInit -Path $p1 -Check
Assert 'project 新建后体检干净' ($out -match '结构完整，未发现缺陷')

# T2 generic 初始化
$p2 = New-Sandbox 't2-generic'
RunInit -Path $p2 -Mode generic -Apply | Out-Null
$out = RunInit -Path $p2 -Check
Assert 'generic 新建后体检干净' ($out -match '结构完整，未发现缺陷')
Assert 'generic 不建分享包' (-not (Test-Path "$p2\skill分享包"))
Assert 'generic 模板含根目录白名单' ((Get-Content "$p2\AGENTS.md" -Raw) -match '根目录白名单')
Assert 'generic 模板含禁止分两步' ((Get-Content "$p2\AGENTS.md" -Raw) -match '禁止分两步')

# T3 幂等
$out = RunInit -Path $p1 -Apply
Assert '重复 Apply 不报错且跳过已有项' (($out -notmatch '\[FAIL\]') -and ($out -match '已存在'))

# T4 新建普通目录
RunInit -Path $p1 -NewDir '素材' -Desc '测试素材' -Apply | Out-Null
Assert 'NewDir 同时生成 README 与 AGENTS' ((Test-Path "$p1\素材\README.md") -and (Test-Path "$p1\素材\AGENTS.md"))
Assert 'NewDir 填入用途描述' ((Get-Content "$p1\素材\README.md" -Raw) -match '测试素材')

# T5 新建 output
RunInit -Path $p1 -NewDir 'output' -Apply | Out-Null
Assert 'NewDir output 选用批次模板' ((Get-Content "$p1\output\AGENTS.md" -Raw) -match '批次')

# T6 根目录散落文件
Set-Content -LiteralPath "$p1\stray.html" -Value '<html></html>'
$out = RunInit -Path $p1 -Check
Assert '检出根目录散落 html' ($out -match 'stray\.html')
Remove-Item -LiteralPath "$p1\stray.html"

# T7 临时目录
New-Item -ItemType Directory -Path "$p1\_tmp_zzz" -Force | Out-Null
$out = RunInit -Path $p1 -Check
Assert '检出根目录临时目录' ($out -match '_tmp_zzz')
Remove-Item -LiteralPath "$p1\_tmp_zzz" -Recurse

# T8 目录表对账（用表里已有的 归档 目录做改名测试）
Rename-Item -LiteralPath "$p1\归档" -NewName '归档旧'
$out = RunInit -Path $p1 -Check
Assert '检出目录改名未同步表格' ($out -match '归档/.*不存在')
Assert '检出新目录未登记' ($out -match '归档旧/.*未在')
Rename-Item -LiteralPath "$p1\归档旧" -NewName '归档'

# T9 升级
$ag = "$p1\AGENTS.md"
$c = Get-Content -LiteralPath $ag -Raw
$c = $c -replace '6\. \*\*产出即归位\*\*[^\r\n]*', ''
$c = $c -replace '规范版本：[\d.]+', '规范版本：1.4.0'
Set-Content -LiteralPath $ag -Value $c -Encoding utf8
$out = RunInit -Path $p1 -Upgrade
Assert '升级前报出缺失条款' ($out -match '缺失条款')
RunInit -Path $p1 -Upgrade -Apply | Out-Null
$out = RunInit -Path $p1 -Upgrade
Assert '升级后条款齐全' ($out -match '关键条款齐全')
Assert '升级后版本号已更新' (((Get-Content -LiteralPath $ag -Raw) -match '规范版本：[\d.]+') -and ((Get-Content -LiteralPath $ag -Raw) -notmatch '规范版本：1\.4\.0'))

# T10 冲突保护
$p3 = New-Sandbox 't10-conflict'
Set-Content -LiteralPath "$p3\AGENTS.md" -Value '旧规范，无版本标记' -Encoding utf8
RunInit -Path $p3 -Apply | Out-Null
Assert '不覆盖无版本标记的 AGENTS.md' ((Get-Content -LiteralPath "$p3\AGENTS.md" -Raw) -match '旧规范，无版本标记')

# T11 模板齐全
$need = @('AGENTS.md.tpl', 'AGENTS.generic.md.tpl', 'README.md.tpl', 'README.generic.md.tpl',
    'skills-README.md.tpl', 'skills-README.generic.md.tpl', 'share-README.md.tpl', 'MEMORY.md.tpl',
    'sub-README.md.tpl', 'sub-AGENTS.md.tpl', 'output-README.md.tpl', 'output-AGENTS.md.tpl')
$miss = @($need | Where-Object { -not (Test-Path -LiteralPath (Join-Path $tplDir $_)) })
Assert '模板文件齐全（12 个）' ($miss.Count -eq 0) ($miss -join ', ')

# T12 无未引用模板
$initText = Get-Content -LiteralPath $init -Raw
$extra = @(Get-ChildItem -LiteralPath $tplDir -Filter '*.tpl' | Where-Object { $initText -notmatch [regex]::Escape($_.Name) } | Select-Object -ExpandProperty Name)
Assert '无未被引用的模板' ($extra.Count -eq 0) ($extra -join ', ')

# T13 版本文件
Assert 'SPEC_VERSION 与 VERSION 均存在' ((Test-Path (Join-Path $PSScriptRoot '..\SPEC_VERSION')) -and (Test-Path (Join-Path $PSScriptRoot '..\VERSION')))

# T14 登记表按标题定位（章节号非 §6、首列无反引号）
$p4 = New-Sandbox 't14-registry'
RunInit -Path $p4 -Apply | Out-Null
New-Item -ItemType Directory -Path "$p4\skills\foo" -Force | Out-Null
Set-Content -LiteralPath "$p4\skills\foo\SKILL.md" -Value "---`nname: foo`n---`n`n# foo" -Encoding utf8
$regText = @(
    '# Skills 管理规范'
    ''
    '## 7. 已安装清单'
    ''
    '| Skill | 版本 | 类型 | 来源 | 安装日期 | 审计结论 |'
    '|---|---|---|---|---|---|'
    '| foo | 1.0.0 | 项目型 | 本地 | 2026-11-21 | 无脚本 |'
    ''
    '**另册（非本目录管理）**：'
    ''
    '| Skill | 版本 | 形态 | 注册位置 | 说明 |'
    '|---|---|---|---|---|'
    '| bar | 1.0 | 插件 | x | y |'
) -join "`n"
Set-Content -LiteralPath "$p4\skills\README.md" -Value $regText -Encoding utf8
$out = RunInit -Path $p4 -Check
Assert '登记表按标题定位（§7 + 首列无反引号）' ($out -notmatch 'foo.*未见登记')
Assert '另册表格不计入已安装清单' ($out -notmatch 'bar')

# T15 反向对账：登记了但无实体
$p5 = New-Sandbox 't15-registry-orphan'
RunInit -Path $p5 -Apply | Out-Null
Set-Content -LiteralPath "$p5\skills\README.md" -Value $regText -Encoding utf8
$out = RunInit -Path $p5 -Check
Assert '检出登记了但无实体' ($out -match 'foo.*无对应实体')

# T16 多 Harness 入口目录创建（.agents/skills 与 .claude/skills）
Assert '初始化同时创建 .agents/skills 与 .claude/skills' ((Test-Path "$p1\.agents\skills") -and (Test-Path "$p1\.claude\skills"))
Assert 'generic 模式也创建 .agents/skills 与 .claude/skills' ((Test-Path "$p2\.agents\skills") -and (Test-Path "$p2\.claude\skills"))

# T17 -SyncSkills 预览与执行补齐多端 Junction
$outSyncDry = RunInit -Path $p4 -SyncSkills
Assert 'SyncSkills dry-run 不创建 Junction' (-not (Test-Path "$p4\.agents\skills\foo") -and ($outSyncDry -match '\[待建\].*\.agents/skills/foo'))
$outSyncApply = RunInit -Path $p4 -SyncSkills -Apply
Assert 'SyncSkills -Apply 补齐三端 Junction' (
    ((Get-Item "$p4\.workbuddy\skills\foo" -Force).LinkType -eq 'Junction') -and
    ((Get-Item "$p4\.agents\skills\foo" -Force).LinkType -eq 'Junction') -and
    ((Get-Item "$p4\.claude\skills\foo" -Force).LinkType -eq 'Junction')
)
$outSyncIdem = RunInit -Path $p4 -SyncSkills -Apply
Assert 'SyncSkills 幂等不报错' ($outSyncIdem -match '变更=0')

# T18 .agents/skills 中误放副本与断链检出
$p6 = New-Sandbox 't18-agents-check'
RunInit -Path $p6 -Apply | Out-Null
New-Item -ItemType Directory -Path "$p6\.agents\skills\copy-skill" -Force | Out-Null
$deadTarget = Join-Path $sandbox 't18-missing-target'
New-Item -ItemType Directory -Path $deadTarget -Force | Out-Null
New-Item -ItemType Junction -Path "$p6\.claude\skills\dead-skill" -Target $deadTarget | Out-Null
Remove-Item -LiteralPath $deadTarget -Force
$outCheckMulti = RunInit -Path $p6 -Check
Assert '检出 .agents/skills 误放文件副本' ($outCheckMulti -match '\.agents/skills/copy-skill 是文件副本')
Assert '检出 .claude/skills 断链' ($outCheckMulti -match '\.claude/skills/dead-skill 是断链')
[System.IO.Directory]::Delete("$p6\.claude\skills\dead-skill")

# T19 Git 仓库 .gitignore 含多端 skills 目录
$p7 = New-Sandbox 't19-gitignore'
New-Item -ItemType Directory -Path "$p7\.git" -Force | Out-Null
RunInit -Path $p7 -Apply | Out-Null
$giLines = Get-Content -LiteralPath "$p7\.gitignore"
Assert '.gitignore 包含 .agents/skills/ 与 .claude/skills/' (($giLines -contains '.agents/skills/') -and ($giLines -contains '.claude/skills/') -and ($giLines -contains '.workbuddy/skills/'))

# T20 Antigravity .agents/skills.json 生成、体检与 -SyncSkills 补齐
Assert 'project 初始化生成 .agents/skills.json' (Test-Path "$p1\.agents\skills.json")
Assert 'generic 初始化生成 .agents/skills.json' (Test-Path "$p2\.agents\skills.json")
$mObj = (Get-Content -LiteralPath "$p1\.agents\skills.json" -Raw -Encoding utf8) | ConvertFrom-Json
Assert '.agents/skills.json 指向 skills 目录' ($mObj.entries.Count -eq 1 -and $mObj.entries[0].path -eq 'skills')
Remove-Item -LiteralPath "$p4\.agents\skills.json" -Force
$outMissMf = RunInit -Path $p4 -Check
Assert '检出缺少 .agents/skills.json' ($outMissMf -match '缺少 \.agents/skills\.json')
$outSyncMfDry = RunInit -Path $p4 -SyncSkills
Assert 'SyncSkills dry-run 预览补齐 .agents/skills.json' ((-not (Test-Path "$p4\.agents\skills.json")) -and ($outSyncMfDry -match '\[待建\] 清单 \.agents/skills\.json'))
$outSyncMfApply = RunInit -Path $p4 -SyncSkills -Apply
Assert 'SyncSkills -Apply 补齐 .agents/skills.json' ((Test-Path "$p4\.agents\skills.json") -and ($outSyncMfApply -match '\[已建\] 清单 \.agents/skills\.json'))
Set-Content -LiteralPath "$p4\.agents\skills.json" -Value '{bad-json' -Encoding utf8
$outBadMf = RunInit -Path $p4 -Check
Assert '检出 .agents/skills.json 格式损坏' ($outBadMf -match '\.agents/skills\.json JSON 格式损坏')
Remove-Item -LiteralPath "$p4\.agents\skills.json" -Force
RunInit -Path $p4 -SyncSkills -Apply | Out-Null

# ---------- 汇总 ----------
$pass = @($script:results | Where-Object { $_.Ok }).Count
$fail = @($script:results | Where-Object { -not $_.Ok }).Count

Write-Host ''
foreach ($r in $script:results) {
    if ($r.Ok) {
        Write-Host ("  [PASS] " + $r.Name) -ForegroundColor Green
    } else {
        $line = "  [FAIL] " + $r.Name
        if ($r.Detail) { $line += "  -> " + $r.Detail }
        Write-Host $line -ForegroundColor Red
    }
}

Write-Host ''
Write-Host "通过 $pass / 共 $($pass + $fail)" -ForegroundColor $(if ($fail -eq 0) { 'Green' } else { 'Yellow' })

if ($KeepArtifacts) {
    Write-Host "沙箱保留在：$sandbox" -ForegroundColor Cyan
} else {
    Remove-Item -LiteralPath $sandbox -Recurse -Force -ErrorAction SilentlyContinue
}

exit $(if ($fail -eq 0) { 0 } else { 1 })
