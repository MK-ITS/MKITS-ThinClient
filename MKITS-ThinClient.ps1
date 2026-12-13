# MKITS-ThinClient
# ----------------------------------------------------------------------------
# Turns a Windows PC into an RDP thin client: connects to a Remote Desktop
# server (optionally automatically), shuts the PC down after the session and
# offers tools to set the PC up as a kiosk device.
#
# Structure (see README.md):
#   MKITS-ThinClient.ps1                 entry point (this file): start-up and main loop
#   Modules\*.psm1                       core logic and installation tools
#   MKITS-ThinClient_Settings.json       settings (next to this file)
#   MKITS-ThinClient\                    resource files:
#     MainForm.ps1                       code-behind of the main window (event handlers)
#     MainForm.designer.ps1              layout, edited with the PowerShell Pro Tools form designer
#     Logging.ps1, UiHelpers.ps1, ...    application functions (dot-sourced)
#     MKITS-ThinClient_UICultureData.psd1  UI texts
#     Help\<language>\help.md           help (Markdown)
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
#
# MK-ITSolutions - Goethestrasse 12 - D-35447 Reiskirchen
# E-Mail: hello@mk-itsolutions.tech - https://github.com/MK-ITS/MKITS-ThinClient
# ----------------------------------------------------------------------------
# Creation Date / Author:    31.01.2026 / MK
# Version Date / Editor:     13.12.2026 / MK
# Version Number:            2.4.0.0

#Requires -Version 5.1

Set-StrictMode -Version Latest

#-----------------------------------------------------------------------------------------------------#
######################################## check apartment state #######################################
#-----------------------------------------------------------------------------------------------------#

if ([Threading.Thread]::CurrentThread.ApartmentState -ne 'STA') {
	$powerShellExe = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
	$restartArgs = New-Object System.Collections.Generic.List[string]
	$restartArgs.AddRange([string[]]@('-NoProfile', '-STA', '-ExecutionPolicy', 'Bypass', '-File', ('"{0}"' -f $PSCommandPath)))
	# Pass the start parameters on to the STA instance.
	foreach ($argument in $args) {
		$restartArgs.Add(('"{0}"' -f ([string]$argument -replace '"', '\"')))
	}
	Start-Process -FilePath $powerShellExe -ArgumentList $restartArgs.ToArray()
	exit
}

#-----------------------------------------------------------------------------------------------------#
################################## add additional buildin assemblys ###################################
#-----------------------------------------------------------------------------------------------------#

Add-Type -AssemblyName System.Windows.Forms
Add-Type -AssemblyName System.Drawing
if (-not ('NativeMethods' -as [type])) {
	Add-Type @'
using System;
using System.Runtime.InteropServices;
public static class NativeMethods {
	[DllImport("user32.dll")]
	public static extern bool ReleaseCapture();
	[DllImport("user32.dll")]
	public static extern IntPtr SendMessage(IntPtr hWnd, int Msg, int wParam, int lParam);
}
'@
}
# Helpers that must run outside the PowerShell thread (callbacks on thread pool threads
# have no PowerShell runspace, so they are written in C#):
#   - single instance (mutex) and activation of the running instance
#   - DPI awareness, idle time (GetLastInputInfo)
#   - crash handler for exceptions on other threads
#   - network change flag (read by the clock timer on the UI thread)
#   - TLS certificate of an RDP server, fetched in the background
if (-not ('MkitsRuntime' -as [type])) {
	Add-Type -ReferencedAssemblies @('System.Windows.Forms', 'System.Drawing') -TypeDefinition @'
using System;
using System.IO;
using System.Net.NetworkInformation;
using System.Net.Security;
using System.Net.Sockets;
using System.Runtime.InteropServices;
using System.Threading;
using System.Threading.Tasks;
using System.Windows.Forms;

public static class MkitsRuntime
{
	[StructLayout(LayoutKind.Sequential)]
	private struct LASTINPUTINFO { public uint cbSize; public uint dwTime; }

	[DllImport("user32.dll")]
	private static extern bool GetLastInputInfo(ref LASTINPUTINFO info);

	[DllImport("user32.dll")]
	private static extern bool SetProcessDPIAware();

	private static Mutex instanceMutex;
	private static EventWaitHandle activationEvent;
	private static RegisteredWaitHandle activationWait;
	private static volatile bool networkChanged;
	private static bool networkWatcherStarted;

	public static bool EnableDpiAwareness()
	{
		try { return SetProcessDPIAware(); } catch { return false; }
	}

	// Seconds since the last keyboard or mouse input of the session.
	public static double GetIdleSeconds()
	{
		LASTINPUTINFO info = new LASTINPUTINFO();
		info.cbSize = (uint)Marshal.SizeOf(typeof(LASTINPUTINFO));
		if (!GetLastInputInfo(ref info)) { return 0; }
		uint idleMs = unchecked((uint)Environment.TickCount - info.dwTime);
		return idleMs / 1000.0;
	}

	// Returns false if another instance with this name is already running in the session.
	public static bool TryAcquireInstance(string name)
	{
		bool createdNew;
		instanceMutex = new Mutex(true, "Local\\" + name + ".Instance", out createdNew);
		if (!createdNew)
		{
			instanceMutex.Dispose();
			instanceMutex = null;
		}
		return createdNew;
	}

	public static void ReleaseInstance()
	{
		if (activationWait != null) { activationWait.Unregister(null); activationWait = null; }
		if (activationEvent != null) { activationEvent.Dispose(); activationEvent = null; }
		if (instanceMutex != null)
		{
			try { instanceMutex.ReleaseMutex(); } catch (ApplicationException) { }
			instanceMutex.Dispose();
			instanceMutex = null;
		}
	}

	// Called by a second instance: brings the running instance to the front.
	public static void SignalActivation(string name)
	{
		EventWaitHandle handle;
		if (EventWaitHandle.TryOpenExisting("Local\\" + name + ".Activate", out handle))
		{
			using (handle) { handle.Set(); }
		}
	}

	public static void RegisterActivation(string name, Form form)
	{
		activationEvent = new EventWaitHandle(false, EventResetMode.AutoReset, "Local\\" + name + ".Activate");
		activationWait = ThreadPool.RegisterWaitForSingleObject(activationEvent, delegate (object state, bool timedOut)
		{
			Form target = (Form)state;
			try
			{
				if (target.IsDisposed || !target.IsHandleCreated) { return; }
				target.BeginInvoke(new MethodInvoker(delegate
				{
					if (target.WindowState == FormWindowState.Minimized) { target.WindowState = FormWindowState.Normal; }
					target.Activate();
					target.BringToFront();
				}));
			}
			catch (ObjectDisposedException) { }
			catch (InvalidOperationException) { }
		}, form, Timeout.Infinite, false);
	}

	// Exceptions on threads without a PowerShell runspace: write them to the log and show them.
	public static void RegisterCrashHandler(string logPath, string title)
	{
		AppDomain.CurrentDomain.UnhandledException += delegate (object sender, UnhandledExceptionEventArgs e)
		{
			string text = e.ExceptionObject == null ? "Unknown error" : e.ExceptionObject.ToString();
			try
			{
				File.AppendAllText(logPath, string.Format("[{0:yyyy-MM-dd HH:mm:ss}] ERROR Unhandled exception: {1}{2}", DateTime.Now, text.Replace("\r", " ").Replace("\n", " "), Environment.NewLine));
			}
			catch (Exception) { }
			try
			{
				Exception exception = e.ExceptionObject as Exception;
				MessageBox.Show(exception != null ? exception.Message : text, title, MessageBoxButtons.OK, MessageBoxIcon.Error);
			}
			catch (Exception) { }
		};
	}

	public static void StartNetworkWatcher()
	{
		if (networkWatcherStarted) { return; }
		networkWatcherStarted = true;
		NetworkChange.NetworkAddressChanged += delegate { networkChanged = true; };
		NetworkChange.NetworkAvailabilityChanged += delegate { networkChanged = true; };
	}

	// True once after every network change.
	public static bool ConsumeNetworkChanged()
	{
		if (!networkChanged) { return false; }
		networkChanged = false;
		return true;
	}

	// Reads the TLS certificate of an RDP server in the background
	// (X.224 negotiation request for TLS/CredSSP, then TLS handshake).
	// The certificate is only read here, it is not trusted by this check.
	public static Task<byte[]> FetchRdpCertificateAsync(string host, int port, int timeoutMs)
	{
		return Task.Run(() => FetchRdpCertificate(host, port, timeoutMs));
	}

	private static byte[] FetchRdpCertificate(string host, int port, int timeoutMs)
	{
		using (TcpClient client = new TcpClient())
		{
			Task connect = client.ConnectAsync(host, port);
			if (!connect.Wait(timeoutMs)) { throw new TimeoutException("TCP connect timed out."); }
			NetworkStream stream = client.GetStream();
			stream.ReadTimeout = timeoutMs;
			stream.WriteTimeout = timeoutMs;
			byte[] request = new byte[] { 0x03, 0x00, 0x00, 0x13, 0x0e, 0xe0, 0x00, 0x00, 0x00, 0x00, 0x00, 0x01, 0x00, 0x08, 0x00, 0x03, 0x00, 0x00, 0x00 };
			stream.Write(request, 0, request.Length);
			byte[] header = ReadExactly(stream, 4);
			int remaining = ((header[2] << 8) | header[3]) - 4;
			if (remaining > 0) { ReadExactly(stream, remaining); }
			using (SslStream ssl = new SslStream(stream, false, delegate { return true; }))
			{
				Task handshake = ssl.AuthenticateAsClientAsync(host);
				if (!handshake.Wait(timeoutMs)) { throw new TimeoutException("TLS handshake timed out."); }
				return ssl.RemoteCertificate == null ? null : ssl.RemoteCertificate.GetRawCertData();
			}
		}
	}

	private static byte[] ReadExactly(Stream stream, int count)
	{
		byte[] buffer = new byte[count];
		int offset = 0;
		while (offset < count)
		{
			int read = stream.Read(buffer, offset, count - offset);
			if (read <= 0) { throw new IOException("Connection closed by the server."); }
			offset += read;
		}
		return buffer;
	}
}
'@
}

# Named constants for NativeMethods
$script:WM_NCLBUTTONDOWN = 0xA1
$script:HTCAPTION = 0x2

#-----------------------------------------------------------------------------------------------------#
########################################## set error handler ##########################################
#-----------------------------------------------------------------------------------------------------#

$script:scriptBaseName = [System.IO.Path]::GetFileNameWithoutExtension($PSCommandPath)

# Only one instance per Windows session: a second start brings the running window to the front.
if (-not [MkitsRuntime]::TryAcquireInstance($script:scriptBaseName)) {
	[MkitsRuntime]::SignalActivation($script:scriptBaseName)
	exit 0
}

# Sharp text and controls on high-DPI screens: must be set before the first window exists.
# The forms scale themselves (AutoScaleMode = Dpi, designed at 96 DPI).
[MkitsRuntime]::EnableDpiAwareness() | Out-Null

[System.Windows.Forms.Application]::EnableVisualStyles()
$script:uiStrings = @{}
$script:currentLanguage = 'en'
$script:ShowErrorMessage = {
	param($Message)
	$title = 'Error'
	if (Get-Command -Name 'Get-UiText' -ErrorAction SilentlyContinue) {
		$localizedTitle = Get-UiText 'ErrorTitle'
		if (-not [string]::IsNullOrWhiteSpace($localizedTitle)) { $title = $localizedTitle }
	}
	[System.Windows.Forms.MessageBox]::Show(
		[string]$Message,
		$title,
		[System.Windows.Forms.MessageBoxButtons]::OK,
		[System.Windows.Forms.MessageBoxIcon]::Error
	) | Out-Null
}

[System.Windows.Forms.Application]::add_ThreadException({
	if ($_.Exception -is [ObjectDisposedException] -and $_.Exception.Message -like '*SafeWaitHandle*') { return }
	if (Get-Command -Name 'Write-ActivityLog' -ErrorAction SilentlyContinue) {
		Write-ActivityLog -Category 'ERROR' -Message ("Unhandled UI exception: {0}" -f $_.Exception) -Force
	}
	& $script:ShowErrorMessage $_.Exception.Message
})

# Exceptions on other threads cannot run PowerShell code: handled in C# (log + message).
[MkitsRuntime]::RegisterCrashHandler((Join-Path $env:TEMP ('{0}_debug.log' -f $script:scriptBaseName)), $script:scriptBaseName)

#-----------------------------------------------------------------------------------------------------#
############################################ set variables ############################################
#-----------------------------------------------------------------------------------------------------#

$script:appVersion = '2.4.0.0'
$script:entryScriptPath = $PSCommandPath
$script:scriptRoot = Split-Path -Parent $PSCommandPath
# Resource folder: named like the program, without extension (main window, application
# functions, texts, help).
$script:resourcePath = Join-Path $script:scriptRoot $script:scriptBaseName
$script:modulesPath = Join-Path $script:scriptRoot 'Modules'

# ThinClient.Core: UI-independent logic. Common-UiHelpers: registry helpers (also used by
# the installation modules).
foreach ($moduleName in @('ThinClient.Core.psm1', 'Common-UiHelpers.psm1')) {
	$modulePath = Join-Path $script:modulesPath $moduleName
	try {
		Import-Module -Name $modulePath -Force -ErrorAction Stop
	} catch {
		& $script:ShowErrorMessage ("ModuleLoadError: {0}`n`n{1}" -f $modulePath, $_.Exception.Message)
		exit 1
	}
}

$script:allowClose = $false
$script:settingsTabVisible = $false
$script:installationTabVisible = $false
$script:adminUnlocked = $false
$script:pinFailedAttempts = 0
$script:pinLockedUntil = [datetime]::MinValue
$script:pinMaxAttempts = 3
# Lock after wrong PINs: 60 s, doubled with every further lock up to 15 minutes.
# Kept in memory only (a restart of the program resets it).
$script:pinLockSeconds = 60
$script:pinLockMaxSeconds = 900
$script:pinLockCount = 0
# The admin area locks itself after this time without keyboard/mouse input.
$script:adminIdleLockSeconds = 300
$script:rdpProcess = $null
$script:rdpProcessId = $null
$script:rdpSessionStartedAt = $null
$script:rdpAttempted = $false
$script:connectInProgress = $false
# Auto-connect: wait for the server (network not ready yet after boot, server still starting).
$script:autoConnectRetrySeconds = 10
$script:autoConnectIsRetry = $false
$script:reachabilityTimeoutMs = 3000
$script:reachabilityClient = $null
$script:reachabilityTask = $null
$script:reachabilityStartedAt = $null
$script:reachabilityTimer = $null
$script:reachabilityTarget = $null
# Certificate check (only with "ignore certificate errors"): timeout per step.
$script:certificateTimeoutMs = 3000
$script:lastShutdownDelayValue = 0
$script:saveDebounceTimer = $null
$script:saveDebounceMs = 500
$script:deviceIp = $null
$script:debugLogEnabled = $false
# $true until the settings are loaded (main part): change events of the controls must not save yet.
$script:isInitializing = $true
$script:isSyncingMonitorOptions = $false
$script:startupLogged = $false
$script:startupArgs = @($args)
$script:remainingSeconds = 0
$script:shutdownRemaining = 0
$script:settings = $null
$script:settingsLoadResult = $null
$script:settingsSaveErrorShown = $false
$script:controlPanelTimer = $null
$script:controlPanelSeen = $false
$script:controlPanelStartedAt = Get-Date
$script:controlPanelOwner = $null
$script:toolTip = $null
$script:form = $null
$script:autoConnectTimer = $null
$script:shutdownTimer = $null
$script:timerClock = $null
$script:tooltipRegistrations = New-Object System.Collections.Generic.List[hashtable]
$script:buttonCornerRadius = 6
$script:resolutionOptions = Get-ThinClientResolutionOption
# Order = order of the entries in the language combo box ("LanguageOptions").
$script:languageCodes = Get-ThinClientSupportedLanguage
$script:rdpClientKeyPath = 'HKCU:\Software\Microsoft\Terminal Server Client'
$script:rdpServerKeyPathFormat = 'HKCU:\Software\Microsoft\Terminal Server Client\Servers\{0}'
$script:appRegistryPath = 'HKCU:\Software\MK-ITSolutions\MKITS-ThinClient'
$script:rdpAuthOverrideBackupPath = 'HKCU:\Software\MK-ITSolutions\MKITS-ThinClient\RdpAuthOverrideBackup'
$script:rdpAuthOverrideValues = @{
	AuthenticationLevelOverride = 0
	EnableCredSSPSupport        = 1
}
$script:rdpAuthOverrideMissingMarker = '<missing>'
$script:exeMstsc = Join-Path $env:SystemRoot 'System32\mstsc.exe'
# mstsc default settings of the current user: receive the connection options (no .rdp file,
# see the design decision in MKITS-ThinClient\RdpClient.ps1).
$script:rdpDefaultFilePath = Join-Path ([Environment]::GetFolderPath('MyDocuments')) 'Default.rdp'
$script:exeShutdown = Join-Path $env:SystemRoot 'System32\shutdown.exe'
$script:exeControlPanel = Join-Path $env:SystemRoot 'System32\control.exe'
$script:exePowerShell = Join-Path $env:SystemRoot 'System32\WindowsPowerShell\v1.0\powershell.exe'
$script:shutdownArgsPowerOff = @('/s', '/t', '0')
$script:shutdownArgsRestart = @('/r', '/t', '0')
$script:timerIntervalMs = 1000
$script:timerIntervalFastMs = 250
$script:controlPanelPollMs = 1000
$script:controlPanelTimeoutSeconds = 5
$script:debugLogFilePattern = '{0}_debug.log'
$script:debugLogMaxSizeBytes = 5242880
$script:debugLogMaxArchives = 3
# Settings live next to this script; the other resource files (main window, texts, help)
# live in $script:resourcePath (see above). Version 2.2 kept the settings in the resource
# folder: Initialize-Settings moves such a file back (Move-LegacySettingsFile).
$script:settingsPath = Join-Path $script:scriptRoot ('{0}_Settings.json' -f $script:scriptBaseName)
$script:legacySettingsPath = Join-Path $script:resourcePath ('{0}_Settings.json' -f $script:scriptBaseName)
$script:uiCulturePath = Join-Path $script:resourcePath ('{0}_UICultureData.psd1' -f $script:scriptBaseName)
$script:helpPath = Join-Path $script:resourcePath 'Help'
# Product and license data (info dialog, see LICENSING.md). The license text is the file
# LICENSE next to this script.
$script:appProductName = 'MKITS-ThinClient'
$script:appCopyright = 'Copyright (c) 2026 MK-ITSolutions, Marvin Kamm'
$script:appSourceUrl = 'https://github.com/MK-ITS/MKITS-ThinClient'
$script:appWebsiteUrl = 'https://mk-itsolutions.tech'
$script:appContactEmail = 'hello@mk-itsolutions.tech'
$script:licensePath = Join-Path $script:scriptRoot 'LICENSE'
$script:licenseUrl = 'https://polyformproject.org/licenses/noncommercial/1.0.0/'

if (-not (Test-Path -LiteralPath $script:uiCulturePath)) {
	& $script:ShowErrorMessage ('UiCultureFileMissing: {0}' -f $script:uiCulturePath)
	exit 1
}

try {
	$imported = Import-PowerShellDataFile -Path $script:uiCulturePath -ErrorAction Stop
	if ($imported -isnot [hashtable]) {
		& $script:ShowErrorMessage ('UiCultureInvalidFormat: {0}' -f $script:uiCulturePath)
		exit 1
	}
	$script:uiStrings = $imported
	if (-not $script:uiStrings.ContainsKey('en')) {
		& $script:ShowErrorMessage ('UiCultureMissingEnglish: {0}' -f $script:uiCulturePath)
		exit 1
	}
} catch {
	& $script:ShowErrorMessage ("UiCultureLoadError: {0}`n`n{1}" -f $script:uiCulturePath, $_.Exception.Message)
	exit 1
}


#-----------------------------------------------------------------------------------------------------#
######################################## load functions and ui ########################################
#-----------------------------------------------------------------------------------------------------#

# Functions (dot-sourced: they share the script scope with the controls).
foreach ($sourceFile in @('Logging', 'UiHelpers', 'SystemHelpers', 'Settings', 'AdminPin', 'RdpClient', 'UiState')) {
	$sourceFilePath = Join-Path $script:resourcePath ('{0}.ps1' -f $sourceFile)
	if (-not (Test-Path -LiteralPath $sourceFilePath)) {
		& $script:ShowErrorMessage ('SourceFileMissing: {0}' -f $sourceFilePath)
		exit 1
	}
	. $sourceFilePath
}

# Main window: event handlers + designer layout + runtime setup.
$mainFormPath = Join-Path $script:resourcePath 'MainForm.ps1'
if (-not (Test-Path -LiteralPath $mainFormPath)) {
	& $script:ShowErrorMessage ('UiFileMissing: {0}' -f $mainFormPath)
	exit 1
}
. $mainFormPath

#-----------------------------------------------------------------------------------------------------#
############################################# main part ###############################################
#-----------------------------------------------------------------------------------------------------#

$script:isInitializing = $true
# Restores the mstsc client settings if the previous run ended unexpectedly.
Restore-RdpClientAuthOverride
Restore-AppRdpDefaultFile
Initialize-Settings
Update-DeviceInfo
Set-Language
Set-SettingsToControls
Set-ShutdownUiState $false
Update-FixedIpUi
$script:isInitializing = $false
if ($script:settingsLoadResult.Status -ne 'Loaded') {
	# First start or invalid file: write a complete, valid settings file.
	Save-SettingsFile
}

try {
	[System.Windows.Forms.Application]::Run($form)
} finally {
	Close-AppResources
	if (-not $form.IsDisposed) { $form.Dispose() }
	[MkitsRuntime]::ReleaseInstance()
}
