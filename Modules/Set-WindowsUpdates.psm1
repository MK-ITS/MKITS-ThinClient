# Set-WindowsUpdates.psm1
# ----------------------------------------------------------------------------
# Disables or re-enables Windows Update (policy NoAutoUpdate and services).
# The original start types of the services are backed up before they are
# disabled and restored when they are enabled again.
#
# WaaSMedicSvc (Windows Update Medic Service) is protected by Windows and
# cannot be changed with supported means; it is therefore not touched.
#
# "Controlled" (2.4, recommended): updates stay on, but are installed at night
# (03:00) and Windows does not restart while a user is logged on. Active hours
# 06-23 are also set; Windows 10/11 Home honours the active hours, while some
# Windows Update policies (AUOptions, scheduled time) only apply to Pro/Enterprise.
# Disabling updates leaves the device without security fixes (also for the
# Remote Desktop client) and asks for confirmation.
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

Set-StrictMode -Version Latest

$script:ModuleRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Import-Module (Join-Path $script:ModuleRoot 'Common-UiHelpers.psm1') -Force

$script:PolicyPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\WindowsUpdate\AU'
$script:BackupPath = 'HKLM:\SOFTWARE\MK-ITSolutions\MKITS-ThinClient\ServiceStartBackup'
$script:ServicesRoot = 'HKLM:\SYSTEM\CurrentControlSet\Services'
$script:DefaultServices = @('wuauserv', 'UsoSvc', 'BITS', 'DoSvc')
$script:ActiveHoursPath = 'HKLM:\SOFTWARE\Microsoft\WindowsUpdate\UX\Settings'
$script:ActiveHoursStart = 6
$script:ActiveHoursEnd = 23
# Policy values of "Controlled": 4 = download and install on schedule, every day, 03:00.
$script:ControlledPolicyValues = [ordered]@{
	AUOptions                     = 4
	ScheduledInstallDay           = 0
	ScheduledInstallTime          = 3
	NoAutoRebootWithLoggedOnUsers = 1
}
# List of the policy values set by this module (so only those are removed again).
$script:ControlledMarkerName = 'ControlledPolicyValues'
$script:UpdateActions = @('Controlled', 'DisableAll', 'DisablePolicy', 'DisableServices', 'EnableAll', 'EnablePolicy', 'EnableServices')
# Windows defaults, used when no backup exists.
$script:DefaultStartModes = @{
	wuauserv = 'demand'
	UsoSvc   = 'delayed-auto'
	BITS     = 'demand'
	DoSvc    = 'delayed-auto'
}

function Get-ServiceStartMode {
	<#
		.SYNOPSIS
			Returns the start mode of a service as sc.exe keyword
			(boot, system, auto, delayed-auto, demand, disabled) or $null.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Name
	)
	$keyPath = Join-Path $script:ServicesRoot $Name
	$start = Get-RegistryValue -Path $keyPath -Name 'Start' -Default $null
	if ($null -eq $start) { return $null }
	switch ([int]$start) {
		0 { return 'boot' }
		1 { return 'system' }
		2 {
			if ([int](Get-RegistryValue -Path $keyPath -Name 'DelayedAutostart' -Default 0) -eq 1) { return 'delayed-auto' }
			return 'auto'
		}
		3 { return 'demand' }
		4 { return 'disabled' }
	}
	return $null
}

function Set-ServiceStartMode {
	[CmdletBinding(SupportsShouldProcess = $true)]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Name,

		[Parameter(Mandatory = $true)]
		[ValidateSet('auto', 'delayed-auto', 'demand', 'disabled')]
		[string]$StartMode
	)
	if (-not $PSCmdlet.ShouldProcess($Name, "Set start mode to $StartMode")) { return }
	$scExe = Join-Path $env:SystemRoot 'System32\sc.exe'
	$process = Start-Process -FilePath $scExe -ArgumentList ('config "{0}" start= {1}' -f $Name, $StartMode) -Wait -PassThru -WindowStyle Hidden
	if ($process.ExitCode -ne 0) {
		throw ('sc.exe config {0} failed (exit code {1}).' -f $Name, $process.ExitCode)
	}
}

function Set-WindowsUpdatePolicyState {
	[CmdletBinding(SupportsShouldProcess = $true)]
	param(
		[Parameter(Mandatory = $true)]
		[bool]$Enable
	)
	if (-not $PSCmdlet.ShouldProcess('Windows Update policy', 'Set NoAutoUpdate')) { return }
	if ($Enable) {
		# Remove the value instead of setting 0: other policy values in AU stay untouched.
		if (Test-Path -LiteralPath $script:PolicyPath) {
			Remove-ItemProperty -LiteralPath $script:PolicyPath -Name 'NoAutoUpdate' -ErrorAction SilentlyContinue
		}
		return
	}
	Confirm-RegistryKey -Path $script:PolicyPath
	New-ItemProperty -LiteralPath $script:PolicyPath -Name 'NoAutoUpdate' -Value 1 -PropertyType DWord -Force | Out-Null
}

function Set-WindowsUpdateControlledState {
	<#
		.SYNOPSIS
			-Enable $true: updates on, installation at night without restart while a user is
			logged on, active hours 06-23. -Enable $false: removes the policy values set here.
	#>
	[CmdletBinding(SupportsShouldProcess = $true)]
	param(
		[Parameter(Mandatory = $true)]
		[bool]$Enable
	)
	if (-not $PSCmdlet.ShouldProcess('Windows Update policy', 'Set controlled updates')) { return }
	$markerValue = Get-RegistryValue -Path $script:BackupPath -Name $script:ControlledMarkerName -Default $null
	$setByModule = New-Object System.Collections.Generic.List[string]
	if ($null -ne $markerValue) {
		foreach ($name in @($markerValue)) {
			if (-not [string]::IsNullOrWhiteSpace($name)) { $setByModule.Add([string]$name) }
		}
	}
	if (-not $Enable) {
		if (Test-Path -LiteralPath $script:PolicyPath) {
			foreach ($name in $setByModule) {
				Remove-ItemProperty -LiteralPath $script:PolicyPath -Name $name -ErrorAction SilentlyContinue
			}
		}
		if (Test-Path -LiteralPath $script:BackupPath) {
			Remove-ItemProperty -LiteralPath $script:BackupPath -Name $script:ControlledMarkerName -ErrorAction SilentlyContinue
		}
		return
	}
	Set-WindowsUpdatePolicyState -Enable $true
	Confirm-RegistryKey -Path $script:PolicyPath
	foreach ($name in $script:ControlledPolicyValues.Keys) {
		$current = Get-RegistryValue -Path $script:PolicyPath -Name $name -Default $null
		if ($null -ne $current -and [int]$current -eq $script:ControlledPolicyValues[$name]) { continue }
		New-ItemProperty -LiteralPath $script:PolicyPath -Name $name -Value $script:ControlledPolicyValues[$name] -PropertyType DWord -Force | Out-Null
		if (-not $setByModule.Contains($name)) { $setByModule.Add($name) }
	}
	if ($setByModule.Count -gt 0) {
		Confirm-RegistryKey -Path $script:BackupPath
		New-ItemProperty -LiteralPath $script:BackupPath -Name $script:ControlledMarkerName -Value $setByModule.ToArray() -PropertyType MultiString -Force | Out-Null
	}
	# Active hours: no automatic restart in this time (also on Windows Home).
	Confirm-RegistryKey -Path $script:ActiveHoursPath
	New-ItemProperty -LiteralPath $script:ActiveHoursPath -Name 'ActiveHoursStart' -Value $script:ActiveHoursStart -PropertyType DWord -Force | Out-Null
	New-ItemProperty -LiteralPath $script:ActiveHoursPath -Name 'ActiveHoursEnd' -Value $script:ActiveHoursEnd -PropertyType DWord -Force | Out-Null
	New-ItemProperty -LiteralPath $script:ActiveHoursPath -Name 'SmartActiveHoursState' -Value 0 -PropertyType DWord -Force | Out-Null
}

function Set-WindowsUpdateServiceState {
	<#
		.SYNOPSIS
			Disables (with backup) or restores the given services.
			Returns one result object per service.
	#>
	[CmdletBinding(SupportsShouldProcess = $true)]
	param(
		[Parameter(Mandatory = $true)]
		[bool]$Enable,

		[Parameter(Mandatory = $true)]
		[string[]]$Services
	)
	$results = New-Object System.Collections.Generic.List[object]
	foreach ($service in $Services) {
		try {
			if (-not (Get-Service -Name $service -ErrorAction SilentlyContinue)) {
				$results.Add([pscustomobject]@{ Service = $service; Success = $true; Message = 'not installed' })
				continue
			}
			if ($Enable) {
				$mode = Get-RegistryValue -Path $script:BackupPath -Name $service -Default $null
				if (-not $mode -or $mode -eq 'disabled') {
					$mode = if ($script:DefaultStartModes.ContainsKey($service)) { $script:DefaultStartModes[$service] } else { 'demand' }
				}
				Set-ServiceStartMode -Name $service -StartMode $mode
				if ($mode -eq 'auto' -or $mode -eq 'delayed-auto') {
					Start-Service -Name $service -ErrorAction Stop
				}
				if (Test-Path -LiteralPath $script:BackupPath) {
					Remove-ItemProperty -LiteralPath $script:BackupPath -Name $service -ErrorAction SilentlyContinue
				}
				$results.Add([pscustomobject]@{ Service = $service; Success = $true; Message = $mode })
			} else {
				$current = Get-ServiceStartMode -Name $service
				$existingBackup = Get-RegistryValue -Path $script:BackupPath -Name $service -Default $null
				if (-not $existingBackup -and $current -and $current -ne 'disabled') {
					Confirm-RegistryKey -Path $script:BackupPath
					New-ItemProperty -LiteralPath $script:BackupPath -Name $service -Value $current -PropertyType String -Force | Out-Null
				}
				Stop-Service -Name $service -Force -ErrorAction SilentlyContinue
				Set-ServiceStartMode -Name $service -StartMode 'disabled'
				$results.Add([pscustomobject]@{ Service = $service; Success = $true; Message = 'disabled' })
			}
		} catch {
			$results.Add([pscustomobject]@{ Service = $service; Success = $false; Message = $_.Exception.Message })
		}
	}
	return ,($results.ToArray())
}

function Invoke-WindowsUpdatesDisable {
	<#
		.SYNOPSIS
			Disables or enables Windows Update (policy and/or services).

		.PARAMETER Action
			Controlled (recommended), DisableAll, DisablePolicy, DisableServices, EnableAll,
			EnablePolicy, EnableServices. Required when -Interactive is $false.

		.PARAMETER Services
			Services to change (default: wuauserv, UsoSvc, BITS, DoSvc).
	#>
	[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
	param(
		[ValidateSet('Controlled', 'DisableAll', 'DisablePolicy', 'DisableServices', 'EnableAll', 'EnablePolicy', 'EnableServices')]
		[string]$Action,

		[string[]]$Services = $script:DefaultServices,

		[switch]$Interactive,

		[switch]$Silent,

		[string]$Language = 'de',

		[string]$UiCulturePath
	)

	if (-not $PSBoundParameters.ContainsKey('Interactive')) { $Interactive = $true }
	$showUi = $Interactive -and -not $Silent
	$ui = @{ Language = $Language; UiCulturePath = $UiCulturePath }

	try {
		if ($Interactive -and -not $Action) {
			$options = @(
				(Get-UiString -Key 'OptionUpdatesControlled' -Default 'Controlled updates: install at 3 AM, no restart while a user is logged on (recommended)' @ui),
				(Get-UiString -Key 'OptionUpdatesDisableAll' -Default 'Disable updates (policy + services)' @ui),
				(Get-UiString -Key 'OptionUpdatesPolicyOnly' -Default 'Disable policy only' @ui),
				(Get-UiString -Key 'OptionUpdatesServicesOnly' -Default 'Disable services only' @ui),
				(Get-UiString -Key 'OptionUpdatesEnableAll' -Default 'Enable updates (policy + services)' @ui),
				(Get-UiString -Key 'OptionUpdatesEnablePolicyOnly' -Default 'Enable policy only' @ui),
				(Get-UiString -Key 'OptionUpdatesEnableServicesOnly' -Default 'Enable services only' @ui)
			)
			$choice = Show-ChoiceDialog -Title (Get-UiString -Key 'DialogWindowsUpdatesTitle' -Default 'Windows Updates' @ui) -Prompt (Get-UiString -Key 'DialogWindowsUpdatesPrompt' -Default 'Which setting should be applied?' @ui) -Options $options @ui
			if ($null -eq $choice) { return [pscustomobject]@{ Status = 'Cancelled' } }
			$Action = $script:UpdateActions[$choice]
			if ($Action.StartsWith('Disable')) {
				$answer = Show-UiMessage -Key 'UpdatesDisableWarning' -Default "Without updates the device receives no security fixes, not even for the Remote Desktop client.\n\nDisable updates anyway?" -TitleKey 'DialogWindowsUpdatesTitle' -TitleDefault 'Windows Updates' -Buttons 'YesNo' -Icon 'Warning' @ui
				if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return [pscustomobject]@{ Status = 'Cancelled' } }
			}
		}
		if (-not $Action) {
			throw (Get-UiString -Key 'ErrorMissingWindowsUpdatesNonInteractive' -Default 'Please set the update action explicitly when Interactive is disabled.' @ui)
		}

		$controlled = $Action -eq 'Controlled'
		$enable = $controlled -or $Action.StartsWith('Enable')
		$applyPolicy = $Action -in @('Controlled', 'DisableAll', 'DisablePolicy', 'EnableAll', 'EnablePolicy')
		$applyServices = $Action -in @('Controlled', 'DisableAll', 'DisableServices', 'EnableAll', 'EnableServices')

		$serviceResults = @()
		if ($applyPolicy) {
			Set-WindowsUpdatePolicyState -Enable $enable
			# The schedule of "Controlled" only stays for "Controlled".
			Set-WindowsUpdateControlledState -Enable $controlled
		}
		if ($applyServices) { $serviceResults = Set-WindowsUpdateServiceState -Enable $enable -Services $Services }

		$failed = @($serviceResults | Where-Object { -not $_.Success })
		if ($showUi) {
			$lines = New-Object System.Collections.Generic.List[string]
			if ($applyPolicy) {
				$lines.Add(('{0}: {1}' -f (Get-UiString -Key 'LabelUpdatesPolicy' -Default 'Policy' @ui), (Get-UiString -Key 'UpdatesResultOk' -Default 'OK' @ui)))
			}
			if ($controlled) {
				$lines.Add((Get-UiString -Key 'LabelUpdatesControlled' -Default 'Controlled updates (3 AM, active hours 6-23, no restart while logged on)' @ui))
			}
			foreach ($result in $serviceResults) {
				$state = if ($result.Success) { Get-UiString -Key 'UpdatesResultOk' -Default 'OK' @ui } else { Get-UiString -Key 'UpdatesResultFailed' -Default 'Failed' @ui }
				$lines.Add(('{0}: {1} ({2})' -f $result.Service, $state, $result.Message))
			}
			$icon = if ($failed.Count -gt 0) { 'Warning' } else { 'Information' }
			Show-UiMessage -Key 'InfoUpdatesResult' -Default "Result:\n{0}" -TitleKey 'DialogWindowsUpdatesTitle' -TitleDefault 'Windows Updates' -Icon $icon -FormatArgs @(($lines.ToArray() -join [Environment]::NewLine)) @ui | Out-Null
		}

		return [pscustomobject]@{
			Status          = if ($failed.Count -gt 0) { 'PartiallyApplied' } else { 'Applied' }
			Action          = $Action
			PolicyApplied   = $applyPolicy
			ServicesApplied = $applyServices
			ServiceResults  = $serviceResults
		}
	} catch {
		if ($showUi) {
			Show-UiError -Text $_.Exception.Message @ui
			return [pscustomobject]@{ Status = 'Failed'; Error = $_.Exception.Message }
		}
		throw
	}
}

Export-ModuleMember -Function Invoke-WindowsUpdatesDisable
