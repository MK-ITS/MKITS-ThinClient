# Logging.ps1
# ----------------------------------------------------------------------------
# Debug/activity log in %TEMP% with rotation.
#
# Dot-sourced by MKITS-ThinClient.ps1 into the script scope: the functions can
# use the script variables and the controls of MainForm.designer.ps1 (same folder).
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

function Get-AppLogPath {
	return Join-Path $env:TEMP ($script:debugLogFilePattern -f $script:scriptBaseName)
}

function Invoke-AppLogRotation {
	try {
		$logPath = Get-AppLogPath
		if (-not (Test-Path -LiteralPath $logPath)) { return }
		$item = Get-Item -LiteralPath $logPath -ErrorAction SilentlyContinue
		if (-not $item -or $item.Length -lt $script:debugLogMaxSizeBytes) { return }
		$archivePath = '{0}.{1}.bak' -f $logPath, (Get-Date -Format 'yyyyMMdd_HHmmss')
		Move-Item -LiteralPath $logPath -Destination $archivePath -Force -ErrorAction SilentlyContinue
		$archiveFilter = '{0}.*.bak' -f (Split-Path -Leaf $logPath)
		Get-ChildItem -Path (Split-Path -Parent $logPath) -Filter $archiveFilter -File -ErrorAction SilentlyContinue |
			Sort-Object -Property Name -Descending |
			Select-Object -Skip $script:debugLogMaxArchives |
			Remove-Item -Force -ErrorAction SilentlyContinue
	} catch {
		return
	}
}

function Write-AppDebugLog {
	param(
		[string[]]$Lines,
		[string]$Category = 'APP',
		[switch]$Force
	)
	if (-not $script:debugLogEnabled -and -not $Force) { return }
	try {
		Invoke-AppLogRotation
		$logPath = Get-AppLogPath
		$timestamp = (Get-Date).ToString('yyyy-MM-dd HH:mm:ss')
		$payload = New-Object System.Collections.Generic.List[string]
		foreach ($line in $Lines) {
			$payload.Add(('[{0}] {1} {2}' -f $timestamp, $Category, $line))
		}
		Add-Content -LiteralPath $logPath -Value ($payload -join [Environment]::NewLine) -Encoding UTF8
	} catch {
		return
	}
}

function Write-ActivityLog {
	param(
		[string]$Message,
		[string]$Category = 'APP',
		[switch]$Force
	)
	if ([string]::IsNullOrWhiteSpace($Message)) { return }
	$singleLine = ($Message -replace '[\r\n]+', ' ' -replace '\s{2,}', ' ').Trim()
	Write-AppDebugLog -Lines @($singleLine) -Category $Category -Force:$Force
}
