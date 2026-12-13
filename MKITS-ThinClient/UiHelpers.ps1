# UiHelpers.ps1
# ----------------------------------------------------------------------------
# UI texts (culture data), message boxes and button styling.
#
# Dot-sourced by MKITS-ThinClient.ps1 into the script scope: the functions can
# use the script variables and the controls of MainForm.designer.ps1 (same folder).
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

function Get-UiText {
	param([string]$Key)
	if ($script:uiStrings.ContainsKey($script:currentLanguage) -and $script:uiStrings[$script:currentLanguage].ContainsKey($Key)) {
		return $script:uiStrings[$script:currentLanguage][$Key]
	}
	if ($script:uiStrings.ContainsKey('en') -and $script:uiStrings['en'].ContainsKey($Key)) {
		return $script:uiStrings['en'][$Key]
	}
	return ''
}

function Get-UiTextFormatted {
	param([string]$Key, [object[]]$FormatArgs)
	$template = [string](Get-UiText $Key)
	$template = $template -replace '\\n', [Environment]::NewLine
	try {
		return [string]::Format($template, $FormatArgs)
	} catch {
		return $template
	}
}

function Set-RoundedButtonRegion {
	param(
		[System.Windows.Forms.Button]$Button,
		[int]$Radius = 6
	)
	if (-not $Button) { return }
	$rect = $Button.ClientRectangle
	if ($rect.Width -le 0 -or $rect.Height -le 0) { return }
	$diameter = [Math]::Max(0, $Radius * 2)
	$path = New-Object System.Drawing.Drawing2D.GraphicsPath
	if ($diameter -le 0) {
		$path.AddRectangle($rect)
	} else {
		$arc = New-Object System.Drawing.Rectangle($rect.X, $rect.Y, $diameter, $diameter)
		$path.AddArc($arc, 180, 90)
		$arc.X = $rect.Right - $diameter
		$path.AddArc($arc, 270, 90)
		$arc.Y = $rect.Bottom - $diameter
		$path.AddArc($arc, 0, 90)
		$arc.X = $rect.Left
		$path.AddArc($arc, 90, 90)
		$path.CloseFigure()
	}
	if ($Button.Region) {
		$oldRegion = $Button.Region
		$Button.Region = $null
		$oldRegion.Dispose()
	}
	$Button.Region = New-Object System.Drawing.Region($path)
	$path.Dispose()
}

function Set-ButtonStyle {
	param(
		[System.Windows.Forms.Button]$Button,
		[int]$CornerRadius = 6
	)
	if (-not $Button) { return }
	$Button.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
	$Button.FlatAppearance.BorderSize = 0
	$Button.UseVisualStyleBackColor = $false
	$Button.Cursor = [System.Windows.Forms.Cursors]::Hand
	$Button.Padding = New-Object System.Windows.Forms.Padding(8, 2, 8, 2)
	try {
		$Button.FlatAppearance.MouseOverBackColor = [System.Windows.Forms.ControlPaint]::Light($Button.BackColor, 0.35)
		$Button.FlatAppearance.MouseDownBackColor = [System.Windows.Forms.ControlPaint]::Dark($Button.BackColor, 0.35)
	} catch {
		$Button.FlatAppearance.MouseOverBackColor = $Button.BackColor
		$Button.FlatAppearance.MouseDownBackColor = $Button.BackColor
	}
	Set-RoundedButtonRegion -Button $Button -Radius $CornerRadius
	$Button.Add_SizeChanged({
		Set-RoundedButtonRegion -Button $this -Radius $script:buttonCornerRadius
	})
}

function Show-AppMessage {
	<#
		.SYNOPSIS
			Shows a message box owned by the main form (if it exists).
	#>
	param(
		[string]$Text,
		[string]$TitleKey = 'InputTitle',
		[System.Windows.Forms.MessageBoxButtons]$Buttons = [System.Windows.Forms.MessageBoxButtons]::OK,
		[System.Windows.Forms.MessageBoxIcon]$Icon = [System.Windows.Forms.MessageBoxIcon]::Information
	)
	$title = Get-UiText $TitleKey
	if ([string]::IsNullOrWhiteSpace($title)) { $title = $script:scriptBaseName }
	if ($script:form -and -not $script:form.IsDisposed -and $script:form.Visible) {
		return [System.Windows.Forms.MessageBox]::Show($script:form, $Text, $title, $Buttons, $Icon)
	}
	return [System.Windows.Forms.MessageBox]::Show($Text, $title, $Buttons, $Icon)
}
