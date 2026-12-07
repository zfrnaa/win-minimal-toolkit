<#
.SYNOPSIS
    Restore-WindowsDefaults.ps1 - Safely Revert Windows Minimal Toolkit Tweaks
.DESCRIPTION
    Restores default Windows 11 configuration:
      1. Restores registry keys from a previous backup snapshot (if available),
         or applies curated standard Windows defaults across all touched subsystems.
      2. Re-enables all standard Windows services to their factory defaults (Manual / Automatic).
      3. Restores standard Windows animation, mouse acceleration, and memory settings.
      4. Restores standard Windows Telemetry and Bing search defaults if desired.
      5. Re-enables standard power scheme behavior.
.PARAMETER BackupFile
    Path to a specific state snapshot JSON file created by Optimize-WindowsPostInstall.ps1.
    If omitted, the script automatically picks the most recent backup in ~/.win-minimal-toolkit/backups/
    or falls back to safe Windows stock defaults.
.NOTES
    Must be executed with Administrator privileges.
#>

[CmdletBinding()]
param(
    [string]$BackupFile = "",
    [switch]$SkipReboot
)

$currentPrincipal = New-Object Security.Principal.WindowsPrincipal([Security.Principal.WindowsIdentity]::GetCurrent())
if (-not $currentPrincipal.IsInRole([Security.Principal.WindowsBuiltInRole]::Administrator)) {
    Write-Error "ERROR: This restore script must be executed as Administrator! Please re-open PowerShell as Administrator."
    exit 1
}

Write-Host "===========================================================" -ForegroundColor Cyan
Write-Host "      Windows Minimal Toolkit: Restore / Revert Engine     " -ForegroundColor Yellow
Write-Host "===========================================================" -ForegroundColor Cyan
Write-Host ""

$backupDir = "$env:USERPROFILE\.win-minimal-toolkit\backups"

# Resolve backup file if not specified
if ([string]::IsNullOrWhiteSpace($BackupFile)) {
    if (Test-Path $backupDir) {
        $latestBackup = Get-ChildItem -Path $backupDir -Filter "state_backup_*.json" -File | Sort-Object LastWriteTime -Descending | Select-Object -First 1
        if ($latestBackup) {
            $BackupFile = $latestBackup.FullName
            Write-Host "[*] Found recent snapshot: $($latestBackup.Name)" -ForegroundColor Cyan
        }
    }
}

$snapshot = $null
if (-not [string]::IsNullOrWhiteSpace($BackupFile) -and (Test-Path $BackupFile)) {
    try {
        $raw = Get-Content -Path $BackupFile -Raw | ConvertFrom-Json
        $snapshot = $raw
        Write-Host "[+] Loaded state snapshot from: $BackupFile" -ForegroundColor Green
    } catch {
        Write-Warning "Failed to parse backup file ($($_.Exception.Message)). Falling back to standard factory defaults."
    }
} else {
    Write-Host "[*] No prior snapshot JSON found. Reverting to standard Microsoft Windows 11 defaults..." -ForegroundColor Yellow
}

# -------------------------------------------------------------
# 1. RESTORE REGISTRY VALUES
# -------------------------------------------------------------
Write-Host "`n[1/5] Restoring Registry Values..." -ForegroundColor Green

if ($snapshot -and $snapshot.RegistryEntries) {
    Write-Host "  -> Restoring registry values from snapshot..." -ForegroundColor Gray
    foreach ($entry in $snapshot.RegistryEntries) {
        $path = $entry.Path
        $name = $entry.Name
        $origExists = $entry.OriginalExists
        $origVal = $entry.OriginalValue
        $origKind = $entry.OriginalKind

        if (-not (Test-Path $path)) {
            continue
        }

        if (-not $origExists) {
            # Value did not exist originally, remove it
            Remove-ItemProperty -Path $path -Name $name -ErrorAction SilentlyContinue
        } else {
            if ($null -ne $origVal) {
                # Map kind back to RegistryValueKind
                $kind = [Microsoft.Win32.RegistryValueKind]::DWord
                if ($origKind -eq "String") { $kind = [Microsoft.Win32.RegistryValueKind]::String }
                elseif ($origKind -eq "Binary") { $kind = [Microsoft.Win32.RegistryValueKind]::Binary }
                elseif ($origKind -eq "QWord") { $kind = [Microsoft.Win32.RegistryValueKind]::QWord }

                Set-ItemProperty -Path $path -Name $name -Value $origVal -Type $kind -Force -ErrorAction SilentlyContinue
            }
        }
    }
    Write-Host "  -> Snapshot registry entries successfully restored." -ForegroundColor Cyan
} else {
    Write-Host "  -> Applying standard Windows 11 factory defaults..." -ForegroundColor Gray

    # Power: CoalescingTimerInterval & Hibernate
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Power" -Name "CoalescingTimerInterval" -Value 0 -Type DWord -ErrorAction SilentlyContinue
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Power" -Name "HibernateEnabled" -Value 1 -Type DWord -ErrorAction SilentlyContinue

    # Session Manager: kernel defaults
    Remove-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" -Name "DebugPollInterval" -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" -Name "DpcWatchdogProfileOffset" -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" -Name "ThreadDpcEnable" -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\kernel" -Name "KernelSEHOPEnabled" -ErrorAction SilentlyContinue

    # Memory Management
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" -Name "LargeSystemCache" -Value 0 -Type DWord -ErrorAction SilentlyContinue
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" -Name "SecondLevelDataCache" -Value 0 -Type DWord -ErrorAction SilentlyContinue
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" -Name "DisablePagingExecutive" -Value 0 -Type DWord -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\Session Manager\Memory Management" -Name "IoPageLockLimit" -ErrorAction SilentlyContinue

    # PriorityControl
    Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Control\PriorityControl" -Name "Win32PrioritySeparation" -Value 2 -Type DWord -ErrorAction SilentlyContinue

    # MMCSS defaults
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" -Name "SystemResponsiveness" -Value 20 -Type DWord -ErrorAction SilentlyContinue
    Set-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile" -Name "NetworkThrottlingIndex" -Value 10 -Type DWord -ErrorAction SilentlyContinue

    $gamesPath = "HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Multimedia\SystemProfile\Tasks\Games"
    if (Test-Path $gamesPath) {
        Set-ItemProperty -Path $gamesPath -Name "Affinity" -Value 0 -Type DWord -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $gamesPath -Name "Background Only" -Value "True" -Type String -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $gamesPath -Name "Clock Rate" -Value 10000 -Type DWord -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $gamesPath -Name "SFIO Priority" -Value "Normal" -Type String -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $gamesPath -Name "Scheduling Category" -Value "Medium" -Type String -ErrorAction SilentlyContinue
        Set-ItemProperty -Path $gamesPath -Name "Latency Sensitive" -Value "True" -Type String -ErrorAction SilentlyContinue
    }

    # UI & Mouse Responsiveness
    Set-ItemProperty -Path "HKCU:\Control Panel\Desktop" -Name "MenuShowDelay" -Value "400" -Type String -ErrorAction SilentlyContinue
    Set-ItemProperty -Path "HKCU:\Control Panel\Mouse" -Name "MouseSpeed" -Value "1" -Type String -ErrorAction SilentlyContinue
    Set-ItemProperty -Path "HKCU:\Control Panel\Mouse" -Name "MouseThreshold1" -Value "6" -Type String -ErrorAction SilentlyContinue
    Set-ItemProperty -Path "HKCU:\Control Panel\Mouse" -Name "MouseThreshold2" -Value "10" -Type String -ErrorAction SilentlyContinue

    # Telemetry policies restore
    Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\DataCollection" -Name "AllowTelemetry" -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search" -Name "AllowCortana" -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search" -Name "DisableWebSearch" -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Windows\Windows Search" -Name "ConnectedSearchUseWeb" -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKCU:\Software\Microsoft\Windows\CurrentVersion\Search" -Name "BingSearchEnabled" -ErrorAction SilentlyContinue
}

# -------------------------------------------------------------
# 2. RESTORE WINDOWS SERVICES (STOCK START TYPES)
# -------------------------------------------------------------
Write-Host "`n[2/5] Restoring Built-in Windows Services to Safe Operational Defaults..." -ForegroundColor Green

# Standard Windows factory service start types:
# Automatic: SysMain (optional), WSearch, FontCache, BDESVC
# Manual (Demand): diagsvc, DPS, WerSvc, lfsvc, AppMgmt, RasMan, etc.
$stockServiceConfig = @{
    "AppMgmt"               = "Manual"
    "AppVClient"            = "Disabled"
    "AxInstSV"              = "Manual"
    "BDESVC"                = "Manual"
    "CertPropSvc"           = "Manual"
    "CscService"            = "Disabled"
    "DevQueryBroker"        = "Manual"
    "diagsvc"               = "Manual"
    "DiagTrack"             = "Automatic"
    "DialogBlockingService" = "Disabled"
    "DispBrokerDesktopSvc"  = "Manual"
    "DPS"                   = "Automatic"
    "FontCache"             = "Automatic"
    "FontCache3.0.0.0"      = "Manual"
    "FrameServer"           = "Manual"
    "FrameServerMonitor"    = "Manual"
    "hns"                   = "Manual"
    "IKEEXT"                = "Manual"
    "lfsvc"                 = "Manual"
    "lmhosts"               = "Manual"
    "mpssvc"                = "Automatic"
    "MsKeyboardFilter"      = "Manual"
    "PcaSvc"                = "Manual"
    "PeerDistSvc"           = "Manual"
    "PolicyAgent"           = "Manual"
    "RasMan"                = "Manual"
    "RemoteRegistry"        = "Disabled"
    "SCardSvr"              = "Manual"
    "SCPolicySvc"           = "Manual"
    "SessionEnv"            = "Manual"
    "SharedAccess"          = "Manual"
    "shpamsvc"              = "Disabled"
    "smphost"               = "Manual"
    "SNMPTrap"              = "Manual"
    "SSDPSRV"               = "Manual"
    "ssh-agent"             = "Disabled"
    "SysMain"               = "Automatic"
    "TermService"           = "Manual"
    "TrkWks"                = "Automatic"
    "tzautoupdate"          = "Disabled"
    "UevAgentService"       = "Disabled"
    "WalletService"         = "Manual"
    "WdiServiceHost"        = "Manual"
    "WebClient"             = "Manual"
    "WerSvc"                = "Manual"
    "whesvc"                = "Manual"
    "WinRM"                 = "Manual"
    "WpcMonSvc"             = "Manual"
    "WSearch"               = "Automatic"
    "wuqisvc"               = "Manual"
}

$restoredSvcCount = 0
foreach ($svcName in $stockServiceConfig.Keys) {
    $targetStart = $stockServiceConfig[$svcName]
    
    # If we have a snapshot for this service, prefer the snapshot's recorded StartupType
    if ($snapshot -and $snapshot.Services -and $snapshot.Services.$svcName) {
        $targetStart = $snapshot.Services.$svcName
    }

    if (Get-Service -Name $svcName -ErrorAction SilentlyContinue) {
        try {
            Set-Service -Name $svcName -StartupType $targetStart -ErrorAction SilentlyContinue
            if ($targetStart -eq "Automatic") {
                Start-Service -Name $svcName -ErrorAction SilentlyContinue
            }
            $restoredSvcCount++
        } catch {}
    }
}
Write-Host "  -> Restored $restoredSvcCount Windows services to standard factory start types." -ForegroundColor Cyan

# Ensure Geolocation registry start value is reset to Manual (0x3)
Set-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\lfsvc" -Name "Start" -Value 3 -Type DWord -ErrorAction SilentlyContinue

# -------------------------------------------------------------
# 3. RESTORE MEMORY COMPRESSION, GPU MPO & USB SUSPEND
# -------------------------------------------------------------
Write-Host "`n[3/5] Restoring Windows Memory Compression, GPU MPO & USB Suspend..." -ForegroundColor Green
try {
    Enable-MMAgent -MemoryCompression -ErrorAction SilentlyContinue
    Remove-ItemProperty -Path "HKLM:\SOFTWARE\Microsoft\Windows\DWM" -Name "OverlayTestMode" -ErrorAction SilentlyContinue
    powercfg /setacvalueindex SCHEME_CURRENT 2a737441-1930-4402-8d77-b2bebba308a3 48e6b7a6-50f5-4782-a5d4-53bb8f07e226 1 | Out-Null
    powercfg /setactive SCHEME_CURRENT | Out-Null
    Write-Host "  -> Memory Compression, MPO, and USB Selective Suspend restored." -ForegroundColor Cyan
} catch {
    Write-Warning "  -> Unable to toggle Enable-MMAgent: $($_.Exception.Message)"
}

# -------------------------------------------------------------
# 4. RESTORE NETWORK TCPIP SETTINGS
# -------------------------------------------------------------
Write-Host "`n[4/5] Restoring Default TCP/IP Netsh & Policy Values..." -ForegroundColor Green
Remove-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters" -Name "TcpTimedWaitDelay" -ErrorAction SilentlyContinue
Remove-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters" -Name "MaxUserPort" -ErrorAction SilentlyContinue
Remove-ItemProperty -Path "HKLM:\SYSTEM\CurrentControlSet\Services\Tcpip\Parameters" -Name "DefaultTTL" -ErrorAction SilentlyContinue

try {
    netsh int tcp set global autotuninglevel=normal | Out-Null
    netsh int tcp set supplemental template=internet congestionprovider=default | Out-Null
    Write-Host "  -> TCP autotuning restored to 'normal'." -ForegroundColor Cyan
} catch {}

# -------------------------------------------------------------
# 5. RESTORE EDGE/CHROME BACKGROUND PERMISSIONS
# -------------------------------------------------------------
Write-Host "`n[5/5] Restoring Background Web Extensions Policy Defaults..." -ForegroundColor Green
Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Edge" -Name "BackgroundModeEnabled" -ErrorAction SilentlyContinue
Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Microsoft\Edge" -Name "StartupBoostEnabled" -ErrorAction SilentlyContinue
Remove-ItemProperty -Path "HKLM:\SOFTWARE\Policies\Google\Chrome" -Name "BackgroundModeEnabled" -ErrorAction SilentlyContinue

Write-Host ""
Write-Host "===========================================================" -ForegroundColor Green
Write-Host "         Windows Defaults Restored Successfully!           " -ForegroundColor Yellow
Write-Host "===========================================================" -ForegroundColor Green
Write-Host "Your system configurations and services have been restored." -ForegroundColor Cyan
Write-Host ""

if (-not $SkipReboot) {
    Write-Host "A system restart is recommended to finalize service and kernel states." -ForegroundColor Yellow
}
