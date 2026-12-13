# RdpClient.ps1
# ----------------------------------------------------------------------------
# RDP connection: certificates, mstsc client overrides, connect and session end.
#
# Dot-sourced by MKITS-ThinClient.ps1 into the script scope: the functions can
# use the script variables and the controls of MainForm.designer.ps1 (same folder).
# ----------------------------------------------------------------------------
# Design decision (2.3.0.0): connect WITHOUT an .rdp file
# ----------------------------------------------------------------------------
# Problem: since the April 2026 Windows security update (CVE-2026-26151) mstsc
# shows a security dialog every time an .rdp file is opened ("Caution: Unknown
# remote connection" for unsigned files). Up to 2.2 the app wrote an .rdp file to
# %TEMP% and opened it, so the dialog appeared before every connection. Worse, in
# that dialog every redirection the file requests (microphone, cameras, ...) is
# unchecked, so a user who just clicks "Connect" has no microphone and no camera.
#
# Decision: the app no longer opens an .rdp file. The dialog only applies to
# opened .rdp files, not to "mstsc /v:<server>". Therefore:
#   1. The connection options are written into the mstsc default settings of
#      the current user (Documents\Default.rdp, Set-RdpDefaultFile). mstsc reads
#      this file for every connection that is not started from an .rdp file.
#   2. mstsc is started with /v:<server> plus the switches for screen mode,
#      monitors and session type (Get-MstscArgumentList).
#   3. The user's original Default.rdp is backed up before and restored after the
#      session (Restore-RdpDefaultFile). After a crash or power loss it is
#      restored on the next start - same pattern as the authentication override.
#
# Rejected alternatives:
#   - Signing the .rdp file (rdpsign.exe + policy with the thumbprints of trusted
#     .rdp publishers): needs a code signing certificate with private key and a
#     policy on every device; reports differ whether the dialog then disappears
#     or only shows the publisher name instead of "Unknown publisher".
#   - Registry policy RedirectionWarningDialogVersion = 1 (HKLM): Microsoft
#     describes it as a temporary revert to the old dialog that a future update
#     may remove, and the old dialog still warns about unsigned files.
#
# Security: no Windows protection is switched off. The dialog protects users
# against .rdp files from unknown sources (e-mail, downloads); this app never
# opens such a file, it only starts mstsc for the server entered by the user.
# Note: the options are now applied through Default.rdp. After Windows updates
# check that sound, microphone and camera still reach the session.
# ----------------------------------------------------------------------------
# "Ignore certificate errors" (2.4.0.0): trust on first use
# ----------------------------------------------------------------------------
# With this option mstsc does not check the server certificate. To still notice a
# changed certificate (man-in-the-middle), the SHA-256 thumbprint seen at the first
# connection is stored per server (Security.PinnedCertificates). A different
# certificate stops the connection; it is only accepted after confirmation and
# admin approval. If the certificate cannot be read, the warnings are NOT
# suppressed: mstsc then checks the certificate itself.
# The certificate is read in the background (C# helper, 3 s timeouts), so the
# window does not freeze while the server is unreachable.
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

function Restore-AppRdpDefaultFile {
	<#
		.SYNOPSIS
			Brings back the user's Default.rdp (see the design decision above).
			Called after the session, on errors, on exit and on the next start.
	#>
	try {
		$result = Restore-RdpDefaultFile -Path $script:rdpDefaultFilePath -ErrorAction Stop
		if ($result -ne 'None') {
			Write-ActivityLog -Category 'CONNECT' -Message ("mstsc default settings restored ({0}): {1}" -f $result, $script:rdpDefaultFilePath)
		}
	} catch {
		Write-ActivityLog -Category 'CONNECT' -Message ("Restoring the mstsc default settings failed: {0}" -f $_.Exception.Message) -Force
	}
}

function Wait-TaskWithUi {
	<#
		.SYNOPSIS
			Waits for a .NET task while the window keeps repainting.
			Returns $true if the task completed within the timeout.
	#>
	param(
		[System.Threading.Tasks.Task]$Task,
		[int]$TimeoutMs
	)
	$stopwatch = [System.Diagnostics.Stopwatch]::StartNew()
	while (-not $Task.IsCompleted -and $stopwatch.ElapsedMilliseconds -lt $TimeoutMs) {
		[System.Windows.Forms.Application]::DoEvents()
		Start-Sleep -Milliseconds 30
	}
	return $Task.IsCompleted
}

function Resolve-HostNameSafe {
	<#
		.SYNOPSIS
			DNS name of a server (for the mstsc certificate cache), $null on error or timeout.
	#>
	param([string]$Name)
	try {
		$task = [System.Net.Dns]::GetHostEntryAsync($Name)
		if (-not (Wait-TaskWithUi -Task $task -TimeoutMs $script:certificateTimeoutMs)) { return $null }
		if ($task.IsFaulted -or $task.IsCanceled) {
			$null = $task.Exception
			return $null
		}
		return $task.Result.HostName
	} catch {
		return $null
	}
}

function Get-RdpServerCertificateInfo {
	<#
		.SYNOPSIS
			Reads the TLS certificate of an RDP server in the background.
			Returns @{ HashBytes (SHA-1, mstsc cache); Certificate; Thumbprint256 } or $null.
	#>
	param([hashtable]$Parsed)
	try {
		$task = [MkitsRuntime]::FetchRdpCertificateAsync($Parsed.Name, $Parsed.Port, $script:certificateTimeoutMs)
		# TCP connect and TLS handshake are limited separately inside the task.
		if (-not (Wait-TaskWithUi -Task $task -TimeoutMs (2 * $script:certificateTimeoutMs + 500))) {
			Write-ActivityLog -Category 'RDP-CERT' -Message ("Certificate retrieval timed out for {0}:{1}" -f $Parsed.Name, $Parsed.Port)
			return $null
		}
		if ($task.IsFaulted -or $task.IsCanceled) {
			$message = if ($task.Exception) { $task.Exception.GetBaseException().Message } else { 'cancelled' }
			Write-ActivityLog -Category 'RDP-CERT' -Message ("Certificate retrieval failed for {0}: {1}" -f $Parsed.Name, $message)
			return $null
		}
		[byte[]]$raw = $task.Result
		if (-not $raw -or $raw.Length -eq 0) { return $null }
		$certificate = New-Object System.Security.Cryptography.X509Certificates.X509Certificate2 -ArgumentList @(, $raw)
		$sha256 = [System.Security.Cryptography.SHA256]::Create()
		try {
			$thumbprint256 = [System.BitConverter]::ToString($sha256.ComputeHash($raw)).Replace('-', '')
		} finally {
			$sha256.Dispose()
		}
		return @{ HashBytes = $certificate.GetCertHash(); Certificate = $certificate; Thumbprint256 = $thumbprint256 }
	} catch {
		Write-ActivityLog -Category 'RDP-CERT' -Message ("Certificate retrieval failed for {0}: {1}" -f $Parsed.Name, $_.Exception.Message)
		return $null
	}
}

function Get-RdpCertificateKeyNames {
	param(
		[hashtable]$Parsed,
		[hashtable]$CertInfo,
		[string]$ResolvedName
	)
	$names = New-Object System.Collections.Generic.List[string]
	$names.Add($Parsed.Name)
	if ($ResolvedName) { $names.Add($ResolvedName) }
	if ($CertInfo -and $CertInfo.Certificate) {
		$dnsName = $CertInfo.Certificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::DnsName, $false)
		if ($dnsName) { $names.Add($dnsName) }
		$simpleName = $CertInfo.Certificate.GetNameInfo([System.Security.Cryptography.X509Certificates.X509NameType]::SimpleName, $false)
		if ($simpleName) { $names.Add($simpleName) }
	}
	return ,(Get-RdpCertificateCacheKeyName -Names $names.ToArray() -Port $Parsed.Port)
}

function Add-RdpServerCertHash {
	<#
		.SYNOPSIS
			Stores the server certificate hash in the mstsc server cache (HKCU) so that
			mstsc does not warn about this certificate. Nothing is added to any certificate store.
	#>
	param(
		[hashtable]$Parsed,
		[hashtable]$CertInfo,
		[string]$ResolvedName
	)
	if (-not $CertInfo -or -not $CertInfo.HashBytes) { return }
	try {
		foreach ($keyName in (Get-RdpCertificateKeyNames -Parsed $Parsed -CertInfo $CertInfo -ResolvedName $ResolvedName)) {
			$serverKeyPath = $script:rdpServerKeyPathFormat -f $keyName
			Confirm-RegistryKey -Path $serverKeyPath
			New-ItemProperty -LiteralPath $serverKeyPath -Name 'CertHash' -PropertyType Binary -Value $CertInfo.HashBytes -Force | Out-Null
		}
	} catch {
		Write-ActivityLog -Category 'RDP-CERT' -Message ("CertHash registration failed for {0}: {1}" -f $Parsed.Name, $_.Exception.Message)
	}
}

function Write-RdpCertDiagnostics {
	param(
		[hashtable]$Parsed,
		[hashtable]$CertInfo,
		[string]$ResolvedName
	)
	if (-not $script:debugLogEnabled) { return }
	try {
		$lines = New-Object System.Collections.Generic.List[string]
		$lines.Add(('Target={0} Port={1} ExplicitPort={2}' -f $Parsed.Name, $Parsed.Port, $Parsed.HasExplicitPort))
		$lines.Add(('ResolvedName={0}' -f $(if ($ResolvedName) { $ResolvedName } else { '<failed>' })))
		if ($CertInfo -and $CertInfo.Certificate) {
			$cert = $CertInfo.Certificate
			$lines.Add("CertThumbprint=$($cert.Thumbprint)")
			$lines.Add("CertSha256=$($CertInfo.Thumbprint256)")
			$lines.Add("CertSubject=$($cert.Subject)")
			$lines.Add("CertIssuer=$($cert.Issuer)")
			$lines.Add("CertNotAfter=$($cert.NotAfter.ToString('yyyy-MM-dd'))")
			$sanExtension = $cert.Extensions | Where-Object { $_.Oid.Value -eq '2.5.29.17' } | Select-Object -First 1
			if ($sanExtension) {
				$lines.Add(('CertSAN={0}' -f ($sanExtension.Format($true) -replace '\r?\n', '; ')))
			}
		} else {
			$lines.Add('CertInfo=<none>')
		}
		foreach ($keyName in (Get-RdpCertificateKeyNames -Parsed $Parsed -CertInfo $CertInfo -ResolvedName $ResolvedName)) {
			$certHash = Get-RegistryValue -Path ($script:rdpServerKeyPathFormat -f $keyName) -Name 'CertHash' -Default $null
			if ($certHash -is [byte[]]) {
				$lines.Add(('CacheKey={0} CertHash={1}' -f $keyName, [System.BitConverter]::ToString($certHash).Replace('-', '')))
			} else {
				$lines.Add(('CacheKey={0} CertHash=<missing>' -f $keyName))
			}
		}
		Write-AppDebugLog -Lines $lines.ToArray() -Category 'RDP-CERT'
	} catch {
		Write-ActivityLog -Category 'RDP-CERT' -Message ("Diagnostics failed: {0}" -f $_.Exception.Message)
	}
}

function Format-Thumbprint {
	param([string]$Thumbprint)
	if ([string]::IsNullOrEmpty($Thumbprint)) { return '-' }
	return (($Thumbprint -split '(.{8})' | Where-Object { $_ }) -join ' ')
}

function Confirm-ServerCertificatePin {
	<#
		.SYNOPSIS
			Trust on first use: stores the certificate of a new server; a changed certificate
			is only accepted after confirmation and admin approval.
			Returns $true if the connection may continue.
	#>
	param(
		[hashtable]$TargetInfo,
		[hashtable]$CertInfo
	)
	$key = Get-CertificatePinKey -TargetInfo $TargetInfo
	$pins = $script:settings['Security']['PinnedCertificates']
	$state = Test-CertificatePin -Pins $pins -Key $key -Thumbprint $CertInfo.Thumbprint256
	if ($state -eq 'Match') {
		Write-ActivityLog -Category 'RDP-CERT' -Message ("Certificate matches the stored one: {0}" -f $key)
		return $true
	}
	if ($state -eq 'New') {
		$pins[$key] = $CertInfo.Thumbprint256
		Save-SettingsFile
		Write-ActivityLog -Category 'RDP-CERT' -Message ("Certificate stored (first connection): {0} {1}" -f $key, $CertInfo.Thumbprint256) -Force
		return $true
	}
	$previous = [string]$pins[$key]
	Write-ActivityLog -Category 'RDP-CERT' -Message ("Certificate CHANGED: {0}; stored={1}; now={2}" -f $key, $previous, $CertInfo.Thumbprint256) -Force
	$text = Get-UiTextFormatted 'CertificateChanged' @($key, (Format-Thumbprint $previous), (Format-Thumbprint $CertInfo.Thumbprint256))
	$answer = Show-AppMessage -Text $text -TitleKey 'ConfirmTitle' -Buttons ([System.Windows.Forms.MessageBoxButtons]::YesNo) -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning)
	if ($answer -ne [System.Windows.Forms.DialogResult]::Yes) {
		Write-ActivityLog -Category 'RDP-CERT' -Message 'Changed certificate rejected by the user.' -Force
		return $false
	}
	if (-not (Request-AdminUnlock)) {
		Write-ActivityLog -Category 'RDP-CERT' -Message 'Changed certificate not approved (admin PIN).' -Force
		return $false
	}
	$pins[$key] = $CertInfo.Thumbprint256
	Save-SettingsFile
	Write-ActivityLog -Category 'RDP-CERT' -Message ("Changed certificate accepted with admin approval: {0}" -f $key) -Force
	return $true
}

function Clear-CertificatePins {
	$script:settings['Security']['PinnedCertificates'] = [ordered]@{}
	Write-ActivityLog -Category 'RDP-CERT' -Message 'Stored server certificates cleared.' -Force
}

function Set-RdpClientAuthOverride {
	<#
		.SYNOPSIS
			Sets AuthenticationLevelOverride/EnableCredSSPSupport for mstsc (HKCU).
			The original values are backed up in the registry, so they are restored
			even after a crash or power loss (on the next start).
	#>
	try {
		Confirm-RegistryKey -Path $script:rdpClientKeyPath
		if (-not (Test-Path -LiteralPath $script:rdpAuthOverrideBackupPath)) {
			Confirm-RegistryKey -Path $script:rdpAuthOverrideBackupPath
			foreach ($name in $script:rdpAuthOverrideValues.Keys) {
				$current = Get-RegistryValue -Path $script:rdpClientKeyPath -Name $name -Default $null
				if ($null -eq $current) {
					New-ItemProperty -LiteralPath $script:rdpAuthOverrideBackupPath -Name $name -PropertyType String -Value $script:rdpAuthOverrideMissingMarker -Force | Out-Null
				} else {
					New-ItemProperty -LiteralPath $script:rdpAuthOverrideBackupPath -Name $name -PropertyType DWord -Value ([int]$current) -Force | Out-Null
				}
			}
		}
		foreach ($name in $script:rdpAuthOverrideValues.Keys) {
			New-ItemProperty -LiteralPath $script:rdpClientKeyPath -Name $name -PropertyType DWord -Value $script:rdpAuthOverrideValues[$name] -Force | Out-Null
		}
		Write-ActivityLog -Category 'RDP-CERT' -Message 'RDP client authentication override set.'
	} catch {
		Write-ActivityLog -Category 'RDP-CERT' -Message ("Setting the RDP client override failed: {0}" -f $_.Exception.Message) -Force
	}
}

function Restore-RdpClientAuthOverride {
	try {
		if (-not (Test-Path -LiteralPath $script:rdpAuthOverrideBackupPath)) { return }
		foreach ($name in $script:rdpAuthOverrideValues.Keys) {
			$backup = Get-RegistryValue -Path $script:rdpAuthOverrideBackupPath -Name $name -Default $null
			if ($null -eq $backup) { continue }
			if ($backup -is [string] -and $backup -eq $script:rdpAuthOverrideMissingMarker) {
				Remove-ItemProperty -LiteralPath $script:rdpClientKeyPath -Name $name -ErrorAction SilentlyContinue
			} else {
				New-ItemProperty -LiteralPath $script:rdpClientKeyPath -Name $name -PropertyType DWord -Value ([int]$backup) -Force | Out-Null
			}
		}
		Remove-Item -LiteralPath $script:rdpAuthOverrideBackupPath -Recurse -Force -ErrorAction Stop
		Write-ActivityLog -Category 'RDP-CERT' -Message 'RDP client authentication override restored.'
	} catch {
		Write-ActivityLog -Category 'RDP-CERT' -Message ("Restoring the RDP client override failed: {0}" -f $_.Exception.Message) -Force
	}
}

function Get-RdpOptionsFromControls {
	return @{
		Fullscreen              = [bool]$checkFullscreen.Checked
		AdminSession            = [bool]$checkAdmin.Checked
		MultiMonitor            = [bool]$checkMultiMon.Checked
		SpanMonitors            = [bool]$checkSpan.Checked
		PromptForCredentials    = [bool]$checkPromptCreds.Checked
		PublicMode              = [bool]$checkPublicMode.Checked
		RestrictedAdmin         = [bool]$checkRestrictedAdmin.Checked
		IgnoreCertificateErrors = [bool]$checkCertIgnore.Checked
		RedirectClipboard       = [bool]$checkClipboard.Checked
		RedirectPrinters        = [bool]$checkPrinters.Checked
		AudioPlayback           = Get-AudioPlaybackFromControl
		RedirectMicrophone      = [bool]$checkMicrophone.Checked
		RedirectCameras         = [bool]$checkCamera.Checked
		RedirectSmartCards      = [bool]$checkSmartCards.Checked
		RedirectWebAuthn        = [bool]$checkWebAuthn.Checked
		Resolution              = Get-SelectedResolution
	}
}

function Register-RdpProcess {
	<#
		.SYNOPSIS
			Watches the mstsc process: the Exited event is raised on the UI thread
			(SynchronizingObject = main window), no polling timer is needed.
	#>
	param([System.Diagnostics.Process]$Process)
	$script:rdpProcess = $Process
	$script:rdpProcessId = $Process.Id
	$script:rdpSessionStartedAt = Get-Date
	$Process.SynchronizingObject = $form
	$Process.EnableRaisingEvents = $true
	$Process.add_Exited({
		Complete-RdpSession -Reason 'process ended'
	})
	# The process may have ended before the event was registered.
	if ($Process.HasExited) {
		Complete-RdpSession -Reason 'exited immediately'
	}
}

function Complete-RdpSession {
	<#
		.SYNOPSIS
			Cleans up after mstsc has ended. The PC is only shut down after a real session:
			a session shorter than App.MinSessionSeconds (connection failed, wrong password,
			cancelled) returns to the start screen.
	#>
	param([string]$Reason)
	if (-not $script:rdpProcessId) { return }
	$duration = 0
	if ($script:rdpSessionStartedAt) {
		$duration = [int][Math]::Floor(((Get-Date) - $script:rdpSessionStartedAt).TotalSeconds)
	}
	Write-ActivityLog -Category 'CONNECT' -Message ("mstsc session ended ({0}): PID={1}; Duration={2}s" -f $Reason, $script:rdpProcessId, $duration)
	$script:rdpProcess = $null
	$script:rdpProcessId = $null
	$script:rdpSessionStartedAt = $null
	# mstsc writes its last settings into Default.rdp when it ends, so restore afterwards.
	Restore-AppRdpDefaultFile
	Restore-RdpClientAuthOverride
	Show-MainWindow

	$shutdownSeconds = [int]$numericShutdownDelay.Value
	if ($shutdownSeconds -le 0) {
		Write-ActivityLog -Category 'SHUTDOWN' -Message 'No automatic shutdown (ShutdownSeconds = 0).'
		return
	}
	$minimumSeconds = [int]$script:settings['App']['MinSessionSeconds']
	if ($duration -lt $minimumSeconds) {
		Write-ActivityLog -Category 'SHUTDOWN' -Message ("No automatic shutdown: session shorter than {0}s." -f $minimumSeconds)
		Set-ConnectionStatus -Text (Get-UiTextFormatted 'StatusSessionShort' @($duration)) -Warning
		return
	}
	Start-ShutdownCountdown
}

function Invoke-Connect {
	if ($script:connectInProgress) { return }
	Stop-AutoConnectCountdown
	Reset-ConnectionStatus
	$targetInfo = Resolve-ValidatedRdpTarget -Target $comboBoxIp.Text
	if (-not $targetInfo) {
		Write-ActivityLog -Category 'CONNECT' -Message 'Invalid host/port input rejected.'
		Show-AppMessage -Text (Get-UiText 'InvalidHost') -TitleKey 'InputTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Warning) | Out-Null
		$comboBoxIp.Focus() | Out-Null
		return
	}
	if ($script:rdpProcessId) {
		Write-ActivityLog -Category 'CONNECT' -Message ("Connect ignored: mstsc is still running (PID={0})." -f $script:rdpProcessId)
		return
	}
	$hostText = $targetInfo.Input
	$options = Get-RdpOptionsFromControls
	$optionText = ($options.GetEnumerator() | Sort-Object -Property Key | ForEach-Object { '{0}={1}' -f $_.Key, $_.Value }) -join '; '
	Write-ActivityLog -Category 'CONNECT' -Message ("Connect requested: Target={0}; {1}" -f $hostText, $optionText)

	$script:connectInProgress = $true
	$buttonConnect.Enabled = $false
	try {
		$script:settings['App']['RecentHosts'] = Add-RecentHost -RecentHosts $script:settings['App']['RecentHosts'] -HostEntry $hostText
		Set-HostListToCombo -SelectedText $hostText
		Save-SettingsFile

		$script:rdpAttempted = $true
		$suppressCertificateWarnings = $false
		if ($options.IgnoreCertificateErrors) {
			Set-ConnectionStatus -Text (Get-UiText 'StatusRetrievingCertificate')
			$resolvedName = Resolve-HostNameSafe -Name $targetInfo.Parsed.Name
			$certInfo = Get-RdpServerCertificateInfo -Parsed $targetInfo.Parsed
			Write-RdpCertDiagnostics -Parsed $targetInfo.Parsed -CertInfo $certInfo -ResolvedName $resolvedName
			Reset-ConnectionStatus
			if ($certInfo) {
				if (-not (Confirm-ServerCertificatePin -TargetInfo $targetInfo -CertInfo $certInfo)) {
					Set-ConnectionStatus -Text (Get-UiText 'StatusCertificateRejected') -Warning
					return
				}
				Add-RdpServerCertHash -Parsed $targetInfo.Parsed -CertInfo $certInfo -ResolvedName $resolvedName
				$suppressCertificateWarnings = $true
			} else {
				# Without a verified certificate the warnings stay on: mstsc checks it itself.
				Write-ActivityLog -Category 'RDP-CERT' -Message 'Certificate could not be read: mstsc checks the certificate itself.' -Force
			}
		}
		$options['IgnoreCertificateErrors'] = $suppressCertificateWarnings

		# No .rdp file is opened (security dialog since April 2026): options go into
		# Default.rdp, mstsc is started with /v:<server>. See the design decision above.
		$rdpLines = New-RdpConnectionFileContent -TargetInfo $targetInfo -Options $options
		try {
			Set-RdpDefaultFile -Path $script:rdpDefaultFilePath -Lines $rdpLines -ErrorAction Stop
			Write-ActivityLog -Category 'CONNECT' -Message ("mstsc default settings written: {0}" -f $script:rdpDefaultFilePath)
			if ($script:debugLogEnabled) {
				Write-AppDebugLog -Lines $rdpLines -Category 'DEFAULT-RDP'
			}
		} catch {
			# e.g. redirected Documents folder offline: connect anyway with the switches only.
			Write-ActivityLog -Category 'CONNECT' -Message ("Default.rdp could not be written, connecting with /v only: {0}" -f $_.Exception.Message) -Force
			Restore-AppRdpDefaultFile
		}
		$arguments = Get-MstscArgumentList -TargetInfo $targetInfo -Options $options
		Write-ActivityLog -Category 'CONNECT' -Message ("mstsc arguments: {0}" -f ((Get-SafeMstscArgumentsForLog -Arguments $arguments) -join ' '))

		if ($suppressCertificateWarnings) {
			Set-RdpClientAuthOverride
		}
		$process = Start-Process -FilePath $script:exeMstsc -ArgumentList $arguments -PassThru -ErrorAction Stop
		Write-ActivityLog -Category 'CONNECT' -Message ("mstsc started: PID={0}" -f $process.Id)
		$form.TopMost = $false
		Hide-AdminTabs
		Register-RdpProcess -Process $process
	} catch {
		Write-ActivityLog -Category 'CONNECT' -Message ("mstsc failed: {0}" -f $_.Exception.Message) -Force
		$script:rdpProcess = $null
		$script:rdpProcessId = $null
		$script:rdpSessionStartedAt = $null
		Restore-AppRdpDefaultFile
		Restore-RdpClientAuthOverride
		Show-MainWindow
		Show-AppMessage -Text (Get-UiText 'MstscError') -TitleKey 'ErrorTitle' -Icon ([System.Windows.Forms.MessageBoxIcon]::Error) | Out-Null
	} finally {
		$script:connectInProgress = $false
		$buttonConnect.Enabled = $true
	}
}

#-----------------------------------------------------------------------------------------------------#
############################ auto-connect: wait until the server is reachable ##########################
#-----------------------------------------------------------------------------------------------------#

function Start-AutoConnectAttempt {
	<#
		.SYNOPSIS
			End of the auto-connect countdown: checks in the background (TCP, 3 s) whether
			the server answers. Reachable -> connect; otherwise a new countdown starts
			(network not ready after boot, server still starting).
	#>
	$targetInfo = Resolve-ValidatedRdpTarget -Target $comboBoxIp.Text
	if (-not $targetInfo) { return }
	Stop-ServerReachabilityCheck
	Set-ConnectionStatus -Text (Get-UiTextFormatted 'StatusCheckingServer' @($targetInfo.Input))
	try {
		$client = New-Object System.Net.Sockets.TcpClient
		$script:reachabilityClient = $client
		$script:reachabilityTarget = $targetInfo
		$script:reachabilityStartedAt = Get-Date
		$script:reachabilityTask = $client.ConnectAsync($targetInfo.Parsed.Name, $targetInfo.Parsed.Port)
		$script:reachabilityTimer.Start()
	} catch {
		Write-ActivityLog -Category 'CONNECT' -Message ("Reachability check failed to start: {0}" -f $_.Exception.Message)
		Stop-ServerReachabilityCheck
		Start-AutoConnectCountdown -Retry
	}
}

function Stop-ServerReachabilityCheck {
	if ($script:reachabilityTimer) { $script:reachabilityTimer.Stop() }
	if ($script:reachabilityTask -and $script:reachabilityTask.IsFaulted) {
		# Observe the exception so it is not reported as unobserved later.
		$null = $script:reachabilityTask.Exception
	}
	if ($script:reachabilityClient) {
		try { $script:reachabilityClient.Close() } catch { Write-ActivityLog -Category 'CONNECT' -Message 'TcpClient close failed.' }
	}
	$script:reachabilityClient = $null
	$script:reachabilityTask = $null
	$script:reachabilityStartedAt = $null
}

function Update-ServerReachabilityCheck {
	<#
		.SYNOPSIS
			Tick of the reachability timer (UI thread): evaluates the background TCP connect.
	#>
	$task = $script:reachabilityTask
	if (-not $task) {
		Stop-ServerReachabilityCheck
		return
	}
	$elapsedMs = ((Get-Date) - $script:reachabilityStartedAt).TotalMilliseconds
	if (-not $task.IsCompleted -and $elapsedMs -lt $script:reachabilityTimeoutMs) { return }
	$reachable = $task.IsCompleted -and -not $task.IsFaulted -and -not $task.IsCanceled
	$targetInfo = $script:reachabilityTarget
	Stop-ServerReachabilityCheck
	if ($reachable) {
		Write-ActivityLog -Category 'CONNECT' -Message ("Server reachable: {0}. Connecting now." -f $targetInfo.FullAddress)
		Reset-ConnectionStatus
		Invoke-Connect
		return
	}
	Write-ActivityLog -Category 'CONNECT' -Message ("Server not reachable: {0}. New attempt in {1}s." -f $targetInfo.FullAddress, $script:autoConnectRetrySeconds)
	Start-AutoConnectCountdown -Retry
}
