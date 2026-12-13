# Invoke-Tests.ps1 - test runner of MKITS-ThinClient
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

<#
	.SYNOPSIS
		Runs the Pester tests and (if installed) PSScriptAnalyzer.

	.DESCRIPTION
		Requirements: Pester 5 (required) and PSScriptAnalyzer (optional). Windows only
		ships Pester 3.4. If a module is missing, the script offers to install it for the
		current user from the PowerShell Gallery (no administrator rights needed).
		Manual installation:
			Install-Module Pester -MinimumVersion 5.5.0 -Scope CurrentUser -Force -SkipPublisherCheck
			Install-Module PSScriptAnalyzer -Scope CurrentUser -Force

	.PARAMETER SkipAnalyzer
		Runs the Pester tests only.

	.PARAMETER InstallPrerequisites
		Installs missing modules without asking (for unattended runs).

	.EXAMPLE
		UnitTest\Run-AllTests.cmd

	.EXAMPLE
		UnitTest\Run-AllTests.cmd -InstallPrerequisites

	.EXAMPLE
		powershell.exe -NoProfile -ExecutionPolicy Bypass -File .\UnitTest\Invoke-Tests.ps1 -SkipAnalyzer
#>
[CmdletBinding()]
param(
	[switch]$SkipAnalyzer,
	[switch]$InstallPrerequisites
)

Set-StrictMode -Version Latest
$ErrorActionPreference = 'Stop'
$projectRoot = Split-Path -Parent $PSScriptRoot

$pesterMinimumVersion = [version]'5.5.0'

function Get-Pester5Module {
	return Get-Module -ListAvailable -Name Pester |
		Where-Object { $_.Version -ge [version]'5.0.0' } |
		Sort-Object -Property Version -Descending |
		Select-Object -First 1
}

function Test-InteractiveRun {
	# No prompt in automatic runs (CI=1) or without a console.
	if ($env:CI) { return $false }
	if (-not [Environment]::UserInteractive) { return $false }
	try { return -not [Console]::IsInputRedirected } catch { return $false }
}

function Install-TestPrerequisite {
	<#
		.SYNOPSIS
			Installs the missing test modules for the current user from the PowerShell Gallery.
	#>
	param([string[]]$Name)
	# Windows PowerShell 5.1 does not use TLS 1.2 by default; the PowerShell Gallery requires it.
	[System.Net.ServicePointManager]::SecurityProtocol = [System.Net.ServicePointManager]::SecurityProtocol -bor [System.Net.SecurityProtocolType]::Tls12
	$nuGet = Get-PackageProvider -ListAvailable -Name NuGet -ErrorAction SilentlyContinue |
		Where-Object { $_.Version -ge [version]'2.8.5.201' }
	if (-not $nuGet) {
		Write-Output 'Installing the NuGet package provider (current user) ...'
		Install-PackageProvider -Name NuGet -MinimumVersion 2.8.5.201 -Scope CurrentUser -Force | Out-Null
	}
	foreach ($moduleName in $Name) {
		Write-Output ('Installing {0} (current user) ...' -f $moduleName)
		if ($moduleName -eq 'Pester') {
			# -SkipPublisherCheck: the Pester 3.4 shipped with Windows has a different publisher certificate.
			Install-Module -Name Pester -MinimumVersion $pesterMinimumVersion -Scope CurrentUser -Repository PSGallery -Force -SkipPublisherCheck -AllowClobber
		} else {
			Install-Module -Name $moduleName -Scope CurrentUser -Repository PSGallery -Force
		}
	}
}

$missingModules = New-Object System.Collections.Generic.List[string]
if (-not (Get-Pester5Module)) { $missingModules.Add('Pester') }
if (-not $SkipAnalyzer -and -not (Get-Module -ListAvailable -Name PSScriptAnalyzer)) { $missingModules.Add('PSScriptAnalyzer') }

if ($missingModules.Count -gt 0) {
	$install = [bool]$InstallPrerequisites
	if (-not $install -and (Test-InteractiveRun)) {
		Write-Output ''
		Write-Output ('Missing test modules: {0}' -f ($missingModules -join ', '))
		Write-Output '  Pester 5         required (Windows only ships Pester 3.4)'
		Write-Output '  PSScriptAnalyzer optional (static code analysis)'
		$answer = Read-Host 'Install them now for the current user from the PowerShell Gallery? [J/N]'
		$install = $answer -match '^(?i)(j|ja|y|yes)$'
	}
	if ($install) {
		try {
			Install-TestPrerequisite -Name $missingModules.ToArray()
		} catch {
			throw ('Installing the test modules failed (internet access to www.powershellgallery.com needed): {0}' -f $_.Exception.Message)
		}
	}
}

$pester = Get-Pester5Module
if (-not $pester) {
	throw ('Pester 5 is required. Run "UnitTest\Run-AllTests.cmd -InstallPrerequisites" or: Install-Module Pester -MinimumVersion {0} -Scope CurrentUser -Force -SkipPublisherCheck' -f $pesterMinimumVersion)
}
# Pester 3.4 may already be loaded (module auto-loading); load Pester 5 instead.
Get-Module -Name Pester | Remove-Module -Force
Import-Module $pester -Force

$configuration = New-PesterConfiguration
$configuration.Run.Path = $PSScriptRoot
$configuration.Run.Exit = $false
$configuration.Run.PassThru = $true
$configuration.Output.Verbosity = 'Detailed'
$result = Invoke-Pester -Configuration $configuration

$analyzerFailed = $false
if (-not $SkipAnalyzer) {
	if (Get-Module -ListAvailable -Name PSScriptAnalyzer) {
		Import-Module PSScriptAnalyzer
		$findings = @(Invoke-ScriptAnalyzer -Path $projectRoot -Recurse -Settings (Join-Path $projectRoot 'PSScriptAnalyzerSettings.psd1') |
			# The designer file is generated by PowerShell Pro Tools; its handlers are assigned in MainForm.ps1 and used there.
			Where-Object { $_.ScriptName -notlike '*.designer.ps1' } |
			# Backups (_Backup_*) are old copies and not part of the product.
			Where-Object { $_.ScriptPath -notmatch '[\\/]_Backup[^\\/]*[\\/]' } |
			Where-Object { -not ($_.ScriptName -eq 'MainForm.ps1' -and $_.RuleName -eq 'PSUseDeclaredVarsMoreThanAssignments') } |
			# Pester tests: variables set in BeforeAll/BeforeEach are used in other script blocks (It),
			# which the analyzer cannot see.
			Where-Object { -not ($_.ScriptName -like '*.Tests.ps1' -and $_.RuleName -eq 'PSUseDeclaredVarsMoreThanAssignments') })
		if ($findings.Count -gt 0) {
			$findings | Format-Table -AutoSize -Property Severity, RuleName, ScriptName, Line, Message
			$analyzerFailed = @($findings | Where-Object { $_.Severity -eq 'Error' }).Count -gt 0
		} else {
			Write-Output 'PSScriptAnalyzer: no findings.'
		}
	} else {
		Write-Warning 'PSScriptAnalyzer is not installed; static analysis skipped.'
	}
}

if ($result.FailedCount -gt 0 -or $analyzerFailed) { exit 1 }
exit 0
