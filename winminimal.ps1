<#
.SYNOPSIS
    Start-MinimalTUI.ps1 - Interactive Terminal UI for Windows Minimal Toolkit
.DESCRIPTION
    Launches an interactive, zero-dependency Terminal User Interface (TUI)
    with the Cyber Obsidian dark theme, ASCII branding, live keyboard navigation,
    checkbox toggling, dynamic details pane, Windows Defender lockout option,
    and built-in factory revert support.
.NOTES
    Must be executed in an elevated PowerShell session (Run as Administrator).
#>

[CmdletBinding()]
param()

# Auto-elevate to Administrator if not running elevated
$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Host "Requesting Administrator privileges..." -ForegroundColor Yellow
    Start-Process powershell.exe -ArgumentList "-NoProfile", "-ExecutionPolicy", "Bypass", "-File", "`"$PSCommandPath`"" -Verb RunAs
    exit 0
}

# Ensure clean UTF-8 console output
[Console]::OutputEncoding = [System.Text.Encoding]::UTF8

# TUI Menu Items Definition
$script:items = @(
    [PSCustomObject]@{
        Id          = "chassis"
        Number      = "01"
        Title       = "Form Factor Optimization"
        Checked     = $true
        Description = "Detects Desktop vs Laptop form factor. On Desktop, disables CPU timer coalescing (CoalescingTimerInterval=0) to eliminate micro-stutters and disables hibernation to free SSD space. On Laptops, battery states are safely preserved."
        Req         = $null
    },
    [PSCustomObject]@{
        Id          = "gaming"
        Number      = "02"
        Title       = "Gaming & DirectFlip MMCSS"
        Checked     = $true
        Description = "Enables Windows Game Mode, sets MMCSS Tasks\Games ClockRate=0x2710 (10000) and SFIO/Scheduling Priority=High. Enables AlwaysUseDirectFlip & AllowTearing to bypass DWM compositor overhead for ultra-low latency."
        Req         = $null
    },
    [PSCustomObject]@{
        Id          = "kernel"
        Number      = "03"
        Title       = "Kernel & DPC Tuning"
        Checked     = $true
        Description = "Optimizes Session Manager\kernel: DebugPollInterval=0x3e8, DpcWatchdogProfileOffset=0x2710, ThreadDpcEnable=0, KernelSEHOPEnabled=0. Reduces DPC/ISR latency spikes during heavy multitasking and gaming."
        Req         = $null
    },
    [PSCustomObject]@{
        Id          = "memory"
        Number      = "04"
        Title       = "CPU, GPU & RAM Latency Tuning"
        Checked     = $true
        Description = "Sets LargeSystemCache=0, DisablePagingExecutive=1, ClearPageFileAtShutdown=0, MemoryCompression=Off, Win32PrioritySeparation=0x26, GPU MSI Mode=1, MPO=Off, Core Parking=100%, and USB Selective Suspend=Off (AC)."
        Req         = $null
    },
    [PSCustomObject]@{
        Id          = "services"
        Number      = "05"
        Title       = "Trim 50 Windows Services"
        Checked     = $true
        Description = "Disables 50 pure Windows internal background services that cause idle bloat (wuqisvc, lfsvc, FontCache, DiagTrack, DPS, WSearch, SysMain, WerSvc, etc.). See 50-disabled-services.txt for the complete list."
        Req         = $null
    },
    [PSCustomObject]@{
        Id          = "network"
        Number      = "06"
        Title       = "Network TCP/IP Tuning"
        Checked     = $true
        Description = "Enables TCP CUBIC congestion provider, optimizes RSS/RSC queues, reduces TcpTimedWaitDelay to 30s, and raises MaxUserPort to 65534 for maximum socket throughput and packet responsiveness."
        Req         = $null
    },
    [PSCustomObject]@{
        Id          = "telemetry"
        Number      = "07"
        Title       = "Disable Telemetry & Ads"
        Checked     = $true
        Description = "Eliminates Windows telemetry, Cortana, Bing cloud search integration in start menu, Windows Error Reporting crash pause popups, and Edge/Chrome background auto-launch tasks."
        Req         = $null
    },
    [PSCustomObject]@{
        Id          = "security"
        Number      = "08"
        Title       = "Security & VBS Mode"
        Checked     = $false
        Description = "Disables Memory Integrity (HVCI) and prompts for Virtualization-Based Security (VBS) disabling to uncap maximum raw CPU clock speeds. Resizable BAR registry enforcement is applied."
        Req         = "May lower hardware virtualization isolation for specific sandboxed hypervisors."
    },
    [PSCustomObject]@{
        Id          = "defender"
        Number      = "09"
        Title       = "Disable Windows Defender"
        Checked     = $false
        Description = "Applies DisableAntiSpyware and DisableRealtimeMonitoring policies, disables auto-wake maintenance/scan tasks, and configures Defender core services to disabled to permanently free ~160 MB RAM."
        Req         = "CRITICAL: You MUST turn off 'Tamper Protection' in Windows Security first, or Windows will revert this on reboot!"
    }
)

$script:selectedIndex = 0
$script:running = $true
$script:action = $null

function Render-TUI {
    Clear-Host
    
    # ASCII Header in Cyan
    Write-Host "  _       ___         __  ____       _                 __  ______            ____   _ __ " -ForegroundColor Cyan
    Write-Host " | |     / (_)___    /  |/  (_)___  (_)___ ___  ____ _/ / /_  __/___  ____  / / /__(_) /_ " -ForegroundColor Cyan
    Write-Host " | | /| / / / __ \  / /|_/ / / __ \/ / __ ``__ \/ __ `/ /   / / / __ \/ __ \/ / //_/ / __/ " -ForegroundColor Cyan
    Write-Host " | |/ |/ / / / / / / /  / / / / / / / / / / / / /_/ / /   / / / /_/ / /_/ / / ,< / / /_   " -ForegroundColor Cyan
    Write-Host " |__/|__/_/_/ /_/ /_/  /_/_/_/ /_/_/_/ /_/ /_/\__,_/_/   /_/  \____/\____/_/_/|_/_/\__/   " -ForegroundColor Cyan
    Write-Host "                               Windows Minimal Toolkit v1.1.0" -ForegroundColor DarkGray
    Write-Host "==========================================================================================" -ForegroundColor DarkCyan
    Write-Host " [UP/DOWN] Navigate  |  [SPACE] Toggle  |  [A] Toggle All  |  [ENTER] Apply  |  [R] Revert" -ForegroundColor Gray
    Write-Host "------------------------------------------------------------------------------------------" -ForegroundColor DarkCyan

    # Menu items
    for ($i = 0; $i -lt $script:items.Count; $i++) {
        $item = $script:items[$i]
        $isHovered = ($i -eq $script:selectedIndex)
        
        $pointer = if ($isHovered) { "[*]" } else { "   " }
        $check = if ($item.Checked) { "[X]" } else { "[ ]" }

        # Pointer coloring
        if ($isHovered) {
            Write-Host "  $pointer " -NoNewline -ForegroundColor Yellow
        } else {
            Write-Host "  $pointer " -NoNewline -ForegroundColor DarkGray
        }

        # Checkbox coloring
        if ($item.Checked) {
            Write-Host "$check " -NoNewline -ForegroundColor Green
        } else {
            Write-Host "$check " -NoNewline -ForegroundColor DarkGray
        }

        # Item text
        if ($isHovered) {
            Write-Host "$($item.Number). $($item.Title)" -ForegroundColor White
        } else {
            Write-Host "$($item.Number). $($item.Title)" -ForegroundColor Gray
        }
    }

    # Revert entry row
    Write-Host "  ----------------------------------------------------------------------------------------" -ForegroundColor DarkCyan
    $isRevertHovered = ($script:selectedIndex -eq $script:items.Count)
    $revertPointer = if ($isRevertHovered) { "[*]" } else { "   " }
    
    if ($isRevertHovered) {
        Write-Host "  $revertPointer " -NoNewline -ForegroundColor Yellow
        Write-Host "[R] Revert to Windows Defaults" -ForegroundColor Magenta
    } else {
        Write-Host "  $revertPointer " -NoNewline -ForegroundColor DarkGray
        Write-Host "[R] Revert to Windows Defaults" -ForegroundColor DarkMagenta
    }

    # Dynamic Details Pane
    Write-Host ""
    Write-Host "---------------------------------------- DETAILS -----------------------------------------" -ForegroundColor DarkCyan

    if ($script:selectedIndex -lt $script:items.Count) {
        $curr = $script:items[$script:selectedIndex]
        Write-Host " >> ITEM: [$($curr.Number). $($curr.Title)]" -ForegroundColor Cyan
        Write-Host " >> DESCRIPTION:" -ForegroundColor Gray
        Write-Host "    $($curr.Description)" -ForegroundColor White

        if ($curr.Req) {
            Write-Host " >> NOTE / PREREQUISITE:" -ForegroundColor Yellow
            Write-Host "    $($curr.Req)" -ForegroundColor Yellow
        }
    } else {
        Write-Host " >> ITEM: [Revert to Windows Defaults]" -ForegroundColor Magenta
        Write-Host " >> DESCRIPTION:" -ForegroundColor Gray
        Write-Host "    Restores factory stock settings across all registry subsystems and re-enables all 50" -ForegroundColor White
        Write-Host "    trimmed services back to Automatic/Manual operational defaults using saved snapshots." -ForegroundColor White
    }

    Write-Host "------------------------------------------------------------------------------------------" -ForegroundColor DarkCyan
    Write-Host " [ENTER] Execute Action   |   [S] Recommended Software   |   [R] Revert   |   [Q] Quit" -ForegroundColor Gray
}

function Show-RecommendedSoftware {
    $swList = @(
        [PSCustomObject]@{ Cat = "Search";        Name = "Everything";      Url = "https://www.voidtools.com/";                              Desc = "Instant NTFS MFT file search in milliseconds (replaces Windows Search)." },
        [PSCustomObject]@{ Cat = "Search";        Name = "goz";             Url = "https://github.com/mustafaahci/goz";                      Desc = "Lightweight, fast Rust NTFS file search alternative to Everything." },
        [PSCustomObject]@{ Cat = "Launcher";      Name = "Flow Launcher";   Url = "https://www.flowlauncher.com/";                           Desc = "Fast keyboard app & file launcher with zero background bloat." },
        [PSCustomObject]@{ Cat = "Launcher";      Name = "Look";            Url = "https://github.com/kunkka19xx/look";                      Desc = "Minimalist fast keyboard launcher." },
        [PSCustomObject]@{ Cat = "File Explorer"; Name = "RustyFiles";      Url = "https://github.com/gelenmedya/rustyfiles";                Desc = "Fast, lightweight Rust-based file explorer alternative." },
        [PSCustomObject]@{ Cat = "File Explorer"; Name = "Files";           Url = "https://files.community/";                                Desc = "Modern, tabbed file explorer for Windows." },
        [PSCustomObject]@{ Cat = "GPU Driver";    Name = "NVCleanstall";    Url = "https://www.techpowerup.com/nvcleanstall/";               Desc = "Install clean NVIDIA drivers without GeForce Experience or telemetry." },
        [PSCustomObject]@{ Cat = "Startup";       Name = "Autoruns";        Url = "https://learn.microsoft.com/sysinternals/downloads/autoruns"; Desc = "Sysinternals tool to inspect and disable hidden startup entries and services." },
        [PSCustomObject]@{ Cat = "Browser";       Name = "Helium";          Url = "https://helium.computer/";                                Desc = "Minimal footprint, unbloated browser for maximum speed." },
        [PSCustomObject]@{ Cat = "Browser";       Name = "Floorp";          Url = "https://floorp.app/";                                     Desc = "Customizable browser with full DRM streaming compatibility." },
        [PSCustomObject]@{ Cat = "Browser";       Name = "LumaBrowser";     Url = "https://lumabrowser.dev/";                                Desc = "Privacy-focused Chromium browser with streaming platform compatibility." },
        [PSCustomObject]@{ Cat = "Browser";       Name = "Brave";           Url = "https://brave.com/";                                      Desc = "Privacy-focused Chromium browser with built-in adblocking and DRM support." },
        [PSCustomObject]@{ Cat = "Browser";       Name = "Chrome";          Url = "https://www.google.com/chrome/";                          Desc = "Standard browser for maximum web and streaming compatibility." },
        [PSCustomObject]@{ Cat = "Image Viewer";  Name = "ImageGlass";      Url = "https://imageglass.org/";                                 Desc = "Lightweight, fast image viewer (replaces Windows Photos app)." },
        [PSCustomObject]@{ Cat = "Video Player";  Name = "VLC";             Url = "https://www.videolan.org/vlc/";                           Desc = "Open-source, zero-bloat media player for any format." },
        [PSCustomObject]@{ Cat = "Video Player";  Name = "Daum PotPlayer";  Url = "https://potplayer.daum.net/";                             Desc = "Hardware-accelerated, ultra-smooth video playback." }
    )

    $swIdx = 0
    $inMenu = $true
    while ($inMenu) {
        Clear-Host
        Write-Host "==========================================================================================" -ForegroundColor Cyan
        Write-Host "                 CURATED MINIMAL SOFTWARE RECOMMENDATIONS (TESTED)                        " -ForegroundColor Yellow
        Write-Host "==========================================================================================" -ForegroundColor Cyan
        Write-Host " [UP/DOWN] Select Software   |   [ENTER] Open Official Link   |   [Q / ESC] Back" -ForegroundColor Gray
        Write-Host "------------------------------------------------------------------------------------------" -ForegroundColor DarkCyan

        for ($i = 0; $i -lt $swList.Count; $i++) {
            $sw = $swList[$i]
            $isHov = ($i -eq $swIdx)
            $ptr = if ($isHov) { "[*]" } else { "   " }
            if ($isHov) {
                Write-Host "  $ptr " -NoNewline -ForegroundColor Yellow
                Write-Host ("[{0,-13}] " -f $sw.Cat) -NoNewline -ForegroundColor Cyan
                Write-Host $sw.Name -ForegroundColor White
            } else {
                Write-Host "  $ptr " -NoNewline -ForegroundColor DarkGray
                Write-Host ("[{0,-13}] " -f $sw.Cat) -NoNewline -ForegroundColor DarkCyan
                Write-Host $sw.Name -ForegroundColor Gray
            }
        }

        $currSw = $swList[$swIdx]
        Write-Host "---------------------------------------- DETAILS -----------------------------------------" -ForegroundColor DarkCyan
        Write-Host " >> $($currSw.Name) ($($currSw.Cat))" -ForegroundColor Cyan
        Write-Host "    $($currSw.Desc)" -ForegroundColor White
        Write-Host "    Link: $($currSw.Url)" -ForegroundColor DarkGray
        Write-Host "------------------------------------------------------------------------------------------" -ForegroundColor DarkCyan

        $k = [Console]::ReadKey($true)
        switch ($k.Key) {
            "UpArrow"   { $swIdx = if ($swIdx -gt 0) { $swIdx - 1 } else { $swList.Count - 1 } }
            "DownArrow" { $swIdx = if ($swIdx -lt ($swList.Count - 1)) { $swIdx + 1 } else { 0 } }
            "Enter"     { Start-Process $currSw.Url }
            "Q"         { $inMenu = $false }
            "Escape"    { $inMenu = $false }
        }
    }
}

# Main Input Loop
while ($script:running) {
    Render-TUI
    
    $keyInfo = [Console]::ReadKey($true)
    switch ($keyInfo.Key) {
        "UpArrow" {
            if ($script:selectedIndex -gt 0) {
                $script:selectedIndex--
            } else {
                $script:selectedIndex = $script:items.Count # loop to revert
            }
        }
        "DownArrow" {
            if ($script:selectedIndex -lt $script:items.Count) {
                $script:selectedIndex++
            } else {
                $script:selectedIndex = 0 # loop to top
            }
        }
        "Spacebar" {
            if ($script:selectedIndex -lt $script:items.Count) {
                $script:items[$script:selectedIndex].Checked = -not $script:items[$script:selectedIndex].Checked
            }
        }
        "A" {
            # Toggle all recommended items (0-6)
            $anyUnchecked = $false
            for ($i = 0; $i -le 6; $i++) {
                if (-not $script:items[$i].Checked) { $anyUnchecked = $true; break }
            }
            for ($i = 0; $i -le 6; $i++) {
                $script:items[$i].Checked = $anyUnchecked
            }
        }
        "S" {
            Show-RecommendedSoftware
        }
        "R" {
            $script:action = "revert"
            $script:running = $false
        }
        "Enter" {
            if ($script:selectedIndex -eq $script:items.Count) {
                $script:action = "revert"
            } else {
                $script:action = "apply"
            }
            $script:running = $false
        }
        "Q" {
            $script:action = "quit"
            $script:running = $false
        }
        "Escape" {
            $script:action = "quit"
            $script:running = $false
        }
    }
}

Clear-Host

# Action Dispatcher
if ($script:action -eq "revert") {
    Write-Host "`nLaunching Restore / Revert Engine..." -ForegroundColor Magenta
    $revertScript = Join-Path $PSScriptRoot "Restore-WindowsDefaults.ps1"
    if (Test-Path $revertScript) {
        & $revertScript
    } else {
        Write-Error "Restore-WindowsDefaults.ps1 not found in $PSScriptRoot"
    }
}
elseif ($script:action -eq "apply") {
    Write-Host "`nApplying Selected Optimizations..." -ForegroundColor Green
    
    # Check if Defender was selected
    $defenderItem = $script:items | Where-Object { $_.Id -eq "defender" }
    if ($defenderItem -and $defenderItem.Checked) {
        Write-Host "`n[*] Applying Windows Defender Policies & Disabling Tasks..." -ForegroundColor Cyan
        New-Item -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender" -Force | Out-Null
        Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender" -Name "DisableAntiSpyware" -Value 1 -Type DWord -Force
        Set-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows Defender" -Name "DisableRealtimeMonitoring" -Value 1 -Type DWord -Force
        Get-ScheduledTask -TaskPath "\Microsoft\Windows\Windows Defender\*" -ErrorAction SilentlyContinue | Disable-ScheduledTask -ErrorAction SilentlyContinue
        Write-Host "  -> Defender Policies applied. (Ensure Tamper Protection was toggled Off in Windows Security)." -ForegroundColor Yellow
    }

    # Execute main optimization engine
    $masterScript = Join-Path $PSScriptRoot "Optimize-WindowsPostInstall.ps1"
    $vbsItem = $script:items | Where-Object { $_.Id -eq "security" }
    $forceVBS = if ($vbsItem -and $vbsItem.Checked) { $true } else { $false }
    
    if (Test-Path $masterScript) {
        if ($forceVBS) {
            & $masterScript -ForceDisableVBS
        } else {
            & $masterScript
        }
    } else {
        Write-Error "Optimize-WindowsPostInstall.ps1 not found in $PSScriptRoot"
    }
}
else {
    Write-Host "`nExited without applying changes." -ForegroundColor Gray
}
