# MainForm.designer.ps1 - layout of the main window (PowerShell Pro Tools form designer)
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------
[void][System.Reflection.Assembly]::Load('System.Drawing, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b03f5f7f11d50a3a')
[void][System.Reflection.Assembly]::Load('System.Windows.Forms, Version=4.0.0.0, Culture=neutral, PublicKeyToken=b77a5c561934e089')
$form = New-Object -TypeName System.Windows.Forms.Form
[System.Windows.Forms.Label]$labelDeviceName = $null
[System.Windows.Forms.Label]$labelDeviceIp = $null
[System.Windows.Forms.Label]$labelDateTime = $null
[System.Windows.Forms.Button]$buttonHelp = $null
[System.Windows.Forms.Panel]$titleBar = $null
[System.Windows.Forms.Label]$titleLabel = $null
[System.Windows.Forms.TabControl]$tabControl = $null
[System.Windows.Forms.TabPage]$tabConnection = $null
[System.Windows.Forms.TabPage]$tabSettings = $null
[System.Windows.Forms.TabPage]$tabInstallation = $null
[System.Windows.Forms.Panel]$panelSettings = $null
[System.Windows.Forms.Panel]$panelInstallation = $null
[System.Windows.Forms.Panel]$panelConnection = $null
[System.Windows.Forms.GroupBox]$groupProgram = $null
[System.Windows.Forms.GroupBox]$groupRdp = $null
[System.Windows.Forms.GroupBox]$groupInstallation = $null
[System.Windows.Forms.GroupBox]$groupOverride = $null
[System.Windows.Forms.Label]$labelIp = $null
[System.Windows.Forms.ComboBox]$comboBoxIp = $null
[System.Windows.Forms.Label]$labelConnectionHint = $null
[System.Windows.Forms.CheckBox]$checkFullscreen = $null
[System.Windows.Forms.CheckBox]$checkAdmin = $null
[System.Windows.Forms.CheckBox]$checkMultiMon = $null
[System.Windows.Forms.CheckBox]$checkSpan = $null
[System.Windows.Forms.CheckBox]$checkPromptCreds = $null
[System.Windows.Forms.CheckBox]$checkPublicMode = $null
[System.Windows.Forms.CheckBox]$checkRestrictedAdmin = $null
[System.Windows.Forms.Label]$labelResolution = $null
[System.Windows.Forms.ComboBox]$comboResolution = $null
[System.Windows.Forms.CheckBox]$checkClipboard = $null
[System.Windows.Forms.CheckBox]$checkPrinters = $null
[System.Windows.Forms.CheckBox]$checkCertIgnore = $null
[System.Windows.Forms.CheckBox]$checkAudioPlayback = $null
[System.Windows.Forms.CheckBox]$checkMicrophone = $null
[System.Windows.Forms.CheckBox]$checkCamera = $null
[System.Windows.Forms.CheckBox]$checkSmartCards = $null
[System.Windows.Forms.CheckBox]$checkWebAuthn = $null
[System.Windows.Forms.CheckBox]$checkDebugLog = $null
[System.Windows.Forms.Button]$buttonOpenLogFolder = $null
[System.Windows.Forms.Button]$buttonOpenDebugLog = $null
[System.Windows.Forms.Label]$labelDefaultIp = $null
[System.Windows.Forms.TextBox]$textBoxDefaultIp = $null
[System.Windows.Forms.Button]$buttonApplyDefaultIp = $null
[System.Windows.Forms.CheckBox]$checkFixedIp = $null
[System.Windows.Forms.Label]$labelAutoConnectSeconds = $null
[System.Windows.Forms.NumericUpDown]$numericAutoConnect = $null
[System.Windows.Forms.Label]$labelShutdownSeconds = $null
[System.Windows.Forms.NumericUpDown]$numericShutdownDelay = $null
[System.Windows.Forms.Button]$buttonConnect = $null
[System.Windows.Forms.Button]$buttonShutdown = $null
[System.Windows.Forms.Button]$buttonRestart = $null
[System.Windows.Forms.Button]$buttonCancelShutdown = $null
[System.Windows.Forms.Button]$buttonClose = $null
[System.Windows.Forms.Button]$buttonLockAdmin = $null
[System.Windows.Forms.Label]$labelLanguage = $null
[System.Windows.Forms.ComboBox]$comboLanguage = $null
[System.Windows.Forms.Button]$buttonApplyLanguage = $null
[System.Windows.Forms.Button]$buttonInstallAutoLogin = $null
[System.Windows.Forms.Button]$buttonInstallAutoStart = $null
[System.Windows.Forms.Button]$buttonInstallPcNameWorkgroup = $null
[System.Windows.Forms.Button]$buttonInstallPowerOptions = $null
[System.Windows.Forms.Button]$buttonInstallWindowsUpdates = $null
[System.Windows.Forms.Button]$buttonLaunchExplorer = $null
[System.Windows.Forms.Button]$buttonOpenControlPanel = $null
[System.Windows.Forms.Button]$buttonSetAdminPin = $null
function InitializeComponent
{
$labelDeviceName = (New-Object -TypeName System.Windows.Forms.Label)
$labelDeviceIp = (New-Object -TypeName System.Windows.Forms.Label)
$labelDateTime = (New-Object -TypeName System.Windows.Forms.Label)
$buttonHelp = (New-Object -TypeName System.Windows.Forms.Button)
$titleBar = (New-Object -TypeName System.Windows.Forms.Panel)
$titleLabel = (New-Object -TypeName System.Windows.Forms.Label)
$tabControl = (New-Object -TypeName System.Windows.Forms.TabControl)
$tabConnection = (New-Object -TypeName System.Windows.Forms.TabPage)
$tabSettings = (New-Object -TypeName System.Windows.Forms.TabPage)
$tabInstallation = (New-Object -TypeName System.Windows.Forms.TabPage)
$panelSettings = (New-Object -TypeName System.Windows.Forms.Panel)
$panelInstallation = (New-Object -TypeName System.Windows.Forms.Panel)
$panelConnection = (New-Object -TypeName System.Windows.Forms.Panel)
$groupProgram = (New-Object -TypeName System.Windows.Forms.GroupBox)
$groupRdp = (New-Object -TypeName System.Windows.Forms.GroupBox)
$groupInstallation = (New-Object -TypeName System.Windows.Forms.GroupBox)
$groupOverride = (New-Object -TypeName System.Windows.Forms.GroupBox)
$labelIp = (New-Object -TypeName System.Windows.Forms.Label)
$comboBoxIp = (New-Object -TypeName System.Windows.Forms.ComboBox)
$labelConnectionHint = (New-Object -TypeName System.Windows.Forms.Label)
$checkFullscreen = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkAdmin = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkMultiMon = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkSpan = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkPromptCreds = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkPublicMode = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkRestrictedAdmin = (New-Object -TypeName System.Windows.Forms.CheckBox)
$labelResolution = (New-Object -TypeName System.Windows.Forms.Label)
$comboResolution = (New-Object -TypeName System.Windows.Forms.ComboBox)
$checkClipboard = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkPrinters = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkCertIgnore = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkAudioPlayback = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkMicrophone = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkCamera = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkSmartCards = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkWebAuthn = (New-Object -TypeName System.Windows.Forms.CheckBox)
$checkDebugLog = (New-Object -TypeName System.Windows.Forms.CheckBox)
$buttonOpenLogFolder = (New-Object -TypeName System.Windows.Forms.Button)
$buttonOpenDebugLog = (New-Object -TypeName System.Windows.Forms.Button)
$labelDefaultIp = (New-Object -TypeName System.Windows.Forms.Label)
$textBoxDefaultIp = (New-Object -TypeName System.Windows.Forms.TextBox)
$buttonApplyDefaultIp = (New-Object -TypeName System.Windows.Forms.Button)
$checkFixedIp = (New-Object -TypeName System.Windows.Forms.CheckBox)
$labelAutoConnectSeconds = (New-Object -TypeName System.Windows.Forms.Label)
$numericAutoConnect = (New-Object -TypeName System.Windows.Forms.NumericUpDown)
$labelShutdownSeconds = (New-Object -TypeName System.Windows.Forms.Label)
$numericShutdownDelay = (New-Object -TypeName System.Windows.Forms.NumericUpDown)
$buttonConnect = (New-Object -TypeName System.Windows.Forms.Button)
$buttonShutdown = (New-Object -TypeName System.Windows.Forms.Button)
$buttonRestart = (New-Object -TypeName System.Windows.Forms.Button)
$buttonCancelShutdown = (New-Object -TypeName System.Windows.Forms.Button)
$buttonClose = (New-Object -TypeName System.Windows.Forms.Button)
$buttonLockAdmin = (New-Object -TypeName System.Windows.Forms.Button)
$labelLanguage = (New-Object -TypeName System.Windows.Forms.Label)
$comboLanguage = (New-Object -TypeName System.Windows.Forms.ComboBox)
$buttonApplyLanguage = (New-Object -TypeName System.Windows.Forms.Button)
$buttonInstallAutoLogin = (New-Object -TypeName System.Windows.Forms.Button)
$buttonInstallAutoStart = (New-Object -TypeName System.Windows.Forms.Button)
$buttonInstallPcNameWorkgroup = (New-Object -TypeName System.Windows.Forms.Button)
$buttonInstallPowerOptions = (New-Object -TypeName System.Windows.Forms.Button)
$buttonInstallWindowsUpdates = (New-Object -TypeName System.Windows.Forms.Button)
$buttonLaunchExplorer = (New-Object -TypeName System.Windows.Forms.Button)
$buttonOpenControlPanel = (New-Object -TypeName System.Windows.Forms.Button)
$buttonSetAdminPin = (New-Object -TypeName System.Windows.Forms.Button)
$titleBar.SuspendLayout()
$tabControl.SuspendLayout()
$tabConnection.SuspendLayout()
$tabSettings.SuspendLayout()
$tabInstallation.SuspendLayout()
$panelSettings.SuspendLayout()
$panelInstallation.SuspendLayout()
$panelConnection.SuspendLayout()
$groupProgram.SuspendLayout()
$groupRdp.SuspendLayout()
$groupInstallation.SuspendLayout()
$groupOverride.SuspendLayout()
([System.ComponentModel.ISupportInitialize]$numericAutoConnect).BeginInit()
([System.ComponentModel.ISupportInitialize]$numericShutdownDelay).BeginInit()
$form.SuspendLayout()
#
#labelDeviceName
#
$labelDeviceName.AutoSize = $true
$labelDeviceName.ForeColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]50),([System.Int32][System.Byte]50),([System.Int32][System.Byte]50))
$labelDeviceName.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]40,[System.Int32]50))
$labelDeviceName.Name = [System.String]'labelDeviceName'
$labelDeviceName.TabIndex = [System.Int32]0
$labelDeviceName.Text = [System.String]'PC-Name:    -'
#
#labelDeviceIp
#
$labelDeviceIp.AutoSize = $true
$labelDeviceIp.ForeColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]80),([System.Int32][System.Byte]80),([System.Int32][System.Byte]80))
$labelDeviceIp.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]40,[System.Int32]75))
$labelDeviceIp.Name = [System.String]'labelDeviceIp'
$labelDeviceIp.TabIndex = [System.Int32]1
$labelDeviceIp.Text = [System.String]'IP-Adresse: -'
#
#labelDateTime
#
$labelDateTime.Anchor = ([System.Windows.Forms.AnchorStyles][System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right)
$labelDateTime.AutoSize = $false
$labelDateTime.ForeColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]50),([System.Int32][System.Byte]50),([System.Int32][System.Byte]50))
$labelDateTime.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]466,[System.Int32]46))
$labelDateTime.Name = [System.String]'labelDateTime'
$labelDateTime.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]260,[System.Int32]32))
$labelDateTime.TabIndex = [System.Int32]2
$labelDateTime.Text = [System.String]'01.01.2026 00:00:00'
$labelDateTime.TextAlign = [System.Drawing.ContentAlignment]::MiddleRight
#
#buttonHelp
#
$buttonHelp.Anchor = ([System.Windows.Forms.AnchorStyles][System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right)
$buttonHelp.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]245),([System.Int32][System.Byte]247),([System.Int32][System.Byte]250))
$buttonHelp.Cursor = [System.Windows.Forms.Cursors]::Hand
$buttonHelp.FlatAppearance.BorderColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]180),([System.Int32][System.Byte]180),([System.Int32][System.Byte]180))
$buttonHelp.FlatAppearance.BorderSize = [System.Int32]1
$buttonHelp.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonHelp.Font = (New-Object -TypeName System.Drawing.Font -ArgumentList @([System.String]'Segoe UI',[System.Single]12,[System.Drawing.FontStyle]::Bold,[System.Drawing.GraphicsUnit]::Point,([System.Byte][System.Byte]0)))
$buttonHelp.ForeColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]50),([System.Int32][System.Byte]50),([System.Int32][System.Byte]50))
$buttonHelp.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]738,[System.Int32]46))
$buttonHelp.Name = [System.String]'buttonHelp'
$buttonHelp.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]32,[System.Int32]32))
$buttonHelp.TabStop = $false
$buttonHelp.Text = [System.String]'?'
$buttonHelp.add_Click($buttonHelp_Click)
#
#titleBar
#
$titleBar.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]234),([System.Int32][System.Byte]240))
$titleBar.Controls.Add($titleLabel)
$titleBar.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]0,[System.Int32]0))
$titleBar.Name = [System.String]'titleBar'
$titleBar.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]800,[System.Int32]40))
$titleBar.add_MouseDown($titleBar_MouseDown)
#
#titleLabel
#
$titleLabel.AutoSize = $false
$titleLabel.Font = (New-Object -TypeName System.Drawing.Font -ArgumentList @([System.String]'Segoe UI',[System.Single]13,[System.Drawing.FontStyle]::Bold,[System.Drawing.GraphicsUnit]::Point,([System.Byte][System.Byte]0)))
$titleLabel.ForeColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]30),([System.Int32][System.Byte]30),([System.Int32][System.Byte]30))
$titleLabel.Name = [System.String]'titleLabel'
$titleLabel.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]800,[System.Int32]40))
$titleLabel.Text = [System.String]'MKITS-ThinClient'
$titleLabel.TextAlign = [System.Drawing.ContentAlignment]::MiddleCenter
$titleLabel.add_MouseDown($titleBar_MouseDown)
#
#tabControl
#
$tabControl.Controls.Add($tabConnection)
$tabControl.Controls.Add($tabSettings)
$tabControl.Controls.Add($tabInstallation)
$tabControl.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]30,[System.Int32]120))
$tabControl.Name = [System.String]'tabControl'
$tabControl.SelectedIndex = [System.Int32]0
$tabControl.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]740,[System.Int32]470))
$tabControl.TabIndex = [System.Int32]3
#
#tabConnection
#
$tabConnection.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]245),([System.Int32][System.Byte]247),([System.Int32][System.Byte]250))
$tabConnection.Controls.Add($panelConnection)
$tabConnection.Controls.Add($buttonShutdown)
$tabConnection.Controls.Add($buttonRestart)
$tabConnection.Controls.Add($buttonCancelShutdown)
$tabConnection.Name = [System.String]'tabConnection'
$tabConnection.Text = [System.String]'Verbindung'
#
#tabSettings
#
$tabSettings.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]245),([System.Int32][System.Byte]247),([System.Int32][System.Byte]250))
$tabSettings.Controls.Add($panelSettings)
$tabSettings.Name = [System.String]'tabSettings'
$tabSettings.Text = [System.String]'Einstellungen'
#
#tabInstallation
#
$tabInstallation.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]245),([System.Int32][System.Byte]247),([System.Int32][System.Byte]250))
$tabInstallation.Controls.Add($panelInstallation)
$tabInstallation.Name = [System.String]'tabInstallation'
$tabInstallation.Text = [System.String]'Installation'
#
#panelSettings
#
$panelSettings.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]255),([System.Int32][System.Byte]255),([System.Int32][System.Byte]255))
$panelSettings.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$panelSettings.Controls.Add($groupProgram)
$panelSettings.Controls.Add($groupRdp)
$panelSettings.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]30,[System.Int32]15))
$panelSettings.Name = [System.String]'panelSettings'
$panelSettings.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]680,[System.Int32]420))
#
#panelInstallation
#
$panelInstallation.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]255),([System.Int32][System.Byte]255),([System.Int32][System.Byte]255))
$panelInstallation.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$panelInstallation.Controls.Add($groupInstallation)
$panelInstallation.Controls.Add($groupOverride)
$panelInstallation.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]30,[System.Int32]15))
$panelInstallation.Name = [System.String]'panelInstallation'
$panelInstallation.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]680,[System.Int32]400))
#
#panelConnection
#
$panelConnection.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]255),([System.Int32][System.Byte]255),([System.Int32][System.Byte]255))
$panelConnection.BorderStyle = [System.Windows.Forms.BorderStyle]::FixedSingle
$panelConnection.Controls.Add($labelIp)
$panelConnection.Controls.Add($comboBoxIp)
$panelConnection.Controls.Add($labelConnectionHint)
$panelConnection.Controls.Add($buttonConnect)
$panelConnection.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]50,[System.Int32]105))
$panelConnection.Name = [System.String]'panelConnection'
$panelConnection.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]640,[System.Int32]140))
#
#groupProgram
#
$groupProgram.Controls.Add($labelDefaultIp)
$groupProgram.Controls.Add($textBoxDefaultIp)
$groupProgram.Controls.Add($buttonApplyDefaultIp)
$groupProgram.Controls.Add($checkFixedIp)
$groupProgram.Controls.Add($labelAutoConnectSeconds)
$groupProgram.Controls.Add($numericAutoConnect)
$groupProgram.Controls.Add($labelShutdownSeconds)
$groupProgram.Controls.Add($numericShutdownDelay)
$groupProgram.Controls.Add($labelLanguage)
$groupProgram.Controls.Add($comboLanguage)
$groupProgram.Controls.Add($buttonApplyLanguage)
$groupProgram.Controls.Add($checkDebugLog)
$groupProgram.Controls.Add($buttonOpenLogFolder)
$groupProgram.Controls.Add($buttonOpenDebugLog)
$groupProgram.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]0,[System.Int32]0))
$groupProgram.Name = [System.String]'groupProgram'
$groupProgram.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]680,[System.Int32]215))
$groupProgram.Text = [System.String]'App-Einstellungen'
#
#groupRdp
#
$groupRdp.Controls.Add($checkFullscreen)
$groupRdp.Controls.Add($checkAdmin)
$groupRdp.Controls.Add($checkMultiMon)
$groupRdp.Controls.Add($checkSpan)
$groupRdp.Controls.Add($checkPromptCreds)
$groupRdp.Controls.Add($checkPublicMode)
$groupRdp.Controls.Add($checkRestrictedAdmin)
$groupRdp.Controls.Add($labelResolution)
$groupRdp.Controls.Add($comboResolution)
$groupRdp.Controls.Add($checkClipboard)
$groupRdp.Controls.Add($checkPrinters)
$groupRdp.Controls.Add($checkCertIgnore)
$groupRdp.Controls.Add($checkAudioPlayback)
$groupRdp.Controls.Add($checkMicrophone)
$groupRdp.Controls.Add($checkCamera)
$groupRdp.Controls.Add($checkSmartCards)
$groupRdp.Controls.Add($checkWebAuthn)
$groupRdp.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]0,[System.Int32]225))
$groupRdp.Name = [System.String]'groupRdp'
$groupRdp.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]680,[System.Int32]195))
$groupRdp.Text = [System.String]'RDP-Einstellungen'
#
#groupInstallation
#
$groupInstallation.Controls.Add($buttonInstallPcNameWorkgroup)
$groupInstallation.Controls.Add($buttonInstallPowerOptions)
$groupInstallation.Controls.Add($buttonInstallWindowsUpdates)
$groupInstallation.Controls.Add($buttonInstallAutoLogin)
$groupInstallation.Controls.Add($buttonInstallAutoStart)
$groupInstallation.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]0,[System.Int32]0))
$groupInstallation.Name = [System.String]'groupInstallation'
$groupInstallation.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]680,[System.Int32]255))
$groupInstallation.Text = [System.String]'Installation'
#
#groupOverride
#
$groupOverride.Controls.Add($buttonLaunchExplorer)
$groupOverride.Controls.Add($buttonOpenControlPanel)
$groupOverride.Controls.Add($buttonSetAdminPin)
$groupOverride.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]0,[System.Int32]262))
$groupOverride.Name = [System.String]'groupOverride'
$groupOverride.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]680,[System.Int32]125))
$groupOverride.Text = [System.String]'Übersteuerung'
#
#labelIp
#
$labelIp.AutoSize = $true
$labelIp.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]18))
$labelIp.Name = [System.String]'labelIp'
$labelIp.TabIndex = [System.Int32]0
$labelIp.Text = [System.String]'Remote Desktop Server-Adresse'
#
#comboBoxIp
#
$comboBoxIp.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDown
$comboBoxIp.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$comboBoxIp.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]50))
$comboBoxIp.MaxLength = [System.Int32]255
$comboBoxIp.Name = [System.String]'comboBoxIp'
$comboBoxIp.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]360,[System.Int32]32))
$comboBoxIp.Sorted = $false
$comboBoxIp.TabIndex = [System.Int32]1
$comboBoxIp.add_TextChanged($comboBoxIp_TextChanged)
$comboBoxIp.add_KeyDown($comboBoxIp_KeyDown)
#
#labelConnectionHint
#
$labelConnectionHint.AutoSize = $true
$labelConnectionHint.Font = (New-Object -TypeName System.Drawing.Font -ArgumentList @([System.String]'Segoe UI',[System.Single]9,[System.Drawing.FontStyle]::Regular,[System.Drawing.GraphicsUnit]::Point,([System.Byte][System.Byte]0)))
$labelConnectionHint.ForeColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]120),([System.Int32][System.Byte]120),([System.Int32][System.Byte]120))
$labelConnectionHint.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]90))
$labelConnectionHint.Name = [System.String]'labelConnectionHint'
$labelConnectionHint.TabIndex = [System.Int32]2
$labelConnectionHint.Text = [System.String]'Tipp: IP oder DNS-Name, optional mit :Port'
#
#checkFullscreen
#
$checkFullscreen.AutoSize = $true
$checkFullscreen.Checked = $true
$checkFullscreen.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]65))
$checkFullscreen.Name = [System.String]'checkFullscreen'
$checkFullscreen.TabIndex = [System.Int32]2
$checkFullscreen.Text = [System.String]'Vollbild'
$checkFullscreen.add_CheckedChanged($settingControl_Changed)
#
#checkAdmin
#
$checkAdmin.AutoSize = $true
$checkAdmin.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]90))
$checkAdmin.Name = [System.String]'checkAdmin'
$checkAdmin.TabIndex = [System.Int32]3
$checkAdmin.Text = [System.String]'Admin (Console)'
$checkAdmin.add_CheckedChanged($checkAdmin_CheckedChanged)
#
#checkMultiMon
#
$checkMultiMon.AutoSize = $true
$checkMultiMon.Checked = $true
$checkMultiMon.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]115))
$checkMultiMon.Name = [System.String]'checkMultiMon'
$checkMultiMon.TabIndex = [System.Int32]4
$checkMultiMon.Text = [System.String]'Multi-Monitor'
$checkMultiMon.add_CheckedChanged($checkMultiMon_CheckedChanged)
#
#checkSpan
#
$checkSpan.AutoSize = $true
$checkSpan.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]140))
$checkSpan.Name = [System.String]'checkSpan'
$checkSpan.TabIndex = [System.Int32]5
$checkSpan.Text = [System.String]'Spanning'
$checkSpan.add_CheckedChanged($checkSpan_CheckedChanged)
#
#checkPromptCreds
#
$checkPromptCreds.AutoSize = $true
$checkPromptCreds.Checked = $true
$checkPromptCreds.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]260,[System.Int32]140))
$checkPromptCreds.Name = [System.String]'checkPromptCreds'
$checkPromptCreds.TabIndex = [System.Int32]6
$checkPromptCreds.Text = [System.String]'Anmeldedaten abfragen'
$checkPromptCreds.add_CheckedChanged($settingControl_Changed)
#
#checkPublicMode
#
$checkPublicMode.AutoSize = $true
$checkPublicMode.Checked = $true
$checkPublicMode.Enabled = $true
$checkPublicMode.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]500,[System.Int32]32))
$checkPublicMode.Name = [System.String]'checkPublicMode'
$checkPublicMode.TabIndex = [System.Int32]7
$checkPublicMode.Text = [System.String]'Public Mode'
$checkPublicMode.add_CheckedChanged($settingControl_Changed)
#
#checkRestrictedAdmin
#
$checkRestrictedAdmin.AutoSize = $true
$checkRestrictedAdmin.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]500,[System.Int32]65))
$checkRestrictedAdmin.Name = [System.String]'checkRestrictedAdmin'
$checkRestrictedAdmin.TabIndex = [System.Int32]8
$checkRestrictedAdmin.Text = [System.String]'Restricted Admin'
$checkRestrictedAdmin.add_CheckedChanged($checkRestrictedAdmin_CheckedChanged)
#
#labelResolution
#
$labelResolution.AutoSize = $true
$labelResolution.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]32))
$labelResolution.Name = [System.String]'labelResolution'
$labelResolution.TabIndex = [System.Int32]9
$labelResolution.Text = [System.String]'Bildschirmauflösung:'
#
#comboResolution
#
$comboResolution.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$comboResolution.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]260,[System.Int32]28))
$comboResolution.Name = [System.String]'comboResolution'
$comboResolution.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]180,[System.Int32]28))
$comboResolution.TabIndex = [System.Int32]10
$comboResolution.add_SelectedIndexChanged($settingControl_Changed)
#
#checkClipboard
#
$checkClipboard.AutoSize = $true
$checkClipboard.Checked = $true
$checkClipboard.Enabled = $true
$checkClipboard.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]260,[System.Int32]65))
$checkClipboard.Name = [System.String]'checkClipboard'
$checkClipboard.TabIndex = [System.Int32]11
$checkClipboard.Text = [System.String]'Zwischenablage'
$checkClipboard.add_CheckedChanged($settingControl_Changed)
#
#checkPrinters
#
$checkPrinters.AutoSize = $true
$checkPrinters.Enabled = $true
$checkPrinters.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]260,[System.Int32]90))
$checkPrinters.Name = [System.String]'checkPrinters'
$checkPrinters.TabIndex = [System.Int32]12
$checkPrinters.Text = [System.String]'Drucker'
$checkPrinters.add_CheckedChanged($settingControl_Changed)
#
#checkCertIgnore
#
$checkCertIgnore.AutoSize = $true
$checkCertIgnore.Checked = $false
$checkCertIgnore.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]260,[System.Int32]115))
$checkCertIgnore.Name = [System.String]'checkCertIgnore'
$checkCertIgnore.TabIndex = [System.Int32]13
$checkCertIgnore.Text = [System.String]'Zertifikatsfehler ignorieren'
$checkCertIgnore.add_CheckedChanged($checkCertIgnore_CheckedChanged)
#
#checkAudioPlayback
#
$checkAudioPlayback.AutoSize = $true
$checkAudioPlayback.Checked = $true
$checkAudioPlayback.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]500,[System.Int32]90))
$checkAudioPlayback.Name = [System.String]'checkAudioPlayback'
$checkAudioPlayback.TabIndex = [System.Int32]14
$checkAudioPlayback.Text = [System.String]'Ton wiedergeben'
$checkAudioPlayback.add_CheckStateChanged($settingControl_Changed)
#
#checkMicrophone
#
$checkMicrophone.AutoSize = $true
$checkMicrophone.Checked = $true
$checkMicrophone.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]500,[System.Int32]115))
$checkMicrophone.Name = [System.String]'checkMicrophone'
$checkMicrophone.TabIndex = [System.Int32]15
$checkMicrophone.Text = [System.String]'Mikrofon'
$checkMicrophone.add_CheckedChanged($settingControl_Changed)
#
#checkCamera
#
$checkCamera.AutoSize = $true
$checkCamera.Checked = $true
$checkCamera.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]500,[System.Int32]140))
$checkCamera.Name = [System.String]'checkCamera'
$checkCamera.TabIndex = [System.Int32]16
$checkCamera.Text = [System.String]'Kamera/Webcam'
$checkCamera.add_CheckedChanged($settingControl_Changed)
#
#checkSmartCards
#
$checkSmartCards.AutoSize = $true
$checkSmartCards.Checked = $true
$checkSmartCards.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]165))
$checkSmartCards.Name = [System.String]'checkSmartCards'
$checkSmartCards.TabIndex = [System.Int32]17
$checkSmartCards.Text = [System.String]'Smartcards'
$checkSmartCards.add_CheckedChanged($settingControl_Changed)
#
#checkWebAuthn
#
$checkWebAuthn.AutoSize = $true
$checkWebAuthn.Checked = $true
$checkWebAuthn.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]260,[System.Int32]165))
$checkWebAuthn.Name = [System.String]'checkWebAuthn'
$checkWebAuthn.TabIndex = [System.Int32]18
$checkWebAuthn.Text = [System.String]'WebAuthn (Passkeys)'
$checkWebAuthn.add_CheckedChanged($settingControl_Changed)
#
#checkDebugLog
#
$checkDebugLog.AutoSize = $true
$checkDebugLog.Checked = $false
$checkDebugLog.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]170))
$checkDebugLog.Name = [System.String]'checkDebugLog'
$checkDebugLog.TabIndex = [System.Int32]21
$checkDebugLog.Text = [System.String]'Debug-Log'
$checkDebugLog.add_CheckedChanged($checkDebugLog_CheckedChanged)
#
#buttonOpenLogFolder
#
$buttonOpenLogFolder.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonOpenLogFolder.FlatAppearance.BorderSize = [System.Int32]0
$buttonOpenLogFolder.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonOpenLogFolder.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]260,[System.Int32]166))
$buttonOpenLogFolder.Name = [System.String]'buttonOpenLogFolder'
$buttonOpenLogFolder.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]180,[System.Int32]30))
$buttonOpenLogFolder.TabIndex = [System.Int32]22
$buttonOpenLogFolder.Text = [System.String]'Log-Pfad öffnen'
$buttonOpenLogFolder.add_Click($buttonOpenLogFolder_Click)
#
#buttonOpenDebugLog
#
$buttonOpenDebugLog.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonOpenDebugLog.FlatAppearance.BorderSize = [System.Int32]0
$buttonOpenDebugLog.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonOpenDebugLog.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]450,[System.Int32]166))
$buttonOpenDebugLog.Name = [System.String]'buttonOpenDebugLog'
$buttonOpenDebugLog.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]180,[System.Int32]30))
$buttonOpenDebugLog.TabIndex = [System.Int32]23
$buttonOpenDebugLog.Text = [System.String]'Log öffnen'
$buttonOpenDebugLog.add_Click($buttonOpenDebugLog_Click)
#
#labelDefaultIp
#
$labelDefaultIp.AutoSize = $true
$labelDefaultIp.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]30))
$labelDefaultIp.Name = [System.String]'labelDefaultIp'
$labelDefaultIp.TabIndex = [System.Int32]11
$labelDefaultIp.Text = [System.String]'RDS-Adresse:'
#
#textBoxDefaultIp
#
$textBoxDefaultIp.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]260,[System.Int32]28))
$textBoxDefaultIp.MaxLength = [System.Int32]255
$textBoxDefaultIp.Name = [System.String]'textBoxDefaultIp'
$textBoxDefaultIp.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]180,[System.Int32]28))
$textBoxDefaultIp.TabIndex = [System.Int32]12
#
#buttonApplyDefaultIp
#
$buttonApplyDefaultIp.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonApplyDefaultIp.FlatAppearance.BorderSize = [System.Int32]0
$buttonApplyDefaultIp.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonApplyDefaultIp.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]450,[System.Int32]28))
$buttonApplyDefaultIp.Name = [System.String]'buttonApplyDefaultIp'
$buttonApplyDefaultIp.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]120,[System.Int32]30))
$buttonApplyDefaultIp.TabIndex = [System.Int32]13
$buttonApplyDefaultIp.Text = [System.String]'Übernehmen'
$buttonApplyDefaultIp.add_Click($buttonApplyDefaultIp_Click)
#
#checkFixedIp
#
$checkFixedIp.AutoSize = $true
$checkFixedIp.Checked = $false
$checkFixedIp.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]580,[System.Int32]32))
$checkFixedIp.Name = [System.String]'checkFixedIp'
$checkFixedIp.TabIndex = [System.Int32]14
$checkFixedIp.Text = [System.String]'Fix'
$checkFixedIp.add_CheckedChanged($checkFixedIp_CheckedChanged)
#
#labelAutoConnectSeconds
#
$labelAutoConnectSeconds.AutoSize = $true
$labelAutoConnectSeconds.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]65))
$labelAutoConnectSeconds.Name = [System.String]'labelAutoConnectSeconds'
$labelAutoConnectSeconds.TabIndex = [System.Int32]14
$labelAutoConnectSeconds.Text = [System.String]'Auto-Verbinden (Sek.):'
#
#numericAutoConnect
#
$numericAutoConnect.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]260,[System.Int32]63))
$numericAutoConnect.Maximum = [System.Int32]3600
$numericAutoConnect.Minimum = [System.Int32]0
$numericAutoConnect.Name = [System.String]'numericAutoConnect'
$numericAutoConnect.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]80,[System.Int32]28))
$numericAutoConnect.TabIndex = [System.Int32]15
$numericAutoConnect.Value = [System.Int32]10
$numericAutoConnect.add_ValueChanged($settingControl_Changed)
#
#labelShutdownSeconds
#
$labelShutdownSeconds.AutoSize = $true
$labelShutdownSeconds.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]100))
$labelShutdownSeconds.Name = [System.String]'labelShutdownSeconds'
$labelShutdownSeconds.TabIndex = [System.Int32]16
$labelShutdownSeconds.Text = [System.String]'Auto-Herunterfahren (Sek.):'
#
#numericShutdownDelay
#
$numericShutdownDelay.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]260,[System.Int32]98))
$numericShutdownDelay.Maximum = [System.Int32]3600
$numericShutdownDelay.Minimum = [System.Int32]0
$numericShutdownDelay.Name = [System.String]'numericShutdownDelay'
$numericShutdownDelay.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]80,[System.Int32]28))
$numericShutdownDelay.TabIndex = [System.Int32]17
$numericShutdownDelay.Value = [System.Int32]15
$numericShutdownDelay.add_ValueChanged($numericShutdownDelay_ValueChanged)
#
#buttonConnect
#
$buttonConnect.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]0),([System.Int32][System.Byte]120),([System.Int32][System.Byte]215))
$buttonConnect.FlatAppearance.BorderSize = [System.Int32]0
$buttonConnect.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonConnect.ForeColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]255),([System.Int32][System.Byte]255),([System.Int32][System.Byte]255))
$buttonConnect.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]400,[System.Int32]48))
$buttonConnect.Name = [System.String]'buttonConnect'
$buttonConnect.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]200,[System.Int32]40))
$buttonConnect.TabIndex = [System.Int32]4
$buttonConnect.Text = [System.String]'Verbinden'
$buttonConnect.add_Click($buttonConnect_Click)
#
#buttonShutdown
#
$buttonShutdown.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]232),([System.Int32][System.Byte]17),([System.Int32][System.Byte]35))
$buttonShutdown.FlatAppearance.BorderSize = [System.Int32]0
$buttonShutdown.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonShutdown.ForeColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]255),([System.Int32][System.Byte]255),([System.Int32][System.Byte]255))
$buttonShutdown.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]160,[System.Int32]290))
$buttonShutdown.Name = [System.String]'buttonShutdown'
$buttonShutdown.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]200,[System.Int32]44))
$buttonShutdown.TabIndex = [System.Int32]1
$buttonShutdown.Text = [System.String]'Herunterfahren'
$buttonShutdown.add_Click($buttonShutdown_Click)
#
#buttonRestart
#
$buttonRestart.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]255),([System.Int32][System.Byte]140),([System.Int32][System.Byte]0))
$buttonRestart.FlatAppearance.BorderSize = [System.Int32]0
$buttonRestart.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonRestart.ForeColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]255),([System.Int32][System.Byte]255),([System.Int32][System.Byte]255))
$buttonRestart.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]380,[System.Int32]290))
$buttonRestart.Name = [System.String]'buttonRestart'
$buttonRestart.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]200,[System.Int32]44))
$buttonRestart.TabIndex = [System.Int32]2
$buttonRestart.Text = [System.String]'Neustarten'
$buttonRestart.add_Click($buttonRestart_Click)
#
#buttonCancelShutdown
#
$buttonCancelShutdown.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonCancelShutdown.FlatAppearance.BorderSize = [System.Int32]0
$buttonCancelShutdown.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonCancelShutdown.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]380,[System.Int32]290))
$buttonCancelShutdown.Name = [System.String]'buttonCancelShutdown'
$buttonCancelShutdown.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]200,[System.Int32]44))
$buttonCancelShutdown.TabIndex = [System.Int32]3
$buttonCancelShutdown.Text = [System.String]'Abbrechen'
$buttonCancelShutdown.Visible = $false
$buttonCancelShutdown.add_Click($buttonCancelShutdown_Click)
#
#buttonClose
#
$buttonClose.Anchor = ([System.Windows.Forms.AnchorStyles][System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right)
$buttonClose.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]200),([System.Int32][System.Byte]200),([System.Int32][System.Byte]200))
$buttonClose.Enabled = $true
$buttonClose.FlatAppearance.BorderSize = [System.Int32]0
$buttonClose.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonClose.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]600,[System.Int32]80))
$buttonClose.Name = [System.String]'buttonClose'
$buttonClose.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]160,[System.Int32]36))
$buttonClose.TabIndex = [System.Int32]30
$buttonClose.Text = [System.String]'Schließen'
$buttonClose.Visible = $false
$buttonClose.add_Click($buttonClose_Click)
#
#buttonLockAdmin
#
$buttonLockAdmin.Anchor = ([System.Windows.Forms.AnchorStyles][System.Windows.Forms.AnchorStyles]::Top -bor [System.Windows.Forms.AnchorStyles]::Right)
$buttonLockAdmin.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonLockAdmin.FlatAppearance.BorderSize = [System.Int32]0
$buttonLockAdmin.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonLockAdmin.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]430,[System.Int32]80))
$buttonLockAdmin.Name = [System.String]'buttonLockAdmin'
$buttonLockAdmin.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]160,[System.Int32]36))
$buttonLockAdmin.TabIndex = [System.Int32]31
$buttonLockAdmin.Text = [System.String]'Sperren'
$buttonLockAdmin.Visible = $false
$buttonLockAdmin.add_Click($buttonLockAdmin_Click)
#
#labelLanguage
#
$labelLanguage.AutoSize = $true
$labelLanguage.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]20,[System.Int32]135))
$labelLanguage.Name = [System.String]'labelLanguage'
$labelLanguage.TabIndex = [System.Int32]18
$labelLanguage.Text = [System.String]'Sprache:'
#
#comboLanguage
#
$comboLanguage.DropDownStyle = [System.Windows.Forms.ComboBoxStyle]::DropDownList
$comboLanguage.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]260,[System.Int32]133))
$comboLanguage.Name = [System.String]'comboLanguage'
$comboLanguage.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]180,[System.Int32]28))
#
#buttonApplyLanguage
#
$buttonApplyLanguage.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonApplyLanguage.FlatAppearance.BorderSize = [System.Int32]0
$buttonApplyLanguage.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonApplyLanguage.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]450,[System.Int32]131))
$buttonApplyLanguage.Name = [System.String]'buttonApplyLanguage'
$buttonApplyLanguage.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]180,[System.Int32]30))
$buttonApplyLanguage.TabIndex = [System.Int32]20
$buttonApplyLanguage.Text = [System.String]'Sprache übernehmen'
$buttonApplyLanguage.add_Click($buttonApplyLanguage_Click)
#
#buttonInstallAutoLogin
#
$buttonInstallAutoLogin.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonInstallAutoLogin.FlatAppearance.BorderSize = [System.Int32]0
$buttonInstallAutoLogin.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonInstallAutoLogin.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]30,[System.Int32]160))
$buttonInstallAutoLogin.Name = [System.String]'buttonInstallAutoLogin'
$buttonInstallAutoLogin.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]620,[System.Int32]36))
$buttonInstallAutoLogin.TabIndex = [System.Int32]4
$buttonInstallAutoLogin.Text = [System.String]'Konfiguriere Auto-Login'
$buttonInstallAutoLogin.add_Click($buttonInstallAutoLogin_Click)
#
#buttonInstallAutoStart
#
$buttonInstallAutoStart.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonInstallAutoStart.FlatAppearance.BorderSize = [System.Int32]0
$buttonInstallAutoStart.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonInstallAutoStart.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]30,[System.Int32]205))
$buttonInstallAutoStart.Name = [System.String]'buttonInstallAutoStart'
$buttonInstallAutoStart.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]620,[System.Int32]36))
$buttonInstallAutoStart.TabIndex = [System.Int32]5
$buttonInstallAutoStart.Text = [System.String]'Konfiguriere Autostart'
$buttonInstallAutoStart.add_Click($buttonInstallAutoStart_Click)
#
#buttonInstallPcNameWorkgroup
#
$buttonInstallPcNameWorkgroup.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonInstallPcNameWorkgroup.FlatAppearance.BorderSize = [System.Int32]0
$buttonInstallPcNameWorkgroup.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonInstallPcNameWorkgroup.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]30,[System.Int32]25))
$buttonInstallPcNameWorkgroup.Name = [System.String]'buttonInstallPcNameWorkgroup'
$buttonInstallPcNameWorkgroup.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]620,[System.Int32]36))
$buttonInstallPcNameWorkgroup.TabIndex = [System.Int32]1
$buttonInstallPcNameWorkgroup.Text = [System.String]'Konfiguriere PC-Namen und Arbeitsgruppe'
$buttonInstallPcNameWorkgroup.add_Click($buttonInstallPcNameWorkgroup_Click)
#
#buttonInstallPowerOptions
#
$buttonInstallPowerOptions.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonInstallPowerOptions.FlatAppearance.BorderSize = [System.Int32]0
$buttonInstallPowerOptions.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonInstallPowerOptions.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]30,[System.Int32]70))
$buttonInstallPowerOptions.Name = [System.String]'buttonInstallPowerOptions'
$buttonInstallPowerOptions.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]620,[System.Int32]36))
$buttonInstallPowerOptions.TabIndex = [System.Int32]2
$buttonInstallPowerOptions.Text = [System.String]'Konfiguriere Energieoptionen'
$buttonInstallPowerOptions.add_Click($buttonInstallPowerOptions_Click)
#
#buttonInstallWindowsUpdates
#
$buttonInstallWindowsUpdates.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonInstallWindowsUpdates.FlatAppearance.BorderSize = [System.Int32]0
$buttonInstallWindowsUpdates.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonInstallWindowsUpdates.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]30,[System.Int32]115))
$buttonInstallWindowsUpdates.Name = [System.String]'buttonInstallWindowsUpdates'
$buttonInstallWindowsUpdates.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]620,[System.Int32]36))
$buttonInstallWindowsUpdates.TabIndex = [System.Int32]3
$buttonInstallWindowsUpdates.Text = [System.String]'Konfiguriere Windows-Updates'
$buttonInstallWindowsUpdates.add_Click($buttonInstallWindowsUpdates_Click)
#
#buttonLaunchExplorer
#
$buttonLaunchExplorer.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonLaunchExplorer.FlatAppearance.BorderSize = [System.Int32]0
$buttonLaunchExplorer.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonLaunchExplorer.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]30,[System.Int32]30))
$buttonLaunchExplorer.Name = [System.String]'buttonLaunchExplorer'
$buttonLaunchExplorer.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]300,[System.Int32]36))
$buttonLaunchExplorer.TabIndex = [System.Int32]1
$buttonLaunchExplorer.Text = [System.String]'Desktop (Explorer) starten'
$buttonLaunchExplorer.add_Click($buttonLaunchExplorer_Click)
#
#buttonOpenControlPanel
#
$buttonOpenControlPanel.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonOpenControlPanel.FlatAppearance.BorderSize = [System.Int32]0
$buttonOpenControlPanel.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonOpenControlPanel.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]350,[System.Int32]30))
$buttonOpenControlPanel.Name = [System.String]'buttonOpenControlPanel'
$buttonOpenControlPanel.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]300,[System.Int32]36))
$buttonOpenControlPanel.TabIndex = [System.Int32]2
$buttonOpenControlPanel.Text = [System.String]'Systemsteuerung öffnen'
$buttonOpenControlPanel.add_Click($buttonOpenControlPanel_Click)
#
#buttonSetAdminPin
#
$buttonSetAdminPin.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]230),([System.Int32][System.Byte]230),([System.Int32][System.Byte]230))
$buttonSetAdminPin.FlatAppearance.BorderSize = [System.Int32]0
$buttonSetAdminPin.FlatStyle = [System.Windows.Forms.FlatStyle]::Flat
$buttonSetAdminPin.Location = (New-Object -TypeName System.Drawing.Point -ArgumentList @([System.Int32]30,[System.Int32]75))
$buttonSetAdminPin.Name = [System.String]'buttonSetAdminPin'
$buttonSetAdminPin.Size = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]620,[System.Int32]36))
$buttonSetAdminPin.TabIndex = [System.Int32]3
$buttonSetAdminPin.Text = [System.String]'Admin-PIN festlegen'
$buttonSetAdminPin.add_Click($buttonSetAdminPin_Click)
#
#form
#
$form.AcceptButton = $buttonConnect
$form.AutoScaleDimensions = (New-Object -TypeName System.Drawing.SizeF -ArgumentList @([System.Single]96,[System.Single]96))
$form.AutoScaleMode = [System.Windows.Forms.AutoScaleMode]::Dpi
$form.BackColor = [System.Drawing.Color]::FromArgb(([System.Int32][System.Byte]245),([System.Int32][System.Byte]247),([System.Int32][System.Byte]250))
$form.ClientSize = (New-Object -TypeName System.Drawing.Size -ArgumentList @([System.Int32]800,[System.Int32]600))
$form.ControlBox = $false
$form.Controls.Add($buttonHelp)
$form.Controls.Add($labelDateTime)
$form.Controls.Add($labelDeviceIp)
$form.Controls.Add($labelDeviceName)
$form.Controls.Add($titleBar)
$form.Controls.Add($tabControl)
$form.Controls.Add($buttonClose)
$form.Controls.Add($buttonLockAdmin)
$form.Font = (New-Object -TypeName System.Drawing.Font -ArgumentList @([System.String]'Segoe UI',[System.Single]12,[System.Drawing.FontStyle]::Regular,[System.Drawing.GraphicsUnit]::Point,([System.Byte][System.Byte]0)))
$form.FormBorderStyle = [System.Windows.Forms.FormBorderStyle]::None
$form.KeyPreview = $true
$form.MaximizeBox = $false
$form.MinimizeBox = $false
$form.Name = [System.String]'form'
$form.StartPosition = [System.Windows.Forms.FormStartPosition]::CenterScreen
$form.Text = [System.String]'MKITS-ThinClient'
$form.TopMost = $true
$form.add_FormClosing($form_FormClosing)
$form.add_KeyDown($form_KeyDown)
$form.add_Shown($form_Shown)
([System.ComponentModel.ISupportInitialize]$numericAutoConnect).EndInit()
([System.ComponentModel.ISupportInitialize]$numericShutdownDelay).EndInit()
$groupOverride.ResumeLayout($false)
$groupInstallation.ResumeLayout($false)
$groupRdp.ResumeLayout($false)
$groupProgram.ResumeLayout($false)
$panelConnection.ResumeLayout($false)
$panelInstallation.ResumeLayout($false)
$panelSettings.ResumeLayout($false)
$tabInstallation.ResumeLayout($false)
$tabSettings.ResumeLayout($false)
$tabConnection.ResumeLayout($false)
$tabControl.ResumeLayout($false)
$titleBar.ResumeLayout($false)
$form.ResumeLayout($false)
$form.PerformLayout()
Add-Member -InputObject $form -Name labelDeviceName -Value $labelDeviceName -MemberType NoteProperty
Add-Member -InputObject $form -Name labelDeviceIp -Value $labelDeviceIp -MemberType NoteProperty
Add-Member -InputObject $form -Name labelDateTime -Value $labelDateTime -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonHelp -Value $buttonHelp -MemberType NoteProperty
Add-Member -InputObject $form -Name titleBar -Value $titleBar -MemberType NoteProperty
Add-Member -InputObject $form -Name titleLabel -Value $titleLabel -MemberType NoteProperty
Add-Member -InputObject $form -Name tabControl -Value $tabControl -MemberType NoteProperty
Add-Member -InputObject $form -Name tabConnection -Value $tabConnection -MemberType NoteProperty
Add-Member -InputObject $form -Name tabSettings -Value $tabSettings -MemberType NoteProperty
Add-Member -InputObject $form -Name tabInstallation -Value $tabInstallation -MemberType NoteProperty
Add-Member -InputObject $form -Name panelSettings -Value $panelSettings -MemberType NoteProperty
Add-Member -InputObject $form -Name panelInstallation -Value $panelInstallation -MemberType NoteProperty
Add-Member -InputObject $form -Name panelConnection -Value $panelConnection -MemberType NoteProperty
Add-Member -InputObject $form -Name groupProgram -Value $groupProgram -MemberType NoteProperty
Add-Member -InputObject $form -Name groupRdp -Value $groupRdp -MemberType NoteProperty
Add-Member -InputObject $form -Name groupInstallation -Value $groupInstallation -MemberType NoteProperty
Add-Member -InputObject $form -Name groupOverride -Value $groupOverride -MemberType NoteProperty
Add-Member -InputObject $form -Name labelIp -Value $labelIp -MemberType NoteProperty
Add-Member -InputObject $form -Name comboBoxIp -Value $comboBoxIp -MemberType NoteProperty
Add-Member -InputObject $form -Name labelConnectionHint -Value $labelConnectionHint -MemberType NoteProperty
Add-Member -InputObject $form -Name checkFullscreen -Value $checkFullscreen -MemberType NoteProperty
Add-Member -InputObject $form -Name checkAdmin -Value $checkAdmin -MemberType NoteProperty
Add-Member -InputObject $form -Name checkMultiMon -Value $checkMultiMon -MemberType NoteProperty
Add-Member -InputObject $form -Name checkSpan -Value $checkSpan -MemberType NoteProperty
Add-Member -InputObject $form -Name checkPromptCreds -Value $checkPromptCreds -MemberType NoteProperty
Add-Member -InputObject $form -Name checkPublicMode -Value $checkPublicMode -MemberType NoteProperty
Add-Member -InputObject $form -Name checkRestrictedAdmin -Value $checkRestrictedAdmin -MemberType NoteProperty
Add-Member -InputObject $form -Name labelResolution -Value $labelResolution -MemberType NoteProperty
Add-Member -InputObject $form -Name comboResolution -Value $comboResolution -MemberType NoteProperty
Add-Member -InputObject $form -Name checkClipboard -Value $checkClipboard -MemberType NoteProperty
Add-Member -InputObject $form -Name checkPrinters -Value $checkPrinters -MemberType NoteProperty
Add-Member -InputObject $form -Name checkCertIgnore -Value $checkCertIgnore -MemberType NoteProperty
Add-Member -InputObject $form -Name checkAudioPlayback -Value $checkAudioPlayback -MemberType NoteProperty
Add-Member -InputObject $form -Name checkMicrophone -Value $checkMicrophone -MemberType NoteProperty
Add-Member -InputObject $form -Name checkCamera -Value $checkCamera -MemberType NoteProperty
Add-Member -InputObject $form -Name checkSmartCards -Value $checkSmartCards -MemberType NoteProperty
Add-Member -InputObject $form -Name checkWebAuthn -Value $checkWebAuthn -MemberType NoteProperty
Add-Member -InputObject $form -Name checkDebugLog -Value $checkDebugLog -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonOpenLogFolder -Value $buttonOpenLogFolder -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonOpenDebugLog -Value $buttonOpenDebugLog -MemberType NoteProperty
Add-Member -InputObject $form -Name labelDefaultIp -Value $labelDefaultIp -MemberType NoteProperty
Add-Member -InputObject $form -Name textBoxDefaultIp -Value $textBoxDefaultIp -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonApplyDefaultIp -Value $buttonApplyDefaultIp -MemberType NoteProperty
Add-Member -InputObject $form -Name checkFixedIp -Value $checkFixedIp -MemberType NoteProperty
Add-Member -InputObject $form -Name labelAutoConnectSeconds -Value $labelAutoConnectSeconds -MemberType NoteProperty
Add-Member -InputObject $form -Name numericAutoConnect -Value $numericAutoConnect -MemberType NoteProperty
Add-Member -InputObject $form -Name labelShutdownSeconds -Value $labelShutdownSeconds -MemberType NoteProperty
Add-Member -InputObject $form -Name numericShutdownDelay -Value $numericShutdownDelay -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonConnect -Value $buttonConnect -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonShutdown -Value $buttonShutdown -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonRestart -Value $buttonRestart -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonCancelShutdown -Value $buttonCancelShutdown -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonClose -Value $buttonClose -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonLockAdmin -Value $buttonLockAdmin -MemberType NoteProperty
Add-Member -InputObject $form -Name labelLanguage -Value $labelLanguage -MemberType NoteProperty
Add-Member -InputObject $form -Name comboLanguage -Value $comboLanguage -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonApplyLanguage -Value $buttonApplyLanguage -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonInstallAutoLogin -Value $buttonInstallAutoLogin -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonInstallAutoStart -Value $buttonInstallAutoStart -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonInstallPcNameWorkgroup -Value $buttonInstallPcNameWorkgroup -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonInstallPowerOptions -Value $buttonInstallPowerOptions -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonInstallWindowsUpdates -Value $buttonInstallWindowsUpdates -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonLaunchExplorer -Value $buttonLaunchExplorer -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonOpenControlPanel -Value $buttonOpenControlPanel -MemberType NoteProperty
Add-Member -InputObject $form -Name buttonSetAdminPin -Value $buttonSetAdminPin -MemberType NoteProperty
}
. InitializeComponent
