# MainForm.ps1
# ----------------------------------------------------------------------------
# Code-behind of the main window (event handlers and runtime setup).
#
# Layout: MainForm.designer.ps1 (same folder) - edit it with the Windows Forms designer of
# PowerShell Pro Tools: open THIS file in VS Code and run
# "PowerShell Pro Tools: Show Windows Forms Designer".
# Event handlers are script block variables named $<control>_<Event>; the designer
# inserts new, empty handlers at the top of this file.
#
# Dot-sourced by MKITS-ThinClient.ps1: runs in the script scope, so the controls
# created by the designer file are script variables ($buttonConnect, ...).
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

#region Event handlers

$form_FormClosing = {
	$closeReason = $_.CloseReason
	$systemClose = $closeReason -eq [System.Windows.Forms.CloseReason]::WindowsShutDown -or $closeReason -eq [System.Windows.Forms.CloseReason]::TaskManagerClosing
	if (-not $script:allowClose -and -not $systemClose) {
		$_.Cancel = $true
		return
	}
	Write-ActivityLog -Category 'APP' -Message ("Application closing ({0})." -f $closeReason)
	Close-AppResources
}

$buttonHelp_Click = {
	Show-HelpDialog
}

$titleBar_MouseDown = {
	if ($_.Button -eq [System.Windows.Forms.MouseButtons]::Left) {
		[NativeMethods]::ReleaseCapture() | Out-Null
		[NativeMethods]::SendMessage($form.Handle, $script:WM_NCLBUTTONDOWN, $script:HTCAPTION, 0) | Out-Null
	}
}

$comboBoxIp_TextChanged = {
	if (-not $script:isInitializing) { Stop-AutoConnectCountdown }
}

$comboBoxIp_KeyDown = {
	if ($_.KeyCode -eq [System.Windows.Forms.Keys]::Enter) {
		$_.SuppressKeyPress = $true
		$buttonConnect.PerformClick()
	}
}

$form_KeyDown = {
	$cancelRequested = $false
	if ($_.KeyCode -eq [System.Windows.Forms.Keys]::F1 -and -not $_.Control) {
		$_.SuppressKeyPress = $true
		Show-HelpDialog
		return
	} elseif ($_.KeyCode -eq [System.Windows.Forms.Keys]::Escape) {
		$cancelRequested = $true
	} elseif ($_.KeyCode -eq [System.Windows.Forms.Keys]::F2 -and $_.Control) {
		$_.SuppressKeyPress = $true
		$cancelRequested = $true
		Stop-AutoConnectCountdown
		Show-AdminTab -Tab $tabSettings
	} elseif ($_.KeyCode -eq [System.Windows.Forms.Keys]::F3 -and $_.Control) {
		$_.SuppressKeyPress = $true
		$cancelRequested = $true
		Stop-AutoConnectCountdown
		Show-AdminTab -Tab $tabInstallation
	} elseif ($_.KeyCode -eq [System.Windows.Forms.Keys]::F1 -and $_.Control) {
		$_.SuppressKeyPress = $true
		$cancelRequested = $true
		Hide-AdminTabs
	}
	if ($cancelRequested) {
		Stop-AutoConnectCountdown
		Stop-ShutdownCountdown
	}
}

$buttonConnect_Click = {
	Stop-AutoConnectCountdown
	Stop-ShutdownCountdown
	Write-ActivityLog -Category 'CONNECT' -Message 'Connect button clicked.'
	Invoke-Connect
}

$buttonApplyDefaultIp_Click = {
	$defaultHostText = $textBoxDefaultIp.Text.Trim()
	if ($defaultHostText -eq '') {
		$script:settings['App']['DefaultHost'] = ''
		Write-ActivityLog -Category 'SETTINGS' -Message 'Default host cleared.'
		# Without a default address there is nothing left to lock the address field to.
		$checkFixedIp.Checked = $false
		Set-HostListToCombo -SelectedText $comboBoxIp.Text
		Save-SettingsFile
		return
	}
	$targetInfo = Resolve-ValidatedRdpTarget -Target $defaultHostText
	if (-not $targetInfo) {
		Write-ActivityLog -Category 'SETTINGS' -Message "Invalid default host entered: $defaultHostText"
		Show-AppMessage -Text (Get-UiText 'InvalidDefaultIp') -TitleKey 'InputTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
		$textBoxDefaultIp.Focus() | Out-Null
		return
	}
	$textBoxDefaultIp.Text = $targetInfo.Input
	$script:settings['App']['DefaultHost'] = $targetInfo.Input
	Set-HostListToCombo -SelectedText $targetInfo.Input
	Write-ActivityLog -Category 'SETTINGS' -Message ("Default host applied: {0}" -f $targetInfo.Input)
	Save-SettingsFile
}

$buttonClose_Click = {
	$script:allowClose = $true
	Write-ActivityLog -Category 'APP' -Message 'Close button clicked.'
	$form.Close()
}

$buttonLockAdmin_Click = {
	Write-ActivityLog -Category 'SECURITY' -Message 'Admin area locked (button).'
	Hide-AdminTabs
}

$buttonCancelShutdown_Click = {
	if ($script:shutdownTimer -and $script:shutdownTimer.Enabled) {
		Stop-ShutdownCountdown
		Write-ActivityLog -Category 'SHUTDOWN' -Message 'Shutdown cancelled.'
	}
}

$buttonApplyLanguage_Click = {
	$languageCode = Get-LanguageCodeFromIndex -Index $comboLanguage.SelectedIndex
	$script:currentLanguage = if ($script:uiStrings.ContainsKey($languageCode)) { $languageCode } else { 'en' }
	Write-ActivityLog -Category 'SETTINGS' -Message "Language applied: $($script:currentLanguage)"
	Set-Language
	if ($script:autoConnectTimer -and $script:autoConnectTimer.Enabled) {
		Update-AutoConnectCountdownText
	}
	if ($script:shutdownTimer -and $script:shutdownTimer.Enabled) {
		$buttonShutdown.Text = "$(Get-UiText 'ButtonShutdown') ($script:shutdownRemaining)"
	}
	Save-SettingsFile
}

$buttonInstallPcNameWorkgroup_Click = {
	Invoke-InstallModuleAction -ModuleName 'Set-SystemNameAndWorkgroup.psm1' -FunctionName 'Invoke-SystemNameAndWorkgroupConfig' -Parameters @{
		Interactive   = $true
		Language      = $script:currentLanguage
		UiCulturePath = $script:uiCulturePath
	}
}

$buttonInstallPowerOptions_Click = {
	Invoke-InstallModuleAction -ModuleName 'Set-SystemPowerOptions.psm1' -FunctionName 'Invoke-SystemPowerOptionsConfig' -Parameters @{
		Interactive   = $true
		Language      = $script:currentLanguage
		UiCulturePath = $script:uiCulturePath
	}
}

$buttonInstallWindowsUpdates_Click = {
	Invoke-InstallModuleAction -ModuleName 'Set-WindowsUpdates.psm1' -FunctionName 'Invoke-WindowsUpdatesDisable' -Parameters @{
		Interactive   = $true
		Language      = $script:currentLanguage
		UiCulturePath = $script:uiCulturePath
	}
}

$buttonInstallAutoLogin_Click = {
	Invoke-InstallModuleAction -ModuleName 'Set-WindowsAutoLogon.psm1' -FunctionName 'Invoke-WindowsAutoLogonConfig' -Parameters @{
		Interactive               = $true
		Language                  = $script:currentLanguage
		UiCulturePath             = $script:uiCulturePath
		DefaultUserName           = [string]$script:settings['Installation']['AutoLogonUserName']
		PromptCreateUserIfMissing = $true
	}
}

$buttonInstallAutoStart_Click = {
	Invoke-InstallModuleAction -ModuleName 'Set-WindowsAutostartAndKioskMode.psm1' -FunctionName 'Invoke-AutostartAndKioskMode' -Parameters @{
		Interactive   = $true
		ScriptPath    = $script:entryScriptPath
		Language      = $script:currentLanguage
		UiCulturePath = $script:uiCulturePath
		DisplayName   = $script:scriptBaseName
	}
}

$buttonSetAdminPin_Click = {
	Set-AdminPinInteractive | Out-Null
}

$buttonLaunchExplorer_Click = {
	$hadForm = $script:form -and -not $script:form.IsDisposed
	if ($hadForm) { $script:form.TopMost = $false }
	Write-ActivityLog -Category 'INSTALL' -Message 'Launch Explorer requested.'
	try {
		$explorer = Join-Path $env:SystemRoot 'explorer.exe'
		if (-not (Get-Process -Name explorer -ErrorAction SilentlyContinue)) {
			Start-Process -FilePath $explorer -ErrorAction Stop | Out-Null
		}
	} catch {
		Show-AppMessage -Text $_.Exception.Message -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
	} finally {
		if ($hadForm -and -not $script:form.IsDisposed) { $script:form.TopMost = $true }
	}
}

$buttonOpenControlPanel_Click = {
	$hadForm = $script:form -and -not $script:form.IsDisposed
	if ($hadForm) { $script:form.TopMost = $false }
	Write-ActivityLog -Category 'INSTALL' -Message 'Open Control Panel requested.'
	try {
		if ($script:controlPanelTimer) {
			$script:controlPanelTimer.Stop()
			$script:controlPanelTimer.Dispose()
			$script:controlPanelTimer = $null
		}
		$script:controlPanelSeen = $false
		$script:controlPanelStartedAt = Get-Date
		$script:controlPanelOwner = if ($hadForm) { $script:form } else { $null }
		# control.exe ends at once and hands over to another process, so the window can
		# only be found by its title (no Exited event to wait for).
		$script:controlPanelTimer = New-Object System.Windows.Forms.Timer
		$script:controlPanelTimer.Interval = $script:controlPanelPollMs
		$script:controlPanelTimer.Add_Tick({
			$open = Test-ControlPanelWindowOpen
			if ($open) {
				$script:controlPanelSeen = $true
				return
			}
			$elapsed = (Get-Date) - $script:controlPanelStartedAt
			if ($script:controlPanelSeen -or $elapsed.TotalSeconds -ge $script:controlPanelTimeoutSeconds) {
				$script:controlPanelTimer.Stop()
				$script:controlPanelTimer.Dispose()
				$script:controlPanelTimer = $null
				if ($script:controlPanelOwner -and -not $script:controlPanelOwner.IsDisposed) {
					$script:controlPanelOwner.TopMost = $true
				}
			}
		})
		$script:controlPanelTimer.Start()
		Start-Process -FilePath $script:exeControlPanel -ErrorAction Stop | Out-Null
	} catch {
		Show-AppMessage -Text $_.Exception.Message -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
	} finally {
		if ($hadForm -and -not $script:form.IsDisposed -and -not $script:controlPanelTimer) {
			$script:form.TopMost = $true
		}
	}
}

$settingControl_Changed = {
	Save-SettingsFileIfReady
}

$numericShutdownDelay_ValueChanged = {
	# Allowed: 0 (no automatic shutdown) or at least 5 seconds. The arrows jump over 1-4.
	$value = [int]$numericShutdownDelay.Value
	$minimum = Get-ThinClientShutdownMinimum
	if ($value -gt 0 -and $value -lt $minimum) {
		# Setting Value raises this event again with an allowed value.
		$numericShutdownDelay.Value = if ($script:lastShutdownDelayValue -ge $minimum) { 0 } else { $minimum }
		return
	}
	$script:lastShutdownDelayValue = $value
	Save-SettingsFileIfReady
}

$checkAdmin_CheckedChanged = {
	if ($script:isInitializing) { return }
	if ($checkAdmin.Checked) {
		$result = Show-AppMessage -Text (Get-UiText 'WarnAdmin') -TitleKey 'ConfirmTitle' -Buttons ([System.Windows.Forms.MessageBoxButtons]::YesNo) -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
		if ($result -ne [System.Windows.Forms.DialogResult]::Yes) {
			$checkAdmin.Checked = $false
			return
		}
	}
	Write-ActivityLog -Category 'SETTINGS' -Message "Admin mode set: $($checkAdmin.Checked)"
	Save-SettingsFileIfReady
}

$checkMultiMon_CheckedChanged = {
	if ($script:isInitializing) { return }
	if ($script:isSyncingMonitorOptions) { return }
	$script:isSyncingMonitorOptions = $true
	if ($checkMultiMon.Checked -and $checkSpan.Checked) {
		$checkSpan.Checked = $false
	}
	$script:isSyncingMonitorOptions = $false
	Write-ActivityLog -Category 'SETTINGS' -Message "Multi-monitor set: $($checkMultiMon.Checked)"
	Save-SettingsFileIfReady
}

$checkSpan_CheckedChanged = {
	if ($script:isInitializing) { return }
	if ($script:isSyncingMonitorOptions) { return }
	$script:isSyncingMonitorOptions = $true
	if ($checkSpan.Checked -and $checkMultiMon.Checked) {
		$checkMultiMon.Checked = $false
	}
	$script:isSyncingMonitorOptions = $false
	Write-ActivityLog -Category 'SETTINGS' -Message "Span monitors set: $($checkSpan.Checked)"
	Save-SettingsFileIfReady
}

$checkRestrictedAdmin_CheckedChanged = {
	if ($script:isInitializing) { return }
	if ($checkRestrictedAdmin.Checked) {
		$result = Show-AppMessage -Text (Get-UiText 'WarnRestrictedAdmin') -TitleKey 'ConfirmTitle' -Buttons ([System.Windows.Forms.MessageBoxButtons]::YesNo) -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
		if ($result -ne [System.Windows.Forms.DialogResult]::Yes) {
			$checkRestrictedAdmin.Checked = $false
			return
		}
	}
	Write-ActivityLog -Category 'SETTINGS' -Message "Restricted admin set: $($checkRestrictedAdmin.Checked)"
	Save-SettingsFileIfReady
}

$checkCertIgnore_CheckedChanged = {
	if ($script:isInitializing) { return }
	if ($checkCertIgnore.Checked) {
		$result = Show-AppMessage -Text (Get-UiText 'WarnCertIgnore') -TitleKey 'ConfirmTitle' -Buttons ([System.Windows.Forms.MessageBoxButtons]::YesNo) -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
		if ($result -ne [System.Windows.Forms.DialogResult]::Yes) {
			$checkCertIgnore.Checked = $false
			return
		}
	} else {
		# Switched off: the stored certificates (trust on first use) are no longer needed.
		Clear-CertificatePins
	}
	Write-ActivityLog -Category 'SETTINGS' -Message "Cert ignore set: $($checkCertIgnore.Checked)"
	Save-SettingsFileIfReady
}

$checkDebugLog_CheckedChanged = {
	if ($script:isInitializing) { return }
	$previous = $script:debugLogEnabled
	$desired = $checkDebugLog.Checked
	if ($previous -ne $desired) {
		Write-ActivityLog -Category 'SETTINGS' -Message "Debug log set: $desired" -Force:($previous -and -not $desired)
	}
	$script:debugLogEnabled = $desired
	Save-SettingsFileIfReady
}

$checkFixedIp_CheckedChanged = {
	# Unchecking the option again raises this event a second time, which updates and saves.
	if (-not $script:isInitializing -and -not (Confirm-FixedIpAvailable)) { return }
	Update-FixedIpUi
	Write-ActivityLog -Category 'SETTINGS' -Message "Fixed IP set: $($checkFixedIp.Checked)"
	Save-SettingsFileIfReady
}

$buttonOpenLogFolder_Click = {
	$logFolder = Split-Path -Parent (Get-AppLogPath)
	if ([string]::IsNullOrWhiteSpace($logFolder)) { return }
	try {
		Write-ActivityLog -Category 'APP' -Message "Open log folder: $logFolder"
		Start-Process -FilePath $logFolder | Out-Null
	} catch {
		Show-AppMessage -Text $_.Exception.Message -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
	}
}

$buttonOpenDebugLog_Click = {
	$logPath = Get-AppLogPath
	if (Test-Path -Path $logPath) {
		try {
			Write-ActivityLog -Category 'APP' -Message "Open log file: $logPath"
			Start-Process -FilePath $logPath | Out-Null
		} catch {
			Show-AppMessage -Text $_.Exception.Message -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
		}
	} else {
		Show-AppMessage -Text (Get-UiText 'DebugLogMissing') -TitleKey 'InputTitle' | Out-Null
	}
}

$buttonShutdown_Click = {
	Write-ActivityLog -Category 'SHUTDOWN' -Message 'Shutdown requested.'
	$result = Show-AppMessage -Text (Get-UiText 'ShutdownConfirm') -TitleKey 'ConfirmTitle' -Buttons ([System.Windows.Forms.MessageBoxButtons]::YesNo) -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
	if ($result -eq [System.Windows.Forms.DialogResult]::Yes) {
		Stop-AutoConnectCountdown
		Start-ShutdownCountdown -Manual
	} else {
		Write-ActivityLog -Category 'SHUTDOWN' -Message 'Shutdown canceled by user.'
	}
}

$buttonRestart_Click = {
	Write-ActivityLog -Category 'SHUTDOWN' -Message 'Restart requested.'
	$result = Show-AppMessage -Text (Get-UiText 'RestartConfirm') -TitleKey 'ConfirmTitle' -Buttons ([System.Windows.Forms.MessageBoxButtons]::YesNo) -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
	if ($result -eq [System.Windows.Forms.DialogResult]::Yes) {
		try {
			Invoke-SystemShutdown -Restart
		} catch {
			Write-ActivityLog -Category 'SHUTDOWN' -Message "Restart failed: $($_.Exception.Message)"
			Show-AppMessage -Text (Get-UiText 'RestartFailedMessage') -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
		}
	} else {
		Write-ActivityLog -Category 'SHUTDOWN' -Message 'Restart canceled by user.'
	}
}

$form_Shown = {
	Write-ActivityLog -Category 'APP' -Message 'Form shown.'
	$form.TopMost = $true
	$form.BringToFront()
	$form.Activate()
	$comboBoxIp.Focus() | Out-Null
	$comboBoxIp.Select()
	$buttonClose.Visible = $false
	$buttonLockAdmin.Visible = $false
	# A second start of the program brings this window to the front.
	[MkitsRuntime]::RegisterActivation($script:scriptBaseName, $form)
	if ($script:settingsLoadResult -and $script:settingsLoadResult.Status -eq 'Invalid') {
		$backupText = if ($script:settingsLoadResult.BackupPath) { $script:settingsLoadResult.BackupPath } else { '-' }
		Show-AppMessage -Text (Get-UiTextFormatted 'SettingsLoadError' @($backupText)) -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
	}
	# Administrator accounts must set an admin PIN first.
	if (-not (Confirm-AdminPinConfigured)) {
		$script:allowClose = $true
		$form.Close()
		return
	}
	Start-AutoConnectCountdown
}

#endregion

#region Layout (generated by the form designer)

. (Join-Path $PSScriptRoot 'MainForm.designer.ps1')
$script:form = $form
# Scale to the screen DPI (designed at 96 DPI) while all tab pages are still part of the
# window; does nothing if the designer layout has already been scaled.
$form.PerformAutoScale()

#endregion

#region Runtime setup (not part of the designer file)

# The admin tabs are part of the designer file so they can be edited there;
# at runtime they are only shown after Ctrl+F2 / Ctrl+F3 (and the admin PIN).
$tabControl.TabPages.Remove($tabSettings)
$tabControl.TabPages.Remove($tabInstallation)

# Number ranges come from the core module (single source, also used to validate the JSON file).
$autoConnectRange = Get-ThinClientSettingRange -Path 'App.AutoConnectSeconds'
$numericAutoConnect.Maximum = $autoConnectRange[1]
$numericAutoConnect.Minimum = $autoConnectRange[0]
$shutdownRange = Get-ThinClientSettingRange -Path 'App.ShutdownSeconds'
$numericShutdownDelay.Maximum = $shutdownRange[1]
$numericShutdownDelay.Minimum = $shutdownRange[0]

# Status line below the address field (hint text or connection status).
$script:connectionStatusActive = $false
$script:connectionHintColor = $labelConnectionHint.ForeColor
$script:connectionWarningColor = [System.Drawing.Color]::FromArgb(190, 90, 0)

# Language list from the culture data (texts of the controls are set by Set-Language).
$languageOptions = Get-UiText 'LanguageOptions'
if ($languageOptions -is [array] -and $languageOptions.Count -gt 0) {
	$comboLanguage.Items.AddRange($languageOptions)
} else {
	$comboLanguage.Items.AddRange([object[]]$script:languageCodes)
}
if ($comboLanguage.Items.Count -gt 0) {
	$comboLanguage.SelectedIndex = 0
}

# Tooltips and button style
$toolTip = New-Object System.Windows.Forms.ToolTip
$script:toolTip = $toolTip
$toolTip.AutoPopDelay = 10000
$toolTip.InitialDelay = 600
$toolTip.ReshowDelay = 200
$toolTip.ShowAlways = $true

Register-TooltipHover -Control $comboBoxIp -Key 'TooltipIpInput'
Register-TooltipHover -Control $buttonConnect -Key 'TooltipConnect'
Register-TooltipHover -Control $buttonShutdown -Key 'TooltipShutdown'
Register-TooltipHover -Control $buttonCancelShutdown -Key 'TooltipCancelShutdown'
Register-TooltipHover -Control $buttonRestart -Key 'TooltipRestart'
Register-TooltipHover -Control $buttonClose -Key 'TooltipClose'
Register-TooltipHover -Control $buttonLockAdmin -Key 'TooltipLockAdmin'
Register-TooltipHover -Control $textBoxDefaultIp -Key 'TooltipDefaultIp'
Register-TooltipHover -Control $buttonApplyDefaultIp -Key 'TooltipApplyDefaultIp'
Register-TooltipHover -Control $checkFixedIp -Key 'TooltipFixedIp'
Register-TooltipHover -Control $numericAutoConnect -Key 'TooltipAutoConnectSeconds'
Register-TooltipHover -Control $numericShutdownDelay -Key 'TooltipShutdownSeconds'
Register-TooltipHover -Control $comboLanguage -Key 'TooltipLanguage'
Register-TooltipHover -Control $buttonApplyLanguage -Key 'TooltipApplyLanguage'
Register-TooltipHover -Control $checkDebugLog -Key 'TooltipDebugLog'
Register-TooltipHover -Control $buttonOpenLogFolder -Key 'TooltipOpenLogFolder'
Register-TooltipHover -Control $buttonOpenDebugLog -Key 'TooltipOpenDebugLog'
Register-TooltipHover -Control $checkFullscreen -Key 'TooltipFullscreen'
Register-TooltipHover -Control $checkAdmin -Key 'TooltipAdmin'
Register-TooltipHover -Control $checkMultiMon -Key 'TooltipMultiMon'
Register-TooltipHover -Control $checkSpan -Key 'TooltipSpan'
Register-TooltipHover -Control $checkPromptCreds -Key 'TooltipPromptCreds'
Register-TooltipHover -Control $checkPublicMode -Key 'TooltipPublicMode'
Register-TooltipHover -Control $checkRestrictedAdmin -Key 'TooltipRestrictedAdmin'
Register-TooltipHover -Control $comboResolution -Key 'TooltipResolution'
Register-TooltipHover -Control $checkClipboard -Key 'TooltipClipboard'
Register-TooltipHover -Control $checkPrinters -Key 'TooltipPrinters'
Register-TooltipHover -Control $checkCertIgnore -Key 'TooltipCertIgnore'
Register-TooltipHover -Control $buttonInstallPcNameWorkgroup -Key 'TooltipInstallPcNameWorkgroup'
Register-TooltipHover -Control $buttonInstallPowerOptions -Key 'TooltipInstallPowerOptions'
Register-TooltipHover -Control $buttonInstallWindowsUpdates -Key 'TooltipInstallWindowsUpdates'
Register-TooltipHover -Control $buttonInstallAutoLogin -Key 'TooltipInstallAutoLogin'
Register-TooltipHover -Control $buttonInstallAutoStart -Key 'TooltipInstallAutoStart' -FormatArgument $script:scriptBaseName
Register-TooltipHover -Control $buttonLaunchExplorer -Key 'TooltipLaunchExplorer'
Register-TooltipHover -Control $buttonOpenControlPanel -Key 'TooltipOpenControlPanel'
Register-TooltipHover -Control $buttonSetAdminPin -Key 'TooltipSetAdminPin'
Register-TooltipHover -Control $checkAudioPlayback -Key 'TooltipAudioPlayback'
Register-TooltipHover -Control $checkMicrophone -Key 'TooltipMicrophone'
Register-TooltipHover -Control $checkCamera -Key 'TooltipCamera'
Register-TooltipHover -Control $checkSmartCards -Key 'TooltipSmartCards'
Register-TooltipHover -Control $checkWebAuthn -Key 'TooltipWebAuthn'

$modernButtons = @(
	$buttonConnect,
	$buttonShutdown,
	$buttonRestart,
	$buttonCancelShutdown,
	$buttonClose,
	$buttonLockAdmin,
	$buttonApplyDefaultIp,
	$buttonApplyLanguage,
	$buttonOpenLogFolder,
	$buttonOpenDebugLog,
	$buttonInstallPcNameWorkgroup,
	$buttonInstallPowerOptions,
	$buttonInstallWindowsUpdates,
	$buttonInstallAutoLogin,
	$buttonInstallAutoStart,
	$buttonLaunchExplorer,
	$buttonOpenControlPanel,
	$buttonSetAdminPin
)
foreach ($btn in $modernButtons) {
	Set-ButtonStyle -Button $btn
}

# Timers (all run on the UI thread). The end of mstsc is reported by the Exited event of
# the process (Register-RdpProcess), not by a timer.
$timerClock = New-Object System.Windows.Forms.Timer
$script:timerClock = $timerClock
$timerClock.Interval = $script:timerIntervalMs
$timerClock.Add_Tick({
	Update-DateTimeLabel
	# The IP address is only read again after a network change (flag set by MkitsRuntime).
	if ([MkitsRuntime]::ConsumeNetworkChanged()) { Update-DeviceInfo }
	Test-AdminIdleLock
})
$timerClock.Start()
[MkitsRuntime]::StartNetworkWatcher()

$script:autoConnectTimer = New-Object System.Windows.Forms.Timer
$script:autoConnectTimer.Interval = $script:timerIntervalMs
$script:autoConnectTimer.Add_Tick({
	if ($script:remainingSeconds -le 1) {
		$script:autoConnectTimer.Stop()
		$buttonConnect.Text = (Get-UiText 'ButtonConnect')
		Write-ActivityLog -Category 'CONNECT' -Message 'Auto-connect countdown reached zero. Checking the server.'
		Start-AutoConnectAttempt
		return
	}
	$script:remainingSeconds -= 1
	Update-AutoConnectCountdownText
})

# Evaluates the background check whether the server is reachable (auto-connect).
$script:reachabilityTimer = New-Object System.Windows.Forms.Timer
$script:reachabilityTimer.Interval = $script:timerIntervalFastMs
$script:reachabilityTimer.Add_Tick({
	Update-ServerReachabilityCheck
})

$script:shutdownTimer = New-Object System.Windows.Forms.Timer
$script:shutdownTimer.Interval = $script:timerIntervalMs
$script:shutdownTimer.Add_Tick({
	if ($script:shutdownRemaining -le 1) {
		$script:shutdownTimer.Stop()
		$buttonShutdown.Text = (Get-UiText 'ButtonShutdown')
		try {
			Invoke-SystemShutdown
		} catch {
			Write-ActivityLog -Category 'SHUTDOWN' -Message ("Shutdown failed: {0}" -f $_.Exception.Message) -Force
		}
		return
	}
	$script:shutdownRemaining -= 1
	$buttonShutdown.Text = "$(Get-UiText 'ButtonShutdown') ($script:shutdownRemaining)"
})

# Delayed save: several changes within $script:saveDebounceMs are written once.
$script:saveDebounceTimer = New-Object System.Windows.Forms.Timer
$script:saveDebounceTimer.Interval = $script:saveDebounceMs
$script:saveDebounceTimer.Add_Tick({
	$script:saveDebounceTimer.Stop()
	Save-SettingsFile
})

#endregion
