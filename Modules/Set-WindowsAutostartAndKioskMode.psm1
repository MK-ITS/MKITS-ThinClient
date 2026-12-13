# Set-WindowsAutostartAndKioskMode.psm1
# ----------------------------------------------------------------------------
# Replaces the Windows shell (Explorer) by MKITS-ThinClient (kiosk mode).
#
# Scope "User" (recommended): the user policy "Custom User Interface"
#   HKU\<SID>\Software\Microsoft\Windows\CurrentVersion\Policies\System\Shell
#   applies to one user only; administrators keep the Explorer shell.
# Scope "Machine": HKLM\...\Winlogon\Shell applies to every user.
#
# Kiosk restrictions (2.4): in the same policy key the kiosk user loses Task Manager
# (Ctrl+Shift+Esc / Ctrl+Alt+Del -> "Run new task" would open cmd.exe), locking and
# changing the password. These are registry policies, so they also work on Windows
# 10/11 Home (no Group Policy editor needed). Only values set by this module are
# removed again (list in the value MKITSThinClientKioskPolicies).
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

Set-StrictMode -Version Latest

$script:ModuleRoot = Split-Path -Parent $MyInvocation.MyCommand.Path
Import-Module (Join-Path $script:ModuleRoot 'Common-UiHelpers.psm1') -Force

$script:WinlogonPath = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\Winlogon'
$script:ProfileListPath = 'HKLM:\SOFTWARE\Microsoft\Windows NT\CurrentVersion\ProfileList'
$script:UserPolicySubKey = 'Software\Microsoft\Windows\CurrentVersion\Policies\System'
$script:MachineBackupValueName = 'ShellBackup_MKITSThinClient'
$script:MachinePolicyPath = 'HKLM:\SOFTWARE\Microsoft\Windows\CurrentVersion\Policies\System'
$script:KioskPolicyMarkerName = 'MKITSThinClientKioskPolicies'
$script:KioskPolicyValues = [ordered]@{
	DisableTaskMgr         = 1
	DisableLockWorkstation = 1
	DisableChangePassword  = 1
}
$script:LegacyMachineBackupValueName = 'ShellBackup_StartThinClient'

function Get-ThinClientShellCommand {
	<#
		.SYNOPSIS
			Returns the shell command line that starts the ThinClient script.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$ScriptPath
	)
	$psExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
	return ('"{0}" -NoProfile -STA -ExecutionPolicy Bypass -WindowStyle Hidden -File "{1}"' -f $psExe, $ScriptPath)
}

function Get-DefaultKioskUserName {
	<#
		.SYNOPSIS
			Suggests the auto-logon user, otherwise the user logged on at the console.
	#>
	[CmdletBinding()]
	param()
	$autoLogonUser = Get-RegistryValue -Path $script:WinlogonPath -Name 'DefaultUserName' -Default ''
	if (-not [string]::IsNullOrWhiteSpace($autoLogonUser)) { return [string]$autoLogonUser }
	try {
		$consoleUser = (Get-CimInstance -ClassName Win32_ComputerSystem -ErrorAction Stop).UserName
		if ($consoleUser) { return ($consoleUser -split '\\')[-1] }
	} catch {
		return ''
	}
	return ''
}

function Get-LocalAccountSid {
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$UserName
	)
	$accountName = if ($UserName.Contains('\')) { $UserName } else { '{0}\{1}' -f $env:COMPUTERNAME, $UserName }
	try {
		$account = New-Object System.Security.Principal.NTAccount($accountName)
		return $account.Translate([System.Security.Principal.SecurityIdentifier]).Value
	} catch {
		return $null
	}
}

function Invoke-RegExe {
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Arguments
	)
	$process = Start-Process -FilePath (Join-Path $env:SystemRoot 'System32\reg.exe') -ArgumentList $Arguments -Wait -PassThru -WindowStyle Hidden
	return $process.ExitCode
}

function Invoke-WithUserRegistryHive {
	<#
		.SYNOPSIS
			Runs $Action with the registry root of a user ("Registry::HKEY_USERS\...").
			Loads the user's NTUSER.DAT temporarily if the user is not logged on.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Sid,

		[Parameter(Mandatory = $true)]
		[scriptblock]$Action
	)
	$loadedRoot = 'Registry::HKEY_USERS\{0}' -f $Sid
	if (Test-Path -LiteralPath $loadedRoot) {
		& $Action $loadedRoot
		return
	}
	$profilePath = Get-RegistryValue -Path (Join-Path $script:ProfileListPath $Sid) -Name 'ProfileImagePath' -Default $null
	if ([string]::IsNullOrWhiteSpace($profilePath)) { throw [System.IO.FileNotFoundException]::new('ProfileMissing') }
	$hivePath = Join-Path $profilePath 'NTUSER.DAT'
	if (-not (Test-Path -LiteralPath $hivePath)) { throw [System.IO.FileNotFoundException]::new('ProfileMissing') }

	$mountName = 'MKITS_{0}' -f ([Guid]::NewGuid().ToString('N'))
	$exitCode = Invoke-RegExe -Arguments ('load "HKU\{0}" "{1}"' -f $mountName, $hivePath)
	if ($exitCode -ne 0) { throw ('reg.exe load failed (exit code {0}).' -f $exitCode) }
	try {
		& $Action ('Registry::HKEY_USERS\{0}' -f $mountName)
	} finally {
		for ($attempt = 0; $attempt -lt 5; $attempt++) {
			[GC]::Collect()
			[GC]::WaitForPendingFinalizers()
			if ((Invoke-RegExe -Arguments ('unload "HKU\{0}"' -f $mountName)) -eq 0) { break }
			Start-Sleep -Milliseconds 500
		}
	}
}

function Set-UserShellValue {
	[CmdletBinding(SupportsShouldProcess = $true)]
	param(
		[Parameter(Mandatory = $true)]
		[string]$RegistryRoot,

		[AllowNull()]
		[AllowEmptyString()]
		[string]$ShellCommand
	)
	$path = Join-Path $RegistryRoot $script:UserPolicySubKey
	if (-not $PSCmdlet.ShouldProcess($path, 'Set user shell')) { return }
	if ([string]::IsNullOrWhiteSpace($ShellCommand)) {
		if (Test-Path -LiteralPath $path) {
			Remove-ItemProperty -LiteralPath $path -Name 'Shell' -ErrorAction SilentlyContinue
		}
		return
	}
	Confirm-RegistryKey -Path $path
	New-ItemProperty -LiteralPath $path -Name 'Shell' -Value $ShellCommand -PropertyType String -Force | Out-Null
}

function Set-KioskPolicyValues {
	<#
		.SYNOPSIS
			Sets (-Enable $true) or removes the kiosk restrictions in a policy key
			(...\Policies\System of the kiosk user, or HKLM for all users).
			Values that already had the kiosk value are left alone and not removed later.
	#>
	[CmdletBinding(SupportsShouldProcess = $true)]
	param(
		[Parameter(Mandatory = $true)]
		[string]$PolicyPath,

		[Parameter(Mandatory = $true)]
		[bool]$Enable
	)
	if (-not $PSCmdlet.ShouldProcess($PolicyPath, 'Set kiosk restrictions')) { return }
	$markerValue = Get-RegistryValue -Path $PolicyPath -Name $script:KioskPolicyMarkerName -Default $null
	$setByModule = New-Object System.Collections.Generic.List[string]
	if ($null -ne $markerValue) {
		foreach ($name in @($markerValue)) {
			if (-not [string]::IsNullOrWhiteSpace($name)) { $setByModule.Add([string]$name) }
		}
	}
	if ($Enable) {
		Confirm-RegistryKey -Path $PolicyPath
		foreach ($name in $script:KioskPolicyValues.Keys) {
			$current = Get-RegistryValue -Path $PolicyPath -Name $name -Default $null
			if ($null -ne $current -and [int]$current -eq $script:KioskPolicyValues[$name]) { continue }
			New-ItemProperty -LiteralPath $PolicyPath -Name $name -Value $script:KioskPolicyValues[$name] -PropertyType DWord -Force | Out-Null
			if (-not $setByModule.Contains($name)) { $setByModule.Add($name) }
		}
		if ($setByModule.Count -gt 0) {
			New-ItemProperty -LiteralPath $PolicyPath -Name $script:KioskPolicyMarkerName -Value $setByModule.ToArray() -PropertyType MultiString -Force | Out-Null
		}
		return
	}
	if (-not (Test-Path -LiteralPath $PolicyPath)) { return }
	foreach ($name in $setByModule) {
		Remove-ItemProperty -LiteralPath $PolicyPath -Name $name -ErrorAction SilentlyContinue
	}
	Remove-ItemProperty -LiteralPath $PolicyPath -Name $script:KioskPolicyMarkerName -ErrorAction SilentlyContinue
}

function Set-MachineShellValue {
	[CmdletBinding(SupportsShouldProcess = $true)]
	param(
		[AllowNull()]
		[AllowEmptyString()]
		[string]$ShellCommand
	)
	if (-not $PSCmdlet.ShouldProcess('Winlogon', 'Set machine shell')) { return }
	if ([string]::IsNullOrWhiteSpace($ShellCommand)) {
		$backup = Get-RegistryValue -Path $script:WinlogonPath -Name $script:MachineBackupValueName -Default $null
		if (-not $backup) { $backup = Get-RegistryValue -Path $script:WinlogonPath -Name $script:LegacyMachineBackupValueName -Default $null }
		$targetShell = if ($backup -and $backup -notmatch '(?i)MKITS-ThinClient|Start-ThinClient') { $backup } else { 'explorer.exe' }
		New-ItemProperty -Path $script:WinlogonPath -Name 'Shell' -Value $targetShell -PropertyType String -Force | Out-Null
		Remove-ItemProperty -Path $script:WinlogonPath -Name $script:MachineBackupValueName -ErrorAction SilentlyContinue
		Remove-ItemProperty -Path $script:WinlogonPath -Name $script:LegacyMachineBackupValueName -ErrorAction SilentlyContinue
		return
	}
	$existingShell = Get-RegistryValue -Path $script:WinlogonPath -Name 'Shell' -Default $null
	$existingBackup = Get-RegistryValue -Path $script:WinlogonPath -Name $script:MachineBackupValueName -Default $null
	# Back up only once and never our own command, so a restore always returns to the original shell.
	if (-not $existingBackup -and $existingShell -and $existingShell -ne $ShellCommand) {
		New-ItemProperty -Path $script:WinlogonPath -Name $script:MachineBackupValueName -Value $existingShell -PropertyType String -Force | Out-Null
	}
	New-ItemProperty -Path $script:WinlogonPath -Name 'Shell' -Value $ShellCommand -PropertyType String -Force | Out-Null
}

function Invoke-AutostartAndKioskMode {
	<#
		.SYNOPSIS
			Sets or removes MKITS-ThinClient as Windows shell.

		.PARAMETER ScriptPath
			Path of MKITS-ThinClient.ps1 (used to build the shell command).

		.PARAMETER ShellCommand
			Full shell command line (instead of -ScriptPath).

		.PARAMETER Scope
			User (recommended, one user only) or Machine (all users).

		.PARAMETER UserName
			Local user for -Scope User.

		.PARAMETER RestoreExplorer
			Restore the Explorer shell instead of setting the kiosk shell.
	#>
	[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
	param(
		[string]$ScriptPath,

		[string]$ShellCommand,

		[ValidateSet('User', 'Machine')]
		[string]$Scope = 'User',

		[string]$UserName,

		[switch]$RestoreExplorer,

		[switch]$Interactive,

		[switch]$Silent,

		[string]$Language = 'de',

		[string]$UiCulturePath,

		[string]$DisplayName
	)

	if (-not $PSBoundParameters.ContainsKey('Interactive')) { $Interactive = $true }
	$showUi = $Interactive -and -not $Silent
	$ui = @{ Language = $Language; UiCulturePath = $UiCulturePath }
	if ([string]::IsNullOrWhiteSpace($DisplayName)) { $DisplayName = 'MKITS-ThinClient' }

	try {
		if ($Interactive -and -not $PSBoundParameters.ContainsKey('RestoreExplorer') -and -not $PSBoundParameters.ContainsKey('Scope')) {
			$options = @(
				(Get-UiString -Key 'OptionKioskUser' -Default 'Set {0} as shell for one user (recommended)' -FormatArgs @($DisplayName) @ui),
				(Get-UiString -Key 'OptionKioskMachine' -Default 'Set {0} as shell for all users' -FormatArgs @($DisplayName) @ui),
				(Get-UiString -Key 'OptionRestoreUser' -Default 'Restore Explorer shell for one user' @ui),
				(Get-UiString -Key 'OptionRestoreMachine' -Default 'Restore Explorer shell for all users' @ui)
			)
			$choice = Show-ChoiceDialog -Title (Get-UiString -Key 'DialogAutostartTitle' -Default 'Autostart/Kiosk' @ui) -Prompt (Get-UiString -Key 'DialogAutostartPrompt' -Default 'Select the action:' @ui) -Options $options @ui
			if ($null -eq $choice) { return [pscustomobject]@{ Status = 'Cancelled' } }
			$Scope = if ($choice -eq 0 -or $choice -eq 2) { 'User' } else { 'Machine' }
			$RestoreExplorer = ($choice -ge 2)
		}

		if ($Scope -eq 'User' -and [string]::IsNullOrWhiteSpace($UserName)) {
			if (-not $Interactive) { throw 'UserName is required for -Scope User.' }
			$UserName = Show-InputDialog -Title (Get-UiString -Key 'DialogAutostartTitle' -Default 'Autostart/Kiosk' @ui) -Prompt (Get-UiString -Key 'PromptKioskUserName' -Default 'User for whom the shell applies:' @ui) -DefaultValue (Get-DefaultKioskUserName) @ui
			if ([string]::IsNullOrWhiteSpace($UserName)) { return [pscustomobject]@{ Status = 'Cancelled' } }
			$UserName = $UserName.Trim()
		}

		if (-not $RestoreExplorer -and [string]::IsNullOrWhiteSpace($ShellCommand)) {
			if ([string]::IsNullOrWhiteSpace($ScriptPath) -or -not (Test-Path -LiteralPath $ScriptPath -PathType Leaf)) {
				if ($showUi) {
					Show-UiMessage -Key 'ErrorScriptPathInvalid' -Default 'Script path is invalid or was not found.' -TitleKey 'ErrorTitle' -TitleDefault 'Error' -Icon 'Error' @ui | Out-Null
					return [pscustomobject]@{ Status = 'InvalidInput' }
				}
				throw (Get-UiString -Key 'ErrorScriptPathInvalid' -Default 'Script path is invalid or was not found.' @ui)
			}
			$ShellCommand = Get-ThinClientShellCommand -ScriptPath (Resolve-Path -LiteralPath $ScriptPath).ProviderPath
		}
		$newShell = if ($RestoreExplorer) { $null } else { $ShellCommand }

		if ($Scope -eq 'User') {
			$sid = Get-LocalAccountSid -UserName $UserName
			if (-not $sid) {
				if ($showUi) {
					Show-UiMessage -Key 'ErrorUserNotFound' -Default "User '{0}' was not found." -TitleKey 'ErrorTitle' -TitleDefault 'Error' -Icon 'Error' -FormatArgs @($UserName) @ui | Out-Null
					return [pscustomobject]@{ Status = 'InvalidInput' }
				}
				throw (Get-UiString -Key 'ErrorUserNotFound' -Default "User '{0}' was not found." -FormatArgs @($UserName) @ui)
			}
			try {
				Invoke-WithUserRegistryHive -Sid $sid -Action {
					param($root)
					Set-UserShellValue -RegistryRoot $root -ShellCommand $newShell
					Set-KioskPolicyValues -PolicyPath (Join-Path $root $script:UserPolicySubKey) -Enable (-not [bool]$RestoreExplorer)
				}
			} catch [System.IO.FileNotFoundException] {
				if ($showUi) {
					Show-UiMessage -Key 'ErrorUserProfileMissing' -Default "There is no user profile for '{0}' yet. Log on once with this user or set the shell for all users." -TitleKey 'ErrorTitle' -TitleDefault 'Error' -Icon 'Warning' -FormatArgs @($UserName) @ui | Out-Null
					return [pscustomobject]@{ Status = 'ProfileMissing' }
				}
				throw
			}
		} else {
			Set-MachineShellValue -ShellCommand $newShell
			# All users (including administrators) get the kiosk restrictions.
			Set-KioskPolicyValues -PolicyPath $script:MachinePolicyPath -Enable (-not [bool]$RestoreExplorer)
		}

		if ($showUi) {
			if ($RestoreExplorer) {
				$text = (Get-UiString -Key 'InfoAutostartRestored' -Default 'The Explorer shell has been restored. It applies from the next logon.' @ui) +
					[Environment]::NewLine + [Environment]::NewLine +
					(Get-UiString -Key 'InfoKioskPoliciesRemoved' -Default 'The restrictions (Task Manager, locking, password change) have been removed.' @ui)
			} else {
				$text = (Get-UiString -Key 'InfoAutostartApplied' -Default 'The shell has been set. It applies from the next logon.' @ui) +
					[Environment]::NewLine + [Environment]::NewLine +
					(Get-UiString -Key 'InfoKioskPoliciesApplied' -Default 'Task Manager, locking and password change have been disabled for the kiosk user.' @ui)
			}
			Show-TopMostMessageBox -Text $text -Title (Get-UiString -Key 'InfoTitle' -Default 'Information' @ui) | Out-Null
		}
		return [pscustomobject]@{
			Status       = 'Applied'
			Scope        = $Scope
			UserName     = $UserName
			ShellCommand = $newShell
			Restored     = [bool]$RestoreExplorer
			Restrictions = -not [bool]$RestoreExplorer
		}
	} catch {
		if ($showUi) {
			Show-UiError -Text $_.Exception.Message @ui
			return [pscustomobject]@{ Status = 'Failed'; Error = $_.Exception.Message }
		}
		throw
	}
}

Export-ModuleMember -Function Invoke-AutostartAndKioskMode, Get-ThinClientShellCommand
