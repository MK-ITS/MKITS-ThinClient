# Set-WindowsAutoLogon.psm1
# ----------------------------------------------------------------------------
# Configures Windows auto-logon for a local user.
# The password is stored as LSA secret "DefaultPassword" (like Sysinternals
# Autologon), never as plain text in the registry.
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
$script:LsaSecretName = 'DefaultPassword'
$script:UsersGroupSid = 'S-1-5-32-545'

if (-not ('MkitsLsaSecret' -as [type])) {
	Add-Type -TypeDefinition @'
using System;
using System.ComponentModel;
using System.Runtime.InteropServices;
using System.Security;

public static class MkitsLsaSecret
{
	[StructLayout(LayoutKind.Sequential)]
	private struct LSA_UNICODE_STRING
	{
		public ushort Length;
		public ushort MaximumLength;
		public IntPtr Buffer;
	}

	[StructLayout(LayoutKind.Sequential)]
	private struct LSA_OBJECT_ATTRIBUTES
	{
		public int Length;
		public IntPtr RootDirectory;
		public IntPtr ObjectName;
		public uint Attributes;
		public IntPtr SecurityDescriptor;
		public IntPtr SecurityQualityOfService;
	}

	[DllImport("advapi32.dll")]
	private static extern uint LsaOpenPolicy(IntPtr systemName, ref LSA_OBJECT_ATTRIBUTES objectAttributes, uint desiredAccess, out IntPtr policyHandle);

	[DllImport("advapi32.dll")]
	private static extern uint LsaStorePrivateData(IntPtr policyHandle, ref LSA_UNICODE_STRING keyName, IntPtr privateData);

	[DllImport("advapi32.dll")]
	private static extern uint LsaClose(IntPtr policyHandle);

	[DllImport("advapi32.dll")]
	private static extern int LsaNtStatusToWinError(uint status);

	private const uint POLICY_CREATE_SECRET = 0x00000020;
	private const uint STATUS_OBJECT_NAME_NOT_FOUND = 0xC0000034;

	// Stores (value != null) or deletes (value == null) an LSA private data secret.
	public static void Store(string keyName, SecureString value)
	{
		if (string.IsNullOrEmpty(keyName)) { throw new ArgumentNullException("keyName"); }
		LSA_OBJECT_ATTRIBUTES attributes = new LSA_OBJECT_ATTRIBUTES();
		attributes.Length = Marshal.SizeOf(typeof(LSA_OBJECT_ATTRIBUTES));
		IntPtr policy;
		uint status = LsaOpenPolicy(IntPtr.Zero, ref attributes, POLICY_CREATE_SECRET, out policy);
		if (status != 0) { throw new Win32Exception(LsaNtStatusToWinError(status)); }

		IntPtr keyBuffer = IntPtr.Zero;
		IntPtr valueBuffer = IntPtr.Zero;
		IntPtr valueStruct = IntPtr.Zero;
		try
		{
			keyBuffer = Marshal.StringToHGlobalUni(keyName);
			LSA_UNICODE_STRING key = new LSA_UNICODE_STRING();
			key.Buffer = keyBuffer;
			key.Length = (ushort)(keyName.Length * 2);
			key.MaximumLength = (ushort)(keyName.Length * 2 + 2);

			if (value != null)
			{
				valueBuffer = Marshal.SecureStringToGlobalAllocUnicode(value);
				LSA_UNICODE_STRING data = new LSA_UNICODE_STRING();
				data.Buffer = valueBuffer;
				data.Length = (ushort)(value.Length * 2);
				data.MaximumLength = (ushort)(value.Length * 2 + 2);
				valueStruct = Marshal.AllocHGlobal(Marshal.SizeOf(typeof(LSA_UNICODE_STRING)));
				Marshal.StructureToPtr(data, valueStruct, false);
			}

			status = LsaStorePrivateData(policy, ref key, valueStruct);
			if (status != 0 && !(value == null && status == STATUS_OBJECT_NAME_NOT_FOUND))
			{
				throw new Win32Exception(LsaNtStatusToWinError(status));
			}
		}
		finally
		{
			if (valueStruct != IntPtr.Zero) { Marshal.FreeHGlobal(valueStruct); }
			if (valueBuffer != IntPtr.Zero) { Marshal.ZeroFreeGlobalAllocUnicode(valueBuffer); }
			if (keyBuffer != IntPtr.Zero) { Marshal.FreeHGlobal(keyBuffer); }
			LsaClose(policy);
		}
	}
}
'@
}

function Open-AutoLogonDialog {
	<#
		.SYNOPSIS
			Asks for user name and password. Returns @{ UserName; Password (SecureString) } or $null.
	#>
	[CmdletBinding()]
	param(
		[string]$DefaultUserName,
		[string]$Language = 'de',
		[string]$UiCulturePath
	)
	$dialog = New-UiDialogForm -Title (Get-UiString -Key 'DialogAutoLogonTitle' -Default 'Auto-logon' -Language $Language -UiCulturePath $UiCulturePath) -Width 420 -Height 210
	try {
		$labelUser = New-Object System.Windows.Forms.Label
		$labelUser.Text = Get-UiString -Key 'LabelAutoLogonUserName' -Default 'User name:' -Language $Language -UiCulturePath $UiCulturePath
		$labelUser.AutoSize = $true
		$labelUser.Location = New-Object System.Drawing.Point(20, 15)

		$textUser = New-Object System.Windows.Forms.TextBox
		$textUser.Width = 380
		$textUser.Location = New-Object System.Drawing.Point(20, 38)
		if (-not [string]::IsNullOrWhiteSpace($DefaultUserName)) { $textUser.Text = $DefaultUserName }

		$labelPassword = New-Object System.Windows.Forms.Label
		$labelPassword.Text = Get-UiString -Key 'LabelAutoLogonPassword' -Default 'Password:' -Language $Language -UiCulturePath $UiCulturePath
		$labelPassword.AutoSize = $true
		$labelPassword.Location = New-Object System.Drawing.Point(20, 72)

		$textPassword = New-Object System.Windows.Forms.TextBox
		$textPassword.Width = 380
		$textPassword.Location = New-Object System.Drawing.Point(20, 95)
		$textPassword.UseSystemPasswordChar = $true

		$checkShowPassword = New-Object System.Windows.Forms.CheckBox
		$checkShowPassword.Text = Get-UiString -Key 'CheckShowPassword' -Default 'Show password' -Language $Language -UiCulturePath $UiCulturePath
		$checkShowPassword.AutoSize = $true
		$checkShowPassword.Location = New-Object System.Drawing.Point(20, 125)
		$checkShowPassword.Add_CheckedChanged({
			$textPassword.UseSystemPasswordChar = -not $checkShowPassword.Checked
		})

		$dialog.Controls.AddRange(@($labelUser, $textUser, $labelPassword, $textPassword, $checkShowPassword))
		Add-UiDialogButton -Dialog $dialog -Top 165 -Language $Language -UiCulturePath $UiCulturePath
		$dialog.Add_Shown({
			if ($textUser.Text) { $textPassword.Focus() | Out-Null } else { $textUser.Focus() | Out-Null }
		})

		$result = $dialog.ShowDialog()
		if ($result -ne [System.Windows.Forms.DialogResult]::OK) { return $null }

		$securePassword = New-Object System.Security.SecureString
		foreach ($character in $textPassword.Text.ToCharArray()) { $securePassword.AppendChar($character) }
		$securePassword.MakeReadOnly()
		$textPassword.Clear()
		return @{
			UserName = $textUser.Text
			Password = $securePassword
		}
	} finally {
		$dialog.Dispose()
	}
}

function Test-LocalUserPassword {
	<#
		.SYNOPSIS
			Returns $true if the password is valid for the local user, $false otherwise
			(also when the check is not possible, e.g. because network logon is denied).
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$UserName,

		[Parameter(Mandatory = $true)]
		[System.Security.SecureString]$Password
	)
	$plain = $null
	try {
		Add-Type -AssemblyName System.DirectoryServices.AccountManagement
		$context = New-Object System.DirectoryServices.AccountManagement.PrincipalContext([System.DirectoryServices.AccountManagement.ContextType]::Machine)
		try {
			$plain = (New-Object System.Net.NetworkCredential('', $Password)).Password
			return [bool]$context.ValidateCredentials($UserName, $plain)
		} finally {
			$context.Dispose()
		}
	} catch {
		return $false
	} finally {
		$plain = $null
	}
}

function Disable-WindowsAutoLogon {
	[CmdletBinding(SupportsShouldProcess = $true)]
	param()
	if ($PSCmdlet.ShouldProcess('Winlogon', 'Disable AutoAdminLogon')) {
		New-ItemProperty -Path $script:WinlogonPath -Name 'AutoAdminLogon' -Value '0' -PropertyType String -Force | Out-Null
		Remove-ItemProperty -Path $script:WinlogonPath -Name 'DefaultPassword' -ErrorAction SilentlyContinue
		[MkitsLsaSecret]::Store($script:LsaSecretName, $null)
	}
}

function Invoke-WindowsAutoLogonConfig {
	<#
		.SYNOPSIS
			Configures or disables Windows auto-logon.

		.DESCRIPTION
			Interactive (default): asks for the action, user name and password.
			Creates the local user on request. For an existing user the password is
			verified first; the user's password is only reset after confirmation.

		.PARAMETER UserName
			Local user for auto-logon (non-interactive).

		.PARAMETER Password
			Password as SecureString (non-interactive).

		.PARAMETER DefaultUserName
			User name preset in the dialog.

		.PARAMETER DisableAutoLogon
			Disable auto-logon and delete the stored password.
	#>
	[CmdletBinding(SupportsShouldProcess = $true, ConfirmImpact = 'High')]
	param(
		[string]$UserName,

		[System.Security.SecureString]$Password,

		[string]$Domain = $env:COMPUTERNAME,

		[switch]$CreateUserIfMissing,

		[switch]$PromptCreateUserIfMissing,

		[bool]$PasswordNeverExpires = $true,

		[bool]$UserMayNotChangePassword = $true,

		[switch]$Interactive,

		[switch]$DisableAutoLogon,

		[switch]$Silent,

		[string]$DefaultUserName,

		[string]$Language = 'de',

		[string]$UiCulturePath
	)

	if (-not $PSBoundParameters.ContainsKey('Interactive')) { $Interactive = $true }
	$showUi = $Interactive -and -not $Silent
	$ui = @{ Language = $Language; UiCulturePath = $UiCulturePath }

	try {
		if ($Interactive -and -not $PSBoundParameters.ContainsKey('DisableAutoLogon')) {
			$options = @(
				(Get-UiString -Key 'OptionAutoLogonEnable' -Default 'Configure auto-logon' @ui),
				(Get-UiString -Key 'OptionAutoLogonDisable' -Default 'Disable auto-logon' @ui)
			)
			$choice = Show-ChoiceDialog -Title (Get-UiString -Key 'DialogAutoLogonTitle' -Default 'Auto-logon' @ui) -Prompt (Get-UiString -Key 'DialogAutoLogonPrompt' -Default 'Select the action:' @ui) -Options $options @ui
			if ($null -eq $choice) { return [pscustomobject]@{ Status = 'Cancelled' } }
			if ($choice -eq 1) { $DisableAutoLogon = $true }
		}

		if ($DisableAutoLogon) {
			Disable-WindowsAutoLogon
			if ($showUi) { Show-UiMessage -Key 'AutoLogonDisabled' -Default 'Auto-logon has been disabled.' @ui | Out-Null }
			return [pscustomobject]@{ Status = 'Disabled'; AutoLogonEnabled = $false }
		}

		if ($Interactive) {
			$dialogResult = Open-AutoLogonDialog -DefaultUserName $DefaultUserName @ui
			if (-not $dialogResult) { return [pscustomobject]@{ Status = 'Cancelled' } }
			$UserName = $dialogResult.UserName
			$Password = $dialogResult.Password
		}

		$UserName = if ($null -eq $UserName) { '' } else { $UserName.Trim() }
		if ([string]::IsNullOrWhiteSpace($UserName)) {
			if ($showUi) {
				Show-UiMessage -Key 'AutoLogonUserMissing' -Default 'Please enter a user name.' -TitleKey 'InputTitle' -TitleDefault 'Invalid input' -Icon 'Warning' @ui | Out-Null
				return [pscustomobject]@{ Status = 'InvalidInput' }
			}
			throw (Get-UiString -Key 'AutoLogonUserMissing' -Default 'Please enter a user name.' @ui)
		}
		if ($null -eq $Password -or $Password.Length -eq 0) {
			if ($showUi) {
				Show-UiMessage -Key 'AutoLogonPasswordMissing' -Default 'Please enter a password.' -TitleKey 'InputTitle' -TitleDefault 'Invalid input' -Icon 'Warning' @ui | Out-Null
				return [pscustomobject]@{ Status = 'InvalidInput' }
			}
			throw (Get-UiString -Key 'AutoLogonPasswordMissing' -Default 'Please enter a password.' @ui)
		}

		$userCreated = $false
		$passwordReset = $false
		$existingUser = Get-LocalUser -Name $UserName -ErrorAction SilentlyContinue
		if (-not $existingUser) {
			$shouldCreateUser = [bool]$CreateUserIfMissing
			if (-not $shouldCreateUser -and $PromptCreateUserIfMissing -and $showUi) {
				$answer = Show-UiMessage -Key 'AutoLogonCreateUserConfirm' -Default "User '{0}' does not exist. Create it now?" -TitleKey 'AutoLogonCreateUserTitle' -TitleDefault 'Create user' -Buttons 'OKCancel' -Icon 'Question' -FormatArgs @($UserName) @ui
				$shouldCreateUser = ($answer -eq [System.Windows.Forms.DialogResult]::OK)
			}
			if (-not $shouldCreateUser) { return [pscustomobject]@{ Status = 'Cancelled' } }
			if ($PSCmdlet.ShouldProcess($UserName, 'Create local user')) {
				New-LocalUser -Name $UserName -Password $Password -PasswordNeverExpires:$PasswordNeverExpires -UserMayNotChangePassword:$UserMayNotChangePassword -ErrorAction Stop | Out-Null
				# Group by SID: the group name is localized ("Users", "Benutzer", ...).
				Add-LocalGroupMember -SID $script:UsersGroupSid -Member $UserName -ErrorAction SilentlyContinue
				$userCreated = $true
			}
		} elseif (-not (Test-LocalUserPassword -UserName $UserName -Password $Password)) {
			if (-not $showUi) {
				throw (Get-UiString -Key 'AutoLogonPasswordNotVerified' -Default "The password could not be verified for '{0}'." -FormatArgs @($UserName) @ui)
			}
			$answer = Show-UiMessage -Key 'AutoLogonPasswordNotVerified' -Default "The password could not be verified for '{0}'." -TitleKey 'DialogAutoLogonTitle' -TitleDefault 'Auto-logon' -Buttons 'YesNoCancel' -Icon 'Warning' -FormatArgs @($UserName) @ui
			if ($answer -eq [System.Windows.Forms.DialogResult]::Cancel) { return [pscustomobject]@{ Status = 'Cancelled' } }
			if ($answer -eq [System.Windows.Forms.DialogResult]::Yes -and $PSCmdlet.ShouldProcess($UserName, 'Reset local user password')) {
				Set-LocalUser -Name $UserName -Password $Password -PasswordNeverExpires:$PasswordNeverExpires -ErrorAction Stop | Out-Null
				$passwordReset = $true
			}
		}

		if ($PSCmdlet.ShouldProcess('Winlogon', 'Enable AutoAdminLogon')) {
			[MkitsLsaSecret]::Store($script:LsaSecretName, $Password)
			Remove-ItemProperty -Path $script:WinlogonPath -Name 'DefaultPassword' -ErrorAction SilentlyContinue
			Remove-ItemProperty -Path $script:WinlogonPath -Name 'AutoLogonCount' -ErrorAction SilentlyContinue
			New-ItemProperty -Path $script:WinlogonPath -Name 'DefaultUserName' -Value $UserName -PropertyType String -Force | Out-Null
			New-ItemProperty -Path $script:WinlogonPath -Name 'DefaultDomainName' -Value $Domain -PropertyType String -Force | Out-Null
			New-ItemProperty -Path $script:WinlogonPath -Name 'AutoAdminLogon' -Value '1' -PropertyType String -Force | Out-Null
		}

		if ($showUi) { Show-UiMessage -Key 'AutoLogonEnabled' -Default "Auto-logon has been configured for '{0}'." -FormatArgs @($UserName) @ui | Out-Null }
		return [pscustomobject]@{
			Status           = 'Applied'
			UserName         = $UserName
			Domain           = $Domain
			AutoLogonEnabled = $true
			UserCreated      = $userCreated
			PasswordReset    = $passwordReset
		}
	} catch {
		if ($showUi) {
			Show-UiError -Text $_.Exception.Message @ui
			return [pscustomobject]@{ Status = 'Failed'; Error = $_.Exception.Message }
		}
		throw
	}
}

Export-ModuleMember -Function Invoke-WindowsAutoLogonConfig
