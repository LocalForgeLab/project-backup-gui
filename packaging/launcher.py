"""Standalone launcher for ProjectBackUP."""

import os
import subprocess
import sys
from pathlib import Path


def _resource_root() -> Path:
    if getattr(sys, "frozen", False):
        return Path(getattr(sys, "_MEIPASS", ".")) / "scripts"
    return Path(__file__).resolve().parent.parent


def _exe_dir() -> Path:
    if getattr(sys, "frozen", False):
        return Path(sys.executable).resolve().parent
    return Path(__file__).resolve().parent.parent


def _powershell_exe() -> str:
    sys_root = os.environ.get("SystemRoot", r"C:\Windows")
    candidate = Path(sys_root) / "System32" / "WindowsPowerShell" / "v1.0" / "powershell.exe"
    return str(candidate) if candidate.is_file() else "powershell.exe"


def _run_selftest(ps_exe: str, rt_dir: Path, data_dir: Path) -> int:
    cmd = (
        "$ErrorActionPreference = 'Stop'; "
        "$rt = $env:PROJECT_BACKUP_RUNTIME_DIR; "
        "$files = Get-ChildItem -LiteralPath $rt -Filter '*.ps1'; "
        "if ($files.Count -lt 15) { throw ('Missing scripts: ' + $files.Count) }; "
        "foreach ($f in $files) { "
        "$tok=$null; $err=$null; "
        "[void][System.Management.Automation.Language.Parser]::ParseFile($f.FullName,[ref]$tok,[ref]$err); "
        "if ($err -and $err.Count -gt 0) { throw ($f.Name + ': ' + $err[0].Message) } "
        "}; "
        ". (Join-Path $rt 'i18n_data.ps1'); "
        ". (Join-Path $rt 'i18n.ps1'); "
        ". (Join-Path $rt 'theme.ps1'); "
        ". (Join-Path $rt 'profile_store.ps1'); "
        "if (-not (T 'app_title')) { throw 'i18n load failed' }; "
        "Write-Output ('SELFTEST OK: ' + $files.Count + ' scripts')"
    )
    env = os.environ.copy()
    env["PROJECT_BACKUP_DATA_DIR"] = str(data_dir)
    env["PROJECT_BACKUP_RUNTIME_DIR"] = str(rt_dir)
    proc = subprocess.run(
        [ps_exe, "-NoProfile", "-ExecutionPolicy", "Bypass", "-Command", cmd],
        cwd=str(data_dir),
        env=env,
        capture_output=True,
        text=True,
        encoding="utf-8",
        creationflags=getattr(subprocess, "CREATE_NO_WINDOW", 0),
    )
    (data_dir / "selftest.log").write_text(
        (proc.stdout or "") + "\n" + (proc.stderr or ""),
        encoding="utf-8",
    )
    return proc.returncode


def main() -> int:
    rt_dir = _resource_root()
    data_dir = _exe_dir()
    ps_exe = _powershell_exe()

    if "--selftest" in sys.argv:
        return _run_selftest(ps_exe, rt_dir, data_dir)

    scheduled = "--scheduled" in sys.argv
    target = rt_dir / ("run_scheduled.ps1" if scheduled else "startup.ps1")
    env = os.environ.copy()
    env["PROJECT_BACKUP_DATA_DIR"] = str(data_dir)
    if getattr(sys, "frozen", False):
        env["PROJECT_BACKUP_EXE"] = str(Path(sys.executable).resolve())

    args = [
        ps_exe,
        "-NoProfile",
        "-STA",
        "-ExecutionPolicy",
        "Bypass",
        "-WindowStyle",
        "Hidden",
        "-File",
        str(target),
    ]
    flags = getattr(subprocess, "CREATE_NO_WINDOW", 0)
    if scheduled:
        proc = subprocess.run(args, cwd=str(data_dir), env=env, creationflags=flags)
        return proc.returncode

    subprocess.Popen(args, cwd=str(data_dir), env=env, creationflags=flags)
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
