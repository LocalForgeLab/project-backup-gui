Option Explicit

Dim shell, fso, scriptPath, powershell, command
Set shell = CreateObject("WScript.Shell")
Set fso = CreateObject("Scripting.FileSystemObject")
scriptPath = fso.BuildPath(fso.GetParentFolderName(WScript.ScriptFullName), _
    "startup.ps1")
powershell = shell.ExpandEnvironmentStrings("%SystemRoot%") & _
    "\System32\WindowsPowerShell\v1.0\powershell.exe"
command = """" & powershell & """ -NoProfile -STA " & _
    "-ExecutionPolicy Bypass -WindowStyle Hidden -File """ & scriptPath & """"

On Error Resume Next
shell.Run command, 0, False
If Err.Number <> 0 Then
    MsgBox "Could not start the backup GUI: " & Err.Description, 16, _
        "Startup error"
End If
On Error GoTo 0
