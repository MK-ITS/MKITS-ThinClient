# SystemHelpers.ps1
# ----------------------------------------------------------------------------
# Administrator check, registry helpers, elevated module calls, help and info dialogs.
#
# Dot-sourced by MKITS-ThinClient.ps1 into the script scope: the functions can
# use the script variables and the controls of MainForm.designer.ps1 (same folder).
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

function Test-IsAdministrator {
	$identity = [Security.Principal.WindowsIdentity]::GetCurrent()
	$principal = New-Object Security.Principal.WindowsPrincipal($identity)
	return $principal.IsInRole([Security.Principal.WindowsBuiltinRole]::Administrator)
}

function Invoke-InstallModuleAction {
	<#
		.SYNOPSIS
			Runs a function of a module from the Modules folder with administrator rights,
			always in a separate PowerShell process: with administrator rights directly,
			otherwise elevated via UAC. The modules never run inside the program (they would
			re-import Common-UiHelpers with -Force and replace the program's copy).
			Parameters are passed as encoded literals: no Invoke-Expression, no quoting issues.
	#>
	param(
		[Parameter(Mandatory = $true)]
		[string]$ModuleName,

		[Parameter(Mandatory = $true)]
		[string]$FunctionName,

		[hashtable]$Parameters = @{}
	)
	$modulePath = Join-Path $script:modulesPath $ModuleName
	Write-ActivityLog -Category 'INSTALL' -Message ("Module action: {0} ({1})" -f $FunctionName, $modulePath)
	if (-not (Test-Path -LiteralPath $modulePath)) {
		Show-AppMessage -Text (Get-UiText 'ModuleNotFoundMessage') -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
		return
	}
	$hadForm = $script:form -and -not $script:form.IsDisposed
	if ($hadForm) {
		$script:form.TopMost = $false
		$script:form.Enabled = $false
	}
	try {
		$invocationScript = New-ModuleInvocationScript -ModulePath $modulePath -FunctionName $FunctionName -Parameters $Parameters
		$encodedCommand = ConvertTo-EncodedCommand -Script $invocationScript
		$startParameters = @{
			FilePath     = $script:exePowerShell
			PassThru     = $true
			ArgumentList = @(
				'-NoProfile',
				'-STA',
				'-ExecutionPolicy', 'Bypass',
				'-WindowStyle', 'Hidden',
				'-EncodedCommand', $encodedCommand
			)
		}
		# Already elevated: the new process inherits the rights, no UAC prompt.
		if (-not (Test-IsAdministrator)) { $startParameters['Verb'] = 'RunAs' }
		$process = Start-Process @startParameters
		if ($process) {
			# Keep the UI responsive (clock, repaint) while the module process runs.
			while (-not $process.HasExited) {
				[System.Windows.Forms.Application]::DoEvents()
				Start-Sleep -Milliseconds 100
			}
			Write-ActivityLog -Category 'INSTALL' -Message ("Module action finished: {0}; ExitCode={1}" -f $FunctionName, $process.ExitCode)
		}
	} catch [System.ComponentModel.Win32Exception] {
		# 1223 = the user cancelled the UAC prompt.
		if ($_.Exception.NativeErrorCode -eq 1223) {
			Write-ActivityLog -Category 'INSTALL' -Message 'UAC prompt cancelled by the user.'
		} else {
			Write-ActivityLog -Category 'INSTALL' -Message ("Module action failed: {0}" -f $_.Exception.Message) -Force
			Show-AppMessage -Text $_.Exception.Message -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
		}
	} catch {
		Write-ActivityLog -Category 'INSTALL' -Message ("Module action failed: {0}" -f $_.Exception.Message) -Force
		Show-AppMessage -Text $_.Exception.Message -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
	} finally {
		if ($hadForm -and -not $script:form.IsDisposed) {
			$script:form.Enabled = $true
			$script:form.TopMost = $true
			$script:form.Activate()
		}
	}
}

function Test-ControlPanelWindowOpen {
	$windowTitles = @()
	$controlPanelTitles = Get-UiText 'ControlPanelWindowTitles'
	if ($controlPanelTitles -is [array]) {
		$windowTitles = $controlPanelTitles
	} elseif (-not [string]::IsNullOrWhiteSpace($controlPanelTitles)) {
		$windowTitles = @($controlPanelTitles)
	}
	foreach ($proc in (Get-Process -ErrorAction SilentlyContinue)) {
		if ($proc.MainWindowHandle -eq 0) { continue }
		$procTitle = $proc.MainWindowTitle
		if ([string]::IsNullOrWhiteSpace($procTitle)) { continue }
		foreach ($title in $windowTitles) {
			if ($procTitle -like "*$title*") { return $true }
		}
	}
	return $false
}

function Show-HelpDialog {
	<#
		.SYNOPSIS
			Shows Help\<language>\help.md (Markdown, rendered as RTF) in a read-only dialog.
			Links are plain text: the help cannot open a browser from the kiosk.
	#>
	$helpTitle = Get-UiText 'HelpTitle'
	if ([string]::IsNullOrWhiteSpace($helpTitle)) { $helpTitle = 'Help' }
	$helpFile = Resolve-HelpFilePath -HelpRoot $script:helpPath -Language $script:currentLanguage
	if (-not $helpFile) {
		Write-ActivityLog -Category 'APP' -Message ("Help file not found below {0}" -f $script:helpPath) -Force
		Show-AppMessage -Text (Get-UiTextFormatted 'HelpFileMissing' @($script:helpPath)) -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
		return
	}
	$markdown = [System.IO.File]::ReadAllText($helpFile, [System.Text.Encoding]::UTF8)

	$helpForm = New-Object System.Windows.Forms.Form
	try {
		# Designed at 96 DPI, scaled by Windows Forms on high-DPI screens.
		$helpForm.AutoScaleDimensions = New-Object System.Drawing.SizeF(96, 96)
		$helpForm.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Dpi
		$helpForm.Text = $helpTitle
		$helpForm.StartPosition = 'CenterParent'
		$helpForm.FormBorderStyle = 'FixedDialog'
		$helpForm.MaximizeBox = $false
		$helpForm.MinimizeBox = $false
		$helpForm.ShowInTaskbar = $false
		$helpForm.TopMost = $true
		$helpForm.BackColor = [System.Drawing.Color]::White
		$helpForm.ClientSize = New-Object System.Drawing.Size(720, 520)

		$helpText = New-Object System.Windows.Forms.RichTextBox
		$helpText.ReadOnly = $true
		$helpText.DetectUrls = $false
		$helpText.BorderStyle = 'None'
		$helpText.BackColor = [System.Drawing.Color]::White
		$helpText.ScrollBars = 'Vertical'
		$helpText.Location = New-Object System.Drawing.Point(20, 16)
		$helpText.Size = New-Object System.Drawing.Size(680, 444)
		$helpText.Anchor = [System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left -bor [System.Windows.Forms.AnchorStyles]::Right
		try {
			$helpText.Rtf = ConvertFrom-HelpMarkdown -Markdown $markdown
		} catch {
			# Show the Markdown as plain text rather than nothing.
			Write-ActivityLog -Category 'APP' -Message ("Help could not be rendered: {0}" -f $_.Exception.Message) -Force
			$helpText.Font = New-Object System.Drawing.Font('Segoe UI', 10)
			$helpText.Text = $markdown
		}

		$buttonOk = New-Object System.Windows.Forms.Button
		$buttonOk.Text = (Get-UiText 'ButtonOk')
		$buttonOk.Size = New-Object System.Drawing.Size(100, 32)
		$buttonOk.Location = New-Object System.Drawing.Point(600, 474)
		$buttonOk.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Right
		$buttonOk.DialogResult = [System.Windows.Forms.DialogResult]::OK

		# Info & license (version, copyright, license text).
		$buttonAbout = New-Object System.Windows.Forms.Button
		$buttonAbout.UseMnemonic = $false
		$buttonAbout.Text = (Get-UiText 'ButtonAbout')
		$buttonAbout.Size = New-Object System.Drawing.Size(220, 32)
		$buttonAbout.Location = New-Object System.Drawing.Point(20, 474)
		$buttonAbout.Anchor = [System.Windows.Forms.AnchorStyles]::Bottom -bor [System.Windows.Forms.AnchorStyles]::Left
		$buttonAbout.Add_Click({ Show-AboutDialog -Owner $helpForm })

		$helpForm.AcceptButton = $buttonOk
		$helpForm.CancelButton = $buttonOk
		$helpForm.Controls.AddRange(@($helpText, $buttonAbout, $buttonOk))
		$helpForm.Add_Shown({ $buttonOk.Focus() | Out-Null })
		$helpForm.PerformAutoScale()
		$helpForm.ShowDialog($script:form) | Out-Null
	} finally {
		$helpForm.Dispose()
	}
}

function Get-LicenseText {
	<#
		.SYNOPSIS
			Full license text (file LICENSE next to the main script) with Windows line breaks,
			as a TextBox needs them. If the file is missing, returns a note with the official
			address of the license.
	#>
	param([string]$Path = $script:licensePath)
	if (-not [string]::IsNullOrWhiteSpace($Path) -and (Test-Path -LiteralPath $Path -PathType Leaf)) {
		try {
			$text = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
			return ($text -replace "`r?`n", "`r`n")
		} catch {
			Write-ActivityLog -Category 'APP' -Message ("License file could not be read: {0}" -f $_.Exception.Message) -Force
		}
	} else {
		Write-ActivityLog -Category 'APP' -Message ("License file not found: {0}" -f $Path) -Force
	}
	return (Get-UiTextFormatted 'AboutLicenseMissing' @($Path, $script:licenseUrl))
}

function Get-AboutText {
	<#
		.SYNOPSIS
			Copyright, license summary (UI language) and addresses for the info dialog.
	#>
	$lines = @(
		$script:appCopyright
		''
		(Get-UiTextFormatted 'AboutLicenseSummary' @())
		''
		(Get-UiTextFormatted 'AboutSourceCode' @($script:appSourceUrl))
		(Get-UiTextFormatted 'AboutCommercialLicense' @($script:appContactEmail))
		(Get-UiTextFormatted 'AboutWebsite' @($script:appWebsiteUrl))
	)
	return ($lines -join [Environment]::NewLine)
}

function Show-AboutDialog {
	<#
		.SYNOPSIS
			Info & license: program name and version, copyright, license summary in the UI
			language and the full license text (LICENSE, English original).
			Addresses are plain, selectable text: the kiosk must not open a browser or a mail
			program (same rule as the help).
	#>
	param([System.Windows.Forms.IWin32Window]$Owner = $script:form)
	$aboutForm = New-Object System.Windows.Forms.Form
	try {
		# Designed at 96 DPI, scaled by Windows Forms on high-DPI screens.
		$aboutForm.AutoScaleDimensions = New-Object System.Drawing.SizeF(96, 96)
		$aboutForm.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Dpi
		$aboutForm.Text = (Get-UiText 'AboutTitle')
		$aboutForm.StartPosition = 'CenterParent'
		$aboutForm.FormBorderStyle = 'FixedDialog'
		$aboutForm.MaximizeBox = $false
		$aboutForm.MinimizeBox = $false
		$aboutForm.ShowInTaskbar = $false
		$aboutForm.TopMost = $true
		$aboutForm.BackColor = [System.Drawing.Color]::White
		$aboutForm.ClientSize = New-Object System.Drawing.Size(720, 604)

		$labelProduct = New-Object System.Windows.Forms.Label
		$labelProduct.AutoSize = $true
		$labelProduct.UseMnemonic = $false
		$labelProduct.Font = New-Object System.Drawing.Font('Segoe UI', 14, [System.Drawing.FontStyle]::Bold)
		$labelProduct.Location = New-Object System.Drawing.Point(18, 14)
		$labelProduct.Text = ('{0}  {1}  {2}' -f $script:appProductName, [char]0x2013, [string]::Format((Get-UiText 'LabelVersion'), $script:appVersion))

		# RichTextBox: selectable (addresses can be copied), scroll bar only when needed.
		$textInfo = New-Object System.Windows.Forms.RichTextBox
		$textInfo.ReadOnly = $true
		$textInfo.DetectUrls = $false
		$textInfo.BorderStyle = 'None'
		$textInfo.BackColor = [System.Drawing.Color]::White
		$textInfo.ScrollBars = 'Vertical'
		$textInfo.Font = New-Object System.Drawing.Font('Segoe UI', 10)
		$textInfo.Location = New-Object System.Drawing.Point(20, 54)
		$textInfo.Size = New-Object System.Drawing.Size(680, 200)
		$textInfo.Text = Get-AboutText

		$labelLicense = New-Object System.Windows.Forms.Label
		$labelLicense.AutoSize = $true
		$labelLicense.UseMnemonic = $false
		$labelLicense.Font = New-Object System.Drawing.Font('Segoe UI', 9, [System.Drawing.FontStyle]::Bold)
		$labelLicense.Location = New-Object System.Drawing.Point(18, 262)
		$labelLicense.Text = (Get-UiText 'AboutLicenseTextLabel')

		$textLicense = New-Object System.Windows.Forms.TextBox
		$textLicense.Multiline = $true
		$textLicense.ReadOnly = $true
		$textLicense.WordWrap = $false
		$textLicense.ScrollBars = 'Both'
		$textLicense.BackColor = [System.Drawing.Color]::FromArgb(248, 248, 248)
		$textLicense.Font = New-Object System.Drawing.Font('Consolas', 9)
		$textLicense.Location = New-Object System.Drawing.Point(20, 286)
		$textLicense.Size = New-Object System.Drawing.Size(680, 258)
		$textLicense.Text = Get-LicenseText

		$buttonAboutClose = New-Object System.Windows.Forms.Button
		$buttonAboutClose.Text = (Get-UiText 'ButtonOk')
		$buttonAboutClose.Size = New-Object System.Drawing.Size(100, 32)
		$buttonAboutClose.Location = New-Object System.Drawing.Point(600, 558)
		$buttonAboutClose.DialogResult = [System.Windows.Forms.DialogResult]::OK

		$aboutForm.AcceptButton = $buttonAboutClose
		$aboutForm.CancelButton = $buttonAboutClose
		$aboutForm.Controls.AddRange(@($labelProduct, $textInfo, $labelLicense, $textLicense, $buttonAboutClose))
		$aboutForm.Add_Shown({
			# Start at the top of the license text without a selection.
			$textLicense.Select(0, 0)
			$buttonAboutClose.Focus() | Out-Null
		})
		Write-ActivityLog -Category 'APP' -Message 'Info dialog opened.'
		$aboutForm.PerformAutoScale()
		$aboutForm.ShowDialog($Owner) | Out-Null
	} finally {
		$aboutForm.Dispose()
	}
}
