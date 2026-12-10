#Requires -Version 7.0
<#
.SYNOPSIS
  新项目 skill 规范骨架初始化器 / 体检器。
.DESCRIPTION
  默认 dry-run，只打印计划。加 -Apply 实际执行。加 -Check 只做只读体检、不写盘。
  幂等：已存在的目录与文件一律跳过，不覆盖。
.PARAMETER Path
  目标项目文件夹绝对路径。
.PARAMETER Check
  只读体检，输出按严重程度分级的缺陷清单，不写盘。
.PARAMETER Apply
  实际执行补缺。
.EXAMPLE
  pwsh init.ps1 -Path "D:\Projects\demo" -Check
.EXAMPLE
  pwsh init.ps1 -Path "D:\Projects\demo" -Apply
#>
[CmdletBinding()]
param(
    [Parameter(Mandatory = $true, Position = 0)]
    [string]$Path,

    [switch]$Check,
    [switch]$Apply,
    [switch]$Upgrade,
    [switch]$SyncSkills,

    [string]$NewDir,
    [string]$Desc,

    [ValidateSet('project', 'generic')]
    [string]$Mode = 'project'
)

$ErrorActionPreference = 'Stop'

$script:issues = @()
$script:warns = @()
$script:infos = @()

function Fail([string]$msg) {
    Write-Host "[FAIL] $msg" -ForegroundColor Red
    exit 2
}
function AddIssue([string]$m) { $script:issues += $m }
function AddWarn([string]$m) { $script:warns += $m }
function AddInfo([string]$m) { $script:infos += $m }

function Test-IsJunction([string]$p) {
    $item = Get-Item -LiteralPath $p -Force -ErrorAction SilentlyContinue
    if (-not $item) { return $false }
    return [bool]($item.Attributes -band [System.IO.FileAttributes]::ReparsePoint)
}

function Get-SkillName([string]$skillDir) {
    $md = Join-Path $skillDir 'SKILL.md'
    if (-not (Test-Path -LiteralPath $md)) { return $null }
    $head = (Get-Content -LiteralPath $md -TotalCount 12) -join "`n"
    if ($head -match '(?m)^name:\s*(.+?)\s*$') { return $Matches[1].Trim() }
    return $null
}

# ---------- 基础检查 ----------
if (-not (Test-Path -LiteralPath $Path -PathType Container)) {
    Fail "目标文件夹不存在：$Path"
}
$root = (Resolve-Path -LiteralPath $Path).Path
$projName = Split-Path $root -Leaf

$isUnc = $root -match '^\\\\'
try {
    $driveType = (New-Object System.IO.DriveInfo($root)).DriveType
} catch {
    $driveType = 'Unknown'
}

if ($isUnc -or $driveType -eq 'Network') {
    if ($Check) {
        AddWarn '目标在网络驱动器/UNC 路径上，无法建 Junction，映射方案不适用'
    } else {
        Fail '目标在网络驱动器或 UNC 路径上，Junction 不可用，请改用本地磁盘。'
    }
}

if (-not $Check) {
    try {
        $probe = Join-Path $root ('.wb_writetest_' + [guid]::NewGuid().ToString('N').Substring(0, 8))
        [System.IO.File]::WriteAllText($probe, '')
        Remove-Item -LiteralPath $probe -Force
    } catch {
        Fail "目标文件夹不可写：$Path"
    }
}

# ---------- 上下文 ----------
$verFile = Join-Path $PSScriptRoot '..\VERSION'
$specFile = Join-Path $PSScriptRoot '..\SPEC_VERSION'
$tplDir = Join-Path $PSScriptRoot '..\references'
$toolVer = if (Test-Path -LiteralPath $verFile) { (Get-Content -LiteralPath $verFile -Raw).Trim() } else { '0.0.0' }
$specVer = if (Test-Path -LiteralPath $specFile) { (Get-Content -LiteralPath $specFile -Raw).Trim() } else { $toolVer }
$today = Get-Date -Format 'yyyy-MM-dd'

$subExclude = @('.workbuddy', '.agents', '.claude', '.git', 'node_modules', '.playwright-cli', '.cache', '.vscode', '.idea')
$skillEntryDirs = @('.workbuddy/skills', '.agents/skills', '.claude/skills')
$agentsSkillsJson = "{`n  `"entries`": [`n    {`n      `"path`": `"skills`"`n    }`n  ]`n}"

function Get-AgentsSkillsManifestState([string]$manifestPath) {
    if (-not (Test-Path -LiteralPath $manifestPath)) { return 'Missing' }
    try {
        $obj = (Get-Content -LiteralPath $manifestPath -Raw -Encoding utf8) | ConvertFrom-Json -ErrorAction Stop
        foreach ($e in @($obj.entries)) {
            $p = (([string]$e.path).Trim().Replace('\', '/') -replace '^\./', '').TrimEnd('/')
            if ($p -ceq 'skills') { return 'Ok' }
        }
        return 'NoSkillsPath'
    } catch {
        return 'InvalidJson'
    }
}

$map = @{
    '{{PROJECT_NAME}}' = $projName
    '{{PROJECT_PATH}}' = $root
    '{{VERSION}}'      = $specVer
    '{{DATE}}'         = $today
}
function Render([string]$text) {
    foreach ($k in $map.Keys) { $text = $text.Replace($k, $map[$k]) }
    return $text
}

function Get-ProjectMode([string]$projRoot) {
    $ag = Join-Path $projRoot 'AGENTS.md'
    if (Test-Path -LiteralPath $ag) {
        $c = Get-Content -LiteralPath $ag -Raw -ErrorAction SilentlyContinue
        if ($null -ne $c -and $c -match '通用工作区') { return 'generic' }
    }
    return 'project'
}

function Get-SpecClauses([string]$m) {
    $mkDirBody = (@(
        '建目录与带规范是**同一个动作**，不许先建空目录、之后再补文档。'
        ''
        '1. 建目录'
        '2. 同一步内生成该目录的 `README.md` 与 `AGENTS.md`'
        '3. 若该目录用于产出，同时在 `output/README.md` 的作品清单登记'
    ) -join "`n")

    if ($m -eq 'generic') {
        return @(
            [pscustomobject]@{ Ver = '1.5.0'; Key = '产出即归位'; Title = '产出即归位'
                Body = '运行中产生的文件一律先建子目录再写入，根目录只放入口文件与文件夹。' }
            [pscustomobject]@{ Ver = '1.5.0'; Key = '根目录白名单'; Title = '根目录白名单'
                Body = '**根目录白名单**：`README.md`、`AGENTS.md`、`CLAUDE.md`、`.gitignore`、`*.genie`（应用配置）。除这五类，任何文件都不该出现在根目录。' }
            [pscustomobject]@{ Ver = '1.7.0'; Key = '禁止分两步'; Title = '新建目录（禁止分两步）'
                Body = $mkDirBody }
            [pscustomobject]@{ Ver = '1.10.0'; Key = '目录约定'; Title = '目录约定与用途'
                Body = '按本区实际目录维护路径与用途；新建目录后同步在此补一行。' }
            [pscustomobject]@{ Ver = '1.10.0'; Key = '\.agents/skills'; Title = '多 Harness 技能入口与全局边界'
                Body = '项目内试验或本区专用 skill 实体放 `skills/<name>/`，并用 Junction 挂载到 `.workbuddy/skills/`、`.agents/skills/`、`.claude/skills/`；跨项目通用 skill 统一归 `global-skill-hub`（`~/.global-skill-hub/`）管理。' }
        )
    }

    return @(
        [pscustomobject]@{ Ver = '1.5.0'; Key = '产出即归位'; Title = '第六条铁律：产出即归位'
            Body = '6. **产出即归位**：运行中产生的文件一律先建子目录再写入，根目录只放入口文件与文件夹' }
        [pscustomobject]@{ Ver = '1.5.0'; Key = '根目录白名单'; Title = '根目录白名单'
            Body = '**根目录白名单**：`README.md`、`AGENTS.md`、`CLAUDE.md`、`.gitignore`、`*.genie`（应用配置）。除这五类，任何文件都不该出现在根目录。' }
        [pscustomobject]@{ Ver = '1.6.0'; Key = '批次之间互不覆盖'; Title = 'output 批次制内部规则'
            Body = '`output/` 内部规则：根目录只放批次子目录与两份规范文件；批次目录名固定 `YYYY-MM-DD_主题`；每个批次自带 `README.md`；**批次之间互不覆盖，禁止清空或批量删除 output**。详见 `output/AGENTS.md`。' }
        [pscustomobject]@{ Ver = '1.7.0'; Key = '禁止分两步'; Title = '新建目录（禁止分两步）'
            Body = $mkDirBody }
        [pscustomobject]@{ Ver = '1.8.0'; Key = '按性质决定去处'; Title = '按性质决定去处'
            Body = (@(
                '| 性质 | 特征 | 去处 |'
                '|---|---|---|'
                '| 资产型 | 会不断往里加、被反复引用 | 按类型/主题建目录 |'
                '| 应用型 | 独立应用、长期迭代 | 独立子项目目录 |'
                '| 一次性 | 做完定稿、不再增补 | `output/YYYY-MM-DD_主题/` |'
                ''
                '两条否定约束：`output/` 不是必建目录；`output/` 内不再按类型二级分类。'
            ) -join "`n") }
        [pscustomobject]@{ Ver = '1.8.0'; Key = '目录(约定与)?性质'; Title = '本项目目录性质'
            Body = '需按本项目实际目录逐条填写：目录名、性质（资产／应用／一次性／框架／废弃）、归置方式。' }
        [pscustomobject]@{ Ver = '1.10.0'; Key = '\.agents/skills'; Title = '多 Harness 技能入口与全局边界'
            Body = '项目级 skill 实体统一放 `skills/<name>/`，并用 Junction 挂载到 `.workbuddy/skills/`、`.agents/skills/`（Antigravity/Codex/Cursor/Copilot）、`.claude/skills/`（Claude Code）；跨项目通用 skill 归 `global-skill-hub`（`~/.global-skill-hub/`）管理，不混入项目目录。' }
    )
}

# ===== 单目录模式：建目录的同时生成规范，绝不留空目录 =====
if ($NewDir) {
    $rel = $NewDir.Trim('\', '/')
    $target = Join-Path $root $rel
    $name = Split-Path $rel -Leaf
    $isOutput = ($name -eq 'output')

    $tpls = if ($isOutput) {
        @{ 'README.md' = 'output-README.md.tpl'; 'AGENTS.md' = 'output-AGENTS.md.tpl' }
    } else {
        @{ 'README.md' = 'sub-README.md.tpl'; 'AGENTS.md' = 'sub-AGENTS.md.tpl' }
    }

    $kind = if ($isOutput) { 'output 作品目录（批次制）' } else { '普通子目录' }
    $lines = @()
    $lines += "新建目录：$rel"
    $lines += "类型：$kind"

    if (Test-Path -LiteralPath $target) {
        $lines += "[已存在] 目录 $rel"
    } elseif ($Apply) {
        New-Item -ItemType Directory -Path $target -Force | Out-Null
        $lines += '[已建] 目录'
    } else {
        $lines += '[待建] 目录'
    }

    foreach ($rn in @('README.md', 'AGENTS.md')) {
        $full = Join-Path $target $rn
        $tplPath = Join-Path $tplDir $tpls[$rn]
        if (-not (Test-Path -LiteralPath $tplPath)) {
            Write-Host "[FAIL] 缺少模板 $($tpls[$rn])" -ForegroundColor Red
            exit 2
        }
        if (Test-Path -LiteralPath $full) {
            $lines += "[跳过] $rn（已存在，不覆盖）"
            continue
        }
        $body = Render (Get-Content -LiteralPath $tplPath -Raw)
        $body = $body.Replace('{{SUB_NAME}}', $name)
        if ($Desc) {
            $body = $body.Replace('（一句话说明这个目录做什么、产出什么）', $Desc)
            $body = $body.Replace('（这个目录负责什么、产出什么，一句话）', $Desc)
        }
        if ($Apply) {
            Set-Content -LiteralPath $full -Value $body -Encoding utf8
            $lines += "[已建] $rn"
        } else {
            $lines += "[待建] $rn"
        }
    }

    $lines += ' '
    $lines += $(if ($Apply) { '目录与规范已同批就位（已存在的跳过，不覆盖）。' } else { '以上为预览，加 -Apply 执行。' })

    foreach ($l in $lines) { Write-Host $l }
    exit 0
}

# ===== 升级模式：比对项目版本，列出并补齐缺失条款 =====
if ($Upgrade) {
    $agentsPath = Join-Path $root 'AGENTS.md'
    if (-not (Test-Path -LiteralPath $agentsPath)) {
        Write-Host '[FAIL] 项目根没有 AGENTS.md，请先走初始化' -ForegroundColor Red
        exit 2
    }
    $content = Get-Content -LiteralPath $agentsPath -Raw
    $curVer = if ($content -match '规范版本：\s*([0-9]+\.[0-9]+\.[0-9]+)') { $matches[1] } else { '未知' }

    $clauses = Get-SpecClauses (Get-ProjectMode $root)

    $missing = @()
    foreach ($c in $clauses) {
        if ($content -notmatch $c.Key) { $missing += $c }
    }

    $out = @()
    $out += "项目：$(Split-Path $root -Leaf)"
    $out += "当前规范版本：$curVer"
    $out += "工具版本：$toolVer"
    $out += "规范版本：$specVer"

    if ($missing.Count -eq 0) {
        $out += ' '
        $out += '关键条款齐全，无缺失。'
        if ($curVer -ne $specVer) {
            $out += "版本号仍为 $curVer，与规范版本 $specVer 不一致；条款已齐，可只改头部版本行。"
        }
        foreach ($l in $out) { Write-Host $l }
        exit 0
    }

    $out += ' '
    $out += "缺失条款（$($missing.Count)）："
    foreach ($m in $missing) { $out += "  [缺] v$($m.Ver)  $($m.Title)" }

    if (-not $Apply) {
        $out += ' '
        $out += '以上为预览。加 -Apply 会追加「补充条款」段到 AGENTS.md 末尾并更新版本号，不改动原有结构。'
        foreach ($l in $out) { Write-Host $l }
        exit 0
    }
    foreach ($l in $out) { Write-Host $l }

    $add = "`n## 补充条款（升级自 v$curVer）`n`n"
    foreach ($m in $missing) {
        $add += "### $($m.Title)（v$($m.Ver)）`n`n"
        $add += $m.Body.TrimEnd() + "`n`n"
    }
    $newContent = $content.TrimEnd() + "`n" + $add
    $newContent = $newContent -replace '规范版本：\s*[0-9]+\.[0-9]+\.[0-9]+', "规范版本：$specVer"
    Set-Content -LiteralPath $agentsPath -Value $newContent -Encoding utf8

    Write-Host ''
    Write-Host "已追加 $($missing.Count) 条到 AGENTS.md 末尾，版本号更新为 $specVer。" -ForegroundColor Green
    Write-Host '原有条款未改动。补充条款段建议后续手工并回对应章节，保持结构整洁。' -ForegroundColor DarkGray
    exit 0
}

# ===== 多 Harness 技能入口同步模式 =====
if ($SyncSkills) {
    $skillRoot = Join-Path $root 'skills'
    $syncConflicts = 0
    $syncChanges = 0

    Write-Host ''
    Write-Host "同步多 Harness 技能入口：$projName" -ForegroundColor Cyan
    Write-Host "路径：$root"
    Write-Host $(if ($Apply) { '模式：执行（-Apply）' } else { '模式：预览（dry-run），不写盘；确认后加 -Apply' }) -ForegroundColor $(if ($Apply) { 'Green' } else { 'Yellow' })
    Write-Host ''

    foreach ($entryRel in $skillEntryDirs) {
        $entryFull = Join-Path $root $entryRel
        if (-not (Test-Path -LiteralPath $entryFull -PathType Container)) {
            if ($Apply) {
                New-Item -ItemType Directory -Path $entryFull -Force | Out-Null
                Write-Host "  [已建] 目录 $entryRel" -ForegroundColor Green
            } else {
                Write-Host "  [待建] 目录 $entryRel" -ForegroundColor Cyan
            }
            $syncChanges++
        }
    }

    $validEntities = @()
    if (Test-Path -LiteralPath $skillRoot -PathType Container) {
        foreach ($d in (Get-ChildItem -LiteralPath $skillRoot -Directory -Force -ErrorAction SilentlyContinue | Sort-Object Name)) {
            $sname = Get-SkillName $d.FullName
            if ($sname -and $sname -eq $d.Name) {
                $validEntities += $d.Name
            } else {
                Write-Host "  [跳过] skills/$($d.Name)（缺少 SKILL.md 或 name 不一致）" -ForegroundColor Yellow
            }
        }
    }

    if ($validEntities.Count -eq 0) {
        Write-Host '  [INFO] skills/ 下暂无可挂载的合法 skill 实体。' -ForegroundColor DarkGray
    }

    foreach ($e in $validEntities) {
        $targetPath = (Join-Path $skillRoot $e).TrimEnd('\', '/')
        foreach ($entryRel in $skillEntryDirs) {
            $entryFull = Join-Path $root $entryRel
            $linkPath = Join-Path $entryFull $e
            $existing = Get-Item -LiteralPath $linkPath -Force -ErrorAction SilentlyContinue
            if ($existing) {
                if (Test-IsJunction $linkPath) {
                    $curTarget = (@($existing.Target)[0] -replace '^\\\\\?\\', '').TrimEnd('\', '/')
                    if ($curTarget -ieq $targetPath -and (Test-Path -LiteralPath $curTarget)) {
                        Write-Host "  [OK] $entryRel/$e" -ForegroundColor DarkGray
                        continue
                    }
                    if ($Apply) {
                        [System.IO.Directory]::Delete($linkPath)
                        New-Item -ItemType Junction -Path $linkPath -Target $targetPath | Out-Null
                        Write-Host "  [已修] 重建 Junction: $entryRel/$e -> skills/$e" -ForegroundColor Green
                    } else {
                        Write-Host "  [待修] 重建 Junction: $entryRel/$e -> skills/$e" -ForegroundColor Cyan
                    }
                    $syncChanges++
                } else {
                    Write-Host "  [CONFLICT] $entryRel/$e 是真实目录/文件而非 Junction，拒绝覆盖" -ForegroundColor Red
                    $syncConflicts++
                }
            } else {
                if ($Apply) {
                    New-Item -ItemType Junction -Path $linkPath -Target $targetPath | Out-Null
                    Write-Host "  [已建] Junction: $entryRel/$e -> skills/$e" -ForegroundColor Green
                } else {
                    Write-Host "  [待建] Junction: $entryRel/$e -> skills/$e" -ForegroundColor Cyan
                }
                $syncChanges++
            }
        }
    }

    $manifestRel = '.agents/skills.json'
    $manifestFull = Join-Path $root $manifestRel
    $manifestState = Get-AgentsSkillsManifestState $manifestFull
    switch ($manifestState) {
        'Ok' {
            Write-Host "  [OK] $manifestRel (已指向 skills)" -ForegroundColor DarkGray
        }
        'Missing' {
            if ($Apply) {
                $mParent = Split-Path $manifestFull -Parent
                if (-not (Test-Path -LiteralPath $mParent -PathType Container)) {
                    New-Item -ItemType Directory -Path $mParent -Force | Out-Null
                }
                Set-Content -LiteralPath $manifestFull -Value $agentsSkillsJson -Encoding utf8
                Write-Host "  [已建] 清单 $manifestRel -> skills" -ForegroundColor Green
            } else {
                Write-Host "  [待建] 清单 $manifestRel -> skills" -ForegroundColor Cyan
            }
            $syncChanges++
        }
        'NoSkillsPath' {
            Write-Host "  [CONFLICT] $manifestRel 已存在但未指向 skills，拒绝覆盖，请人工补充" -ForegroundColor Red
            $syncConflicts++
        }
        'InvalidJson' {
            Write-Host "  [CONFLICT] $manifestRel JSON 格式损坏，拒绝覆盖，请人工修复" -ForegroundColor Red
            $syncConflicts++
        }
    }

    Write-Host ''
    Write-Host "同步完成：变更=$syncChanges, 冲突=$syncConflicts, Apply=$([bool]$Apply)" -ForegroundColor $(if ($syncConflicts -gt 0) { 'Red' } else { 'Cyan' })
    if ($Apply -and $syncChanges -gt 0 -and $syncConflicts -eq 0) {
        Write-Host '新开会话或重启客户端后，新增入口中的技能才会被扫描到。' -ForegroundColor Green
    }
    if ($syncConflicts -gt 0) { exit 2 } else { exit 0 }
}

if (-not $PSBoundParameters.ContainsKey('Mode')) {
    $Mode = Get-ProjectMode $root
}

if ($Mode -eq 'generic') {
    $dirs = @('skills', '归档', '.workbuddy/skills', '.workbuddy/memory', '.agents/skills', '.claude/skills')
    $files = @(
        [pscustomobject]@{ Rel = 'README.md'; Tpl = 'README.generic.md.tpl'; Literal = $null },
        [pscustomobject]@{ Rel = 'AGENTS.md'; Tpl = 'AGENTS.generic.md.tpl'; Literal = $null },
        [pscustomobject]@{ Rel = 'CLAUDE.md'; Tpl = $null; Literal = "@AGENTS.md`r`n" },
        [pscustomobject]@{ Rel = 'skills/README.md'; Tpl = 'skills-README.generic.md.tpl'; Literal = $null },
        [pscustomobject]@{ Rel = '.workbuddy/memory/MEMORY.md'; Tpl = 'MEMORY.md.tpl'; Literal = $null },
        [pscustomobject]@{ Rel = '.agents/skills.json'; Tpl = $null; Literal = $agentsSkillsJson }
    )
} else {
    $dirs = @('skills', 'skill训练', 'skill分享包', '归档', '.workbuddy/skills', '.workbuddy/memory', '.agents/skills', '.claude/skills')
    $files = @(
        [pscustomobject]@{ Rel = 'README.md'; Tpl = 'README.md.tpl'; Literal = $null },
        [pscustomobject]@{ Rel = 'AGENTS.md'; Tpl = 'AGENTS.md.tpl'; Literal = $null },
        [pscustomobject]@{ Rel = 'CLAUDE.md'; Tpl = $null; Literal = "@AGENTS.md`r`n" },
        [pscustomobject]@{ Rel = 'skills/README.md'; Tpl = 'skills-README.md.tpl'; Literal = $null },
        [pscustomobject]@{ Rel = 'skill分享包/README.md'; Tpl = 'share-README.md.tpl'; Literal = $null },
        [pscustomobject]@{ Rel = '.workbuddy/memory/MEMORY.md'; Tpl = 'MEMORY.md.tpl'; Literal = $null },
        [pscustomobject]@{ Rel = '.agents/skills.json'; Tpl = $null; Literal = $agentsSkillsJson }
    )
}

# ================= 体检模式 =================
if ($Check) {
    Write-Host ''
    Write-Host "体检：$projName" -ForegroundColor Cyan
    Write-Host "路径：$root"
    Write-Host "规范基准：工具 v$toolVer · 规范 v$specVer"

    foreach ($d in $dirs) {
        if (-not (Test-Path -LiteralPath (Join-Path $root $d) -PathType Container)) {
            if ($d -eq '.workbuddy/skills' -or $d -eq 'skills') {
                AddIssue "缺少目录 $d"
            } else {
                AddWarn "缺少目录 $d"
            }
        }
    }

    foreach ($f in $files) {
        $full = Join-Path $root $f.Rel
        if (-not (Test-Path -LiteralPath $full)) {
            switch ($f.Rel) {
                'AGENTS.md' { AddIssue '缺少 AGENTS.md，跨工具规范无人读取' }
                'skills/README.md' { AddIssue '缺少 skills/README.md，skill 管理无细则与登记' }
                '.workbuddy/memory/MEMORY.md' { AddWarn '缺少 .workbuddy/memory/MEMORY.md，WorkBuddy 无项目记忆入口' }
                'CLAUDE.md' { AddWarn '缺少 CLAUDE.md，Claude Code 只能用回退方式读 AGENTS.md' }
                '.agents/skills.json' { AddWarn '缺少 .agents/skills.json，Antigravity 在 Windows 上不穿透 Junction，可能扫描不到项目技能；可运行 -SyncSkills -Apply 补齐' }
                default { AddWarn "缺少 $($f.Rel)" }
            }
        }
    }

    $agentsManifest = Join-Path $root '.agents/skills.json'
    if (Test-Path -LiteralPath $agentsManifest) {
        $mState = Get-AgentsSkillsManifestState $agentsManifest
        if ($mState -eq 'InvalidJson') {
            AddIssue '.agents/skills.json JSON 格式损坏，Antigravity 无法解析项目技能'
        } elseif ($mState -eq 'NoSkillsPath') {
            AddWarn '.agents/skills.json 未指向 skills 目录，Antigravity 可能扫描不到项目技能'
        }
    }

    $ag = Join-Path $root 'AGENTS.md'
    if (Test-Path -LiteralPath $ag) {
        $head = (Get-Content -LiteralPath $ag -TotalCount 10) -join "`n"
        if ($head -match '规范版本[：:]\s*([0-9][0-9.]*)') {
            $agVer = $Matches[1]
            if ($agVer -ne $specVer) {
                AddWarn "AGENTS.md 规范版本为 $agVer，落后于当前 $specVer"
            }
        } else {
            AddIssue 'AGENTS.md 缺少「规范版本」标记，无法判断新旧'
        }

        $agFull = Get-Content -LiteralPath $ag -Raw -ErrorAction SilentlyContinue
        $clausesForCheck = Get-SpecClauses (Get-ProjectMode $root)
        $lost = @($clausesForCheck | Where-Object { $agFull -notmatch $_.Key })
        if ($lost.Count -gt 0) {
            $names = @($lost | ForEach-Object { $_.Title })
            AddWarn "AGENTS.md 缺少 $($lost.Count) 项关键条款：$($names -join '、')；用 -Upgrade 查看并按需补齐"
        }

        $declared = @()
        foreach ($line in ($agFull -split "`n")) {
            if ($line -match '^\|\s*`([^`/]+)/`\s*\|') {
                $dn = $Matches[1]
                if ($dn -notlike '.*') { $declared += $dn }
            }
        }
        if ($declared.Count -gt 0) {
            $actualDirs = @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue |
                Where-Object { $subExclude -notcontains $_.Name -and $_.Name -notlike '.*' } |
                Select-Object -ExpandProperty Name)
            $skipDecl = @('output', '.workbuddy', '.agents', '.claude')
            foreach ($dd in $declared) {
                if ($skipDecl -contains $dd) { continue }
                if ($actualDirs -notcontains $dd) {
                    AddWarn "AGENTS.md 目录表列了 $dd/，但该目录不存在（已改名或已删除？）"
                }
            }
            foreach ($ad in $actualDirs) {
                if ($declared -notcontains $ad) { AddInfo "目录 $ad/ 未在 AGENTS.md 目录表登记" }
            }
        }
    }

    $claude = Join-Path $root 'CLAUDE.md'
    if (Test-Path -LiteralPath $claude) {
        $first = (Get-Content -LiteralPath $claude -TotalCount 1)
        if ($first -notmatch '^@AGENTS\.md') {
            AddIssue 'CLAUDE.md 首行不是 @AGENTS.md，Claude Code 读不到 AGENTS.md'
        }
    }

    $skillRoot = Join-Path $root 'skills'
    $entities = @()
    $validEntities = @()
    if (Test-Path -LiteralPath $skillRoot) {
        $entities = @(Get-ChildItem -LiteralPath $skillRoot -Directory -Force -ErrorAction SilentlyContinue | Select-Object -ExpandProperty Name)
        foreach ($e in $entities) {
            $expected = Get-SkillName (Join-Path $skillRoot $e)
            if ($null -eq $expected) {
                AddIssue "skills/$e 缺少 SKILL.md"
            } elseif ($expected -ne $e) {
                AddIssue "skills/$e 的目录名与 SKILL.md name（$expected）不一致"
            } else {
                $validEntities += $e
            }
        }
    }

    foreach ($entryRel in $skillEntryDirs) {
        $entryRoot = Join-Path $root $entryRel
        if (Test-Path -LiteralPath $entryRoot) {
            $entries = @(Get-ChildItem -LiteralPath $entryRoot -Force -ErrorAction SilentlyContinue)
            foreach ($it in $entries) {
                if (Test-IsJunction $it.FullName) {
                    $target = @($it.Target)[0]
                    if ($target -and -not (Test-Path -LiteralPath $target)) {
                        AddIssue "$entryRel/$($it.Name) 是断链，目标 $target 不存在"
                    }
                } else {
                    AddIssue "$entryRel/$($it.Name) 是文件副本而非 Junction，存在版本漂移风险"
                }
            }
            foreach ($ve in $validEntities) {
                $expectedLink = Join-Path $entryRoot $ve
                if (-not (Get-Item -LiteralPath $expectedLink -Force -ErrorAction SilentlyContinue)) {
                    AddWarn "$entryRel/$ve 缺少指回 skills/$ve 的 Junction；可运行 -SyncSkills -Apply 补齐"
                }
            }
        }
    }

    $reg = Join-Path $root 'skills/README.md'
    if (Test-Path -LiteralPath $reg) {
        $readmeText = Get-Content -LiteralPath $reg -Raw
        $lines = @(Get-Content -LiteralPath $reg)
        $registered = @()
        $registeredProject = @()

        # 定位「已安装清单」表：按标题找，不依赖章节编号；找不到再退回旧的 §6
        $startIdx = -1
        for ($i = 0; $i -lt $lines.Count; $i++) {
            if ($lines[$i] -match '^##\s.*已安装清单') { $startIdx = $i; break }
        }
        if ($startIdx -lt 0) {
            for ($i = 0; $i -lt $lines.Count; $i++) {
                if ($lines[$i] -match '^##\s*6\.') { $startIdx = $i; break }
            }
        }

        $tableParsed = $false
        if ($startIdx -ge 0) {
            $typeCol = 2
            $headerSeen = $false
            for ($i = $startIdx + 1; $i -lt $lines.Count; $i++) {
                $l = $lines[$i]
                if ($l -match '^##\s') { break }
                if ($l -match '另册') { break }
                if ($l -match '^\|\s*Skill\s*\|') {
                    if ($headerSeen) { break }
                    $cols = @($l.Trim().Trim('|') -split '\|')
                    for ($c = 0; $c -lt $cols.Count; $c++) {
                        if ($cols[$c].Trim() -match '类型') { $typeCol = $c; break }
                    }
                    $headerSeen = $true
                    continue
                }
                if (-not $headerSeen) { continue }
                if ($l -notmatch '^\|') { continue }
                $cells = @($l.Trim().Trim('|') -split '\|')
                if ($cells.Count -lt 2) { continue }
                $name = $cells[0].Trim().Trim('`').Trim()
                if ([string]::IsNullOrWhiteSpace($name)) { continue }
                if ($name -match '^[-—:\s]+$') { continue }
                $type = if ($typeCol -lt $cells.Count) { $cells[$typeCol].Trim() } else { '' }
                $registered += $name
                if ($type -notmatch '用户型') { $registeredProject += $name }
            }
            $tableParsed = $headerSeen
        }

        foreach ($e in $entities) {
            if ($registered -contains $e) { continue }
            # 登记表没解析出来时才退回「全文出现过即算」，解析成功则严格按表判断
            if (-not $tableParsed -and $readmeText -match [regex]::Escape($e)) { continue }
            AddWarn "skills/$e 在 skills/README.md 已安装清单中未见登记"
        }
        foreach ($r in $registeredProject) {
            if ($entities -notcontains $r) { AddWarn "登记表列了 $r，但 skills/ 下无对应实体" }
        }
    }

    if (Test-Path -LiteralPath (Join-Path $root 'skill训练')) {
        $stray = @(Get-ChildItem -LiteralPath (Join-Path $root 'skill训练') -Filter 'SKILL.md' -Recurse -File -ErrorAction SilentlyContinue)
        if ($stray.Count -gt 0) {
            AddWarn "skill训练/ 下有 $($stray.Count) 个 SKILL.md，疑似成品放错区域"
        }
    }

    if (Test-Path -LiteralPath (Join-Path $root '.git')) {
        $gi = Join-Path $root '.gitignore'
        $lines = if (Test-Path -LiteralPath $gi) { Get-Content -LiteralPath $gi } else { @() }
        foreach ($need in @('.workbuddy/skills/', '.workbuddy/memory/', '.agents/skills/', '.claude/skills/')) {
            if ($lines -notcontains $need) { AddWarn ".gitignore 缺少 $need（Junction 或本地记忆会进库）" }
        }
    }

    $rootAllowed = @('README.md', 'AGENTS.md', 'CLAUDE.md', '.gitignore')
    $strayRoot = @(Get-ChildItem -LiteralPath $root -File -Force -ErrorAction SilentlyContinue | Where-Object {
        $rootAllowed -notcontains $_.Name -and $_.Name -notlike '*.genie'
    })
    foreach ($s in $strayRoot) {
        $hint = '应归入合适的子目录（如 资料/、笔记/、归档/）'
        $ext = $s.Extension.ToLower()
        if ($ext -in @('.html', '.htm')) { $hint = '成品应归入 output/YYYY-MM-DD_主题/index.html' }
        elseif ($ext -in @('.png', '.jpg', '.jpeg', '.webp', '.gif')) { $hint = '截图应归入对应批次的 shots/，无用则删除' }
        elseif ($ext -in @('.log', '.tmp') -or $s.Name -like '_tmp_*') { $hint = '临时文件与日志用完即删，不留存' }
        AddWarn "根目录散落 $($s.Name)，$hint"
    }

    foreach ($td in @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue | Where-Object {
        $_.Name -like '_tmp_*' -or $_.Name -like 'tmp_*' -or $_.Name -like '*临时*' -or $_.Name -in @('新建文件夹', 'New folder')
    })) {
        AddWarn "根目录有临时目录 $($td.Name)，任务结束应删除"
    }

    $subDirs = @()
    if ($Mode -eq 'project') {
        $subDirs = @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $subExclude -notcontains $_.Name -and $_.Name -notlike '.*' })
    }
    foreach ($sd in $subDirs) {
        foreach ($need in @('README.md', 'AGENTS.md')) {
            $np = Join-Path $sd.FullName $need
            if (-not (Test-Path -LiteralPath $np)) {
                AddWarn "子项目 $($sd.Name) 缺少 $need"
            } else {
                $txt = Get-Content -LiteralPath $np -Raw -ErrorAction SilentlyContinue
                if ($null -ne $txt -and ($txt.Contains('一句话说明这个目录做什么') -or $txt.Contains('这个目录负责什么') -or $txt.Contains('按项目补充'))) {
                    AddInfo "子项目 $($sd.Name) 的 $need 用途待补充（当前为模板占位）"
                }
            }
        }
        foreach ($t in @(Get-ChildItem -LiteralPath $sd.FullName -Force -Recurse -Depth 1 -ErrorAction SilentlyContinue | Where-Object {
            $_.Name -like '_tmp_*' -or $_.Name -like 'tmp_*' -or $_.Name -like '*_check.txt'
        })) {
            $rel = $t.FullName.Substring($root.Length).TrimStart('\', '/')
            AddWarn "残留临时文件 $rel，任务结束应清理"
        }
    }

    $outDir = Join-Path $root 'output'
    if (Test-Path -LiteralPath $outDir) {
        $outAllowed = @('README.md', 'AGENTS.md')
        foreach ($of in @(Get-ChildItem -LiteralPath $outDir -File -Force -ErrorAction SilentlyContinue)) {
            if ($outAllowed -notcontains $of.Name) {
                AddWarn "output 根散落 $($of.Name)，应归入所属批次目录；无归属则删除"
            }
        }
        foreach ($batch in @(Get-ChildItem -LiteralPath $outDir -Directory -Force -ErrorAction SilentlyContinue)) {
            if ($batch.Name -notmatch '^\d{4}-\d{2}-\d{2}_.+') {
                AddWarn "output/$($batch.Name) 目录名不符合 YYYY-MM-DD_主题 格式"
            }
            if (-not (Test-Path -LiteralPath (Join-Path $batch.FullName 'README.md'))) {
                AddWarn "output/$($batch.Name) 缺少 README.md，无法说明这是什么作品"
            }
            foreach ($t in @(Get-ChildItem -LiteralPath $batch.FullName -Force -ErrorAction SilentlyContinue | Where-Object {
                $_.Name -like '_tmp_*' -or $_.Extension -in @('.log', '.bak', '.tmp')
            })) {
                AddWarn "output/$($batch.Name) 残留临时文件 $($t.Name)，任务结束应清理"
            }
        }
    }

    Write-Host ''
    if ($script:issues.Count -eq 0 -and $script:warns.Count -eq 0) {
        if ($script:infos.Count -eq 0) {
            Write-Host '结构完整，未发现缺陷。' -ForegroundColor Green
            exit 0
        }
        Write-Host "结构完整，未发现缺陷（另有 $($script:infos.Count) 项待办，见下）。" -ForegroundColor Green
    }
    if ($script:issues.Count -gt 0) {
        Write-Host "严重（$($script:issues.Count)）：" -ForegroundColor Red
        $script:issues | ForEach-Object { Write-Host "  [!!] $_" -ForegroundColor Red }
    }
    if ($script:warns.Count -gt 0) {
        Write-Host "警告（$($script:warns.Count)）：" -ForegroundColor Yellow
        $script:warns | ForEach-Object { Write-Host "  [!]  $_" -ForegroundColor Yellow }
    }
    if ($script:infos.Count -gt 0) {
        Write-Host "提示（$($script:infos.Count)）：" -ForegroundColor Cyan
        $script:infos | ForEach-Object { Write-Host "  [i]  $_" -ForegroundColor Cyan }
    }
    Write-Host ''
    if ($script:issues.Count -gt 0) { exit 2 } else { exit 0 }
}

# ================= 初始化模式 =================
Write-Host ''
Write-Host "项目：$projName" -ForegroundColor Cyan
Write-Host "路径：$root"
Write-Host "规范版本：$specVer"
if ($Apply) {
    Write-Host '模式：执行（-Apply）' -ForegroundColor Green
} else {
    Write-Host '模式：预览（dry-run），不写盘；确认后加 -Apply' -ForegroundColor Yellow
}
Write-Host ''

$created = @()
$skipped = @()
$warnings = @()

foreach ($d in $dirs) {
    $full = Join-Path $root $d
    if (Test-Path -LiteralPath $full -PathType Container) {
        $skipped += "目录 $d（已存在）"
    } else {
        if ($Apply) { New-Item -ItemType Directory -Path $full -Force | Out-Null }
        $created += "目录 $d"
    }
}

foreach ($f in $files) {
    $full = Join-Path $root $f.Rel
    if (Test-Path -LiteralPath $full) {
        $skipped += "文件 $($f.Rel)（已存在）"
        if ($f.Rel -eq 'AGENTS.md') {
            $head = (Get-Content -LiteralPath $full -TotalCount 6) -join "`n"
            if ($head -notmatch '规范版本') {
                $warnings += 'AGENTS.md 已存在但无「规范版本」标记，可能不是本规范生成，请人工确认后再决定是否覆盖'
            }
        }
        continue
    }

    if ($f.Literal) {
        $body = $f.Literal
    } else {
        $tplPath = Join-Path $tplDir $f.Tpl
        if (-not (Test-Path -LiteralPath $tplPath)) {
            $script:issues += "缺少模板 $($f.Tpl)"
            continue
        }
        $body = Render (Get-Content -LiteralPath $tplPath -Raw)
    }

    if ($Apply) {
        $parent = Split-Path $full -Parent
        if (-not (Test-Path -LiteralPath $parent)) {
            New-Item -ItemType Directory -Path $parent -Force | Out-Null
        }
        Set-Content -LiteralPath $full -Value $body -Encoding utf8
    }
    $created += "文件 $($f.Rel)"
}

$subDirs = @()
if ($Mode -eq 'project') {
    $subDirs = @(Get-ChildItem -LiteralPath $root -Directory -Force -ErrorAction SilentlyContinue | Where-Object { $subExclude -notcontains $_.Name -and $_.Name -notlike '.*' })
}
$subTpl = @{
    'README.md' = 'sub-README.md.tpl'
    'AGENTS.md' = 'sub-AGENTS.md.tpl'
}
foreach ($sd in $subDirs) {
    foreach ($rel in @('README.md', 'AGENTS.md')) {
        $full = Join-Path $sd.FullName $rel
        if (Test-Path -LiteralPath $full) { continue }
        $tplPath = Join-Path $tplDir $subTpl[$rel]
        if (-not (Test-Path -LiteralPath $tplPath)) {
            $script:issues += "缺少模板 $($subTpl[$rel])"
            continue
        }
        $body = (Render (Get-Content -LiteralPath $tplPath -Raw)).Replace('{{SUB_NAME}}', $sd.Name)
        if ($Apply) {
            Set-Content -LiteralPath $full -Value $body -Encoding utf8
        }
        $created += "子项目 $($sd.Name)/$rel"
    }
}

if (Test-Path -LiteralPath (Join-Path $root '.git')) {
    $gi = Join-Path $root '.gitignore'
    $lines = if (Test-Path -LiteralPath $gi) { Get-Content -LiteralPath $gi } else { @() }
    $need = @('.workbuddy/skills/', '.workbuddy/memory/', '.agents/skills/', '.claude/skills/')
    $missing = @($need | Where-Object { $lines -notcontains $_ })
    if ($missing.Count -gt 0) {
        if ($Apply) { Add-Content -LiteralPath $gi -Value ($missing -join [Environment]::NewLine) -Encoding utf8 }
        $created += ".gitignore 追加：$($missing -join ', ')"
    } else {
        $skipped += '.gitignore（已包含）'
    }
}

Write-Host '计划 / 结果：' -ForegroundColor Cyan
if ($created.Count -gt 0) { $created | ForEach-Object { Write-Host "  + $_" -ForegroundColor Green } }
if ($skipped.Count -gt 0) { $skipped | ForEach-Object { Write-Host "  = $_" -ForegroundColor Gray } }
if ($warnings.Count -gt 0) {
    Write-Host ''
    Write-Host '提醒：' -ForegroundColor Yellow
    $warnings | ForEach-Object { Write-Host "  ! $_" -ForegroundColor Yellow }
}

if (-not $Apply) {
    Write-Host ''
    Write-Host '以上为预览，未写盘。确认后加 -Apply 执行。' -ForegroundColor Yellow
    exit 0
}

Write-Host ''
Write-Host '验收：' -ForegroundColor Cyan
foreach ($d in $dirs) {
    $full = Join-Path $root $d
    if (Test-Path -LiteralPath $full -PathType Container) {
        Write-Host "  [OK] $d" -ForegroundColor Green
    } else {
        $script:issues += "目录缺失 $d"
        Write-Host "  [!!] $d" -ForegroundColor Red
    }
}
foreach ($f in $files) {
    $full = Join-Path $root $f.Rel
    if (Test-Path -LiteralPath $full) {
        Write-Host "  [OK] $($f.Rel)" -ForegroundColor Green
    } else {
        $script:issues += "文件缺失 $($f.Rel)"
        Write-Host "  [!!] $($f.Rel)" -ForegroundColor Red
    }
}
$claude = Join-Path $root 'CLAUDE.md'
if (Test-Path -LiteralPath $claude) {
    $first = Get-Content -LiteralPath $claude -TotalCount 1
    if ($first -eq '@AGENTS.md') {
        Write-Host '  [OK] CLAUDE.md 指向 AGENTS.md' -ForegroundColor Green
    } else {
        $script:issues += 'CLAUDE.md 首行不是 @AGENTS.md'
        Write-Host '  [!!] CLAUDE.md 首行异常' -ForegroundColor Red
    }
}

if ($script:issues.Count -gt 0) {
    Write-Host ''
    Write-Host '需人工处理：' -ForegroundColor Yellow
    $script:issues | ForEach-Object { Write-Host "  - $_" -ForegroundColor Yellow }
    exit 2
}

Write-Host ''
Write-Host '骨架已就位。需新开一个会话，技能才会被扫描到。' -ForegroundColor Green
exit 0
