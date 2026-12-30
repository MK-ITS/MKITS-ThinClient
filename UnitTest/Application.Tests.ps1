#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
#
# Tests of the application flows (Pester 5, Windows only).
#
# The functions of MKITS-ThinClient\*.ps1 and the controls of the designer file are loaded
# like in the program; processes, dialogs and network access are replaced by mocks.
# The registry tests of the installation modules only use a test key below
# HKCU:\Software\MKITS-ThinClient-Tests, which is removed afterwards.

BeforeAll {
	Add-Type -AssemblyName System.Windows.Forms
	Add-Type -AssemblyName System.Drawing
	$projectRoot = Split-Path -Parent $PSScriptRoot
	$resourceRoot = Join-Path $projectRoot 'MKITS-ThinClient'
	$modulesRoot = Join-Path $projectRoot 'Modules'
	$testRegistryRoot = 'HKCU:\Software\MKITS-ThinClient-Tests'
	Import-Module (Join-Path $modulesRoot 'ThinClient.Core.psm1') -Force
	Import-Module (Join-Path $modulesRoot 'Common-UiHelpers.psm1') -Force

	# Script variables of MKITS-ThinClient.ps1 that the tested functions use.
	$script:uiStrings = Import-PowerShellDataFile -Path (Join-Path $resourceRoot 'MKITS-ThinClient_UICultureData.psd1')
	$script:currentLanguage = 'en'
	$script:scriptBaseName = 'MKITS-ThinClient-Tests'
	$script:appVersion = '0.0.0.0'
	$script:debugLogEnabled = $false
	$script:isInitializing = $false
	$script:settings = Get-ThinClientDefaultSettings
	$script:exeMstsc = Join-Path $env:SystemRoot 'System32\mstsc.exe'
	$script:rdpDefaultFilePath = Join-Path $TestDrive 'Documents\Default.rdp'
	$script:rdpClientKeyPath = Join-Path $testRegistryRoot 'TerminalServerClient'
	$script:rdpServerKeyPathFormat = (Join-Path $testRegistryRoot 'TerminalServerClient\Servers') + '\{0}'
	$script:rdpAuthOverrideBackupPath = Join-Path $testRegistryRoot 'RdpAuthOverrideBackup'
	$script:rdpAuthOverrideValues = @{ AuthenticationLevelOverride = 0; EnableCredSSPSupport = 1 }
	$script:rdpAuthOverrideMissingMarker = '<missing>'
	$script:rdpProcess = $null
	$script:rdpProcessId = $null
	$script:rdpSessionStartedAt = $null
	$script:rdpAttempted = $false
	$script:connectInProgress = $false
	$script:autoConnectTimer = $null
	$script:autoConnectIsRetry = $false
	$script:reachabilityTimer = $null
	$script:reachabilityTask = $null
	$script:reachabilityClient = $null
	$script:reachabilityStartedAt = $null
	$script:saveDebounceTimer = $null
	$script:adminUnlocked = $false
	$script:adminIdleLockSeconds = 300
	$script:pinFailedAttempts = 0
	$script:pinMaxAttempts = 3
	$script:pinLockSeconds = 60
	$script:pinLockMaxSeconds = 900
	$script:pinLockCount = 0
	$script:pinLockedUntil = [datetime]::MinValue
	$script:certificateTimeoutMs = 3000
	$script:connectionStatusActive = $false
	$script:connectionHintColor = [System.Drawing.Color]::Gray
	$script:connectionWarningColor = [System.Drawing.Color]::DarkOrange
	$script:allowClose = $false
	$script:settingsTabVisible = $false
	$script:installationTabVisible = $false
	$script:autoConnectRetrySeconds = 10
	$script:reachabilityTimeoutMs = 3000
	$script:reachabilityTarget = $null
	$script:lastShutdownDelayValue = 0
	$script:deviceIp = $null
	$script:startupLogged = $false
	$script:startupArgs = @()
	$script:remainingSeconds = 0
	$script:shutdownRemaining = 0
	$script:shutdownTimer = $null
	$script:settingsLoadResult = $null
	$script:settingsSaveErrorShown = $false
	$script:toolTip = $null
	$script:tooltipRegistrations = New-Object System.Collections.Generic.List[hashtable]
	$script:buttonCornerRadius = 6
	$script:languageCodes = Get-ThinClientSupportedLanguage
	$script:resolutionOptions = Get-ThinClientResolutionOption
	$script:entryScriptPath = Join-Path $projectRoot 'MKITS-ThinClient.ps1'
	$script:modulesPath = $modulesRoot
	$script:helpPath = Join-Path $resourceRoot 'Help'
	$script:exeShutdown = Join-Path $env:SystemRoot 'System32\shutdown.exe'
	$script:exePowerShell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
	$script:shutdownArgsPowerOff = @('/s', '/t', '0')
	$script:shutdownArgsRestart = @('/r', '/t', '0')
	$script:debugLogFilePattern = '{0}_debug.log'
	$script:debugLogMaxSizeBytes = 5242880
	$script:debugLogMaxArchives = 3
	$script:appProductName = 'MKITS-ThinClient'
	$script:appCopyright = 'Copyright (c) 2026 MK-ITSolutions, Marvin Kamm'
	$script:appSourceUrl = 'https://github.com/MK-ITS/MKITS-ThinClient'
	$script:appWebsiteUrl = 'https://mk-itsolutions.tech'
	$script:appContactEmail = 'hello@mk-itsolutions.tech'
	$script:licensePath = Join-Path $projectRoot 'LICENSE'
	$script:licenseUrl = 'https://polyformproject.org/licenses/noncommercial/1.0.0/'

	foreach ($sourceFile in @('Logging', 'UiHelpers', 'SystemHelpers', 'Settings', 'AdminPin', 'RdpClient', 'UiState')) {
		. (Join-Path $resourceRoot ('{0}.ps1' -f $sourceFile))
	}
	# Controls of the main window. The designer wires the event handlers of MainForm.ps1;
	# the tests run with Set-StrictMode, so every handler variable gets an empty script block.
	$designerPath = Join-Path $resourceRoot 'MainForm.designer.ps1'
	$designerText = Get-Content -LiteralPath $designerPath -Raw
	$handlerNames = [regex]::Matches($designerText, '\.add_\w+\(\$(\w+)\)') | ForEach-Object { $_.Groups[1].Value } | Sort-Object -Unique
	foreach ($handlerName in $handlerNames) {
		Set-Variable -Name $handlerName -Value ([scriptblock]::Create('return'))
	}
	. $designerPath
	$script:form = $form

	# Nothing is written to the real debug log.
	Mock Write-AppDebugLog { return }
}

AfterAll {
	if (Test-Path -LiteralPath $testRegistryRoot) {
		Remove-Item -LiteralPath $testRegistryRoot -Recurse -Force
	}
	if ($form -and -not $form.IsDisposed) { $form.Dispose() }
}

Describe 'Session end (Complete-RdpSession)' {
	BeforeEach {
		$script:settings = Get-ThinClientDefaultSettings
		$script:rdpProcessId = 1234
		$script:rdpSessionStartedAt = (Get-Date).AddSeconds(-120)
		$numericShutdownDelay.Value = 15
		Mock Restore-AppRdpDefaultFile { return }
		Mock Restore-RdpClientAuthOverride { return }
		Mock Show-MainWindow { return }
		Mock Start-ShutdownCountdown { return }
		Mock Set-ConnectionStatus { return }
	}

	It 'starts the shutdown countdown after a real session' {
		Complete-RdpSession -Reason 'test'
		Should -Invoke Start-ShutdownCountdown -Times 1 -Exactly
		Should -Invoke Restore-AppRdpDefaultFile -Times 1 -Exactly
		Should -Invoke Restore-RdpClientAuthOverride -Times 1 -Exactly
		$script:rdpProcessId | Should -BeNullOrEmpty
	}

	It 'does not shut down after a short session (failed connection, wrong password)' {
		$script:rdpSessionStartedAt = (Get-Date).AddSeconds(-10)
		Complete-RdpSession -Reason 'test'
		Should -Invoke Start-ShutdownCountdown -Times 0 -Exactly
		Should -Invoke Set-ConnectionStatus -Times 1 -Exactly
	}

	It 'never shuts down automatically with ShutdownSeconds = 0' {
		$numericShutdownDelay.Value = 0
		Complete-RdpSession -Reason 'test'
		Should -Invoke Start-ShutdownCountdown -Times 0 -Exactly
	}

	It 'cleans up only once (Exited event and HasExited check)' {
		Complete-RdpSession -Reason 'first'
		Complete-RdpSession -Reason 'second'
		Should -Invoke Restore-AppRdpDefaultFile -Times 1 -Exactly
	}
}

Describe 'Connect (Invoke-Connect)' {
	BeforeEach {
		$script:settings = Get-ThinClientDefaultSettings
		$script:rdpProcessId = $null
		$script:connectInProgress = $false
		$comboBoxIp.Text = 'rds01'
		$checkCertIgnore.Checked = $false
		Mock Save-SettingsFile { return }
		Mock Set-HostListToCombo { return }
		Mock Start-Process { [System.Diagnostics.Process]::GetCurrentProcess() }
		Mock Register-RdpProcess { return }
		Mock Hide-AdminTabs { return }
		Mock Set-RdpDefaultFile { return }
		Mock Restore-AppRdpDefaultFile { return }
		Mock Restore-RdpClientAuthOverride { return }
		Mock Set-RdpClientAuthOverride { return }
		Mock Show-AppMessage { return }
		Mock Show-MainWindow { return }
		Mock Set-ConnectionStatus { return }
		Mock Reset-ConnectionStatus { return }
	}

	It 'writes Default.rdp and starts mstsc with /v (no .rdp file)' {
		Invoke-Connect
		Should -Invoke Set-RdpDefaultFile -Times 1 -Exactly
		Should -Invoke Start-Process -Times 1 -Exactly -ParameterFilter { $FilePath -eq $script:exeMstsc -and ($ArgumentList -contains '/v:rds01') }
		Should -Invoke Register-RdpProcess -Times 1 -Exactly
		$buttonConnect.Enabled | Should -BeTrue
	}

	It 'connects even if Default.rdp cannot be written' {
		Mock Set-RdpDefaultFile { throw 'Documents folder offline' }
		Invoke-Connect
		Should -Invoke Start-Process -Times 1 -Exactly
		Should -Invoke Restore-AppRdpDefaultFile -Times 1
		Should -Invoke Show-AppMessage -Times 0 -Exactly
	}

	It 'rejects an invalid address' {
		$comboBoxIp.Text = 'bad host'
		Invoke-Connect
		Should -Invoke Show-AppMessage -Times 1 -Exactly
		Should -Invoke Start-Process -Times 0 -Exactly
	}

	It 'does not start a second mstsc' {
		$script:rdpProcessId = 999
		Invoke-Connect
		Should -Invoke Start-Process -Times 0 -Exactly
	}

	Context 'with "ignore certificate errors"' {
		BeforeEach {
			$checkCertIgnore.Checked = $true
			Mock Resolve-HostNameSafe { 'rds01.example.local' }
			Mock Write-RdpCertDiagnostics { return }
			Mock Add-RdpServerCertHash { return }
			Mock Get-RdpServerCertificateInfo { @{ HashBytes = [byte[]](1, 2, 3); Certificate = $null; Thumbprint256 = ('B' * 64) } }
		}

		It 'stores the certificate at the first connection and suppresses the warnings' {
			Invoke-Connect
			$script:settings['Security']['PinnedCertificates']['rds01:3389'] | Should -Be ('B' * 64)
			Should -Invoke Set-RdpClientAuthOverride -Times 1 -Exactly
			Should -Invoke Start-Process -Times 1 -Exactly
		}

		It 'stops at a changed certificate that is not confirmed' {
			$script:settings['Security']['PinnedCertificates']['rds01:3389'] = 'A' * 64
			Mock Show-AppMessage { [System.Windows.Forms.DialogResult]::No }
			Invoke-Connect
			Should -Invoke Start-Process -Times 0 -Exactly
			Should -Invoke Set-ConnectionStatus -Times 1 -ParameterFilter { $Warning }
			$script:settings['Security']['PinnedCertificates']['rds01:3389'] | Should -Be ('A' * 64)
		}

		It 'accepts a changed certificate after confirmation and admin approval' {
			$script:settings['Security']['PinnedCertificates']['rds01:3389'] = 'A' * 64
			Mock Show-AppMessage { [System.Windows.Forms.DialogResult]::Yes }
			Mock Request-AdminUnlock { $true }
			Invoke-Connect
			Should -Invoke Start-Process -Times 1 -Exactly
			$script:settings['Security']['PinnedCertificates']['rds01:3389'] | Should -Be ('B' * 64)
		}

		It 'keeps the warnings of mstsc when the certificate cannot be read' {
			Mock Get-RdpServerCertificateInfo { $null }
			Invoke-Connect
			Should -Invoke Set-RdpClientAuthOverride -Times 0 -Exactly
			Should -Invoke Start-Process -Times 1 -Exactly
		}
	}
}

Describe 'Settings file migration (Move-LegacySettingsFile)' {
	BeforeEach {
		$folder = Join-Path $TestDrive ([Guid]::NewGuid().ToString('N'))
		$script:settingsPath = Join-Path $folder 'App_Settings.json'
		$script:legacySettingsPath = Join-Path $folder 'App\App_Settings.json'
		New-Item -ItemType Directory -Path (Split-Path -Parent $script:legacySettingsPath) -Force | Out-Null
		Set-Content -LiteralPath $script:legacySettingsPath -Value '{"SchemaVersion":1}'
	}

	It 'moves the settings file of version 2.2 next to the script' {
		Move-LegacySettingsFile
		Test-Path -LiteralPath $script:settingsPath | Should -BeTrue
		Test-Path -LiteralPath $script:legacySettingsPath | Should -BeFalse
	}

	It 'does not overwrite an existing settings file' {
		Set-Content -LiteralPath $script:settingsPath -Value '{"SchemaVersion":1,"App":{"Language":"en"}}'
		Move-LegacySettingsFile
		(Get-Content -LiteralPath $script:settingsPath -Raw) | Should -Match '"en"'
		Test-Path -LiteralPath $script:legacySettingsPath | Should -BeTrue
	}
}

Describe 'Recovery at start (Restore-AppRdpDefaultFile)' {
	It 'brings back the original Default.rdp after a crash' {
		New-Item -ItemType Directory -Path (Split-Path -Parent $script:rdpDefaultFilePath) -Force | Out-Null
		[System.IO.File]::WriteAllLines($script:rdpDefaultFilePath, [string[]]@('full address:s:original'), [System.Text.Encoding]::Unicode)
		Set-RdpDefaultFile -Path $script:rdpDefaultFilePath -Lines @('full address:s:rds01')
		Restore-AppRdpDefaultFile
		[System.IO.File]::ReadAllLines($script:rdpDefaultFilePath, [System.Text.Encoding]::Unicode) | Should -Be @('full address:s:original')
	}
}

Describe 'Admin area' {
	BeforeEach {
		Mock Hide-AdminTabs { return }
		Mock Show-AppMessage { return }
	}

	It 'locks itself after 5 minutes without input' {
		$script:adminUnlocked = $true
		Mock Get-IdleSeconds { 301 }
		Test-AdminIdleLock
		Should -Invoke Hide-AdminTabs -Times 1 -Exactly
	}

	It 'stays open while the user is working' {
		$script:adminUnlocked = $true
		Mock Get-IdleSeconds { 10 }
		Test-AdminIdleLock
		Should -Invoke Hide-AdminTabs -Times 0 -Exactly
	}

	It 'doubles the lock time after repeated wrong PINs (memory only)' {
		$script:settings = Get-ThinClientDefaultSettings
		$script:settings['Security']['AdminPinHash'] = New-AdminPinHash -Pin '1234' -Iterations 1000
		$script:adminUnlocked = $false
		$script:pinLockCount = 0
		$script:pinFailedAttempts = 0
		Mock Show-PinDialog { return ,@('0000') }
		foreach ($round in 1..2) {
			$script:pinLockedUntil = [datetime]::MinValue
			foreach ($attempt in 1..3) { Request-AdminUnlock | Should -BeFalse }
		}
		$script:pinLockCount | Should -Be 2
		$lockSeconds = ($script:pinLockedUntil - (Get-Date)).TotalSeconds
		$lockSeconds | Should -BeGreaterThan 110
		$lockSeconds | Should -BeLessOrEqual 120
	}
}

Describe 'Fixed address' {
	BeforeEach {
		$script:settings = Get-ThinClientDefaultSettings
		$checkFixedIp.Checked = $false
		$comboBoxIp.Enabled = $true
		$comboBoxIp.Text = ''
		Mock Show-AppMessage { return }
	}

	It 'locks the address field to the default address' {
		$script:settings['App']['DefaultHost'] = 'server01'
		$checkFixedIp.Checked = $true
		Confirm-FixedIpAvailable | Should -BeTrue
		Update-FixedIpUi
		$comboBoxIp.Enabled | Should -BeFalse
		$comboBoxIp.Text | Should -Be 'server01'
		Should -Invoke Show-AppMessage -Times 0 -Exactly
	}

	It 'rejects the option with a hint if there is no default address' {
		$checkFixedIp.Checked = $true
		Confirm-FixedIpAvailable | Should -BeFalse
		$checkFixedIp.Checked | Should -BeFalse
		Should -Invoke Show-AppMessage -Times 1 -Exactly
	}

	It 'never locks the address field without a default address' {
		$checkFixedIp.Checked = $true
		Update-FixedIpUi
		$comboBoxIp.Enabled | Should -BeTrue
	}

	It 'ignores FixedHost in the settings file if there is no default address' {
		$script:settings['App']['FixedHost'] = $true
		Set-SettingsToControls
		$checkFixedIp.Checked | Should -BeFalse
		$comboBoxIp.Enabled | Should -BeTrue
	}
}

Describe 'Info and license' {
	It 'reads the license file with Windows line breaks (needed by the TextBox)' {
		$path = Join-Path $TestDrive 'LICENSE'
		[System.IO.File]::WriteAllText($path, "line 1`nline 2`n")
		Get-LicenseText -Path $path | Should -BeExactly "line 1`r`nline 2`r`n"
	}

	It 'shows the official address if the license file is missing' {
		Get-LicenseText -Path (Join-Path $TestDrive 'missing\LICENSE') | Should -Match ([regex]::Escape($script:licenseUrl))
	}

	It 'shows the LICENSE file of the project (PolyForm Noncommercial 1.0.0)' {
		Get-LicenseText | Should -Match '# PolyForm Noncommercial License 1\.0\.0'
	}

	It 'shows license, source code and contact in every language' {
		try {
			foreach ($language in (Get-ThinClientSupportedLanguage)) {
				$script:currentLanguage = $language
				$text = Get-AboutText
				$text | Should -Match 'PolyForm Noncommercial License 1\.0\.0' -Because $language
				$text | Should -Match ([regex]::Escape($script:appSourceUrl)) -Because $language
				$text | Should -Match ([regex]::Escape($script:appContactEmail)) -Because $language
				$text | Should -Match ([regex]::Escape($script:appCopyright)) -Because $language
				$text | Should -Not -Match '\\n' -Because $language
			}
		} finally {
			$script:currentLanguage = 'en'
		}
	}

	It 'puts the version into the window title' {
		Get-AppTitleText | Should -Match ([regex]::Escape($script:appVersion))
	}
}

Describe 'Installation modules (registry, test key)' {
	BeforeAll {
		Import-Module (Join-Path $modulesRoot 'Set-WindowsAutostartAndKioskMode.psm1') -Force
		Import-Module (Join-Path $modulesRoot 'Set-WindowsUpdates.psm1') -Force
	}

	It 'sets the kiosk restrictions and removes only its own values' {
		$policyPath = Join-Path $testRegistryRoot ('Kiosk{0}\Policies\System' -f [Guid]::NewGuid().ToString('N'))
		InModuleScope 'Set-WindowsAutostartAndKioskMode' -Parameters @{ PolicyPath = $policyPath } {
			param($PolicyPath)
			Confirm-RegistryKey -Path $PolicyPath
			# Set by an administrator before: must stay after the restore.
			New-ItemProperty -LiteralPath $PolicyPath -Name 'DisableChangePassword' -Value 1 -PropertyType DWord -Force | Out-Null

			Set-KioskPolicyValues -PolicyPath $PolicyPath -Enable $true
			Get-RegistryValue -Path $PolicyPath -Name 'DisableTaskMgr' | Should -Be 1
			Get-RegistryValue -Path $PolicyPath -Name 'DisableLockWorkstation' | Should -Be 1
			$marker = Get-RegistryValue -Path $PolicyPath -Name 'MKITSThinClientKioskPolicies'
			@($marker) | Sort-Object | Should -Be @('DisableLockWorkstation', 'DisableTaskMgr')

			Set-KioskPolicyValues -PolicyPath $PolicyPath -Enable $false
			Get-RegistryValue -Path $PolicyPath -Name 'DisableTaskMgr' | Should -BeNullOrEmpty
			Get-RegistryValue -Path $PolicyPath -Name 'DisableLockWorkstation' | Should -BeNullOrEmpty
			Get-RegistryValue -Path $PolicyPath -Name 'MKITSThinClientKioskPolicies' | Should -BeNullOrEmpty
			Get-RegistryValue -Path $PolicyPath -Name 'DisableChangePassword' | Should -Be 1
		}
	}

	It 'sets controlled updates and removes only its own values' {
		$root = Join-Path $testRegistryRoot ('Updates{0}' -f [Guid]::NewGuid().ToString('N'))
		InModuleScope 'Set-WindowsUpdates' -Parameters @{ Root = $root } {
			param($Root)
			$saved = @($script:PolicyPath, $script:BackupPath, $script:ActiveHoursPath)
			try {
				$script:PolicyPath = Join-Path $Root 'Policy\AU'
				$script:BackupPath = Join-Path $Root 'Backup'
				$script:ActiveHoursPath = Join-Path $Root 'UX\Settings'
				Confirm-RegistryKey -Path $script:PolicyPath
				New-ItemProperty -LiteralPath $script:PolicyPath -Name 'NoAutoUpdate' -Value 1 -PropertyType DWord -Force | Out-Null
				# Set by an administrator before: must stay.
				New-ItemProperty -LiteralPath $script:PolicyPath -Name 'NoAutoRebootWithLoggedOnUsers' -Value 1 -PropertyType DWord -Force | Out-Null

				Set-WindowsUpdateControlledState -Enable $true
				Get-RegistryValue -Path $script:PolicyPath -Name 'NoAutoUpdate' | Should -BeNullOrEmpty
				Get-RegistryValue -Path $script:PolicyPath -Name 'AUOptions' | Should -Be 4
				Get-RegistryValue -Path $script:PolicyPath -Name 'ScheduledInstallTime' | Should -Be 3
				Get-RegistryValue -Path $script:ActiveHoursPath -Name 'ActiveHoursStart' | Should -Be 6
				Get-RegistryValue -Path $script:ActiveHoursPath -Name 'ActiveHoursEnd' | Should -Be 23

				Set-WindowsUpdateControlledState -Enable $false
				Get-RegistryValue -Path $script:PolicyPath -Name 'AUOptions' | Should -BeNullOrEmpty
				Get-RegistryValue -Path $script:PolicyPath -Name 'ScheduledInstallTime' | Should -BeNullOrEmpty
				Get-RegistryValue -Path $script:PolicyPath -Name 'NoAutoRebootWithLoggedOnUsers' | Should -Be 1
				Get-RegistryValue -Path $script:BackupPath -Name 'ControlledPolicyValues' | Should -BeNullOrEmpty
			} finally {
				$script:PolicyPath, $script:BackupPath, $script:ActiveHoursPath = $saved
			}
		}
	}
}
