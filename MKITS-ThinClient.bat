@echo off
REM Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
REM SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
REM Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
REM (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
REM
REM Starts MKITS-ThinClient.ps1 (same name as this file) with Windows PowerShell.
REM -STA is required for Windows Forms; -ExecutionPolicy Bypass only applies to this process.

setlocal
pushd "%~dp0"

set "ScriptPath=%~dpn0.ps1"
if not exist "%ScriptPath%" (
	echo Script not found: "%ScriptPath%"
	popd
	exit /b 1
)

"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -STA -ExecutionPolicy Bypass -File "%ScriptPath%"
set "ExitCode=%ERRORLEVEL%"

popd
endlocal & exit /b %ExitCode%
