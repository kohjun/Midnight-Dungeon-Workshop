<#
.SYNOPSIS
    Builds the Windows distribution of Midnight Dungeon Workshop (a fused LOVE 11.5 executable for Steam).

.DESCRIPTION
    1. Collects the runtime whitelist: main.lua, conf.lua and the folders core/ lib/ data/ entities/ systems/ states/ ui/
       shaders/ assets/ - minus dev/test/temp files (tools/, the --tune panel ui/TunePanel*.lua, raw art sheets
       assets/sheets/, deprecated assets/voices/, loose web-prototype files in the assets/ root, *.py, *.md except
       assets/LICENSE.md, saves, smoke screenshots, hidden placeholder files ...). Optional user folders ship when they
       hold files: assets/ui/ (9-slice skin PNGs), assets/sfx_custom/ (replacement sounds), and assets/vfx/ (2D combat
       VFX sprite sheets); data/tune_overrides.lua (human-tuned values) always ships.
    2. Validates the manifest: main.lua, conf.lua, data/version.lua, every require() target, state modules, shaders,
       fonts + OFL licence texts, and every asset path written in the Lua code that exists on disk.
       Prints "[BUILD] MANIFEST OK (<n> files, <size> MB)" or "[BUILD] MANIFEST FAIL: ..." (exit code 1).
    3. Without -DryRun: writes dist/MidnightDungeonWorkshop.love (zip with forward-slash entry names) and fuses it with
       love.exe into dist/MidnightDungeonWorkshop/MidnightDungeonWorkshop.exe next to the LOVE runtime DLLs and a
       licenses/ folder. Only those two outputs are replaced - anything else in dist/ is left alone.
    Windows PowerShell 5.1 compatible. Keep this file ASCII-only (5.1 reads BOM-less scripts in the ANSI code page).

.PARAMETER DryRun
    Only print the manifest and validate it. No files are written.

.PARAMETER LovePath
    love.exe (or the folder containing it). Default: C:\Program Files\LOVE, C:\Program Files (x86)\LOVE, then PATH.

.PARAMETER ListFiles
    Also print every file of the manifest (default: one line per folder).

.PARAMETER Playtest
    The .love carries data/edition.lua with `playtest_log = true,` (systems/PlaytestLog appends run/day/session lines to
    playtest_log.csv in the save folder - local only, testers send the file). Combine with -Demo for a demo playtest build.

.PARAMETER Demo
    Free demo build: the .love carries data/edition.lua with `demo = true,` (systems/Edition - apprentice contract only,
    other contracts locked as full game, no endless mode, no Steam achievements) and the outputs are named
    MidnightDungeonWorkshopDemo (.love / folder / .exe). The project file itself is not changed.

.EXAMPLE
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build_windows.ps1 -DryRun
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build_windows.ps1
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build_windows.ps1 -LovePath "D:\love-11.5-win64"
    powershell -NoProfile -ExecutionPolicy Bypass -File tools\build_windows.ps1 -Demo
#>
[CmdletBinding()]
param(
    [switch]$DryRun,
    [string]$LovePath = "",
    [switch]$ListFiles,
    [switch]$Demo,
    [switch]$Playtest
)

Set-StrictMode -Version 2.0
$ErrorActionPreference = "Stop"
# any unexpected error (e.g. the exe is locked because the game is still running) ends with a clear marker + exit code 1
trap {
    Write-Output ("[BUILD] FAIL: " + $_.Exception.Message)
    exit 1
}

$GameName = "MidnightDungeonWorkshop"
if ($Demo) { $GameName = "MidnightDungeonWorkshopDemo" }
$EditionFile = "data/edition.lua"
$EditionDemoText = $null           # -Demo: data/edition.lua with demo = true (written into the .love instead of the file)
$ProjectRoot = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot "..")).Path
$Invariant = [System.Globalization.CultureInfo]::InvariantCulture

# ---- whitelist / exclusion rules -----------------------------------------------------------------------------------
$IncludeRootFiles = @("main.lua", "conf.lua")
$IncludeDirs = @("core", "lib", "data", "entities", "systems", "states", "ui", "shaders", "assets")
$CodeDirs = @("core", "lib", "data", "entities", "systems", "states", "ui")     # only *.lua is shipped from these
$ShaderExtensions = @(".glsl", ".frag", ".vert")
$ExcludedSegments = @(".git", "tools", "node_modules", "dist", "src", "scripts", "__pycache__", ".claude", ".vscode", ".idea", "_raw_packs")
# inside assets/ these names are ordinary art folders (assets/ui/tools/uv_lens.png - the bench tool art), not dev folders
$AssetFolderNames = @("tools")
$ExcludedExtensions = @(".py", ".pyc", ".md", ".love", ".zip", ".ps1", ".bak", ".tmp", ".log", ".psd", ".kra", ".xcf", ".aseprite", ".blend")
$ExcludedNames = @("save_run.lua", "save_meta.lua", "save_settings.lua", "progress.txt", "thumbs.db", "desktop.ini")
$KeepFiles = @("assets/LICENSE.md", "lib/moonshine/LICENSE")                     # exceptions to the rules above
$StoredExtensions = @(".png", ".jpg", ".jpeg", ".mp3", ".ogg", ".ogv")            # already compressed: store in the zip
$RequiredFiles = @("main.lua", "conf.lua", "data/version.lua", "data/tune_overrides.lua", "assets/LICENSE.md")
# lib/moonshine (vrld/moonshine, MIT): ui/PostFx loads the effects by name through moonshine's autoloader
# (require(BASE .. "." .. name)), which the require scan below cannot see - list them here
$RequiredFiles += @("lib/moonshine/init.lua", "lib/moonshine/LICENSE", "lib/moonshine/glow.lua", "lib/moonshine/chromasep.lua",
    "lib/moonshine/colorgradesimple.lua", "lib/moonshine/vignette.lua")
# developer-only Lua files inside shipped code folders (the --tune panel - only tools/DevTune requires them)
$DevOnlyPrefixes = @("ui/TunePanel")
# require() targets that are not project files: LuaJIT / LOVE built-ins and the optional Steam binary module
# (luasteam.dll next to the exe, found through package.cpath "!\?.dll" - loaded with pcall by systems/SteamBridge)
$BuiltinModules = @("bit", "utf8", "ffi", "jit", "string.buffer", "table.new", "table.clear", "luasteam")
$BuiltinPrefixes = @("love.", "jit.")
# vendored third-party code shipped unmodified: an unresolved require inside it is a warning, not a failure
# (lib/moonshine/fog.lua requires a top-level "moonshine" - the game never loads fog, only the four effects above)
$VendoredPrefixes = @("lib/moonshine/")

function Get-ExcludeReason([string]$rel) {
    $parts = $rel.Split('/')
    $name = $parts[$parts.Length - 1]
    $nameLower = $name.ToLowerInvariant()
    $ext = [System.IO.Path]::GetExtension($nameLower)
    for ($i = 0; $i -lt $parts.Length - 1; $i++) {
        if ($i -gt 0 -and $parts[0] -eq "assets" -and ($AssetFolderNames -contains $parts[$i])) { continue }
        if ($ExcludedSegments -contains $parts[$i]) { return "dev folder " + $parts[$i] + "/" }
    }
    if ($rel.ToLowerInvariant().StartsWith("assets/sheets/")) { return "raw art sheets assets/sheets/ (tools/extract_sprites.py input)" }
    if ($rel.ToLowerInvariant().StartsWith("assets/voices/")) { return "deprecated edge-tts voices assets/voices/ (replaced by assets/sfx_custom/)" }
    foreach ($prefix in $DevOnlyPrefixes) {
        if ($rel.StartsWith($prefix)) { return "developer-only --tune panel (" + $prefix + "*)" }
    }
    if ($KeepFiles -contains $rel) { return $null }
    if ($name.StartsWith(".")) { return "hidden / placeholder file (.gitkeep ...)" }
    if ($ExcludedNames -contains $nameLower) { return "save / OS file" }
    if ($nameLower.StartsWith("smoke_")) { return "smoke test screenshot" }
    if ($ExcludedExtensions -contains $ext) { return "dev file type *" + $ext }
    if ($parts.Length -eq 2 -and $parts[0] -eq "assets") { return "loose assets/ root file (web prototype, unused by the Lua game)" }
    if (($CodeDirs -contains $parts[0]) -and $ext -ne ".lua") { return "non-Lua file in a code folder" }
    if ($parts[0] -eq "shaders" -and -not ($ShaderExtensions -contains $ext)) { return "non-shader file in shaders/" }
    return $null
}

function Format-MB([double]$bytes) {
    return [string]::Format($Invariant, "{0:0.0}", $bytes / 1MB)
}

function Get-RelativePath([string]$full) {
    return $full.Substring($ProjectRoot.Length + 1).Replace('\', '/')
}

# ---- collect --------------------------------------------------------------------------------------------------------
$Manifest = New-Object 'System.Collections.Generic.List[object]'
$Excluded = @{}                         # reason -> List[string]
$NotWhitelisted = New-Object 'System.Collections.Generic.List[string]'

function Add-Excluded([string]$reason, [string]$rel) {
    if (-not $Excluded.ContainsKey($reason)) { $Excluded[$reason] = New-Object 'System.Collections.Generic.List[string]' }
    $Excluded[$reason].Add($rel)
}

foreach ($item in @(Get-ChildItem -LiteralPath $ProjectRoot -Force)) {
    $isWhitelisted = ($item.PSIsContainer -and ($IncludeDirs -contains $item.Name)) -or ((-not $item.PSIsContainer) -and ($IncludeRootFiles -contains $item.Name))
    if (-not $isWhitelisted) {
        if ($item.PSIsContainer) { $NotWhitelisted.Add($item.Name + "/") } else { $NotWhitelisted.Add($item.Name) }
    }
}
foreach ($name in $IncludeRootFiles) {
    $full = Join-Path $ProjectRoot $name
    if (Test-Path -LiteralPath $full -PathType Leaf) {
        $Manifest.Add([pscustomobject]@{ Rel = $name; Full = $full; Size = (Get-Item -LiteralPath $full).Length })
    }
}
foreach ($dir in $IncludeDirs) {
    $fullDir = Join-Path $ProjectRoot $dir
    if (-not (Test-Path -LiteralPath $fullDir -PathType Container)) { continue }
    foreach ($file in @(Get-ChildItem -LiteralPath $fullDir -Recurse -File -Force)) {
        $rel = Get-RelativePath $file.FullName
        $reason = Get-ExcludeReason $rel
        if ($null -ne $reason) { Add-Excluded $reason $rel; continue }
        $Manifest.Add([pscustomobject]@{ Rel = $rel; Full = $file.FullName; Size = $file.Length })
    }
}
$Manifest = @($Manifest | Sort-Object -Property @{ Expression = { if ($IncludeRootFiles -contains $_.Rel) { 0 } else { 1 } } }, Rel)

$InManifest = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)
$InManifestNoCase = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::OrdinalIgnoreCase)
$TotalBytes = [double]0
foreach ($entry in $Manifest) {
    [void]$InManifest.Add($entry.Rel)
    [void]$InManifestNoCase.Add($entry.Rel)
    $TotalBytes += $entry.Size
}

# ---- print manifest -------------------------------------------------------------------------------------------------
Write-Output ("[BUILD] project: " + $ProjectRoot)
Write-Output "[BUILD] include manifest (folder: files, MB):"
$groups = $Manifest | Group-Object -Property { $i = $_.Rel.LastIndexOf('/'); if ($i -lt 0) { "." } else { $_.Rel.Substring(0, $i) } } | Sort-Object Name
foreach ($group in $groups) {
    $bytes = ($group.Group | Measure-Object -Property Size -Sum).Sum
    Write-Output ([string]::Format($Invariant, "  {0,-34} {1,5}  {2,7}", $group.Name + "/", $group.Count, (Format-MB $bytes)))
    if ($ListFiles) { foreach ($entry in $group.Group) { Write-Output ("      " + $entry.Rel) } }
}
Write-Output "[BUILD] exclude summary:"
Write-Output ("  not whitelisted (project root): " + (($NotWhitelisted | Sort-Object) -join ", "))
foreach ($reason in @($Excluded.Keys | Sort-Object)) {
    $list = $Excluded[$reason]
    $sample = @($list | Select-Object -First 4) -join ", "
    if ($list.Count -gt 4) { $sample += ", ..." }
    Write-Output ([string]::Format("  {0} - {1} file(s): {2}", $reason, $list.Count, $sample))
}

# ---- validate -------------------------------------------------------------------------------------------------------
$Problems = New-Object 'System.Collections.Generic.List[string]'
$Warnings = New-Object 'System.Collections.Generic.List[string]'

# a project path the Lua code needs: "ok" | "case" (zip lookups are case-sensitive) | "dropped" (exists, excluded) | "missing"
function Test-Shipped([string]$rel) {
    if ($InManifest.Contains($rel)) { return "ok" }
    if ($InManifestNoCase.Contains($rel)) { return "case" }
    if (Test-Path -LiteralPath (Join-Path $ProjectRoot $rel)) { return "dropped" }
    return "missing"
}
$StateText = @{ ok = "shipped"; case = "a case mismatch (zip lookups are case-sensitive)"; dropped = "excluded by the build rules"; missing = "missing" }

function Resolve-Module([string]$module) {
    $base = $module.Replace('.', '/')
    $states = @()
    foreach ($candidate in @(($base + ".lua"), ($base + "/init.lua"))) {
        $state = Test-Shipped $candidate
        if ($state -eq "ok") { return "ok" }
        $states += $state
    }
    if ($states -contains "case") { return "case" }
    if ($states -contains "dropped") { return "dropped" }
    return "missing"
}

foreach ($rel in $RequiredFiles) {
    $state = Test-Shipped $rel
    if ($state -ne "ok") { $Problems.Add("required file " + $rel + " is " + $StateText[$state]) }
}

# data/version.lua: semver
$VersionText = ""
$versionFile = Join-Path $ProjectRoot "data/version.lua"
if (Test-Path -LiteralPath $versionFile) {
    $match = [regex]::Match([System.IO.File]::ReadAllText($versionFile), 'version\s*=\s*"(\d+\.\d+\.\d+(?:-[0-9A-Za-z.-]+)?(?:\+[0-9A-Za-z.-]+)?)"')
    if ($match.Success) { $VersionText = $match.Groups[1].Value } else { $Problems.Add("data/version.lua has no semver version = ""x.y.z""") }
}

# Lua sources: require targets, module-name strings, state names, asset / shader paths
$RequirePattern = [regex]'require\s*\(?\s*["'']([^"'']+)["'']'
$ModulePattern = [regex]'["''](?:core|lib|data|entities|systems|states|ui)(?:\.[A-Za-z_][A-Za-z0-9_]*)+["'']'
$StatePattern = [regex]'"([A-Z][A-Za-z0-9]*State)"'
$PathPattern = [regex]'["'']((?:assets|shaders)/[^"'']*)["'']'
$Checked = New-Object 'System.Collections.Generic.HashSet[string]' ([System.StringComparer]::Ordinal)   # case-sensitive like zip lookups
$LuaCount = 0
foreach ($entry in $Manifest) {
    if (-not $entry.Rel.EndsWith(".lua")) { continue }
    $LuaCount++
    $lines = [System.IO.File]::ReadAllLines($entry.Full)
    for ($n = 0; $n -lt $lines.Length; $n++) {
        $code = $lines[$n] -replace '--.*$', ''        # line comments (block comments are not used in runtime code)
        if ($code.Length -eq 0) { continue }
        $where = $entry.Rel + ":" + ($n + 1)
        foreach ($m in $RequirePattern.Matches($code)) {
            $module = $m.Groups[1].Value
            if ($module.StartsWith("tools.")) {
                # dev tools are absent from the build: only allowed behind a getInfo("tools/<X>.lua") guard on the same line
                $guard = "getInfo(""" + $module.Replace('.', '/') + ".lua"")"
                if (-not $code.Contains($guard)) { $Problems.Add($where + ": unguarded require of dev module " + $module) }
                continue
            }
            $builtin = $BuiltinModules -contains $module
            foreach ($prefix in $BuiltinPrefixes) { if ($module.StartsWith($prefix)) { $builtin = $true } }
            if ($builtin) { continue }
            $key = "require:" + $module
            if ($Checked.Contains($key)) { continue }
            [void]$Checked.Add($key)
            $state = Resolve-Module $module
            $vendored = $false
            foreach ($prefix in $VendoredPrefixes) { if ($entry.Rel.StartsWith($prefix)) { $vendored = $true } }
            if ($state -ne "ok" -and $vendored) { $Warnings.Add($where + ": vendored require(""" + $module + """) is " + $StateText[$state] + " (not loaded by the game)") }
            elseif ($state -ne "ok") { $Problems.Add($where + ": require(""" + $module + """) target is " + $StateText[$state]) }
        }
        foreach ($m in $ModulePattern.Matches($code)) {
            $module = $m.Value.Trim('"', "'")
            $key = "module:" + $module
            if ($Checked.Contains($key) -or $Checked.Contains("require:" + $module)) { continue }
            [void]$Checked.Add($key)
            $state = Resolve-Module $module
            if ($state -eq "missing") { $Warnings.Add($where + ": module-like string """ + $module + """ has no file") }
            elseif ($state -ne "ok") { $Problems.Add($where + ": module """ + $module + """ is " + $StateText[$state]) }
        }
        foreach ($m in $StatePattern.Matches($code)) {
            $rel = "states/" + $m.Groups[1].Value + ".lua"
            if ($Checked.Contains($rel)) { continue }
            [void]$Checked.Add($rel)
            $state = Test-Shipped $rel
            if ($state -ne "ok") { $Problems.Add($where + ": state " + $m.Groups[1].Value + " (" + $rel + ") is " + $StateText[$state]) }
        }
        foreach ($m in $PathPattern.Matches($code)) {
            $rel = $m.Groups[1].Value
            if ($Checked.Contains($rel)) { continue }
            [void]$Checked.Add($rel)
            if ([System.IO.Path]::GetExtension($rel) -eq "") {
                # folder prefix ("assets/sprites/", "assets/voices"): something must ship from it if it has files on disk
                $prefix = $rel.TrimEnd('/') + "/"
                $diskDir = Join-Path $ProjectRoot $prefix.TrimEnd('/')
                # only files the whitelist would ship count (a README.md or .gitkeep in an empty user folder is fine)
                $onDisk = (Test-Path -LiteralPath $diskDir -PathType Container) -and (@(Get-ChildItem -LiteralPath $diskDir -Recurse -File |
                    Where-Object { $null -eq (Get-ExcludeReason (Get-RelativePath $_.FullName)) }).Count -gt 0)
                $shipped = @($Manifest | Where-Object { $_.Rel.StartsWith($prefix) }).Count
                if ($onDisk -and $shipped -eq 0) { $Problems.Add($where + ": folder " + $prefix + " has files but none are shipped") }
                continue
            }
            $state = Test-Shipped $rel
            if ($state -eq "ok") { continue }
            $stem = $rel.Substring(0, $rel.Length - [System.IO.Path]::GetExtension($rel).Length)
            $sibling = @($Manifest | Where-Object { $_.Rel.StartsWith($stem + ".") }).Count -gt 0
            if ($state -eq "missing" -and $sibling) { continue }    # alternative format (display.otf when display.ttf ships)
            if ($state -eq "missing" -and -not $rel.StartsWith("shaders/")) {
                $Warnings.Add($where + ": optional asset " + $rel + " not present (the game falls back)")
            } else {
                $Problems.Add($where + ": " + $rel + " is " + $StateText[$state])
            }
        }
    }
}

# fonts: every role in data/fonts.lua ships assets/fonts/<role>.ttf|otf, plus the OFL licence texts
$fontsFile = Join-Path $ProjectRoot "data/fonts.lua"
$fontRoles = @{}
if (Test-Path -LiteralPath $fontsFile) {
    foreach ($m in [regex]::Matches([System.IO.File]::ReadAllText($fontsFile), '"assets/fonts/([A-Za-z0-9_]+)\.(?:ttf|otf)"')) {
        $role = $m.Groups[1].Value
        if (-not $fontRoles.ContainsKey($role)) { $fontRoles[$role] = $false }
        if ($InManifest.Contains($m.Value.Trim('"'))) { $fontRoles[$role] = $true }
    }
} else {
    $Problems.Add("data/fonts.lua not found")
}
if ($fontRoles.Count -eq 0) { $Problems.Add("no assets/fonts/<role>.ttf entries found in data/fonts.lua") }
foreach ($role in @($fontRoles.Keys | Sort-Object)) {
    if (-not $fontRoles[$role]) { $Problems.Add("font for role '" + $role + "' (assets/fonts/" + $role + ".ttf|otf) is not shipped") }
}
$oflFiles = @(Get-ChildItem -LiteralPath (Join-Path $ProjectRoot "assets/fonts") -Filter "OFL-*.txt" -File -ErrorAction SilentlyContinue)
if ($oflFiles.Count -eq 0) { $Problems.Add("no font licence texts assets/fonts/OFL-*.txt") }
foreach ($file in $oflFiles) {
    $rel = Get-RelativePath $file.FullName
    if (-not $InManifest.Contains($rel)) { $Problems.Add("font licence " + $rel + " is not shipped") }
}

# exclusion rules must never leak dev content into the build
foreach ($entry in $Manifest) {
    $lower = $entry.Rel.ToLowerInvariant()
    if ($lower.StartsWith("tools/") -or $lower.StartsWith("assets/sheets/") -or $lower.StartsWith("assets/voices/") -or $lower.EndsWith(".py") -or ($lower.EndsWith(".md") -and -not ($KeepFiles -contains $entry.Rel))) {
        $Problems.Add("dev file leaked into the manifest: " + $entry.Rel)
    }
}

# -Demo / -Playtest: flip single `<key> = false,` lines of data/edition.lua in memory (the project file is not changed)
if ($Demo -or $Playtest) {
    $editionPath = Join-Path $ProjectRoot $EditionFile
    $editionText = [System.IO.File]::ReadAllText($editionPath, (New-Object System.Text.UTF8Encoding($false)))
    $flips = @()
    if ($Demo) { $flips += "demo" }
    if ($Playtest) { $flips += "playtest_log" }
    foreach ($key in $flips) {
        $pattern = '(?m)^(\s*)' + $key + ' = false,'
        if ([regex]::Matches($editionText, $pattern).Count -ne 1) {
            $Problems.Add($EditionFile + " needs exactly one '" + $key + " = false,' line")
        } else {
            $editionText = [regex]::Replace($editionText, $pattern, '${1}' + $key + ' = true,')
            Write-Output ("[BUILD] edition: " + $key + " = true inside the .love")
        }
    }
    $EditionDemoText = $editionText
}

foreach ($warning in $Warnings) { Write-Output ("[BUILD] warning: " + $warning) }
Write-Output ([string]::Format("[BUILD] checked {0} Lua files, {1} references; version {2}", $LuaCount, $Checked.Count, $VersionText))
if ($Problems.Count -gt 0) {
    foreach ($problem in $Problems) { Write-Output ("[BUILD]   problem: " + $problem) }
    Write-Output ([string]::Format("[BUILD] MANIFEST FAIL: {0} problem(s) - first: {1}", $Problems.Count, $Problems[0]))
    exit 1
}
Write-Output ([string]::Format("[BUILD] MANIFEST OK ({0} files, {1} MB)", $Manifest.Count, (Format-MB $TotalBytes)))

# ---- locate LOVE ----------------------------------------------------------------------------------------------------
function Find-LoveExe([string]$hint) {
    if ($hint -ne "") {
        if (Test-Path -LiteralPath $hint -PathType Container) { $hint = Join-Path $hint "love.exe" }
        if (Test-Path -LiteralPath $hint -PathType Leaf) { return (Resolve-Path -LiteralPath $hint).Path }
        return $null
    }
    $candidates = @("C:\Program Files\LOVE\love.exe", "C:\Program Files (x86)\LOVE\love.exe")
    if ($env:ProgramFiles) { $candidates += (Join-Path $env:ProgramFiles "LOVE\love.exe") }
    foreach ($candidate in $candidates) {
        if (Test-Path -LiteralPath $candidate -PathType Leaf) { return $candidate }
    }
    $command = Get-Command "love.exe" -ErrorAction SilentlyContinue
    if ($null -ne $command) { return $command.Source }
    return $null
}

$LoveExe = Find-LoveExe $LovePath
if ($DryRun) {
    if ($null -eq $LoveExe) { Write-Output "[BUILD] dry run: love.exe not found (pass -LovePath for a real build)" }
    else { Write-Output ("[BUILD] dry run: would fuse with " + $LoveExe + " - no files written") }
    exit 0
}
if ($null -eq $LoveExe) {
    Write-Output "[BUILD] FAIL: love.exe not found - install LOVE 11.5 or pass -LovePath"
    exit 1
}
$LoveDir = Split-Path -Parent $LoveExe
$loveVersion = (Get-Item -LiteralPath $LoveExe).VersionInfo.ProductVersion
Write-Output ("[BUILD] LOVE runtime: " + $LoveExe + " (" + $loveVersion + ")")
if ($null -ne $loveVersion -and -not $loveVersion.StartsWith("11.")) { Write-Output "[BUILD] warning: conf.lua targets LOVE 11.5" }

# ---- write .love and the fused exe ----------------------------------------------------------------------------------
$DistDir = Join-Path $ProjectRoot "dist"
$LoveOut = Join-Path $DistDir ($GameName + ".love")
$OutDir = Join-Path $DistDir $GameName
$ExeOut = Join-Path $OutDir ($GameName + ".exe")
if (-not (Test-Path -LiteralPath $DistDir)) { [void](New-Item -ItemType Directory -Path $DistDir) }
if (Test-Path -LiteralPath $ExeOut) {
    # a running exe cannot be opened for writing - stop before deleting anything of the previous build
    try { $probe = [System.IO.File]::Open($ExeOut, "Open", "ReadWrite", "None"); $probe.Dispose() }
    catch { Write-Output ("[BUILD] FAIL: " + (Get-RelativePath $ExeOut) + " is in use - close the game and build again"); exit 1 }
}
# replace only our own outputs - dist/ also holds an unrelated web build
if (Test-Path -LiteralPath $OutDir) { Remove-Item -LiteralPath $OutDir -Recurse -Force }
if (Test-Path -LiteralPath $LoveOut) { Remove-Item -LiteralPath $LoveOut -Force }
[void](New-Item -ItemType Directory -Path $OutDir)

Add-Type -AssemblyName System.IO.Compression
Add-Type -AssemblyName System.IO.Compression.FileSystem
$zip = [System.IO.Compression.ZipFile]::Open($LoveOut, [System.IO.Compression.ZipArchiveMode]::Create)
try {
    foreach ($entry in $Manifest) {
        $level = [System.IO.Compression.CompressionLevel]::Optimal
        if ($StoredExtensions -contains [System.IO.Path]::GetExtension($entry.Rel).ToLowerInvariant()) {
            $level = [System.IO.Compression.CompressionLevel]::NoCompression
        }
        # entry names are the forward-slash relative paths (LOVE / PhysFS need '/')
        if ($null -ne $EditionDemoText -and $entry.Rel -eq $EditionFile) {
            $bytes = (New-Object System.Text.UTF8Encoding($false)).GetBytes($EditionDemoText)
            $stream = $zip.CreateEntry($entry.Rel, $level).Open()
            try { $stream.Write($bytes, 0, $bytes.Length) } finally { $stream.Dispose() }
            continue
        }
        [void][System.IO.Compression.ZipFileExtensions]::CreateEntryFromFile($zip, $entry.Full, $entry.Rel, $level)
    }
} finally {
    $zip.Dispose()
}
Write-Output ("[BUILD] wrote " + (Get-RelativePath $LoveOut) + " (" + (Format-MB (Get-Item -LiteralPath $LoveOut).Length) + " MB)")

# fused exe = love.exe bytes + .love bytes (same as: copy /b love.exe+game.love game.exe)
$writer = [System.IO.File]::Create($ExeOut)
try {
    foreach ($source in @($LoveExe, $LoveOut)) {
        $reader = [System.IO.File]::OpenRead($source)
        try { $reader.CopyTo($writer) } finally { $reader.Dispose() }
    }
} finally {
    $writer.Dispose()
}

foreach ($dll in @(Get-ChildItem -LiteralPath $LoveDir -Filter "*.dll" -File)) {
    Copy-Item -LiteralPath $dll.FullName -Destination $OutDir
}
$LicenseDir = Join-Path $OutDir "licenses"
[void](New-Item -ItemType Directory -Path $LicenseDir)
$loveLicense = Join-Path $LoveDir "license.txt"
if (Test-Path -LiteralPath $loveLicense) { Copy-Item -LiteralPath $loveLicense -Destination (Join-Path $LicenseDir "LOVE-license.txt") }
else { Write-Output "[BUILD] warning: LOVE license.txt not found next to love.exe" }
$gameLicense = Join-Path $ProjectRoot "LICENSE"
if (Test-Path -LiteralPath $gameLicense) { Copy-Item -LiteralPath $gameLicense -Destination (Join-Path $LicenseDir "LICENSE.txt") }
Copy-Item -LiteralPath (Join-Path $ProjectRoot "assets/LICENSE.md") -Destination (Join-Path $LicenseDir "ASSETS-LICENSE.md")
$creditsAssets = Join-Path $ProjectRoot "CREDITS_ASSETS.md"
if (Test-Path -LiteralPath $creditsAssets) { Copy-Item -LiteralPath $creditsAssets -Destination (Join-Path $LicenseDir "CREDITS-ASSETS.md") }
Copy-Item -LiteralPath (Join-Path $ProjectRoot "lib/moonshine/LICENSE") -Destination (Join-Path $LicenseDir "MOONSHINE-LICENSE.txt")
foreach ($file in $oflFiles) { Copy-Item -LiteralPath $file.FullName -Destination $LicenseDir }

$exeSize = (Get-Item -LiteralPath $ExeOut).Length
$folderFiles = @(Get-ChildItem -LiteralPath $OutDir -Recurse -File)
Write-Output ([string]::Format("[BUILD] DONE v{0}: {1} ({2} MB, {3} files in {4}/)", $VersionText, (Get-RelativePath $ExeOut), (Format-MB $exeSize), $folderFiles.Count, (Get-RelativePath $OutDir)))
exit 0
