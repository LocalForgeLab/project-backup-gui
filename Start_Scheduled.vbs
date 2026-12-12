Option Explicit

Dim shell, fso, scriptPath, powershell, command
Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
scriptPath = fso.BuildPath(fso.GetParentFolderName(WScript.ScriptFullName), _
    "run_scheduled.ps1")
powershell = shell.ExpandEnvironmentStrings("%SystemRoot%") & _
    "\System32\WindowsPowerShell\v1.0\powershell.exe"
command = """" & powershell & """ -NoProfile -ExecutionPolicy Bypass " & _
    "-WindowStyle Hidden -File """ & scriptPath & """"
shell.Run command, 0, False
