# Set-SystemPowerOptions.psm1
# ----------------------------------------------------------------------------
# Configures the power scheme, sleep/hibernate timeouts and the screen saver.
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

Set-StrictMode -Version Latest

$script:ModuleRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Import-Module (Join-Path $script:ModuleRoot 'Common-UiHelpers.psm1') -Force

$script:ScreenSaverPolicyPath = 'HKLM:\SOFTWARE\Policies\Microsoft\Windows\Control Panel\Desktop'
$script:DefaultUserDesktopPath = 'Registry::HKEY_USERS\.DEFAULT\Control Panel\Desktop'

function Invoke-PowerCfg {
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string[]]$Arguments
	)
	$powerCfg = Join-Path $env:SystemRoot 'System32\powercfg.exe'
	& $powerCfg @Arguments | Out-Null
	if ($LASTEXITCODE -ne 0) {
		throw ('powercfg {0} failed (exit code {1}).' -f ($Arguments -join ' '), $LASTEXITCODE)
	}
}

function Set-ScreenSaverValues {
	[CmdletBinding(SupportsShouldProcess = $true)]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Path
	)
	if (-not $PSCmdlet.ShouldProcess($Path, 'Disable screen saver')) { return }
	Confirm-RegistryKey -Path $Path
	New-ItemProperty -LiteralPath $Path -Name 'ScreenSaveActive' -Value '0' -PropertyType String -Force | Out-Null
	New-ItemProperty -LiteralPath $Path -Name 'ScreenSaveTimeOut' -Value '0' -PropertyType String -Force | Out-Null
	New-ItemProperty -LiteralPath $Path -Name 'ScreenSaverIsSecure' -Value '0' -PropertyType String -Force | Out-Null
}

function Invoke-SystemPowerOptionsConfig {
	<#
		.SYNOPSIS
			Sets the power scheme and disables sleep, hibernation and screen saver as requested.

		.PARAMETER PowerScheme
			HighPerformance, Balanced or PowerSaver.

		.PARAMETER DisableSleep
			Disable standby and monitor timeouts (default $true).

		.PARAMETER DisableHibernate
			Disable hibernation (default $true).

		.PARAMETER DisableScreenSaver
			Disable the screen saver by policy (default $true).

		.PARAMETER ApplyToDefaultUser
			Also disable the screen saver for the logon screen (.DEFAULT, default $true).
	#>
	[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'Medium')]
	param(
		[ValidateSet('HighPerformance', 'Balanced', 'PowerSaver')]
		[string]$PowerScheme = 'HighPerformance',

		[bool]$DisableSleep = $true,

		[bool]$DisableHibernate = $true,

		[bool]$DisableScreenSaver = $true,

		[bool]$ApplyToDefaultUser = $true,

		[switch]$Interactive,

		[switch]$Silent,

		[string]$Language = 'de',

		[string]$UiCulturePath
	)

	if (-not $PSBoundParameters.ContainsKey('Interactive')) { $Interactive = $true }
	$showUi = $Interactive -and -not $Silent
	$ui = @{ Language = $Language; UiCulturePath = $UiCulturePath }

	try {
		if ($Interactive) {
			$options = @(
				(Get-UiString -Key 'OptionPowerBalanced' -Default 'Balanced' @ui),
				(Get-UiString -Key 'OptionPowerBalancedNoScreensaver' -Default 'Balanced + screen saver off' @ui),
				(Get-UiString -Key 'OptionPowerHighPerformance' -Default 'High performance' @ui),
				(Get-UiString -Key 'OptionPowerHighPerformanceNoScreensaver' -Default 'High performance + screen saver off' @ui),
				(Get-UiString -Key 'OptionPowerSaver' -Default 'Power saver' @ui),
				(Get-UiString -Key 'OptionPowerSaverNoScreensaver' -Default 'Power saver + screen saver off' @ui)
			)
			$choice = Show-ChoiceDialog -Title (Get-UiString -Key 'DialogPowerOptionsTitle' -Default 'Power options' @ui) -Prompt (Get-UiString -Key 'DialogPowerOptionsPrompt' -Default 'Select a profile:' @ui) -Options $options @ui
			if ($null -eq $choice) { return [pscustomobject]@{ Status = 'Cancelled' } }
			$PowerScheme = @('Balanced', 'Balanced', 'HighPerformance', 'HighPerformance', 'PowerSaver', 'PowerSaver')[$choice]
			$DisableScreenSaver = ($choice % 2 -eq 1)
			$ApplyToDefaultUser = $DisableScreenSaver
		}

		if ($PSCmdlet.ShouldProcess('PowerCfg', "Set power scheme to $PowerScheme")) {
			switch ($PowerScheme) {
				'HighPerformance' { Invoke-PowerCfg -Arguments @('-setactive', 'SCHEME_MIN') }
				'Balanced' { Invoke-PowerCfg -Arguments @('-setactive', 'SCHEME_BALANCED') }
				'PowerSaver' { Invoke-PowerCfg -Arguments @('-setactive', 'SCHEME_MAX') }
			}
			if ($DisableSleep) {
				foreach ($setting in @('monitor-timeout-ac', 'monitor-timeout-dc', 'standby-timeout-ac', 'standby-timeout-dc')) {
					Invoke-PowerCfg -Arguments @('-change', $setting, '0')
				}
			}
			if ($DisableHibernate) {
				Invoke-PowerCfg -Arguments @('-change', 'hibernate-timeout-ac', '0')
				Invoke-PowerCfg -Arguments @('-change', 'hibernate-timeout-dc', '0')
				Invoke-PowerCfg -Arguments @('-hibernate', 'off')
			}
		}
		if ($DisableScreenSaver) {
			Set-ScreenSaverValues -Path $script:ScreenSaverPolicyPath
			if ($ApplyToDefaultUser) {
				Set-ScreenSaverValues -Path $script:DefaultUserDesktopPath
			}
		}

		if ($showUi) { Show-UiMessage -Key 'InfoPowerOptionsApplied' -Default 'The power options have been applied.' @ui | Out-Null }
		return [pscustomobject]@{
			Status              = 'Applied'
			PowerScheme         = $PowerScheme
			SleepDisabled       = $DisableSleep
			HibernateDisabled   = $DisableHibernate
			ScreenSaverDisabled = $DisableScreenSaver
		}
	} catch {
		if ($showUi) {
			Show-UiError -Text $_.Exception.Message @ui
			return [pscustomobject]@{ Status = 'Failed'; Error = $_.Exception.Message }
		}
		throw
	}
}

Export-ModuleMember -Function Invoke-SystemPowerOptionsConfig
