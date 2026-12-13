@echo off
REM Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
REM SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
REM Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
REM (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
REM
REM Runs all unit tests of MKITS-ThinClient: Pester 5 tests in this folder and,
REM if installed, PSScriptAnalyzer (via Invoke-Tests.ps1).
REM
REM Usage:     Run-AllTests.cmd                  (double-click or from a console)
REM            Run-AllTests.cmd -SkipAnalyzer    (arguments are passed to Invoke-Tests.ps1)
REM            Run-AllTests.cmd -InstallPrerequisites   (installs missing test modules without asking)
REM Missing test modules (Pester 5, PSScriptAnalyzer) are offered for installation (current user).
REM Manually:  Install-Module Pester -MinimumVersion 5.5.0 -Scope CurrentUser -Force -SkipPublisherCheck
REM            Install-Module PSScriptAnalyzer -Scope CurrentUser -Force   (optional)
REM Exit code: 0 = all tests passed, otherwise 1.
REM Set CI=1 to suppress the pause at the end when started by double-click.

setlocal
set "ExitCode=1"
set "RunnerPath=%~dp0Invoke-Tests.ps1"

if exist "%RunnerPath%" goto :run
echo Test runner not found: "%RunnerPath%"
goto :end

:run

pushd "%~dp0.."
"%SystemRoot%\System32\WindowsPowerShell\v1.0\powershell.exe" -NoProfile -ExecutionPolicy Bypass -File "%RunnerPath%" %*
set "ExitCode=%ERRORLEVEL%"
popd

echo.
if "%ExitCode%"=="0" (
	echo All tests passed.
) else (
	echo Tests FAILED, exit code %ExitCode%.
)

:end
REM Keep the window open when the file was started by double-click from Explorer.
if defined CI goto :finish
echo %CMDCMDLINE% | findstr /i /c:"%~nx0" >nul && pause

:finish
endlocal & exit /b %ExitCode%
