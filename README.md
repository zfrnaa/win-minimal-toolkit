<p align="center">
  <img src="assets/banner.svg" alt="win-minimal-toolkit banner" />
</p>

<p align="center">
  <img src="assets/features-overview.svg" alt="Core Optimization Pillars" />
</p>

<p align="center">
  <img src="assets/workflow.svg" alt="Quick Start & Revert Workflow" />
</p>

---

## Quick Start

### 1. Interactive Terminal UI (Recommended)
Double-click **`winminimal.bat`** (auto-elevates to Administrator), or run in an elevated PowerShell:

```powershell
Set-ExecutionPolicy Bypass -Scope Process -Force
.\winminimal.ps1
```

* **`UP / DOWN`** — Navigate tweaks &nbsp;|&nbsp; **`SPACE`** — Toggle `[X]` &nbsp;|&nbsp; **`ENTER`** — Apply
* **`S`** — Curated Minimal Software (with direct official links)
* **`R`** — Revert to Windows Defaults

### 2. Unattended CLI
```powershell
.\Optimize-WindowsPostInstall.ps1 -DeviceType Desktop
.\Optimize-WindowsPostInstall.ps1 -DeviceType Laptop -ForceDisableVBS
```

### 3. Revert Anytime
```powershell
.\Optimize-WindowsPostInstall.ps1 -Revert
# or directly:
.\Restore-WindowsDefaults.ps1
```

---

## Included Files

| File | Purpose |
| :--- | :--- |
| `winminimal.bat` / `winminimal.ps1` | Cyber Obsidian interactive TUI launcher & software guide |
| `Optimize-WindowsPostInstall.ps1` | Automated optimization, service trimming, & JSON snapshotter |
| `Restore-WindowsDefaults.ps1` | Rollback engine restoring prior snapshot or stock Windows defaults |
| `Unhide-PowerSettings.ps1` | Exposes 34 curated advanced power settings in `powercfg.cpl` |
| `50-disabled-services.txt` | Full list of the 50 built-in Windows services disabled |
