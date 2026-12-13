# AdminPin.ps1
# ----------------------------------------------------------------------------
# Admin PIN dialog and unlocking of the admin tabs.
#
# Dot-sourced by MKITS-ThinClient.ps1 into the script scope: the functions can
# use the script variables and the controls of MainForm.designer.ps1 (same folder).
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

function Show-PinDialog {
	<#
		.SYNOPSIS
			Shows a dialog with one or two masked PIN fields.
			Returns the entered values (string[]) or $null if cancelled.
	#>
	param(
		[string]$Title,
		[string[]]$Prompts
	)
	$dialog = New-Object System.Windows.Forms.Form
	try {
		# Designed at 96 DPI, scaled by Windows Forms on high-DPI screens.
		$dialog.AutoScaleDimensions = New-Object System.Drawing.SizeF(96, 96)
		$dialog.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Dpi
		$dialog.Text = $Title
		$dialog.StartPosition = 'CenterParent'
		$dialog.FormBorderStyle = 'FixedDialog'
		$dialog.MaximizeBox = $false
		$dialog.MinimizeBox = $false
		$dialog.ShowInTaskbar = $false
		$dialog.TopMost = $true
		$dialog.Font = New-Object System.Drawing.Font('Segoe UI', 10)
		$top = 15
		$textBoxes = New-Object System.Collections.Generic.List[System.Windows.Forms.TextBox]
		foreach ($prompt in $Prompts) {
			$label = New-Object System.Windows.Forms.Label
			$label.Text = $prompt
			$label.AutoSize = $true
			$label.Location = New-Object System.Drawing.Point(20, $top)
			$textBox = New-Object System.Windows.Forms.TextBox
			$textBox.UseSystemPasswordChar = $true
			$textBox.MaxLength = 64
			$textBox.Location = New-Object System.Drawing.Point(20, ($top + 24))
			$textBox.Size = New-Object System.Drawing.Size(380, 26)
			$dialog.Controls.AddRange(@($label, $textBox))
			$textBoxes.Add($textBox)
			$top += 62
		}
		$buttonOk = New-Object System.Windows.Forms.Button
		$buttonOk.Text = Get-UiText 'ButtonOk'
		$buttonOk.Size = New-Object System.Drawing.Size(120, 32)
		$buttonOk.Location = New-Object System.Drawing.Point(280, ($top + 5))
		$buttonOk.DialogResult = [System.Windows.Forms.DialogResult]::OK
		$buttonCancel = New-Object System.Windows.Forms.Button
		$buttonCancel.Text = Get-UiText 'ButtonCancel'
		$buttonCancel.Size = New-Object System.Drawing.Size(120, 32)
		$buttonCancel.Location = New-Object System.Drawing.Point(150, ($top + 5))
		$buttonCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel
		$dialog.AcceptButton = $buttonOk
		$dialog.CancelButton = $buttonCancel
		$dialog.Controls.AddRange(@($buttonOk, $buttonCancel))
		$dialog.ClientSize = New-Object System.Drawing.Size(420, ($top + 50))
		$firstBox = $textBoxes[0]
		$dialog.Add_Shown({ $firstBox.Focus() | Out-Null })
		$dialog.PerformAutoScale()

		$result = $dialog.ShowDialog($script:form)
		if ($result -ne [System.Windows.Forms.DialogResult]::OK) { return $null }
		$values = New-Object System.Collections.Generic.List[string]
		foreach ($box in $textBoxes) {
			$values.Add($box.Text)
			$box.Clear()
		}
		return ,($values.ToArray())
	} finally {
		$dialog.Dispose()
	}
}

function Get-AdminPinHash {
	if (-not $script:settings) { return '' }
	return [string]$script:settings['Security']['AdminPinHash']
}

function Request-AdminUnlock {
	<#
		.SYNOPSIS
			Asks for the admin PIN (if one is set). Returns $true when the admin area may be opened.
			After 3 wrong PINs further attempts are blocked: 60 seconds, doubled with every
			further lock up to 15 minutes. Kept in memory only.
	#>
	if ($script:adminUnlocked) { return $true }
	$pinHash = Get-AdminPinHash
	if ([string]::IsNullOrEmpty($pinHash)) {
		$script:adminUnlocked = $true
		Write-ActivityLog -Category 'SECURITY' -Message 'Admin area opened (no admin PIN configured).'
		return $true
	}
	$now = Get-Date
	if ($now -lt $script:pinLockedUntil) {
		$remaining = [int][Math]::Ceiling(($script:pinLockedUntil - $now).TotalSeconds)
		Show-AppMessage -Text (Get-UiTextFormatted 'AdminPinLocked' @($remaining)) -TitleKey 'AdminPinTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
		return $false
	}
	$values = Show-PinDialog -Title (Get-UiText 'AdminPinTitle') -Prompts @((Get-UiText 'AdminPinPrompt'))
	if ($null -eq $values) { return $false }
	if (Test-AdminPin -Pin $values[0] -PinHash $pinHash) {
		$script:pinFailedAttempts = 0
		$script:pinLockCount = 0
		$script:adminUnlocked = $true
		Write-ActivityLog -Category 'SECURITY' -Message 'Admin area unlocked with PIN.' -Force
		return $true
	}
	$script:pinFailedAttempts++
	Write-ActivityLog -Category 'SECURITY' -Message ("Wrong admin PIN (attempt {0})." -f $script:pinFailedAttempts) -Force
	if ($script:pinFailedAttempts -ge $script:pinMaxAttempts) {
		$script:pinFailedAttempts = 0
		$script:pinLockCount++
		$lockSeconds = [int][Math]::Min($script:pinLockMaxSeconds, $script:pinLockSeconds * [Math]::Pow(2, $script:pinLockCount - 1))
		$script:pinLockedUntil = (Get-Date).AddSeconds($lockSeconds)
		Write-ActivityLog -Category 'SECURITY' -Message ("Admin PIN locked for {0}s (lock {1})." -f $lockSeconds, $script:pinLockCount) -Force
		Show-AppMessage -Text (Get-UiTextFormatted 'AdminPinLocked' @($lockSeconds)) -TitleKey 'AdminPinTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
	} else {
		Show-AppMessage -Text (Get-UiText 'AdminPinWrong') -TitleKey 'AdminPinTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
	}
	return $false
}

function Set-AdminPinInteractive {
	<#
		.SYNOPSIS
			Sets, changes or removes the admin PIN (empty fields = remove).
			-Required: a PIN must be set (empty fields do not remove it).
			Returns $true if a new PIN was saved.
	#>
	param([switch]$Required)
	$values = Show-PinDialog -Title (Get-UiText 'SetPinTitle') -Prompts @((Get-UiText 'SetPinPromptNew'), (Get-UiText 'SetPinPromptRepeat'))
	if ($null -eq $values) { return $false }
	$newPin = $values[0]
	$repeatPin = $values[1]
	if ($newPin -eq '' -and $repeatPin -eq '') {
		if ($Required) { return $false }
		if ([string]::IsNullOrEmpty((Get-AdminPinHash))) { return $false }
		$answer = Show-AppMessage -Text (Get-UiText 'SetPinRemoveConfirm') -TitleKey 'SetPinTitle' -Buttons ([System.Windows.Forms.MessageBoxButtons]::YesNo) -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
		if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) { return $false }
		$script:settings['Security']['AdminPinHash'] = ''
		Save-SettingsFile
		Write-ActivityLog -Category 'SECURITY' -Message 'Admin PIN removed.' -Force
		Show-AppMessage -Text (Get-UiText 'SetPinRemoved') -TitleKey 'SetPinTitle' | Out-Null
		return $false
	}
	if ($newPin -cne $repeatPin) {
		Show-AppMessage -Text (Get-UiText 'SetPinMismatch') -TitleKey 'SetPinTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
		return $false
	}
	if (-not (Test-AdminPinPolicy -Pin $newPin)) {
		Show-AppMessage -Text (Get-UiText 'SetPinTooShort') -TitleKey 'SetPinTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
		return $false
	}
	$script:settings['Security']['AdminPinHash'] = New-AdminPinHash -Pin $newPin
	Save-SettingsFile
	Write-ActivityLog -Category 'SECURITY' -Message 'Admin PIN set.' -Force
	Show-AppMessage -Text (Get-UiText 'SetPinSaved') -TitleKey 'SetPinTitle' | Out-Null
	return $true
}

function Confirm-AdminPinConfigured {
	<#
		.SYNOPSIS
			At start: an administrator account must set an admin PIN first, otherwise
			anyone could open the admin area. Standard accounts are not asked.
			Returns $false if the user chose to exit the program.
	#>
	if (-not [string]::IsNullOrEmpty((Get-AdminPinHash))) { return $true }
	if (-not (Test-IsAdministrator)) { return $true }
	Write-ActivityLog -Category 'SECURITY' -Message 'Administrator account without admin PIN: PIN required.' -Force
	while ($true) {
		Show-AppMessage -Text (Get-UiText 'AdminPinRequired') -TitleKey 'SetPinTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
		if (Set-AdminPinInteractive -Required) { return $true }
		$answer = Show-AppMessage -Text (Get-UiText 'AdminPinRequiredExit') -TitleKey 'SetPinTitle' -Buttons ([System.Windows.Forms.MessageBoxButtons]::YesNo) -Icon ([System.Windows.Forms.MessageBoxIcon]::Question)
		if ($answer -eq [System.Windows.Forms.DialogResult]::Yes) {
			Write-ActivityLog -Category 'SECURITY' -Message 'Program closed: no admin PIN set.' -Force
			return $false
		}
	}
}

function Show-AdminTab {
	param([System.Windows.Forms.TabPage]$Tab)
	if (-not (Request-AdminUnlock)) { return }
	if (-not $tabControl.TabPages.Contains($Tab)) {
		$tabControl.TabPages.Add($Tab)
	}
	$script:settingsTabVisible = $tabControl.TabPages.Contains($tabSettings)
	$script:installationTabVisible = $tabControl.TabPages.Contains($tabInstallation)
	$tabControl.SelectedTab = $Tab
	$buttonClose.Visible = $true
	$buttonLockAdmin.Visible = $true
}

function Hide-AdminTabs {
	if ($tabControl.TabPages.Contains($tabSettings)) {
		$tabControl.TabPages.Remove($tabSettings)
	}
	if ($tabControl.TabPages.Contains($tabInstallation)) {
		$tabControl.TabPages.Remove($tabInstallation)
	}
	$script:settingsTabVisible = $false
	$script:installationTabVisible = $false
	$script:adminUnlocked = $false
	$tabControl.SelectedTab = $tabConnection
	$buttonClose.Visible = $false
	$buttonLockAdmin.Visible = $false
}
