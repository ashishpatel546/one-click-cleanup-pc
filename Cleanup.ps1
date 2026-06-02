# ============================================================
#  Windows C Drive Cleanup Script  v2.1
#  Run : Right-click Cleanup.ps1 -> "Run with PowerShell"
#        It will SCAN first, show you what it found,
#        then ASK before deleting anything.
#
#  Optional flags (run from terminal):
#    -ScanLarge   Also scan for files > 500 MB in your profile
#    -NoLog       Skip saving a log file to Desktop
# ============================================================
param(
    [switch]$ScanLarge,
    [switch]$NoLog
)

# ── Auto-elevate to Administrator ────────────────────────────
if (-not ([Security.Principal.WindowsPrincipal][Security.Principal.WindowsIdentity]::GetCurrent()).IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    $argList = "-ExecutionPolicy Bypass -File `"$PSCommandPath`""
    if ($ScanLarge) { $argList += " -ScanLarge" }
    if ($NoLog)     { $argList += " -NoLog"     }
    $exe = if (Get-Command pwsh -ErrorAction SilentlyContinue) { "pwsh" } else { "powershell" }
    Start-Process $exe -Verb RunAs -ArgumentList $argList
    exit
}

$ErrorActionPreference = "SilentlyContinue"

# $items = display table entries
# $queue = deletion actions (run only after user says Y)
$items = [System.Collections.Generic.List[hashtable]]::new()
$queue = [System.Collections.Generic.List[hashtable]]::new()

# ── Helpers ──────────────────────────────────────────────────
function Get-FolderSizeMB($path) {
    if (-not (Test-Path $path)) { return 0 }
    $bytes = (Get-ChildItem $path -Recurse -Force -ErrorAction SilentlyContinue |
              Measure-Object -Property Length -Sum).Sum
    if ($null -eq $bytes) { $bytes = 0 }
    return [math]::Round($bytes / 1MB, 1)
}

function Is-Running($name) {
    return $null -ne (Get-Process $name -ErrorAction SilentlyContinue)
}

# Scan a folder: measure size, queue for deletion (unless blocked by running app)
function Scan-Folder($label, $path, $category, $blocked = $false) {
    $size = Get-FolderSizeMB $path
    if ($size -eq 0 -and -not (Test-Path $path)) { return 0 }

    $status = if ($blocked)        { "BLOCKED" }
              elseif ($size -eq 0) { "EMPTY"   }
              else                 { "PENDING" }

    $items.Add(@{ Label = $label; SizeMB = $size; Status = $status; Category = $category })

    if ($status -eq "PENDING") {
        $queue.Add(@{ Type = "Folder"; Path = $path })
        return $size
    }
    return 0
}

try {

# ── Header ───────────────────────────────────────────────────
$before = (Get-PSDrive C).Free / 1GB
Clear-Host
Write-Host ""
Write-Host "  ================================================" -ForegroundColor Cyan
Write-Host "   Windows C Drive Cleanup  v2.1" -ForegroundColor Cyan
Write-Host "   C Drive Free: $([math]::Round($before,2)) GB" -ForegroundColor Cyan
Write-Host "  ================================================" -ForegroundColor Cyan
Write-Host ""

$totalMB = 0

# ── 1. Windows System ────────────────────────────────────────
Write-Host "  Scanning Windows system files..." -ForegroundColor DarkGray

$totalMB += Scan-Folder "Windows Temp"                   "$env:SystemRoot\Temp"                                     "System"
$totalMB += Scan-Folder "User Temp"                      "$env:TEMP"                                                "System"
$totalMB += Scan-Folder "LocalAppData Temp"              "$env:LOCALAPPDATA\Temp"                                   "System"
$totalMB += Scan-Folder "Windows Prefetch"               "$env:SystemRoot\Prefetch"                                 "System"
$totalMB += Scan-Folder "CBS Logs"                       "$env:SystemRoot\Logs\CBS"                                 "System"
$totalMB += Scan-Folder "Windows Error Reports"          "$env:LOCALAPPDATA\Microsoft\Windows\WER"                  "System"
$totalMB += Scan-Folder "Windows Error Reports (System)" "$env:ProgramData\Microsoft\Windows\WER"                   "System"
$totalMB += Scan-Folder "Thumbnail Cache"                "$env:LOCALAPPDATA\Microsoft\Windows\Explorer"             "System"
$totalMB += Scan-Folder "IE / Legacy Web Cache"          "$env:LOCALAPPDATA\Microsoft\Windows\INetCache"            "System"
$totalMB += Scan-Folder "Crash Dumps"                    "$env:LOCALAPPDATA\CrashDumps"                             "System"

# Windows Update (needs service stop/start)
$wuPath = "$env:SystemRoot\SoftwareDistribution\Download"
$wuSize = Get-FolderSizeMB $wuPath
if ($wuSize -gt 0) {
    $items.Add(@{ Label = "Windows Update Downloads"; SizeMB = $wuSize; Status = "PENDING"; Category = "System" })
    $queue.Add(@{ Type = "WindowsUpdate"; Path = $wuPath })
    $totalMB += $wuSize
}

# Windows.old (left after a Windows upgrade, can be 10-20 GB)
$winOldSize = Get-FolderSizeMB "C:\Windows.old"
if ($winOldSize -gt 0) {
    $items.Add(@{ Label = "Windows.old (old OS files)"; SizeMB = $winOldSize; Status = "PENDING"; Category = "System" })
    $queue.Add(@{ Type = "WindowsOld" })
    $totalMB += $winOldSize
}

# Recycle Bin
$items.Add(@{ Label = "Recycle Bin"; SizeMB = 0; Status = "PENDING"; Category = "System" })
$queue.Add(@{ Type = "RecycleBin" })

# ── 2. Browsers ──────────────────────────────────────────────
Write-Host "  Scanning browsers..." -ForegroundColor DarkGray

$chromeOn = Is-Running "chrome"
$edgeOn   = Is-Running "msedge"

$chromeBase = "$env:LOCALAPPDATA\Google\Chrome\User Data"
foreach ($p in @("Default","Profile 1","Profile 2","Profile 3","Profile 4","Profile 5","Profile 6","Profile 7","Profile 8","Profile 9")) {
    $pp = "$chromeBase\$p"
    if (Test-Path $pp) {
        $totalMB += Scan-Folder "Chrome $p Cache"      "$pp\Cache"      "Browsers" $chromeOn
        $totalMB += Scan-Folder "Chrome $p Code Cache" "$pp\Code Cache" "Browsers" $chromeOn
    }
}
$totalMB += Scan-Folder "Chrome AI Model (OptGuide)"   "$chromeBase\OptGuideOnDeviceModel"          "Browsers" $chromeOn
$totalMB += Scan-Folder "Chrome AI Model Store"        "$chromeBase\optimization_guide_model_store" "Browsers" $chromeOn
$totalMB += Scan-Folder "Chrome Shader Cache"          "$chromeBase\GrShaderCache"                  "Browsers" $chromeOn
$totalMB += Scan-Folder "Chrome GPU Cache"             "$chromeBase\GPUPersistentCache"             "Browsers" $chromeOn
$totalMB += Scan-Folder "Chrome Component Cache"       "$chromeBase\component_crx_cache"            "Browsers" $chromeOn

$edgeBase = "$env:LOCALAPPDATA\Microsoft\Edge\User Data"
foreach ($p in @("Default","Profile 1","Profile 2","Profile 3")) {
    $pp = "$edgeBase\$p"
    if (Test-Path $pp) {
        $totalMB += Scan-Folder "Edge $p Cache"        "$pp\Cache"      "Browsers" $edgeOn
        $totalMB += Scan-Folder "Edge $p Code Cache"   "$pp\Code Cache" "Browsers" $edgeOn
    }
}
$totalMB += Scan-Folder "Edge AI Model"                "$edgeBase\OptGuideOnDeviceModel"            "Browsers" $edgeOn
$totalMB += Scan-Folder "Edge Shader Cache"            "$edgeBase\GrShaderCache"                    "Browsers" $edgeOn

# ── 3. Developer Tools ───────────────────────────────────────
Write-Host "  Scanning developer tools..." -ForegroundColor DarkGray

$vsOn = Is-Running "Code"

# npm
$npmCache = (& npm config get cache 2>$null)
$npmSize  = Get-FolderSizeMB $npmCache
if ($npmSize -gt 0) {
    $items.Add(@{ Label = "npm cache"; SizeMB = $npmSize; Status = "PENDING"; Category = "Dev" })
    $queue.Add(@{ Type = "npm" })
    $totalMB += $npmSize
}

# uv (Python)
if (Get-Command uv -ErrorAction SilentlyContinue) {
    $uvSize = Get-FolderSizeMB "$env:LOCALAPPDATA\uv\cache"
    if ($uvSize -gt 0) {
        $items.Add(@{ Label = "uv (Python) cache"; SizeMB = $uvSize; Status = "PENDING"; Category = "Dev" })
        $queue.Add(@{ Type = "uv" })
        $totalMB += $uvSize
    }
}

# pip
if (Get-Command pip -ErrorAction SilentlyContinue) {
    $pipSize = Get-FolderSizeMB "$env:LOCALAPPDATA\pip\Cache"
    if ($pipSize -gt 0) {
        $items.Add(@{ Label = "pip cache"; SizeMB = $pipSize; Status = "PENDING"; Category = "Dev" })
        $queue.Add(@{ Type = "pip" })
        $totalMB += $pipSize
    }
}

$totalMB += Scan-Folder "Yarn cache"                   "$env:LOCALAPPDATA\Yarn\Cache"               "Dev"
$totalMB += Scan-Folder "Gradle cache"                 "$env:USERPROFILE\.gradle\caches"            "Dev"
$totalMB += Scan-Folder "VS Code Extension Cache"      "$env:APPDATA\Code\CachedExtensionVSIXs"     "Dev" $vsOn
$totalMB += Scan-Folder "VS Code Logs"                 "$env:APPDATA\Code\logs"                     "Dev" $vsOn
$totalMB += Scan-Folder "VS Code Crash Reports"        "$env:APPDATA\Code\CrashReports"             "Dev" $vsOn

# JetBrains IDEs
$jbBase = "$env:LOCALAPPDATA\JetBrains"
if (Test-Path $jbBase) {
    Get-ChildItem $jbBase -Directory | ForEach-Object {
        $totalMB += Scan-Folder "JetBrains $($_.Name) caches" "$($_.FullName)\caches" "Dev"
        $totalMB += Scan-Folder "JetBrains $($_.Name) logs"   "$($_.FullName)\logs"   "Dev"
    }
}

# ── 4. Apps ──────────────────────────────────────────────────
Write-Host "  Scanning apps..." -ForegroundColor DarkGray

$totalMB += Scan-Folder "Discord Cache"                "$env:APPDATA\discord\Cache"                 "Apps" (Is-Running "Discord")
$totalMB += Scan-Folder "Discord Code Cache"           "$env:APPDATA\discord\Code Cache"            "Apps" (Is-Running "Discord")
$totalMB += Scan-Folder "Spotify Cache"                "$env:LOCALAPPDATA\Spotify\Data"             "Apps" (Is-Running "Spotify")
$totalMB += Scan-Folder "OneDrive Logs"                "$env:LOCALAPPDATA\Microsoft\OneDrive\logs"  "Apps"
$totalMB += Scan-Folder "Teams Cache (Classic)"        "$env:APPDATA\Microsoft\Teams\Cache"         "Apps"
$totalMB += Scan-Folder "Teams Cache (New)"            "$env:LOCALAPPDATA\Packages\MSTeams_8wekyb3d8bbwe\LocalCache\Microsoft\MSTeams\Logs" "Apps"

# ── 5. Docker ────────────────────────────────────────────────
Write-Host "  Scanning Docker..." -ForegroundColor DarkGray

$dockerVhdx = "$env:LOCALAPPDATA\Docker\wsl\disk\docker_data.vhdx"
if (Test-Path $dockerVhdx) {
    $dockerMB = [math]::Round((Get-Item $dockerVhdx).Length / 1MB, 1)
    if (Is-Running "Docker Desktop") {
        $items.Add(@{ Label = "Docker - will prune images/containers (VHDX = $dockerMB MB, Docker is running)"; SizeMB = $dockerMB; Status = "PENDING"; Category = "Docker" })
        $queue.Add(@{ Type = "DockerPrune" })
    } else {
        $items.Add(@{ Label = "Docker VHDX - will delete (Docker not running)"; SizeMB = $dockerMB; Status = "PENDING"; Category = "Docker" })
        $queue.Add(@{ Type = "DockerVhdx"; Path = $dockerVhdx })
        $totalMB += $dockerMB
    }
}

# ── Hibernation file - INFO only, not auto-deleted ───────────
if (Test-Path "C:\hiberfil.sys") {
    $hibGB = [math]::Round((Get-Item "C:\hiberfil.sys" -Force).Length / 1GB, 2)
    $items.Add(@{ Label = "hiberfil.sys $hibGB GB  [INFO only - run 'powercfg /h off' to remove]"; SizeMB = 0; Status = "INFO"; Category = "System" })
}

# ── Large File Scanner (optional) ────────────────────────────
if ($ScanLarge) {
    Write-Host ""
    Write-Host "  ================================================" -ForegroundColor Magenta
    Write-Host "   Large Files (>500 MB) in your profile" -ForegroundColor Magenta
    Write-Host "   Scanning... this may take a minute..." -ForegroundColor DarkGray
    Get-ChildItem "$env:USERPROFILE" -Recurse -Force -File -ErrorAction SilentlyContinue |
        Where-Object { $_.Length -gt 500MB } |
        Sort-Object Length -Descending |
        Select-Object -First 20 |
        ForEach-Object {
            Write-Host ("   {0,6} GB   {1}" -f [math]::Round($_.Length/1GB,2), $_.FullName) -ForegroundColor Yellow
        }
    Write-Host "  ================================================" -ForegroundColor Magenta
}

# ── Results Table ─────────────────────────────────────────────
Write-Host ""
Write-Host "  ================================================" -ForegroundColor Green
Write-Host "   SCAN RESULTS - sorted by size" -ForegroundColor Green
Write-Host "  ================================================" -ForegroundColor Green
Write-Host ""

$toShow = $items | Where-Object { $_.SizeMB -gt 0 -or $_.Status -eq "PENDING" } | Sort-Object SizeMB -Descending
foreach ($r in $toShow) {
    $color = switch ($r.Status) {
        "PENDING" { "Yellow"     }
        "BLOCKED" { "DarkGray"   }
        "INFO"    { "DarkYellow" }
        default   { "DarkGray"   }
    }
    $sizeStr   = if ($r.SizeMB -gt 0) { "$($r.SizeMB) MB".PadLeft(10) } else { "".PadLeft(10) }
    $statusStr = "[$($r.Status)]".PadRight(10)
    Write-Host ("   {0} {1}   {2}" -f $statusStr, $sizeStr, $r.Label) -ForegroundColor $color
}

$blockedItems = @($items | Where-Object { $_.Status -eq "BLOCKED" -and $_.SizeMB -gt 0 })
if ($blockedItems.Count -gt 0) {
    Write-Host ""
    Write-Host "   [$($blockedItems.Count) item(s) BLOCKED] Close Chrome / Edge / VS Code / Discord first, then re-run." -ForegroundColor DarkYellow
}

$pendingCount = @($queue).Count
Write-Host ""
Write-Host "  ------------------------------------------------" -ForegroundColor Green
Write-Host ("   Items ready to clean : {0}"         -f $pendingCount)                         -ForegroundColor White
Write-Host ("   Space to free        : ~{0:N2} GB"  -f [math]::Round($totalMB/1024,2))        -ForegroundColor White
Write-Host "  ------------------------------------------------" -ForegroundColor Green

# ── Ask User ──────────────────────────────────────────────────
Write-Host ""
if ($pendingCount -eq 0) {
    Write-Host "   Nothing to clean - your drive is already tidy!" -ForegroundColor Green
} else {
    $answer = Read-Host "   Delete these files now? Type  Y  and press Enter  (anything else = cancel)"

    if ($answer -match '^[Yy]$') {
        Write-Host ""
        Write-Host "  Deleting..." -ForegroundColor Yellow

        foreach ($action in $queue) {
            switch ($action.Type) {

                "Folder" {
                    if (Test-Path $action.Path) {
                        Get-ChildItem $action.Path -Force -ErrorAction SilentlyContinue |
                            Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                    }
                }

                "WindowsUpdate" {
                    # Delete what we can — locked files are skipped silently
                    Get-ChildItem $action.Path -Force -ErrorAction SilentlyContinue |
                        Remove-Item -Recurse -Force -ErrorAction SilentlyContinue
                }

                "WindowsOld"  { cmd /c "rmdir /s /q C:\Windows.old" 2>$null }
                "RecycleBin"  { Clear-RecycleBin -Force -ErrorAction SilentlyContinue }
                "npm"         { npm cache clean --force 2>$null }
                "uv"          { uv cache clean 2>$null }
                "pip"         { pip cache purge 2>$null }
                "DockerPrune" { docker system prune -a --volumes -f 2>$null }
                "DockerVhdx"  { Remove-Item $action.Path -Force -ErrorAction SilentlyContinue }
            }
        }

        $after = (Get-PSDrive C).Free / 1GB
        $freed = [math]::Round($after - $before, 2)

        Write-Host ""
        Write-Host "  ================================================" -ForegroundColor Green
        Write-Host "   Done!" -ForegroundColor Green
        Write-Host ("   Free before : {0:N2} GB" -f $before) -ForegroundColor White
        Write-Host ("   Free after  : {0:N2} GB" -f $after)  -ForegroundColor White
        Write-Host ("   Freed       : +{0:N2} GB" -f $freed)  -ForegroundColor Green
        Write-Host "  ================================================" -ForegroundColor Green

        if (-not $NoLog) {
            $logPath = "$env:USERPROFILE\Desktop\CleanupLog_$(Get-Date -Format 'yyyy-MM-dd_HH-mm').txt"
            $lines = @(
                "Windows Cleanup Log - $(Get-Date -Format 'yyyy-MM-dd HH:mm')",
                "Free before : $([math]::Round($before,2)) GB",
                "Free after  : $([math]::Round($after,2)) GB",
                "Freed       : +$freed GB",
                "",
                "Items:"
            )
            foreach ($r in ($items | Sort-Object SizeMB -Descending)) {
                $lines += "  [{0,-7}] {1,10}   {2}" -f $r.Status, "$($r.SizeMB) MB", $r.Label
            }
            $lines | Out-File $logPath -Encoding UTF8
            Write-Host ""
            Write-Host "   Log saved -> $logPath" -ForegroundColor DarkGray
        }

    } else {
        Write-Host ""
        Write-Host "   Cancelled - nothing was deleted." -ForegroundColor DarkGray
    }
}

Read-Host "`n   Press Enter to close"

} catch {
    Write-Host ""
    Write-Host "  ERROR: $_" -ForegroundColor Red
    Write-Host "  Line : $($_.InvocationInfo.ScriptLineNumber)" -ForegroundColor Red
    Write-Host ""
    Read-Host "  Press Enter to close"
}
