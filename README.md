# 🗑️ One-Click PC Cleanup for Windows

![Windows](https://img.shields.io/badge/Windows-10%20%7C%2011-0078D6?style=for-the-badge&logo=windows&logoColor=white)
![PowerShell](https://img.shields.io/badge/PowerShell-%3E%3D%205.1-5391FE?style=for-the-badge&logo=powershell&logoColor=white)
![License](https://img.shields.io/badge/License-Free-green?style=for-the-badge)

Is your `C:` drive filling up automatically? This powerful, easy-to-use PowerShell script is designed to safely reclaim gigabytes of storage space on your Windows PC in just a few seconds.

It thoroughly scans your system for temporary files, browser caches, leftover application data, and developer tool bloat, showing you exactly what it found **before** deleting anything.

---

## ✨ Features

The script cleans up unnecessary files across several categories:

- **🖥️ System Junk**: Windows Temp, Prefetch, Error Reports, Windows Update cache, `Windows.old`, and the Recycle Bin.
- **🌐 Browsers**: Cache, Code Cache, and AI models for Google Chrome and Microsoft Edge.
- **👨‍💻 Developer Tools**: Cache for `npm`, `yarn`, `pip`, `uv`, `gradle`, JetBrains IDEs, and VS Code.
- **📱 Applications**: Cache for Discord, Spotify, MS Teams, and OneDrive logs.
- **🐳 Docker**: Unused Docker VHDX files or prunes images/containers if Docker is running.
- **🔍 Large File Scanner**: Optional feature to find files larger than 500 MB in your user profile.

---

## 🚀 How to Use

1. **Download** or clone the `Cleanup.ps1` script to your PC.
2. **Right-click** on `Cleanup.ps1`.
3. Select **"Run with PowerShell"**.
4. The script will automatically request **Administrator privileges** (necessary for cleaning Windows system folders).
5. It will scan your PC and show a detailed summary of what it found and how much space can be freed.
6. Type `Y` and press **Enter** to confirm and start the cleanup!

> 💡 **Tip:** For maximum cleanup, ensure apps like Chrome, Edge, VS Code, and Discord are **closed** before running the script. If they are open, their cache files will be marked as **BLOCKED** and skipped to prevent errors.

---

## ⚙️ Advanced Options (Command Line)

You can run the script via your PowerShell terminal with optional flags for extra features:

| Flag         | Description                                                                       |
| :----------- | :-------------------------------------------------------------------------------- |
| `‑ScanLarge` | 🔎 Scans your user profile for massive files (larger than 500 MB) and lists them. |
| `‑NoLog`     | 🚫 Skips saving the cleanup summary log text file to your Desktop.                |

**Example:**

```powershell
.\Cleanup.ps1 -ScanLarge -NoLog
```

---

## 🛡️ Safe & Transparent

- **Preview First:** The script _never_ deletes files automatically on launch. It always presents a sorted list of what it found and waits for your explicit `Y` confirmation.
- **Detailed Logs:** By default, it generates a handy log file on your Desktop (`CleanupLog_YYYY-MM-DD_HH-mm.txt`) showing exactly what was removed and how much space was saved.
- **Smart Handling:** If a file is locked by a running application, it safely skips it rather than throwing errors or crashing.

---

## ⚠️ Disclaimer

Use this script at your own risk. While it is designed to only target known cache and temporary folders, it is always recommended to review the scan results before confirming deletion.
