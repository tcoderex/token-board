' TokenBoard silent launcher — starts the floating board with no console window.
' Double-click this file (or a shortcut to it) to open the board.
Option Explicit

Dim fso, shell, here, command
Set fso = CreateObject("Scripting.FileSystemObject")
Set shell = CreateObject("WScript.Shell")

here = fso.GetParentFolderName(WScript.ScriptFullName)
command = "powershell.exe -NoProfile -ExecutionPolicy Bypass -WindowStyle Hidden -File """ & here & "\TokenBoard.ps1"""

' 0 = hidden window, False = do not wait for PowerShell to finish
shell.Run command, 0, False
