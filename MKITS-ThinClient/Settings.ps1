# Settings.ps1
# ----------------------------------------------------------------------------
# Settings: JSON file <-> controls.
#
# Dot-sourced by MKITS-ThinClient.ps1 into the script scope: the functions can
# use the script variables and the controls of MainForm.designer.ps1 (same folder).
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

function Get-LanguageCodeFromIndex {
	param([int]$Index)
	if ($Index -ge 0 -and $Index -lt $script:languageCodes.Count) { return $script:languageCodes[$Index] }
	return 'de'
}

function Get-LanguageIndexFromCode {
	param([string]$Code)
	$index = [Array]::IndexOf($script:languageCodes, $Code)
	if ($index -lt 0) { return 0 }
	return $index
}

function Get-IntValue {
	param(
		$Value,
		[int]$Default,
		[int]$Min,
		[int]$Max
	)
	return (ConvertTo-IntegerSetting -Value $Value -Default $Default -Minimum $Min -Maximum $Max)
}

function Move-LegacySettingsFile {
	<#
		.SYNOPSIS
			Moves a settings file of version 2.2 (in the resource folder) back next to the
			script, unless a settings file already exists there.
	#>
	if ([string]::Equals($script:legacySettingsPath, $script:settingsPath, [System.StringComparison]::OrdinalIgnoreCase)) { return }
	if ((Test-Path -LiteralPath $script:settingsPath) -or -not (Test-Path -LiteralPath $script:legacySettingsPath)) { return }
	try {
		$directory = Split-Path -Parent $script:settingsPath
		if (-not (Test-Path -LiteralPath $directory)) {
			New-Item -ItemType Directory -Path $directory -Force | Out-Null
		}
		Move-Item -LiteralPath $script:legacySettingsPath -Destination $script:settingsPath -ErrorAction Stop
		Write-ActivityLog -Category 'SETTINGS' -Message ("Settings file moved to: {0}" -f $script:settingsPath) -Force
	} catch {
		Write-ActivityLog -Category 'SETTINGS' -Message ("Moving the settings file failed: {0}" -f $_.Exception.Message) -Force
	}
}

function Initialize-Settings {
	Move-LegacySettingsFile
	$script:settingsLoadResult = Read-ThinClientSettings -Path $script:settingsPath
	$script:settings = $script:settingsLoadResult.Settings
	$languageCode = [string]$script:settings['App']['Language']
	if ($script:uiStrings.ContainsKey($languageCode)) {
		$script:currentLanguage = $languageCode
	} elseif ($script:uiStrings.ContainsKey('de')) {
		$script:currentLanguage = 'de'
	} else {
		$script:currentLanguage = 'en'
	}
	$script:debugLogEnabled = [bool]$script:settings['App']['DebugLog']
	if ($script:debugLogEnabled) {
		$argText = if ($script:startupArgs -and $script:startupArgs.Count -gt 0) { $script:startupArgs -join ' ' } else { '(none)' }
		Write-ActivityLog -Category 'APP' -Message ("Startup: Script={0}; Version={1}; Args={2}; User={3}; Machine={4}; OS={5}; Settings={6} ({7})" -f $script:entryScriptPath, $script:appVersion, $argText, $env:USERNAME, $env:COMPUTERNAME, [Environment]::OSVersion.VersionString, $script:settingsPath, $script:settingsLoadResult.Status)
	}
	if ($script:settingsLoadResult.Status -eq 'Invalid') {
		Write-ActivityLog -Category 'SETTINGS' -Message ("Settings file invalid, defaults used: {0}; Backup={1}" -f $script:settingsLoadResult.ErrorMessage, $script:settingsLoadResult.BackupPath) -Force
	}
}

function Get-SelectedResolution {
	if ($comboResolution.SelectedIndex -le 0 -or -not $comboResolution.SelectedItem) { return 'Auto' }
	return [string]$comboResolution.SelectedItem
}

function Set-AudioPlaybackToControl {
	<#
		.SYNOPSIS
			Checked = sound on the thin client, unchecked = no sound,
			indeterminate = sound on the server ("Remote", only configurable in the JSON file).
	#>
	param([string]$Value)
	switch ($Value) {
		'Remote' { $checkAudioPlayback.CheckState = [System.Windows.Forms.CheckState]::Indeterminate }
		'None' { $checkAudioPlayback.CheckState = [System.Windows.Forms.CheckState]::Unchecked }
		default { $checkAudioPlayback.CheckState = [System.Windows.Forms.CheckState]::Checked }
	}
}

function Get-AudioPlaybackFromControl {
	switch ($checkAudioPlayback.CheckState) {
		([System.Windows.Forms.CheckState]::Indeterminate) { return 'Remote' }
		([System.Windows.Forms.CheckState]::Unchecked) { return 'None' }
	}
	return 'Local'
}

function Set-HostListToCombo {
	<#
		.SYNOPSIS
			Fills the address combo box with the default host and the recent hosts.
	#>
	param([string]$SelectedText)
	$app = $script:settings['App']
	$entries = New-Object System.Collections.Generic.List[string]
	if (-not [string]::IsNullOrWhiteSpace($app['DefaultHost'])) { $entries.Add([string]$app['DefaultHost']) }
	foreach ($recentHost in @($app['RecentHosts'])) {
		if ([string]::IsNullOrWhiteSpace($recentHost)) { continue }
		$exists = $false
		foreach ($entry in $entries) {
			if ([string]::Equals($entry, $recentHost, [System.StringComparison]::OrdinalIgnoreCase)) { $exists = $true; break }
		}
		if (-not $exists) { $entries.Add([string]$recentHost) }
	}
	$comboBoxIp.BeginUpdate()
	try {
		$comboBoxIp.Items.Clear()
		foreach ($entry in $entries) { $comboBoxIp.Items.Add($entry) | Out-Null }
	} finally {
		$comboBoxIp.EndUpdate()
	}
	if (-not [string]::IsNullOrWhiteSpace($SelectedText)) {
		$comboBoxIp.Text = $SelectedText
	} elseif ($entries.Count -gt 0) {
		$comboBoxIp.Text = $entries[0]
	} else {
		$comboBoxIp.Text = ''
	}
}

function Set-SettingsToControls {
	$app = $script:settings['App']
	$rdp = $script:settings['Rdp']
	if ($comboLanguage.Items.Count -gt 0) {
		$languageIndex = Get-LanguageIndexFromCode -Code $script:currentLanguage
		$comboLanguage.SelectedIndex = if ($languageIndex -lt $comboLanguage.Items.Count) { $languageIndex } else { 0 }
	}
	$textBoxDefaultIp.Text = [string]$app['DefaultHost']
	# "Fixed" without a default address has no effect (e.g. file edited by hand).
	$checkFixedIp.Checked = [bool]$app['FixedHost'] -and (Test-DefaultHostConfigured)
	$numericAutoConnect.Value = Get-IntValue -Value $app['AutoConnectSeconds'] -Default ([int]$numericAutoConnect.Value) -Min ([int]$numericAutoConnect.Minimum) -Max ([int]$numericAutoConnect.Maximum)
	$numericShutdownDelay.Value = Get-IntValue -Value $app['ShutdownSeconds'] -Default ([int]$numericShutdownDelay.Value) -Min ([int]$numericShutdownDelay.Minimum) -Max ([int]$numericShutdownDelay.Maximum)
	$script:lastShutdownDelayValue = [int]$numericShutdownDelay.Value
	$checkDebugLog.Checked = $script:debugLogEnabled

	$checkFullscreen.Checked = [bool]$rdp['Fullscreen']
	$checkAdmin.Checked = [bool]$rdp['AdminSession']
	$checkMultiMon.Checked = [bool]$rdp['MultiMonitor']
	$checkSpan.Checked = [bool]$rdp['SpanMonitors'] -and -not [bool]$rdp['MultiMonitor']
	$checkPromptCreds.Checked = [bool]$rdp['PromptForCredentials']
	$checkPublicMode.Checked = [bool]$rdp['PublicMode']
	$checkRestrictedAdmin.Checked = [bool]$rdp['RestrictedAdmin']
	$checkCertIgnore.Checked = [bool]$rdp['IgnoreCertificateErrors']
	$checkClipboard.Checked = [bool]$rdp['RedirectClipboard']
	$checkPrinters.Checked = [bool]$rdp['RedirectPrinters']
	Set-AudioPlaybackToControl -Value ([string]$rdp['AudioPlayback'])
	$checkMicrophone.Checked = [bool]$rdp['RedirectMicrophone']
	$checkCamera.Checked = [bool]$rdp['RedirectCameras']
	$checkSmartCards.Checked = [bool]$rdp['RedirectSmartCards']
	$checkWebAuthn.Checked = [bool]$rdp['RedirectWebAuthn']

	$resolution = [string]$rdp['Resolution']
	if ($resolution -eq 'Auto' -or -not $comboResolution.Items.Contains($resolution)) {
		if ($comboResolution.Items.Count -gt 0) { $comboResolution.SelectedIndex = 0 }
	} else {
		$comboResolution.SelectedItem = $resolution
	}
	Set-HostListToCombo
	Update-FixedIpUi
}

function Update-SettingsFromControls {
	<#
		.SYNOPSIS
			Copies the control values into $script:settings.
			DefaultHost, RecentHosts and the PIN are changed by their own actions.
	#>
	$app = $script:settings['App']
	$rdp = $script:settings['Rdp']
	$app['Language'] = $script:currentLanguage
	$app['FixedHost'] = [bool]$checkFixedIp.Checked
	$app['AutoConnectSeconds'] = [int]$numericAutoConnect.Value
	$app['ShutdownSeconds'] = [int]$numericShutdownDelay.Value
	$app['DebugLog'] = [bool]$script:debugLogEnabled
	$rdp['Fullscreen'] = [bool]$checkFullscreen.Checked
	$rdp['AdminSession'] = [bool]$checkAdmin.Checked
	$rdp['MultiMonitor'] = [bool]$checkMultiMon.Checked
	$rdp['SpanMonitors'] = [bool]$checkSpan.Checked
	$rdp['PromptForCredentials'] = [bool]$checkPromptCreds.Checked
	$rdp['PublicMode'] = [bool]$checkPublicMode.Checked
	$rdp['RestrictedAdmin'] = [bool]$checkRestrictedAdmin.Checked
	$rdp['IgnoreCertificateErrors'] = [bool]$checkCertIgnore.Checked
	$rdp['RedirectClipboard'] = [bool]$checkClipboard.Checked
	$rdp['RedirectPrinters'] = [bool]$checkPrinters.Checked
	$rdp['AudioPlayback'] = Get-AudioPlaybackFromControl
	$rdp['RedirectMicrophone'] = [bool]$checkMicrophone.Checked
	$rdp['RedirectCameras'] = [bool]$checkCamera.Checked
	$rdp['RedirectSmartCards'] = [bool]$checkSmartCards.Checked
	$rdp['RedirectWebAuthn'] = [bool]$checkWebAuthn.Checked
	$rdp['Resolution'] = Get-SelectedResolution
}

function Save-SettingsFile {
	# A pending delayed save is covered by this one.
	if ($script:saveDebounceTimer) { $script:saveDebounceTimer.Stop() }
	Update-SettingsFromControls
	try {
		Save-ThinClientSettings -Path $script:settingsPath -Settings $script:settings
		$script:settingsSaveErrorShown = $false
		Write-ActivityLog -Category 'SETTINGS' -Message ("Settings saved: {0}" -f $script:settingsPath)
	} catch {
		Write-ActivityLog -Category 'SETTINGS' -Message ("Saving settings failed: {0}" -f $_.Exception.Message) -Force
		if (-not $script:settingsSaveErrorShown) {
			$script:settingsSaveErrorShown = $true
			Show-AppMessage -Text (Get-UiTextFormatted 'SettingsSaveError' @($script:settingsPath, $_.Exception.Message)) -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
		}
	}
}

function Save-SettingsFileIfReady {
	<#
		.SYNOPSIS
			Saves after a change in the UI. Several changes within 500 ms (e.g. clicking the
			arrows of a number field) are written once.
	#>
	if ($script:isInitializing) { return }
	if (-not $script:saveDebounceTimer) {
		Save-SettingsFile
		return
	}
	$script:saveDebounceTimer.Stop()
	$script:saveDebounceTimer.Start()
}

function Complete-PendingSettingsSave {
	if ($script:saveDebounceTimer -and $script:saveDebounceTimer.Enabled) {
		Save-SettingsFile
	}
}
