# Set-SystemNameAndWorkgroup.psm1
# ----------------------------------------------------------------------------
# Changes the computer name and/or the workgroup.
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

Set-StrictMode -Version Latest

$script:ModuleRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Import-Module (Join-Path $script:ModuleRoot 'Common-UiHelpers.psm1') -Force

function Test-ComputerNameValid {
	<#
		.SYNOPSIS
			NetBIOS-compatible computer name: 1-15 characters, letters, digits and hyphens,
			not only digits, no leading or trailing hyphen.
	#>
	[CmdletBinding()]
	param(
		[AllowEmptyString()]
		[string]$Name
	)
	if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
	if ($Name.Length -gt 15) { return $false }
	if ($Name -notmatch '^[A-Za-z0-9-]+$') { return $false }
	if ($Name -match '^\d+$') { return $false }
	if ($Name.StartsWith('-') -or $Name.EndsWith('-')) { return $false }
	return $true
}

function Test-WorkgroupNameValid {
	[CmdletBinding()]
	param(
		[AllowEmptyString()]
		[string]$Name
	)
	if ([string]::IsNullOrWhiteSpace($Name)) { return $false }
	if ($Name.Length -gt 15) { return $false }
	return ($Name -notmatch '[\\/:*?"<>|;,=+\[\]\x00-\x1f]')
}

function Get-CurrentWorkgroup {
	[CmdletBinding()]
	param()
	$system = Get-CimInstance -ClassName Win32_ComputerSystem
	if ($system.PartOfDomain) { return $null }
	return $system.Workgroup
}

function Open-SystemNameWorkgroupDialog {
	<#
		.SYNOPSIS
			Asks for computer name and workgroup. Returns @{ ComputerName; Workgroup } or $null.
	#>
	[CmdletBinding()]
	param(
		[string]$CurrentWorkgroup,
		[string]$Language = 'de',
		[string]$UiCulturePath
	)
	$dialog = New-UiDialogForm -Title (Get-UiString -Key 'DialogNameWorkgroupTitle' -Default 'PC name/workgroup' -Language $Language -UiCulturePath $UiCulturePath) -Width 420 -Height 180
	try {
		$labelName = New-Object System.Windows.Forms.Label
		$labelName.Text = Get-UiString -Key 'PromptComputerName' -Default 'Computer name:' -Language $Language -UiCulturePath $UiCulturePath
		$labelName.AutoSize = $true
		$labelName.Location = New-Object System.Drawing.Point(20, 15)

		$textName = New-Object System.Windows.Forms.TextBox
		$textName.Width = 380
		$textName.MaxLength = 15
		$textName.Location = New-Object System.Drawing.Point(20, 38)
		$textName.Text = $env:COMPUTERNAME

		$labelWorkgroup = New-Object System.Windows.Forms.Label
		$labelWorkgroup.Text = Get-UiString -Key 'PromptWorkgroup' -Default 'Workgroup:' -Language $Language -UiCulturePath $UiCulturePath
		$labelWorkgroup.AutoSize = $true
		$labelWorkgroup.Location = New-Object System.Drawing.Point(20, 72)

		$textWorkgroup = New-Object System.Windows.Forms.TextBox
		$textWorkgroup.Width = 380
		$textWorkgroup.MaxLength = 15
		$textWorkgroup.Location = New-Object System.Drawing.Point(20, 95)
		$textWorkgroup.Text = $CurrentWorkgroup

		$dialog.Controls.AddRange(@($labelName, $textName, $labelWorkgroup, $textWorkgroup))
		Add-UiDialogButton -Dialog $dialog -Top 135 -Language $Language -UiCulturePath $UiCulturePath

		$result = $dialog.ShowDialog()
		if ($result -ne [System.Windows.Forms.DialogResult]::OK) { return $null }
		return @{
			ComputerName = $textName.Text
			Workgroup    = $textWorkgroup.Text
		}
	} finally {
		$dialog.Dispose()
	}
}

function Invoke-SystemNameAndWorkgroupConfig {
	<#
		.SYNOPSIS
			Sets the computer name and/or workgroup. Interactive by default.

		.PARAMETER ComputerName
			New computer name (non-interactive).

		.PARAMETER Workgroup
			New workgroup (non-interactive).

		.PARAMETER OfferRestart
			Ask for a restart after changes (interactive).

		.PARAMETER RestartIfNeeded
			Restart immediately if changes require it.
	#>
	[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
	param(
		[string]$ComputerName,

		[string]$Workgroup,

		[switch]$Interactive,

		[switch]$OfferRestart,

		[switch]$RestartIfNeeded,

		[switch]$Silent,

		[string]$Language = 'de',

		[string]$UiCulturePath
	)

	if (-not $PSBoundParameters.ContainsKey('Interactive')) { $Interactive = $true }
	$showUi = $Interactive -and -not $Silent
	$ui = @{ Language = $Language; UiCulturePath = $UiCulturePath }

	try {
		$currentName = $env:COMPUTERNAME
		$currentWorkgroup = Get-CurrentWorkgroup

		if ($Interactive) {
			$options = @(
				(Get-UiString -Key 'OptionNameWorkgroupBoth' -Default 'Change PC name and workgroup' @ui),
				(Get-UiString -Key 'OptionNameOnly' -Default 'Change PC name only' @ui),
				(Get-UiString -Key 'OptionWorkgroupOnly' -Default 'Change workgroup only' @ui)
			)
			$choice = Show-ChoiceDialog -Title (Get-UiString -Key 'DialogNameWorkgroupTitle' -Default 'PC name/workgroup' @ui) -Prompt (Get-UiString -Key 'DialogNameWorkgroupPrompt' -Default 'Select the action:' @ui) -Options $options @ui
			if ($null -eq $choice) { return [pscustomobject]@{ Status = 'Cancelled'; RestartRequired = $false } }
			switch ($choice) {
				0 {
					$data = Open-SystemNameWorkgroupDialog -CurrentWorkgroup $currentWorkgroup @ui
					if (-not $data) { return [pscustomobject]@{ Status = 'Cancelled'; RestartRequired = $false } }
					$ComputerName = $data.ComputerName
					$Workgroup = $data.Workgroup
				}
				1 {
					$ComputerName = Show-InputDialog -Title (Get-UiString -Key 'DialogComputerNameTitle' -Default 'Change PC name' @ui) -Prompt (Get-UiString -Key 'PromptComputerName' -Default 'New PC name:' @ui) -DefaultValue $currentName @ui
					if ($null -eq $ComputerName) { return [pscustomobject]@{ Status = 'Cancelled'; RestartRequired = $false } }
					$Workgroup = $null
				}
				2 {
					$Workgroup = Show-InputDialog -Title (Get-UiString -Key 'DialogWorkgroupTitle' -Default 'Change workgroup' @ui) -Prompt (Get-UiString -Key 'PromptWorkgroup' -Default 'New workgroup:' @ui) -DefaultValue $currentWorkgroup @ui
					if ($null -eq $Workgroup) { return [pscustomobject]@{ Status = 'Cancelled'; RestartRequired = $false } }
					$ComputerName = $null
				}
			}
		} elseif ([string]::IsNullOrWhiteSpace($ComputerName) -and [string]::IsNullOrWhiteSpace($Workgroup)) {
			throw (Get-UiString -Key 'ErrorMissingNameOrWorkgroupNonInteractive' -Default 'ComputerName or Workgroup must be provided when Interactive is disabled.' @ui)
		}

		$ComputerName = if ($ComputerName) { $ComputerName.Trim() } else { $null }
		$Workgroup = if ($Workgroup) { $Workgroup.Trim() } else { $null }

		if ($ComputerName -and -not (Test-ComputerNameValid -Name $ComputerName)) {
			if ($showUi) {
				Show-UiMessage -Key 'ErrorInvalidComputerName' -Default 'Invalid PC name.' -TitleKey 'InputTitle' -TitleDefault 'Invalid input' -Icon 'Warning' @ui | Out-Null
				return [pscustomobject]@{ Status = 'InvalidInput'; RestartRequired = $false }
			}
			throw (Get-UiString -Key 'ErrorInvalidComputerName' -Default 'Invalid PC name.' @ui)
		}
		if ($Workgroup -and -not (Test-WorkgroupNameValid -Name $Workgroup)) {
			if ($showUi) {
				Show-UiMessage -Key 'ErrorInvalidWorkgroup' -Default 'Invalid workgroup name.' -TitleKey 'InputTitle' -TitleDefault 'Invalid input' -Icon 'Warning' @ui | Out-Null
				return [pscustomobject]@{ Status = 'InvalidInput'; RestartRequired = $false }
			}
			throw (Get-UiString -Key 'ErrorInvalidWorkgroup' -Default 'Invalid workgroup name.' @ui)
		}

		$renameNeeded = [bool]$ComputerName -and ($ComputerName -ne $currentName)
		$workgroupNeeded = [bool]$Workgroup -and ($Workgroup -ne $currentWorkgroup)

		if (-not $renameNeeded -and -not $workgroupNeeded) {
			if ($showUi) { Show-UiMessage -Key 'InfoNoChangesRequired' -Default 'No changes required.' @ui | Out-Null }
			return [pscustomobject]@{ Status = 'NoChanges'; ComputerName = $currentName; Workgroup = $currentWorkgroup; RestartRequired = $false }
		}

		# Workgroup first: Add-Computer would otherwise refer to the pending new name.
		if ($workgroupNeeded -and $PSCmdlet.ShouldProcess($currentName, "Set workgroup to $Workgroup")) {
			Add-Computer -WorkgroupName $Workgroup -Force -ErrorAction Stop
		}
		if ($renameNeeded -and $PSCmdlet.ShouldProcess($currentName, "Rename computer to $ComputerName")) {
			Rename-Computer -NewName $ComputerName -Force -ErrorAction Stop
		}

		if ($RestartIfNeeded) {
			Restart-Computer -Force
		} elseif ($showUi -or $OfferRestart) {
			if ($showUi) {
				$answer = Show-UiMessage -Key 'InfoChangesAppliedRestartNow' -Default 'Changes applied. Restart now?' -TitleKey 'InfoRestartRequiredTitle' -TitleDefault 'Restart required' -Buttons 'YesNo' -Icon 'Question' @ui
				if ($answer -eq [System.Windows.Forms.DialogResult]::Yes) { Restart-Computer -Force }
			}
		}
		return [pscustomobject]@{
			Status           = 'Applied'
			ComputerName     = if ($renameNeeded) { $ComputerName } else { $currentName }
			Workgroup        = if ($workgroupNeeded) { $Workgroup } else { $currentWorkgroup }
			RenameApplied    = $renameNeeded
			WorkgroupApplied = $workgroupNeeded
			RestartRequired  = $true
		}
	} catch {
		if ($showUi) {
			Show-UiError -Text $_.Exception.Message @ui
			return [pscustomobject]@{ Status = 'Failed'; Error = $_.Exception.Message; RestartRequired = $false }
		}
		throw
	}
}

Export-ModuleMember -Function Invoke-SystemNameAndWorkgroupConfig
