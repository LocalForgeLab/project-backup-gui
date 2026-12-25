# project-backup-gui v0.5.0

[한국어 문서 (Korean)](./README.ko.md)

A lightweight Windows PowerShell GUI for backing up, incrementally archiving, restoring folders, and installing essential development tools.

## Standalone Windows Application

Download `ProjectBackUP.exe` from [Releases](https://github.com/LocalForgeLab/project-backup-gui/releases) and run it directly. No additional files or dependency installation are required.
Settings (`backup_profile.json`) are saved next to the executable, and logs default to `Documents\ProjectBackUP\logs` (or a custom log folder you choose in the Logs ribbon).

## Run from Source

1. Download all files in this repository into the same folder (`Start_GUI.vbs` requires the `.ps1` modules in the same directory).
2. Double-click `Start_GUI.vbs` to launch the GUI without a console window.
3. Choose your source folders and target drives, and test backup & restore with a small sample folder first.
4. To build the standalone executable yourself, run `powershell -File packaging\build.ps1` (`dist\ProjectBackUP.exe`).

### Requirements

- Windows PowerShell 5.1, Windows Forms, Windows Script Host, and `robocopy`
- `winget` (Windows Package Manager) for the optional developer tool installer
- The launcher runs PowerShell with `-ExecutionPolicy Bypass` for its own process; antivirus or Windows SmartScreen warnings may appear depending on your system policy.

## Features

- **Multi-Source & Multi-Target Backup**: Select multiple source folders and back up to multiple drives/folders at once.
- **Exclusions**: Exclude folders (`node_modules`, `.venv`, `__pycache__`, etc.) and file patterns (`*.tmp`), with preset save/load and case-insensitive matching.
- **Incremental Backup**: Initial full copy (`project\`) followed by changed-file snapshots (`증분 1`, `증분 2`, ...), keeping up to 5 recent incrementals by merging older ones into `project\`.
- **Full / Incremental Toggle & Live Progress**: Switch between Full and Incremental backup directly in the source header, track real-time `%` progress, and stop safely with `■ Stop Backup`.
- **Sleep Prevention & Crisis Recovery**: Blocks system sleep during backup, uses atomic JSON writes with `.bak` auto-recovery, isolates multi-drive errors, and detects abnormal stops (`running.lock`).
- **Restore & Essential Tools**: Copy any backup folder back to a target path, or batch-install 12 common developer tools via `winget`.
- **Scheduled Backup**: Register or remove silent daily/weekly backups in Windows Task Scheduler with independent **Full / Incremental** mode selection, and abort registration safely if profile saving fails.
- **2-Tier Connected Ribbon UI & OwnerDraw Buttons**: Top-level tabs (`Dashboard`, `Backup`, `Schedule`, `Restore`, `Logs`, `Theme`, `Language`, `Help`) with `F11` on the far right, smooth OwnerDraw rounded buttons, pre-backup confirmation summary dialog, and a 1-line bottom hover help bar.
- **21 Languages & 5 Themes**: Instant UI, dialog, log, and help switching across 21 standard languages (`ko`, `en`, `ja`, `zh-CN`, `zh-TW`, `es`, `fr`, `de`, `ru`, `ar`, `hi`, `pt`, `id`, `vi`, `it`, `th`, `tr`, `nl`, `pl`, `uk`, `sv`) and 5 themes (Dark, Nord Aurora, Warm Charcoal, Sepia, Light) via large clickable tiles, plus `F11` full-screen mode.
- **Reliable Completion Tracking**: Automatically selects and previews the latest log entry and records an atomic `result.json` completion marker for accurate success/failure status.

## Important Notes & Limitations

- **Incremental Detection**: Changes are detected using file modification timestamps and file sizes; file deletions are not tracked. Unreadable folders may be skipped if access is denied.
- **Restore Behavior**: Restore copies the selected folder directly. Restoring `project\` alone does not automatically apply unmerged incremental folders—restore the base `project\` first and then any needed `증분 N` folders in order into a test location to verify results.
- **Sensitive Data**: `.env` files and IDE settings (`VS Code`, `.claude`) may contain credentials or tokens. Store backups on secure drives and never upload backup data, `backup_profile.json`, or `logs\` to public repositories.
- **File Overwrites**: Existing files with the same name in the destination will be overwritten during backup and restore.
- **Task Scheduler**: Scheduled backups use a fixed task name (`ProjectBackUP_AutoBackup`). Resetting settings in the Dashboard does not delete an already-registered Windows scheduled task.

## License

**Distributed under CC BY-NC-SA 4.0 License. Free for personal/research use. Commercial utilization or proprietary redistribution is strictly prohibited.**

*(CC BY-NC-SA 4.0 라이선스에 따라 배포됩니다. 개인 및 연구용으로는 무료이며, 상업적 활용 및 독점적 재배포는 엄격히 금지됩니다.)*

See [LICENSE](./LICENSE) for full details.
