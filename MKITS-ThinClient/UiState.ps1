# UiState.ps1
# ----------------------------------------------------------------------------
# UI state: language, device info, countdowns, shutdown, cleanup.
#
# Dot-sourced by MKITS-ThinClient.ps1 into the script scope: the functions can
# use the script variables and the controls of MainForm.designer.ps1 (same folder).
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

function Test-DefaultHostConfigured {
	return (-not [string]::IsNullOrWhiteSpace([string]$script:settings['App']['DefaultHost']))
}

function Confirm-FixedIpAvailable {
	<#
		.SYNOPSIS
			"Fixed" needs a saved default address, otherwise the address field would be locked
			without a usable address. Without one: shows a hint, unchecks the option and
			returns $false.
	#>
	if (-not $checkFixedIp.Checked -or (Test-DefaultHostConfigured)) { return $true }
	Write-ActivityLog -Category 'SETTINGS' -Message 'Fixed IP rejected: no default host.'
	Show-AppMessage -Text (Get-UiTextFormatted 'FixedIpNoDefault' @()) -TitleKey 'InputTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
	$checkFixedIp.Checked = $false
	$textBoxDefaultIp.Focus() | Out-Null
	return $false
}

function Update-FixedIpUi {
	# The address field is only locked if there is a default address to lock it to.
	$locked = $checkFixedIp.Checked -and (Test-DefaultHostConfigured)
	$comboBoxIp.Enabled = -not $locked
	if ($locked) {
		$comboBoxIp.BackColor = [System.Drawing.Color]::FromArgb(235, 235, 235)
		$comboBoxIp.Text = [string]$script:settings['App']['DefaultHost']
	} else {
		$comboBoxIp.BackColor = [System.Drawing.Color]::White
	}
}

function Register-TooltipHover {
	<#
		.SYNOPSIS
			Registers a localized tooltip for a control. The texts are (re)applied by Update-Tooltips.
	#>
	param(
		[System.Windows.Forms.Control]$Control,
		[string]$Key,
		[string]$FormatArgument
	)
	if (-not $Control) { return }
	$script:tooltipRegistrations.Add(@{ Control = $Control; Key = $Key; FormatArgument = $FormatArgument })
}

function Update-Tooltips {
	if (-not $script:toolTip) { return }
	foreach ($registration in $script:tooltipRegistrations) {
		$text = Get-UiText $registration.Key
		if (-not [string]::IsNullOrWhiteSpace($registration.FormatArgument)) {
			$text = [string]::Format($text, $registration.FormatArgument)
		}
		$script:toolTip.SetToolTip($registration.Control, $text)
	}
}

function Get-AppTitleText {
	<#
		.SYNOPSIS
			Program name and version, e.g. "MKITS-ThinClient  -  Version 2.5.0.0" (with an en dash).
	#>
	$name = [string]::Format((Get-UiText 'FormTitle'), $script:scriptBaseName)
	$version = [string]::Format((Get-UiText 'LabelVersion'), $script:appVersion)
	return ('{0}  {1}  {2}' -f $name, [char]0x2013, $version)
}

function Set-Language {
	# The version is shown in the title (title bar and taskbar), not in the window.
	$titleText = Get-AppTitleText
	$form.Text = $titleText
	$titleLabel.Text = $titleText
	$tabConnection.Text = Get-UiText 'TabConnection'
	$tabSettings.Text = Get-UiText 'TabSettings'
	$tabInstallation.Text = Get-UiText 'TabInstallation'
	$labelIp.Text = Get-UiText 'LabelIpInput'
	if (-not $script:connectionStatusActive) {
		$labelConnectionHint.Text = Get-UiText 'LabelConnectionHint'
	}
	$buttonConnect.Text = Get-UiText 'ButtonConnect'
	$buttonShutdown.Text = Get-UiText 'ButtonShutdown'
	$buttonCancelShutdown.Text = Get-UiText 'ButtonCancelShutdown'
	$buttonRestart.Text = Get-UiText 'ButtonRestart'
	$buttonClose.Text = Get-UiText 'ButtonClose'
	$buttonLockAdmin.Text = Get-UiText 'ButtonLockAdmin'
	$checkFullscreen.Text = Get-UiText 'CheckFullscreen'
	$checkAdmin.Text = Get-UiText 'CheckAdmin'
	$checkMultiMon.Text = Get-UiText 'CheckMultiMon'
	$checkSpan.Text = Get-UiText 'CheckSpan'
	$checkPromptCreds.Text = Get-UiText 'CheckPromptCreds'
	$checkPublicMode.Text = Get-UiText 'CheckPublicMode'
	$checkRestrictedAdmin.Text = Get-UiText 'CheckRestrictedAdmin'
	$labelResolution.Text = Get-UiText 'LabelResolution'
	$checkClipboard.Text = Get-UiText 'CheckClipboard'
	$checkPrinters.Text = Get-UiText 'CheckPrinters'
	$checkCertIgnore.Text = Get-UiText 'CheckCertIgnore'
	$checkAudioPlayback.Text = Get-UiText 'CheckAudioPlayback'
	$checkMicrophone.Text = Get-UiText 'CheckMicrophone'
	$checkCamera.Text = Get-UiText 'CheckCamera'
	$checkSmartCards.Text = Get-UiText 'CheckSmartCards'
	$checkWebAuthn.Text = Get-UiText 'CheckWebAuthn'
	$checkDebugLog.Text = Get-UiText 'CheckDebugLog'
	$buttonOpenLogFolder.Text = Get-UiText 'ButtonOpenLogFolder'
	$buttonOpenDebugLog.Text = Get-UiText 'ButtonOpenDebugLog'
	$labelDefaultIp.Text = Get-UiText 'LabelDefaultIp'
	$buttonApplyDefaultIp.Text = Get-UiText 'ButtonApplyDefaultIp'
	$checkFixedIp.Text = Get-UiText 'CheckFixedIp'
	$labelLanguage.Text = Get-UiText 'LabelLanguage'
	$buttonApplyLanguage.Text = Get-UiText 'ButtonApplyLanguage'
	$labelAutoConnectSeconds.Text = Get-UiText 'LabelAutoConnectSeconds'
	$labelShutdownSeconds.Text = Get-UiText 'LabelShutdownSeconds'
	$groupProgram.Text = Get-UiText 'GroupProgram'
	$groupRdp.Text = Get-UiText 'GroupRdp'
	$groupInstallation.Text = Get-UiText 'GroupInstallation'
	$groupOverride.Text = Get-UiText 'GroupOverride'
	$buttonInstallAutoLogin.Text = Get-UiText 'ButtonInstallAutoLogin'
	$buttonInstallAutoStart.Text = Get-UiText 'ButtonInstallAutoStart'
	$buttonInstallPcNameWorkgroup.Text = Get-UiText 'ButtonInstallPcNameWorkgroup'
	$buttonInstallPowerOptions.Text = Get-UiText 'ButtonInstallPowerOptions'
	$buttonInstallWindowsUpdates.Text = Get-UiText 'ButtonInstallWindowsUpdates'
	$buttonLaunchExplorer.Text = Get-UiText 'ButtonLaunchExplorer'
	$buttonOpenControlPanel.Text = Get-UiText 'ButtonOpenControlPanel'
	$buttonSetAdminPin.Text = Get-UiText 'ButtonSetAdminPin'
	Update-Tooltips

	$wasInitializing = $script:isInitializing
	$script:isInitializing = $true
	try {
		$selectedResolutionIndex = $comboResolution.SelectedIndex
		$comboResolution.Items.Clear()
		$comboResolution.Items.AddRange(@((Get-UiText 'ComboAuto')) + $script:resolutionOptions)
		$comboResolution.SelectedIndex = if ($selectedResolutionIndex -ge 0 -and $selectedResolutionIndex -lt $comboResolution.Items.Count) { $selectedResolutionIndex } else { 0 }
	} finally {
		$script:isInitializing = $wasInitializing
	}
	Update-DeviceInfoLabels
	Update-DateTimeLabel
}

function Update-DateTimeLabel {
	$labelDateTime.Text = (Get-Date).ToString((Get-UiText 'DateTimeFormat'))
}

function Get-PrimaryIPv4Address {
	<#
		.SYNOPSIS
			IPv4 address of the active network adapter (adapters with a default gateway first).
			Uses .NET instead of Get-NetIPConfiguration (CIM), which takes up to seconds.
	#>
	$withGateway = $null
	$withoutGateway = $null
	foreach ($adapter in [System.Net.NetworkInformation.NetworkInterface]::GetAllNetworkInterfaces()) {
		if ($adapter.OperationalStatus -ne [System.Net.NetworkInformation.OperationalStatus]::Up) { continue }
		if ($adapter.NetworkInterfaceType -eq [System.Net.NetworkInformation.NetworkInterfaceType]::Loopback -or
			$adapter.NetworkInterfaceType -eq [System.Net.NetworkInformation.NetworkInterfaceType]::Tunnel) { continue }
		$properties = $adapter.GetIPProperties()
		$hasGateway = $false
		foreach ($gateway in $properties.GatewayAddresses) {
			if ($gateway.Address.AddressFamily -eq [System.Net.Sockets.AddressFamily]::InterNetwork -and $gateway.Address.ToString() -ne '0.0.0.0') { $hasGateway = $true }
		}
		foreach ($unicast in $properties.UnicastAddresses) {
			if ($unicast.Address.AddressFamily -ne [System.Net.Sockets.AddressFamily]::InterNetwork) { continue }
			$address = $unicast.Address.ToString()
			if ($address.StartsWith('169.254.')) { continue }
			if ($hasGateway -and -not $withGateway) { $withGateway = $address }
			if (-not $withoutGateway) { $withoutGateway = $address }
		}
	}
	if ($withGateway) { return $withGateway }
	return $withoutGateway
}

function Update-DeviceInfo {
	<#
		.SYNOPSIS
			Reads the IP address (at start and after a network change, see the clock timer).
	#>
	try {
		$script:deviceIp = Get-PrimaryIPv4Address
	} catch {
		$script:deviceIp = $null
	}
	Update-DeviceInfoLabels
	if (-not $script:startupLogged -and $script:debugLogEnabled) {
		$script:startupLogged = $true
		$ipValue = if ($script:deviceIp) { $script:deviceIp } else { '-' }
		Write-ActivityLog -Category 'APP' -Message ("Startup system info: Version={0}; PC={1}; IP={2}; User={3}; OS={4}; PS={5}" -f $script:appVersion, $env:COMPUTERNAME, $ipValue, $env:USERNAME, [Environment]::OSVersion.VersionString, $PSVersionTable.PSVersion)
	}
}

function Update-DeviceInfoLabels {
	$labelDeviceName.Text = [string]::Format((Get-UiText 'LabelPcName'), $env:COMPUTERNAME)
	$ipValue = if ($script:deviceIp) { $script:deviceIp } else { '-' }
	$labelDeviceIp.Text = [string]::Format((Get-UiText 'LabelPcIp'), $ipValue)
}

function Set-ConnectionStatus {
	<#
		.SYNOPSIS
			Shows a status text below the address field (instead of the input hint).
	#>
	param(
		[string]$Text,
		[switch]$Warning
	)
	$script:connectionStatusActive = $true
	$labelConnectionHint.Text = $Text
	$labelConnectionHint.ForeColor = if ($Warning) { $script:connectionWarningColor } else { $script:connectionHintColor }
	$labelConnectionHint.Refresh()
}

function Reset-ConnectionStatus {
	$script:connectionStatusActive = $false
	$labelConnectionHint.Text = Get-UiText 'LabelConnectionHint'
	$labelConnectionHint.ForeColor = $script:connectionHintColor
}

function Show-MainWindow {
	<#
		.SYNOPSIS
			Brings the kiosk window back to the front (after the RDP session).
	#>
	if (-not $form -or $form.IsDisposed) { return }
	$form.TopMost = $true
	$form.BringToFront()
	$form.Activate()
}

function Get-IdleSeconds {
	# Seconds since the last keyboard/mouse input (own function, so tests can replace it).
	return [MkitsRuntime]::GetIdleSeconds()
}

function Test-AdminIdleLock {
	<#
		.SYNOPSIS
			Locks the admin area after $script:adminIdleLockSeconds without keyboard/mouse input.
	#>
	if (-not $script:adminUnlocked) { return }
	if ((Get-IdleSeconds) -lt $script:adminIdleLockSeconds) { return }
	Write-ActivityLog -Category 'SECURITY' -Message ("Admin area locked after {0}s without input." -f $script:adminIdleLockSeconds) -Force
	Hide-AdminTabs
}

function Set-ShutdownUiState {
	param([bool]$isCountdown)
	$buttonCancelShutdown.Visible = $isCountdown
	$buttonRestart.Visible = -not $isCountdown
}

function Stop-AutoConnectCountdown {
	if ($script:autoConnectTimer -and $script:autoConnectTimer.Enabled) {
		$script:autoConnectTimer.Stop()
		$buttonConnect.Text = (Get-UiText 'ButtonConnect')
	}
	$wasWaiting = $script:autoConnectIsRetry -or $script:reachabilityTask
	Stop-ServerReachabilityCheck
	$script:autoConnectIsRetry = $false
	if ($wasWaiting) { Reset-ConnectionStatus }
}

function Stop-ShutdownCountdown {
	if ($script:shutdownTimer -and $script:shutdownTimer.Enabled) {
		$script:shutdownTimer.Stop()
		$buttonShutdown.Text = (Get-UiText 'ButtonShutdown')
		Set-ShutdownUiState $false
	}
}

function Invoke-SystemShutdown {
	param([switch]$Restart)
	$arguments = if ($Restart) { $script:shutdownArgsRestart } else { $script:shutdownArgsPowerOff }
	Write-ActivityLog -Category 'SHUTDOWN' -Message ("Executing shutdown.exe {0}" -f ($arguments -join ' ')) -Force
	# The form must not block the session end (see FormClosing).
	$script:allowClose = $true
	Start-Process -FilePath $script:exeShutdown -ArgumentList $arguments -WindowStyle Hidden
}

function Start-ShutdownCountdown {
	<#
		.SYNOPSIS
			Starts the shutdown countdown. Without -Manual (automatic after a session)
			it only runs if a connection was attempted and ShutdownSeconds is not 0
			(0 = no automatic shutdown). A confirmed manual shutdown with 0 shuts down at once.
	#>
	param([switch]$Manual)
	if (-not $Manual -and -not $script:rdpAttempted) { return }
	$script:shutdownRemaining = [int]$numericShutdownDelay.Value
	if ($script:shutdownRemaining -le 0) {
		if (-not $Manual) { return }
		try {
			Invoke-SystemShutdown
		} catch {
			Write-ActivityLog -Category 'SHUTDOWN' -Message ("Shutdown failed: {0}" -f $_.Exception.Message) -Force
		}
		return
	}
	Write-ActivityLog -Category 'SHUTDOWN' -Message "Shutdown countdown started: $($script:shutdownRemaining)s"
	Set-ShutdownUiState $true
	$buttonShutdown.Text = "$(Get-UiText 'ButtonShutdown') ($script:shutdownRemaining)"
	$script:shutdownTimer.Start()
}

function Start-AutoConnectCountdown {
	<#
		.SYNOPSIS
			Starts the auto-connect countdown. -Retry: new attempt after the server was not
			reachable (fixed interval, status text with the remaining seconds).
	#>
	param([switch]$Retry)
	if (-not $script:autoConnectTimer) { return }
	$script:autoConnectTimer.Stop()
	$script:autoConnectIsRetry = [bool]$Retry
	$script:remainingSeconds = if ($Retry) { $script:autoConnectRetrySeconds } else { [int]$numericAutoConnect.Value }
	if ($script:remainingSeconds -le 0) {
		$buttonConnect.Text = (Get-UiText 'ButtonConnect')
		return
	}
	$targetInfo = Resolve-ValidatedRdpTarget -Target $comboBoxIp.Text
	if (-not $targetInfo) {
		Write-ActivityLog -Category 'CONNECT' -Message 'Auto-connect skipped: no valid server address.'
		return
	}
	Write-ActivityLog -Category 'CONNECT' -Message "Auto-connect countdown started: $($script:remainingSeconds)s"
	Update-AutoConnectCountdownText
	$script:autoConnectTimer.Start()
}

function Update-AutoConnectCountdownText {
	$buttonConnect.Text = "$(Get-UiText 'ButtonConnect') ($script:remainingSeconds)"
	if ($script:autoConnectIsRetry) {
		Set-ConnectionStatus -Text (Get-UiTextFormatted 'StatusServerUnreachable' @($comboBoxIp.Text, $script:remainingSeconds)) -Warning
	}
}

function Close-AppResources {
	# Write a change that is still waiting for the delayed save.
	Complete-PendingSettingsSave
	Stop-ServerReachabilityCheck
	foreach ($timerName in @('autoConnectTimer', 'shutdownTimer', 'reachabilityTimer', 'saveDebounceTimer', 'timerClock', 'controlPanelTimer')) {
		$timer = Get-Variable -Name $timerName -Scope Script -ValueOnly -ErrorAction SilentlyContinue
		if ($timer) {
			try {
				$timer.Stop()
				$timer.Dispose()
			} catch {
				Write-ActivityLog -Category 'APP' -Message ("Disposing timer {0} failed." -f $timerName)
			}
			Set-Variable -Name $timerName -Scope Script -Value $null
		}
	}
	$tip = Get-Variable -Name 'toolTip' -Scope Script -ValueOnly -ErrorAction SilentlyContinue
	if ($tip) {
		$tip.Dispose()
		$script:toolTip = $null
	}
	# While mstsc is still running it would overwrite the restored Default.rdp when it
	# ends; in that case the original is restored on the next start instead.
	$mstscRunning = $false
	if ($script:rdpProcessId) {
		$mstscRunning = [bool](Get-Process -Id $script:rdpProcessId -ErrorAction SilentlyContinue)
	}
	if (-not $mstscRunning) {
		Restore-AppRdpDefaultFile
	}
	Restore-RdpClientAuthOverride
}
