# Common-UiHelpers.psm1
# ----------------------------------------------------------------------------
# Shared UI helper functions for the MKITS-ThinClient modules:
# localized texts, message boxes, simple input/choice dialogs and registry helpers.
# All dialogs are top-most so they never disappear behind the kiosk window.
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

Set-StrictMode -Version Latest

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing

$script:uiCache = $null
$script:uiCachePath = $null

function Get-UiString {
	<#
		.SYNOPSIS
			Retrieves a localized UI string from the culture data file.

		.DESCRIPTION
			Loads and caches the culture data file (.psd1). Falls back to English
			and then to -Default. "\n" in a text becomes a line break.
			With -FormatArgs the text is formatted with [string]::Format.
	#>
	[CmdletBinding()]
	param(
		[string]$Key,

		[string]$Default,

		[string]$Language = 'de',

		[string]$UiCulturePath,

		[object[]]$FormatArgs
	)

	$text = $Default
	if (-not [string]::IsNullOrWhiteSpace($Key) -and $UiCulturePath -and (Test-Path -LiteralPath $UiCulturePath)) {
		if (-not $script:uiCache -or $script:uiCachePath -ne $UiCulturePath) {
			try {
				$script:uiCache = Import-PowerShellDataFile -Path $UiCulturePath -ErrorAction Stop
				$script:uiCachePath = $UiCulturePath
			} catch {
				$script:uiCache = $null
				$script:uiCachePath = $null
			}
		}
		if ($script:uiCache -and $script:uiCache.ContainsKey($Language) -and $script:uiCache[$Language].ContainsKey($Key)) {
			$text = $script:uiCache[$Language][$Key]
		} elseif ($script:uiCache -and $script:uiCache.ContainsKey('en') -and $script:uiCache['en'].ContainsKey($Key)) {
			$text = $script:uiCache['en'][$Key]
		}
	}
	if ($text -is [string]) {
		$text = $text -replace '\\n', [Environment]::NewLine
		if ($FormatArgs -and $FormatArgs.Count -gt 0) {
			try { $text = [string]::Format($text, $FormatArgs) } catch { $text = [string]$text }
		}
	}
	return $text
}

function Show-TopMostMessageBox {
	<#
		.SYNOPSIS
			Shows a message box owned by an invisible top-most window and returns the DialogResult.
	#>
	[CmdletBinding()]
	param(
		[AllowEmptyString()]
		[string]$Text,

		[string]$Title = 'MKITS-ThinClient',

		[ValidateSet('OK', 'OKCancel', 'YesNo', 'YesNoCancel')]
		[string]$Buttons = 'OK',

		[ValidateSet('None', 'Information', 'Warning', 'Error', 'Question')]
		[string]$Icon = 'Information'
	)
	$owner = New-Object System.Windows.Forms.Form
	try {
		$owner.TopMost = $true
		$owner.ShowInTaskbar = $false
		$owner.FormBorderStyle = 'None'
		$owner.StartPosition = 'CenterScreen'
		$owner.Size = New-Object System.Drawing.Size(1, 1)
		$owner.Opacity = 0
		$owner.Show()
		return [System.Windows.Forms.MessageBox]::Show(
			$owner,
			$Text,
			$Title,
			[System.Windows.Forms.MessageBoxButtons]$Buttons,
			[System.Windows.Forms.MessageBoxIcon]$Icon
		)
	} finally {
		$owner.Close()
		$owner.Dispose()
	}
}

function Show-UiMessage {
	<#
		.SYNOPSIS
			Shows a localized, top-most message box and returns the DialogResult.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Key,

		[string]$Default,

		[string]$TitleKey = 'InfoTitle',

		[string]$TitleDefault = 'Information',

		[ValidateSet('OK', 'OKCancel', 'YesNo', 'YesNoCancel')]
		[string]$Buttons = 'OK',

		[ValidateSet('None', 'Information', 'Warning', 'Error', 'Question')]
		[string]$Icon = 'Information',

		[object[]]$FormatArgs,

		[string]$Language = 'de',

		[string]$UiCulturePath
	)
	$message = Get-UiString -Key $Key -Default $Default -Language $Language -UiCulturePath $UiCulturePath -FormatArgs $FormatArgs
	$title = Get-UiString -Key $TitleKey -Default $TitleDefault -Language $Language -UiCulturePath $UiCulturePath
	return (Show-TopMostMessageBox -Text $message -Title $title -Buttons $Buttons -Icon $Icon)
}

function Show-UiError {
	<#
		.SYNOPSIS
			Shows an error text (e.g. an exception message) with the localized error title.
	#>
	[CmdletBinding()]
	param(
		[AllowEmptyString()]
		[string]$Text,

		[string]$Language = 'de',

		[string]$UiCulturePath
	)
	$title = Get-UiString -Key 'ErrorTitle' -Default 'Error' -Language $Language -UiCulturePath $UiCulturePath
	Show-TopMostMessageBox -Text $Text -Title $title -Buttons 'OK' -Icon 'Error' | Out-Null
}

function New-UiDialogForm {
	[CmdletBinding()]
	param(
		[string]$Title,

		[int]$Width,

		[int]$Height
	)
	$dialog = New-Object System.Windows.Forms.Form
	# Designed at 96 DPI; scaled in Add-UiDialogButton (after all controls are added).
	$dialog.AutoScaleDimensions = New-Object System.Drawing.SizeF(96, 96)
	$dialog.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Dpi
	$dialog.Text = $Title
	$dialog.StartPosition = 'CenterScreen'
	$dialog.FormBorderStyle = 'FixedDialog'
	$dialog.MaximizeBox = $false
	$dialog.MinimizeBox = $false
	$dialog.ShowInTaskbar = $false
	$dialog.TopMost = $true
	$dialog.ClientSize = New-Object System.Drawing.Size($Width, $Height)
	return $dialog
}

function Add-UiDialogButton {
	<#
		.SYNOPSIS
			Adds localized OK and Cancel buttons (right-aligned) to a dialog.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[System.Windows.Forms.Form]$Dialog,

		[int]$Top,

		[string]$Language = 'de',

		[string]$UiCulturePath
	)
	$buttonOk = New-Object System.Windows.Forms.Button
	$buttonOk.Text = Get-UiString -Key 'ButtonOk' -Default 'OK' -Language $Language -UiCulturePath $UiCulturePath
	$buttonOk.Size = New-Object System.Drawing.Size(120, 30)
	$buttonOk.Location = New-Object System.Drawing.Point(($Dialog.ClientSize.Width - 140), $Top)
	$buttonOk.DialogResult = [System.Windows.Forms.DialogResult]::OK

	$buttonCancel = New-Object System.Windows.Forms.Button
	$buttonCancel.Text = Get-UiString -Key 'ButtonCancel' -Default 'Cancel' -Language $Language -UiCulturePath $UiCulturePath
	$buttonCancel.Size = New-Object System.Drawing.Size(120, 30)
	$buttonCancel.Location = New-Object System.Drawing.Point(($Dialog.ClientSize.Width - 270), $Top)
	$buttonCancel.DialogResult = [System.Windows.Forms.DialogResult]::Cancel

	$Dialog.AcceptButton = $buttonOk
	$Dialog.CancelButton = $buttonCancel
	$Dialog.Controls.AddRange(@($buttonOk, $buttonCancel))
	# The buttons are added last: scale the finished dialog to the screen DPI.
	$Dialog.PerformAutoScale()
}

function Show-ChoiceDialog {
	<#
		.SYNOPSIS
			Displays a list of options. Returns the selected index or $null if cancelled.
	#>
	[CmdletBinding()]
	param(
		[string]$Title,

		[string]$Prompt,

		[string[]]$Options,

		[string]$Language = 'de',

		[string]$UiCulturePath
	)

	if (-not $Options -or $Options.Count -eq 0) { return $null }

	$dialog = New-UiDialogForm -Title $Title -Width 540 -Height 270
	try {
		$label = New-Object System.Windows.Forms.Label
		$label.Text = $Prompt
		$label.AutoSize = $true
		$label.Location = New-Object System.Drawing.Point(16, 16)

		$list = New-Object System.Windows.Forms.ListBox
		$list.Location = New-Object System.Drawing.Point(20, 40)
		$list.Size = New-Object System.Drawing.Size(500, 160)
		$list.Items.AddRange($Options)
		$list.SelectedIndex = 0
		$list.Add_DoubleClick({
			if ($list.SelectedIndex -ge 0) {
				$dialog.DialogResult = [System.Windows.Forms.DialogResult]::OK
			}
		})

		$dialog.Controls.AddRange(@($label, $list))
		Add-UiDialogButton -Dialog $dialog -Top 220 -Language $Language -UiCulturePath $UiCulturePath

		$result = $dialog.ShowDialog()
		if ($result -ne [System.Windows.Forms.DialogResult]::OK) { return $null }
		if ($list.SelectedIndex -lt 0) { return $null }
		return $list.SelectedIndex
	} finally {
		$dialog.Dispose()
	}
}

function Show-InputDialog {
	<#
		.SYNOPSIS
			Displays a text input dialog. Returns the text or $null if cancelled.
	#>
	[CmdletBinding()]
	param(
		[string]$Title,

		[string]$Prompt,

		[string]$DefaultValue = '',

		[string]$Language = 'de',

		[string]$UiCulturePath
	)

	$dialog = New-UiDialogForm -Title $Title -Width 540 -Height 130
	try {
		$label = New-Object System.Windows.Forms.Label
		$label.Text = $Prompt
		$label.AutoSize = $true
		$label.Location = New-Object System.Drawing.Point(16, 16)

		$textBox = New-Object System.Windows.Forms.TextBox
		$textBox.Location = New-Object System.Drawing.Point(20, 42)
		$textBox.Size = New-Object System.Drawing.Size(500, 24)
		$textBox.Text = $DefaultValue

		$dialog.Controls.AddRange(@($label, $textBox))
		Add-UiDialogButton -Dialog $dialog -Top 85 -Language $Language -UiCulturePath $UiCulturePath

		$result = $dialog.ShowDialog()
		if ($result -ne [System.Windows.Forms.DialogResult]::OK) { return $null }
		return $textBox.Text
	} finally {
		$dialog.Dispose()
	}
}

function Confirm-RegistryKey {
	<#
		.SYNOPSIS
			Creates a registry key only if it does not exist yet.
			(New-Item -Force on an existing key re-creates it and can drop its values.)
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Path
	)
	if (-not (Test-Path -LiteralPath $Path)) {
		New-Item -Path $Path -Force | Out-Null
	}
}

function Get-RegistryValue {
	<#
		.SYNOPSIS
			Returns a registry value or -Default if the key or value does not exist
			(safe under Set-StrictMode, unlike "(Get-ItemProperty ...).Name").
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Path,

		[Parameter(Mandatory = $true)]
		[string]$Name,

		[AllowNull()]
		$Default = $null
	)
	if (-not (Test-Path -LiteralPath $Path)) { return $Default }
	$key = Get-Item -LiteralPath $Path -ErrorAction SilentlyContinue
	if (-not $key) { return $Default }
	try {
		# The comma keeps array values (REG_BINARY, REG_MULTI_SZ) intact.
		return ,($key.GetValue($Name, $Default))
	} finally {
		$key.Close()
	}
}

Export-ModuleMember -Function Get-UiString, Show-TopMostMessageBox, Show-UiMessage, Show-UiError, New-UiDialogForm, Add-UiDialogButton, Show-ChoiceDialog, Show-InputDialog, Confirm-RegistryKey, Get-RegistryValue
