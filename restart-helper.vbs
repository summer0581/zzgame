' Legacy helper, no longer used by Slot.exe (kept only so older folders still have it).
' Current restart path: Slot.exe --wait-pid <oldPid>, which waits and applies the update itself.
' Usage: wscript.exe restart-helper.vbs [pid]
' ASCII only so the script works on any Windows code page.
Option Explicit

Dim fso, sh, dir, pending, target, bak, verPending, verTarget, verBak
Dim pid, delay, wmi, procs

Set fso = CreateObject("Scripting.FileSystemObject")
Set sh  = CreateObject("WScript.Shell")
dir = fso.GetParentFolderName(WScript.ScriptFullName)

pid = 0
If WScript.Arguments.Count >= 1 Then
  On Error Resume Next
  pid = CLng(WScript.Arguments(0))
  On Error Goto 0
End If

delay = 0
If pid > 0 Then
  Do
    WScript.Sleep 400
    delay = delay + 400
    On Error Resume Next
    Set wmi = GetObject("winmgmts:\\.\root\cimv2")
    Set procs = wmi.ExecQuery("SELECT * FROM Win32_Process WHERE ProcessId=" & pid)
    If Err.Number <> 0 Then Exit Do
    If procs.Count = 0 Then Exit Do
    On Error Goto 0
    If delay >= 30000 Then Exit Do
  Loop
Else
  WScript.Sleep 1500
End If

pending = dir & "\slot.love.pending"
target  = dir & "\slot.love"
bak     = dir & "\slot.love.bak"
If fso.FileExists(pending) Then
  On Error Resume Next
  If fso.FileExists(bak) Then fso.DeleteFile bak, True
  If fso.FileExists(target) Then fso.MoveFile target, bak
  If fso.FileExists(pending) Then fso.MoveFile pending, target
  If (Not fso.FileExists(target)) And fso.FileExists(bak) Then
    fso.MoveFile bak, target
  End If
  On Error Goto 0
End If

verPending = dir & "\version.pending.txt"
verTarget  = dir & "\version.txt"
verBak     = dir & "\version.bak.txt"
If fso.FileExists(verPending) Then
  On Error Resume Next
  If fso.FileExists(verBak) Then fso.DeleteFile verBak, True
  If fso.FileExists(verTarget) Then fso.MoveFile verTarget, verBak
  If fso.FileExists(verPending) Then fso.MoveFile verPending, verTarget
  If (Not fso.FileExists(verTarget)) And fso.FileExists(verBak) Then
    fso.MoveFile verBak, verTarget
  End If
  On Error Goto 0
End If

sh.CurrentDirectory = dir
sh.Run """" & dir & "\Slot.exe""", 1, False
