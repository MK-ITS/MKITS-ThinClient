# ThinClient.Core.psm1
# ----------------------------------------------------------------------------
# UI-independent core functions of MKITS-ThinClient:
#   - RDP target parsing and validation
#   - settings (JSON): defaults, validation/normalization, atomic save
#   - admin PIN hashing (PBKDF2) and verification
#   - mstsc default settings (Default.rdp) with backup/restore and mstsc argument list
#   - safe building of PowerShell commands for elevated module calls
#
# This module must not depend on WinForms or on Windows-only APIs so that it
# can be tested with Pester on any platform.
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

Set-StrictMode -Version Latest

$script:RdpDefaultPort = 3389
# Suffix of the state files next to Default.rdp (backup of the original / marker "no original").
$script:RdpDefaultFileStateTag = 'MKITS-ThinClient'
$script:MaxRdpTargetLength = 255
$script:MaxRecentHosts = 20
$script:SettingsSchemaVersion = 1
$script:SupportedLanguages = @('de', 'en', 'it', 'nl', 'zh', 'zh-Hans', 'ja', 'tlh')
$script:ResolutionOptions = @('1024x768', '1280x720', '1366x768', '1600x900', '1920x1080')
$script:ResolutionAuto = 'Auto'
# Local = play on the thin client, Remote = play on the server, None = no sound.
$script:AudioPlaybackOptions = @('Local', 'Remote', 'None')
$script:PinMinLength = 4
$script:PinMaxLength = 64
$script:PinIterations = 100000
$script:PinHashPattern = '^pbkdf2-(sha256|sha1)\$\d+\$[A-Za-z0-9+/=]+\$[A-Za-z0-9+/=]+$'
# Single source for the number ranges; the UI takes its minimum/maximum from here
# (Get-ThinClientSettingRange).
$script:IntRanges = @{
	'App.AutoConnectSeconds' = @(0, 3600)
	'App.ShutdownSeconds'    = @(0, 3600)
	'App.MinSessionSeconds'  = @(0, 3600)
}
# ShutdownSeconds: 0 = no automatic shutdown, otherwise at least 5 seconds, so that the
# countdown can always be cancelled.
$script:ShutdownMinimumSeconds = 5
$script:MaxPinnedCertificates = 100
$script:CertificatePinKeyPattern = '^(\[[0-9a-f:.%]+\]|[^\s:\[\]]+):\d{1,5}$'
$script:CertificateThumbprintPattern = '^[0-9A-F]{64}$'

#-----------------------------------------------------------------------------------------------------#
############################################ RDP targets ##############################################
#-----------------------------------------------------------------------------------------------------#

function Split-RdpTarget {
	<#
		.SYNOPSIS
			Splits an RDP target ("host", "host:port", "[IPv6]:port") into name and port.
	#>
	[CmdletBinding()]
	[OutputType([hashtable])]
	param(
		[AllowNull()]
		[AllowEmptyString()]
		[string]$RdpTarget
	)
	$name = if ($null -eq $RdpTarget) { '' } else { $RdpTarget.Trim() }
	$port = $script:RdpDefaultPort
	$hasExplicitPort = $false
	$isValid = -not [string]::IsNullOrWhiteSpace($name)
	$portText = $null

	if ($name -match '^\[(.+?)\]:(\d+)$') {
		$name = $Matches[1]
		$portText = $Matches[2]
	} elseif ($name -match '^\[(.+?)\]$') {
		$name = $Matches[1]
	} elseif ($name -match '^([^:]+?)(?::(\d+))?$') {
		$name = $Matches[1]
		if ($Matches.ContainsKey(2) -and $Matches[2]) { $portText = $Matches[2] }
	}

	if ($null -ne $portText) {
		$hasExplicitPort = $true
		$parsedPort = 0
		if ([int]::TryParse($portText, [ref]$parsedPort)) { $port = $parsedPort } else { $port = 0 }
	}
	if ($name -match '[\x00-\x1f\x7f]') { $isValid = $false }
	if ($port -lt 1 -or $port -gt 65535) { $isValid = $false }
	if ($isValid -and [System.Uri]::CheckHostName($name) -eq [System.UriHostNameType]::Unknown) { $isValid = $false }

	return @{ Name = $name; Port = $port; HasExplicitPort = $hasExplicitPort; IsValid = $isValid }
}

function Resolve-ValidatedRdpTarget {
	<#
		.SYNOPSIS
			Validates an RDP target and returns @{ Input; Parsed; FullAddress } or $null.
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		[AllowEmptyString()]
		[string]$Target
	)
	if ([string]::IsNullOrWhiteSpace($Target)) { return $null }
	$normalized = $Target.Trim()
	if ($normalized.Length -gt $script:MaxRdpTargetLength) { return $null }
	if ($normalized -match '[\x00-\x1f\x7f]') { return $null }
	$parsed = Split-RdpTarget -RdpTarget $normalized
	if (-not $parsed.IsValid) { return $null }
	# IPv6 addresses always in brackets: mstsc would read the last part of "fe80::1" as port.
	$hostPart = if ($parsed.Name -match ':') { '[{0}]' -f $parsed.Name } else { $parsed.Name }
	$fullAddress = $hostPart
	if ($parsed.HasExplicitPort) {
		$fullAddress = '{0}:{1}' -f $hostPart, $parsed.Port
	}
	return @{ Input = $normalized; Parsed = $parsed; FullAddress = $fullAddress; HostPart = $hostPart }
}

function Resolve-ValidatedHost {
	<#
		.SYNOPSIS
			Returns the trimmed target if it is a valid RDP target, otherwise the fallback.
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		[AllowEmptyString()]
		[string]$Value,

		[AllowNull()]
		[AllowEmptyString()]
		[string]$Fallback = ''
	)
	$resolved = Resolve-ValidatedRdpTarget -Target $Value
	if ($resolved) { return $resolved.Input }
	return $Fallback
}

function Get-SafeMstscArgumentsForLog {
	<#
		.SYNOPSIS
			Returns mstsc arguments with passwords and connection file paths redacted.
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		[string[]]$Arguments
	)
	if (-not $Arguments) { return ,([string[]]@()) }
	$safe = New-Object System.Collections.Generic.List[string]
	foreach ($arg in $Arguments) {
		if ($null -eq $arg) { continue }
		$item = [string]$arg
		if ($item -match '^(?i)(/p:|password:s:|password\s*=)') {
			$safe.Add('<redacted>')
			continue
		}
		if ($item -match '(?i)\.rdp"?$') {
			$safe.Add('<rdp-file>')
			continue
		}
		$safe.Add(($item -replace '[\x00-\x1f\x7f]+', ' '))
	}
	return ,($safe.ToArray())
}

function Get-RdpCertificateCacheKeyName {
	<#
		.SYNOPSIS
			Returns the key names below "Terminal Server Client\Servers" that mstsc may use
			to look up a cached server certificate hash ("name" and "name:port").
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		[string[]]$Names,

		[int]$Port = 3389
	)
	$keys = New-Object System.Collections.Generic.List[string]
	foreach ($name in @($Names)) {
		if ([string]::IsNullOrWhiteSpace($name)) { continue }
		$trimmed = $name.Trim()
		if ($trimmed -match '[\\/\x00-\x1f]') { continue }
		foreach ($candidate in @($trimmed, ('{0}:{1}' -f $trimmed, $Port))) {
			$exists = $false
			foreach ($existing in $keys) {
				if ([string]::Equals($existing, $candidate, [System.StringComparison]::OrdinalIgnoreCase)) { $exists = $true; break }
			}
			if (-not $exists) { $keys.Add($candidate) }
		}
	}
	return ,($keys.ToArray())
}

#-----------------------------------------------------------------------------------------------------#
############################################## settings ###############################################
#-----------------------------------------------------------------------------------------------------#

function Get-ThinClientSupportedLanguage {
	[CmdletBinding()]
	param()
	return ,([string[]]$script:SupportedLanguages)
}

function Get-ThinClientAudioPlaybackOption {
	[CmdletBinding()]
	param()
	return ,([string[]]$script:AudioPlaybackOptions)
}

function Get-ThinClientResolutionOption {
	[CmdletBinding()]
	param()
	return ,([string[]]$script:ResolutionOptions)
}

function Get-ThinClientSettingRange {
	<#
		.SYNOPSIS
			Returns @(minimum, maximum) of a number setting ("App.ShutdownSeconds") or $null.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Path
	)
	if ($script:IntRanges.ContainsKey($Path)) { return ,([int[]]$script:IntRanges[$Path]) }
	return $null
}

function Get-ThinClientShutdownMinimum {
	[CmdletBinding()]
	param()
	return $script:ShutdownMinimumSeconds
}

function Get-ThinClientDefaultSettings {
	<#
		.SYNOPSIS
			Returns the default settings. This is also the schema of the settings file:
			keys that are not listed here are dropped when a file is loaded.
	#>
	[CmdletBinding()]
	param()
	return [ordered]@{
		SchemaVersion = $script:SettingsSchemaVersion
		App           = [ordered]@{
			Language           = 'de'
			DefaultHost        = ''
			FixedHost          = $false
			AutoConnectSeconds = 10
			# 0 = no automatic shutdown after the session.
			ShutdownSeconds    = 15
			# Sessions shorter than this (failed connection, wrong password) do not shut down the PC.
			MinSessionSeconds  = 60
			DebugLog           = $false
			RecentHosts        = [string[]]@()
		}
		Rdp           = [ordered]@{
			Fullscreen              = $true
			AdminSession            = $false
			MultiMonitor            = $true
			SpanMonitors            = $false
			PromptForCredentials    = $true
			PublicMode              = $true
			RestrictedAdmin         = $false
			IgnoreCertificateErrors = $false
			RedirectClipboard       = $true
			RedirectPrinters        = $false
			AudioPlayback           = 'Local'
			RedirectMicrophone      = $true
			RedirectCameras         = $true
			RedirectSmartCards      = $true
			RedirectWebAuthn        = $true
			Resolution              = $script:ResolutionAuto
		}
		Installation  = [ordered]@{
			AutoLogonUserName = 'Remote'
		}
		Security      = [ordered]@{
			AdminPinHash       = ''
			# Server certificates seen first (trust on first use) while certificate errors are
			# ignored: "<host>:<port>" -> SHA-256 thumbprint.
			PinnedCertificates = [ordered]@{}
		}
	}
}

function ConvertTo-SettingsDictionary {
	<#
		.SYNOPSIS
			Converts the output of ConvertFrom-Json (PSCustomObject) recursively into hashtables.
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		$InputObject
	)
	if ($null -eq $InputObject) { return $null }
	if ($InputObject.GetType().FullName -eq 'System.Management.Automation.PSCustomObject') {
		$table = @{}
		foreach ($property in $InputObject.PSObject.Properties) {
			$table[$property.Name] = ConvertTo-SettingsDictionary -InputObject $property.Value
		}
		return $table
	}
	if ($InputObject -is [System.Array]) {
		$items = New-Object System.Collections.Generic.List[object]
		foreach ($item in $InputObject) {
			$items.Add((ConvertTo-SettingsDictionary -InputObject $item))
		}
		return ,($items.ToArray())
	}
	return $InputObject
}

function ConvertTo-BooleanSetting {
	[CmdletBinding()]
	param(
		[AllowNull()]
		$Value,

		[bool]$Default
	)
	if ($Value -is [bool]) { return $Value }
	if ($Value -is [int] -or $Value -is [long]) { return ($Value -ne 0) }
	if ($Value -is [string]) {
		$text = $Value.Trim()
		if ($text -match '^(?i)(true|1|yes|on)$') { return $true }
		if ($text -match '^(?i)(false|0|no|off)$') { return $false }
	}
	return $Default
}

function ConvertTo-IntegerSetting {
	[CmdletBinding()]
	param(
		[AllowNull()]
		$Value,

		[int]$Default,

		[int]$Minimum = [int]::MinValue,

		[int]$Maximum = [int]::MaxValue
	)
	$number = $null
	if ($Value -is [int] -or $Value -is [long] -or $Value -is [double] -or $Value -is [decimal]) {
		$number = [double]$Value
	} elseif ($Value -is [string]) {
		$parsed = 0
		if ([int]::TryParse($Value.Trim(), [ref]$parsed)) { $number = [double]$parsed }
	}
	if ($null -eq $number) { return $Default }
	if ($number -lt $Minimum) { $number = $Minimum }
	if ($number -gt $Maximum) { $number = $Maximum }
	return [int][Math]::Round($number)
}

function ConvertTo-RecentHostList {
	<#
		.SYNOPSIS
			Returns a de-duplicated list (max. 20) of valid RDP targets.
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		$Value
	)
	$list = New-Object System.Collections.Generic.List[string]
	foreach ($item in @($Value)) {
		if ($item -isnot [string]) { continue }
		$resolved = Resolve-ValidatedRdpTarget -Target $item
		if (-not $resolved) { continue }
		$exists = $false
		foreach ($existing in $list) {
			if ([string]::Equals($existing, $resolved.Input, [System.StringComparison]::OrdinalIgnoreCase)) { $exists = $true; break }
		}
		if ($exists) { continue }
		$list.Add($resolved.Input)
		if ($list.Count -ge $script:MaxRecentHosts) { break }
	}
	return ,([string[]]$list.ToArray())
}

function Add-RecentHost {
	<#
		.SYNOPSIS
			Puts a host at the top of the recent host list.
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		[string[]]$RecentHosts,

		[Parameter(Mandatory = $true)]
		[string]$HostEntry
	)
	$items = New-Object System.Collections.Generic.List[string]
	$items.Add($HostEntry)
	foreach ($entry in @($RecentHosts)) {
		if ($null -ne $entry) { $items.Add($entry) }
	}
	return ,(ConvertTo-RecentHostList -Value $items.ToArray())
}

function ConvertTo-SettingValue {
	<#
		.SYNOPSIS
			Validates one settings value against its default; returns the default when invalid.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Path,

		[AllowNull()]
		$Value,

		[AllowNull()]
		$Default
	)
	switch ($Path) {
		'App.Language' {
			if ($Value -is [string]) {
				foreach ($language in $script:SupportedLanguages) {
					if ([string]::Equals($language, $Value.Trim(), [System.StringComparison]::OrdinalIgnoreCase)) { return $language }
				}
			}
			return $Default
		}
		'App.DefaultHost' {
			if ($Value -is [string]) {
				if ([string]::IsNullOrWhiteSpace($Value)) { return '' }
				$resolved = Resolve-ValidatedRdpTarget -Target $Value
				if ($resolved) { return $resolved.Input }
			}
			return $Default
		}
		'App.RecentHosts' {
			return ,(ConvertTo-RecentHostList -Value $Value)
		}
		'Rdp.Resolution' {
			if ($Value -is [string]) {
				$text = $Value.Trim()
				if ([string]::Equals($text, $script:ResolutionAuto, [System.StringComparison]::OrdinalIgnoreCase)) { return $script:ResolutionAuto }
				if ($script:ResolutionOptions -contains $text) { return $text }
			}
			return $Default
		}
		'Rdp.AudioPlayback' {
			if ($Value -is [string]) {
				foreach ($option in $script:AudioPlaybackOptions) {
					if ([string]::Equals($option, $Value.Trim(), [System.StringComparison]::OrdinalIgnoreCase)) { return $option }
				}
			}
			return $Default
		}
		'Installation.AutoLogonUserName' {
			if ($Value -is [string]) {
				$text = $Value.Trim()
				if ($text.Length -ge 1 -and $text.Length -le 104 -and $text -notmatch '[\x00-\x1f"/\[\]:;|=,+*?<>]') { return $text }
			}
			return $Default
		}
		'Security.AdminPinHash' {
			if ($Value -is [string] -and ($Value -eq '' -or (Test-AdminPinHashFormat -PinHash $Value))) { return $Value }
			return $Default
		}
		'Security.PinnedCertificates' {
			return (ConvertTo-CertificatePinTable -Value $Value)
		}
		'App.ShutdownSeconds' {
			$range = $script:IntRanges[$Path]
			$seconds = ConvertTo-IntegerSetting -Value $Value -Default $Default -Minimum $range[0] -Maximum $range[1]
			if ($seconds -gt 0 -and $seconds -lt $script:ShutdownMinimumSeconds) { $seconds = $script:ShutdownMinimumSeconds }
			return $seconds
		}
	}
	if ($Default -is [bool]) {
		return (ConvertTo-BooleanSetting -Value $Value -Default $Default)
	}
	if ($Default -is [int]) {
		$range = $script:IntRanges[$Path]
		if ($range) {
			return (ConvertTo-IntegerSetting -Value $Value -Default $Default -Minimum $range[0] -Maximum $range[1])
		}
		return (ConvertTo-IntegerSetting -Value $Value -Default $Default)
	}
	if ($Default -is [string]) {
		if ($Value -is [string]) { return $Value.Trim() }
		return $Default
	}
	return $Default
}

function ConvertTo-NormalizedSettings {
	<#
		.SYNOPSIS
			Merges loaded settings into the defaults: unknown keys are dropped,
			invalid values are replaced by their defaults.
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		[System.Collections.IDictionary]$InputSettings
	)
	$result = Get-ThinClientDefaultSettings
	if ($null -eq $InputSettings) { return $result }
	foreach ($sectionName in @($result.Keys)) {
		if ($sectionName -eq 'SchemaVersion') { continue }
		if (-not $InputSettings.Contains($sectionName)) { continue }
		$inputSection = $InputSettings[$sectionName]
		if ($inputSection -isnot [System.Collections.IDictionary]) { continue }
		$outputSection = $result[$sectionName]
		foreach ($key in @($outputSection.Keys)) {
			if (-not $inputSection.Contains($key)) { continue }
			$outputSection[$key] = ConvertTo-SettingValue -Path ('{0}.{1}' -f $sectionName, $key) -Value $inputSection[$key] -Default $outputSection[$key]
		}
	}
	return $result
}

function ConvertTo-CertificatePinTable {
	<#
		.SYNOPSIS
			Returns a validated, ordered table "<host>:<port>" -> SHA-256 thumbprint (max. 100).
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		$Value
	)
	$table = [ordered]@{}
	if ($Value -isnot [System.Collections.IDictionary]) { return $table }
	foreach ($key in @($Value.Keys)) {
		$name = ([string]$key).Trim().ToLowerInvariant()
		$thumbprint = ([string]$Value[$key]).Trim().ToUpperInvariant()
		if ($name -notmatch $script:CertificatePinKeyPattern) { continue }
		if ($thumbprint -notmatch $script:CertificateThumbprintPattern) { continue }
		$table[$name] = $thumbprint
		if ($table.Count -ge $script:MaxPinnedCertificates) { break }
	}
	return $table
}

function Get-CertificatePinKey {
	<#
		.SYNOPSIS
			Returns the key of a server in the certificate pin table: "<host>:<port>" in lower case,
			IPv6 addresses in brackets.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[hashtable]$TargetInfo
	)
	return ('{0}:{1}' -f $TargetInfo.HostPart, $TargetInfo.Parsed.Port).ToLowerInvariant()
}

function Test-CertificatePin {
	<#
		.SYNOPSIS
			Compares a server certificate with the pinned one.
			Returns 'New' (not pinned yet), 'Match' or 'Changed'.
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		[System.Collections.IDictionary]$Pins,

		[Parameter(Mandatory = $true)]
		[string]$Key,

		[Parameter(Mandatory = $true)]
		[string]$Thumbprint
	)
	if ($null -eq $Pins -or -not $Pins.Contains($Key)) { return 'New' }
	if ([string]::Equals([string]$Pins[$Key], $Thumbprint, [System.StringComparison]::OrdinalIgnoreCase)) { return 'Match' }
	return 'Changed'
}

function Read-ThinClientSettings {
	<#
		.SYNOPSIS
			Loads the settings file.

		.OUTPUTS
			Hashtable: Settings (normalized), Status ('Loaded' | 'Missing' | 'Invalid'),
			ErrorMessage, BackupPath (copy of an invalid file).
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Path
	)
	$result = @{
		Settings     = (Get-ThinClientDefaultSettings)
		Status       = 'Missing'
		ErrorMessage = $null
		BackupPath   = $null
	}
	if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return $result }
	try {
		$text = [System.IO.File]::ReadAllText($Path, [System.Text.Encoding]::UTF8)
		if ([string]::IsNullOrWhiteSpace($text)) { throw 'The settings file is empty.' }
		$parsed = ConvertFrom-Json -InputObject $text -ErrorAction Stop
		$data = ConvertTo-SettingsDictionary -InputObject $parsed
		if ($data -isnot [System.Collections.IDictionary]) { throw 'The settings file must contain a JSON object.' }
		$result.Settings = ConvertTo-NormalizedSettings -InputSettings $data
		$result.Status = 'Loaded'
	} catch {
		$result.Status = 'Invalid'
		$result.ErrorMessage = $_.Exception.Message
		try {
			$backupPath = '{0}.invalid-{1}' -f $Path, (Get-Date -Format 'yyyyMMdd_HHmmss')
			Copy-Item -LiteralPath $Path -Destination $backupPath -Force -ErrorAction Stop
			$result.BackupPath = $backupPath
		} catch {
			$result.BackupPath = $null
		}
	}
	return $result
}

function ConvertTo-ThinClientSettingsJson {
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[System.Collections.IDictionary]$Settings
	)
	$normalized = ConvertTo-NormalizedSettings -InputSettings $Settings
	return (ConvertTo-Json -InputObject $normalized -Depth 6)
}

function Save-ThinClientSettings {
	<#
		.SYNOPSIS
			Writes the settings atomically (temporary file + replace) as UTF-8 JSON.
			A power loss while saving cannot leave a half-written file behind.
	#>
	[CmdletBinding(SupportsShouldProcess = $true)]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Path,

		[Parameter(Mandatory = $true)]
		[System.Collections.IDictionary]$Settings
	)
	$json = ConvertTo-ThinClientSettingsJson -Settings $Settings
	if (-not $PSCmdlet.ShouldProcess($Path, 'Save settings')) { return }
	$directory = Split-Path -Parent $Path
	if ($directory -and -not (Test-Path -LiteralPath $directory)) {
		New-Item -ItemType Directory -Path $directory -Force | Out-Null
	}
	$tempPath = '{0}.{1}.tmp' -f $Path, ([Guid]::NewGuid().ToString('N'))
	$encoding = New-Object System.Text.UTF8Encoding($false)
	try {
		[System.IO.File]::WriteAllText($tempPath, $json, $encoding)
		if (Test-Path -LiteralPath $Path -PathType Leaf) {
			try {
				# No backup file: [NullString]::Value passes a real null. A plain $null would be
				# converted to an empty string, which File.Replace rejects ("invalid path format").
				[System.IO.File]::Replace($tempPath, $Path, [NullString]::Value)
			} catch [System.PlatformNotSupportedException] {
				[System.IO.File]::Copy($tempPath, $Path, $true)
			} catch [System.IO.IOException] {
				[System.IO.File]::Copy($tempPath, $Path, $true)
			}
		} else {
			[System.IO.File]::Move($tempPath, $Path)
		}
	} finally {
		if (Test-Path -LiteralPath $tempPath) {
			Remove-Item -LiteralPath $tempPath -Force -ErrorAction SilentlyContinue
		}
	}
}

#-----------------------------------------------------------------------------------------------------#
############################################## admin PIN ##############################################
#-----------------------------------------------------------------------------------------------------#

function Get-Pbkdf2Bytes {
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[AllowEmptyString()]
		[string]$Pin,

		[Parameter(Mandatory = $true)]
		[byte[]]$Salt,

		[Parameter(Mandatory = $true)]
		[int]$Iterations,

		[Parameter(Mandatory = $true)]
		[ValidateSet('sha256', 'sha1')]
		[string]$Algorithm
	)
	if ($Algorithm -eq 'sha256') {
		$kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes -ArgumentList @($Pin, $Salt, $Iterations, [System.Security.Cryptography.HashAlgorithmName]::SHA256)
	} else {
		$kdf = New-Object System.Security.Cryptography.Rfc2898DeriveBytes -ArgumentList @($Pin, $Salt, $Iterations)
	}
	try {
		return ,($kdf.GetBytes(32))
	} finally {
		$kdf.Dispose()
	}
}

function Test-AdminPinHashFormat {
	[CmdletBinding()]
	param(
		[AllowNull()]
		[AllowEmptyString()]
		[string]$PinHash
	)
	if ([string]::IsNullOrEmpty($PinHash)) { return $false }
	return ($PinHash -match $script:PinHashPattern)
}

function Test-AdminPinPolicy {
	<#
		.SYNOPSIS
			Returns $true if the PIN meets the length rules.
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		[AllowEmptyString()]
		[string]$Pin
	)
	if ($null -eq $Pin) { return $false }
	return ($Pin.Length -ge $script:PinMinLength -and $Pin.Length -le $script:PinMaxLength)
}

function New-AdminPinHash {
	<#
		.SYNOPSIS
			Returns "pbkdf2-<alg>$<iterations>$<salt>$<hash>" for a PIN.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Pin,

		[int]$Iterations = $script:PinIterations
	)
	if (-not (Test-AdminPinPolicy -Pin $Pin)) {
		throw ('The PIN must be {0} to {1} characters long.' -f $script:PinMinLength, $script:PinMaxLength)
	}
	$salt = New-Object byte[] 16
	$rng = [System.Security.Cryptography.RandomNumberGenerator]::Create()
	try { $rng.GetBytes($salt) } finally { $rng.Dispose() }
	# New hashes always use SHA-256 (.NET Framework 4.7.2+, included in every supported
	# Windows 10/11). Existing "pbkdf2-sha1" hashes can still be verified (Test-AdminPin).
	$hash = Get-Pbkdf2Bytes -Pin $Pin -Salt $salt -Iterations $Iterations -Algorithm 'sha256'
	return ('pbkdf2-sha256${0}${1}${2}' -f $Iterations, [Convert]::ToBase64String($salt), [Convert]::ToBase64String($hash))
}

function Test-AdminPin {
	<#
		.SYNOPSIS
			Verifies a PIN against a hash created by New-AdminPinHash (constant-time comparison).
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		[AllowEmptyString()]
		[string]$Pin,

		[AllowNull()]
		[AllowEmptyString()]
		[string]$PinHash
	)
	if ($null -eq $Pin -or -not (Test-AdminPinHashFormat -PinHash $PinHash)) { return $false }
	$parts = $PinHash.Split('$')
	$algorithm = $parts[0].Substring('pbkdf2-'.Length)
	$iterations = 0
	if (-not [int]::TryParse($parts[1], [ref]$iterations) -or $iterations -lt 1000) { return $false }
	try {
		$salt = [Convert]::FromBase64String($parts[2])
		$expected = [Convert]::FromBase64String($parts[3])
	} catch {
		return $false
	}
	$actual = Get-Pbkdf2Bytes -Pin $Pin -Salt $salt -Iterations $iterations -Algorithm $algorithm
	if ($actual.Length -ne $expected.Length) { return $false }
	$difference = 0
	for ($i = 0; $i -lt $actual.Length; $i++) {
		$difference = $difference -bor ($actual[$i] -bxor $expected[$i])
	}
	return ($difference -eq 0)
}

#-----------------------------------------------------------------------------------------------------#
############################################ RDP connection ###########################################
#-----------------------------------------------------------------------------------------------------#

function Test-EffectivePublicMode {
	<#
		.SYNOPSIS
			Public mode (/public) prevents mstsc from caching certificates, so it is
			switched off while certificate errors are ignored.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[System.Collections.IDictionary]$Options
	)
	return ([bool]$Options['PublicMode'] -and -not [bool]$Options['IgnoreCertificateErrors'])
}

function New-RdpConnectionFileContent {
	<#
		.SYNOPSIS
			Returns the connection options as .rdp lines. They are written to the mstsc
			default settings (Default.rdp, see Set-RdpDefaultFile), never to a separate
			.rdp file that is opened. The lines never contain credentials.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[hashtable]$TargetInfo,

		[Parameter(Mandatory = $true)]
		[System.Collections.IDictionary]$Options
	)
	$fullscreen = [bool]$Options['Fullscreen']
	$multiMonitor = [bool]$Options['MultiMonitor']
	$span = [bool]$Options['SpanMonitors'] -and -not $multiMonitor
	$screenModeId = if ($fullscreen) { 2 } else { 1 }
	$authenticationLevel = if ([bool]$Options['IgnoreCertificateErrors']) { 0 } else { 2 }
	$audioMode = switch ([string]$Options['AudioPlayback']) {
		'Remote' { 1 }
		'None' { 2 }
		default { 0 }
	}

	$lines = New-Object System.Collections.Generic.List[string]
	$lines.Add(('full address:s:{0}' -f $TargetInfo.FullAddress))
	$lines.Add(('server port:i:{0}' -f $TargetInfo.Parsed.Port))
	$lines.Add(('prompt for credentials on client:i:{0}' -f [int][bool]$Options['PromptForCredentials']))
	$lines.Add(('administrative session:i:{0}' -f [int][bool]$Options['AdminSession']))
	$lines.Add(('use multimon:i:{0}' -f [int]$multiMonitor))
	$lines.Add(('span monitors:i:{0}' -f [int]$span))
	$lines.Add(('screen mode id:i:{0}' -f $screenModeId))
	$lines.Add(('redirectclipboard:i:{0}' -f [int][bool]$Options['RedirectClipboard']))
	$lines.Add(('redirectprinters:i:{0}' -f [int][bool]$Options['RedirectPrinters']))
	$lines.Add(('audiomode:i:{0}' -f $audioMode))
	$lines.Add(('audiocapturemode:i:{0}' -f [int][bool]$Options['RedirectMicrophone']))
	if ([bool]$Options['RedirectCameras']) {
		# "*" = all cameras, including webcams connected later.
		$lines.Add('camerastoredirect:s:*')
		$lines.Add('encode redirected video capture:i:1')
	}
	# All other redirections are set explicitly, so the mstsc defaults do not apply:
	# smart cards and WebAuthn (passkeys/security keys) as configured; drives, COM ports,
	# PnP/USB devices and point-of-service devices are never redirected.
	$lines.Add(('redirectsmartcards:i:{0}' -f [int][bool]$Options['RedirectSmartCards']))
	$lines.Add(('redirectwebauthn:i:{0}' -f [int][bool]$Options['RedirectWebAuthn']))
	$lines.Add('drivestoredirect:s:')
	$lines.Add('redirectcomports:i:0')
	$lines.Add('devicestoredirect:s:')
	$lines.Add('usbdevicestoredirect:s:')
	$lines.Add('redirectposdevices:i:0')
	$lines.Add(('authentication level:i:{0}' -f $authenticationLevel))
	$lines.Add('enablecredsspsupport:i:1')
	$resolution = [string]$Options['Resolution']
	if (-not $fullscreen -and $resolution -match '^(\d+)x(\d+)$') {
		$lines.Add(('desktopwidth:i:{0}' -f $Matches[1]))
		$lines.Add(('desktopheight:i:{0}' -f $Matches[2]))
	}
	return ,($lines.ToArray())
}

function Get-MstscArgumentList {
	<#
		.SYNOPSIS
			Returns the mstsc arguments for a connection WITHOUT an .rdp file:
			/v:<address> plus the switches for screen mode, monitors and session type.
			All other options (sound, microphone, cameras, clipboard, printers,
			authentication) are taken by mstsc from Default.rdp (Set-RdpDefaultFile).
			Why no .rdp file: see the design decision in MKITS-ThinClient\RdpClient.ps1.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[hashtable]$TargetInfo,

		[Parameter(Mandatory = $true)]
		[System.Collections.IDictionary]$Options
	)
	$list = New-Object System.Collections.Generic.List[string]
	$list.Add(('/v:{0}' -f $TargetInfo.FullAddress))
	if ([bool]$Options['Fullscreen']) {
		$list.Add('/f')
	} elseif ([string]$Options['Resolution'] -match '^(\d+)x(\d+)$') {
		$list.Add(('/w:{0}' -f $Matches[1]))
		$list.Add(('/h:{0}' -f $Matches[2]))
	}
	if ([bool]$Options['MultiMonitor']) {
		$list.Add('/multimon')
	} elseif ([bool]$Options['SpanMonitors']) {
		$list.Add('/span')
	}
	if (Test-EffectivePublicMode -Options $Options) { $list.Add('/public') }
	if ([bool]$Options['AdminSession']) { $list.Add('/admin') }
	if ([bool]$Options['RestrictedAdmin']) { $list.Add('/restrictedAdmin') }
	return ,($list.ToArray())
}

function Get-RdpDefaultFileStatePath {
	<#
		.SYNOPSIS
			Returns the paths of the state files next to Default.rdp:
			Backup  = the user's original Default.rdp while the app's settings are active
			Created = marker: there was no original, the file is removed on restore
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Path
	)
	return @{
		Backup  = ('{0}.{1}.backup' -f $Path, $script:RdpDefaultFileStateTag)
		Created = ('{0}.{1}.created' -f $Path, $script:RdpDefaultFileStateTag)
	}
}

function Invoke-ForcedFileDelete {
	# Deletes a file even if it is hidden or read-only (mstsc creates Default.rdp as a hidden file).
	param([string]$Path)
	if (-not (Test-Path -LiteralPath $Path -PathType Leaf)) { return }
	[System.IO.File]::SetAttributes($Path, [System.IO.FileAttributes]::Normal)
	[System.IO.File]::Delete($Path)
}

function Set-RdpDefaultFile {
	<#
		.SYNOPSIS
			Writes the connection options into the mstsc default settings (Default.rdp).
			The user's original file is backed up once next to it; after a crash the
			backup is kept, so Restore-RdpDefaultFile always brings back the original.
	#>
	[CmdletBinding(SupportsShouldProcess = $true)]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Path,

		[Parameter(Mandatory = $true)]
		[string[]]$Lines
	)
	if (-not $PSCmdlet.ShouldProcess($Path, 'Write mstsc default settings')) { return }
	$state = Get-RdpDefaultFileStatePath -Path $Path
	$directory = Split-Path -Parent $Path
	if ($directory -and -not (Test-Path -LiteralPath $directory)) {
		New-Item -ItemType Directory -Path $directory -Force | Out-Null
	}
	if (-not (Test-Path -LiteralPath $state.Backup) -and -not (Test-Path -LiteralPath $state.Created)) {
		if (Test-Path -LiteralPath $Path -PathType Leaf) {
			[System.IO.File]::Move($Path, $state.Backup)
		} else {
			[System.IO.File]::WriteAllText($state.Created, '')
			[System.IO.File]::SetAttributes($state.Created, [System.IO.FileAttributes]::Hidden)
		}
	}
	Invoke-ForcedFileDelete -Path $Path
	# UTF-16 LE with BOM, like the files mstsc writes itself.
	[System.IO.File]::WriteAllLines($Path, $Lines, [System.Text.Encoding]::Unicode)
}

function Restore-RdpDefaultFile {
	<#
		.SYNOPSIS
			Restores the user's Default.rdp after the session (or on the next start).
			Returns 'Restored' (original back), 'Removed' (there was no original) or 'None'.
	#>
	[CmdletBinding(SupportsShouldProcess = $true)]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Path
	)
	$state = Get-RdpDefaultFileStatePath -Path $Path
	$hasBackup = Test-Path -LiteralPath $state.Backup -PathType Leaf
	$hasMarker = Test-Path -LiteralPath $state.Created -PathType Leaf
	if (-not $hasBackup -and -not $hasMarker) { return 'None' }
	if (-not $PSCmdlet.ShouldProcess($Path, 'Restore mstsc default settings')) { return 'None' }
	Invoke-ForcedFileDelete -Path $Path
	if ($hasBackup) {
		[System.IO.File]::Move($state.Backup, $Path)
		Invoke-ForcedFileDelete -Path $state.Created
		return 'Restored'
	}
	Invoke-ForcedFileDelete -Path $state.Created
	return 'Removed'
}

#-----------------------------------------------------------------------------------------------------#
###################################### elevated module invocation #####################################
#-----------------------------------------------------------------------------------------------------#

function ConvertTo-PsLiteral {
	<#
		.SYNOPSIS
			Converts a value into a PowerShell literal that can be embedded safely in a script.
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		$Value
	)
	if ($null -eq $Value) { return '$null' }
	if ($Value -is [System.Management.Automation.SwitchParameter]) { $Value = $Value.IsPresent }
	if ($Value -is [bool]) {
		if ($Value) { return '$true' }
		return '$false'
	}
	if ($Value -is [int] -or $Value -is [long] -or $Value -is [byte] -or $Value -is [int16]) {
		return $Value.ToString([System.Globalization.CultureInfo]::InvariantCulture)
	}
	if ($Value -is [string]) {
		# Typographic single quotes also end a single-quoted string in PowerShell.
		return "'" + ($Value -replace "['‘’‚‛]", '$0$0') + "'"
	}
	if ($Value -is [System.Array]) {
		$items = New-Object System.Collections.Generic.List[string]
		foreach ($item in $Value) { $items.Add((ConvertTo-PsLiteral -Value $item)) }
		return ('@(' + ($items.ToArray() -join ', ') + ')')
	}
	throw ('Unsupported value type for a PowerShell literal: {0}' -f $Value.GetType().FullName)
}

function New-ModuleInvocationScript {
	<#
		.SYNOPSIS
			Builds a script that imports a module and calls one function with literal arguments.
			Unexpected errors are shown in a message box so that an elevated window
			never disappears silently.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$ModulePath,

		[Parameter(Mandatory = $true)]
		[ValidatePattern('^[A-Za-z][A-Za-z0-9-]*$')]
		[string]$FunctionName,

		[AllowNull()]
		[System.Collections.IDictionary]$Parameters
	)
	$call = New-Object System.Text.StringBuilder
	[void]$call.Append($FunctionName)
	if ($Parameters) {
		foreach ($key in $Parameters.Keys) {
			if ([string]$key -notmatch '^[A-Za-z][A-Za-z0-9]*$') {
				throw ('Invalid parameter name: {0}' -f $key)
			}
			[void]$call.Append((' -{0}:{1}' -f $key, (ConvertTo-PsLiteral -Value $Parameters[$key])))
		}
	}
	$lines = @(
		'$ErrorActionPreference = ''Stop'''
		'try {'
		('	Import-Module -Name {0} -Force' -f (ConvertTo-PsLiteral -Value $ModulePath))
		('	{0} | Out-Null' -f $call.ToString())
		'} catch {'
		'	Add-Type -AssemblyName System.Windows.Forms'
		'	[System.Windows.Forms.MessageBox]::Show($_.Exception.Message, ''MKITS-ThinClient'', ''OK'', ''Error'') | Out-Null'
		'	exit 1'
		'}'
	)
	return ($lines -join "`r`n")
}

function ConvertTo-EncodedCommand {
	<#
		.SYNOPSIS
			Encodes a script for powershell.exe -EncodedCommand (avoids all quoting issues).
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$Script
	)
	return [Convert]::ToBase64String([System.Text.Encoding]::Unicode.GetBytes($Script))
}

#-----------------------------------------------------------------------------------------------------#
################################################ help #################################################
#-----------------------------------------------------------------------------------------------------#

# Inline Markdown: **bold**, *italic*, `code`, [text](url), <url> / <mail@address>
$script:MarkdownInlinePattern = '\*\*(?<bold>.+?)\*\*|\*(?<italic>[^*\s][^*]*?)\*|`(?<code>[^`]+)`|\[(?<linktext>[^\]]+)\]\((?<linkurl>[^)\s]+)\)|<(?<auto>(?:https?://|mailto:)[^<>\s]+|[^@<>\s]+@[^@<>\s]+)>'
$script:RtfBodyFontSize = 20
# Bullet paragraph as written by WordPad: the bullet comes from the Symbol font (\f2) and is
# drawn by the RichTextBox itself, independent of the font of the text (e.g. CJK font fallback).
$script:RtfBulletPrefix = '{\pntext\f2\''B7\tab}{\*\pn\pnlvlblt\pnf2\pnindent0{\pntxtb\''B7}}'

function Resolve-HelpFilePath {
	<#
		.SYNOPSIS
			Returns the path of Help\<language>\help.md, falling back to English and German;
			$null if no help file exists.
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[string]$HelpRoot,

		[AllowNull()]
		[AllowEmptyString()]
		[string]$Language
	)
	$candidates = New-Object System.Collections.Generic.List[string]
	foreach ($code in @($Language, 'en', 'de')) {
		if ([string]::IsNullOrWhiteSpace($code) -or $code -match '[\\/.:]') { continue }
		if (-not $candidates.Contains($code)) { $candidates.Add($code) }
	}
	foreach ($code in $candidates) {
		$path = Join-Path (Join-Path $HelpRoot $code) 'help.md'
		if (Test-Path -LiteralPath $path -PathType Leaf) { return $path }
	}
	return $null
}

function ConvertTo-RtfText {
	<#
		.SYNOPSIS
			Escapes plain text for RTF (\ { } and all non-ASCII characters as \uN?).
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		[AllowEmptyString()]
		[string]$Text
	)
	if ([string]::IsNullOrEmpty($Text)) { return '' }
	$builder = New-Object System.Text.StringBuilder
	foreach ($character in $Text.ToCharArray()) {
		$code = [int]$character
		if ($code -eq 92) { [void]$builder.Append('\\') }
		elseif ($code -eq 123) { [void]$builder.Append('\{') }
		elseif ($code -eq 125) { [void]$builder.Append('\}') }
		elseif ($code -eq 9) { [void]$builder.Append('\tab ') }
		elseif ($code -lt 32) { continue }
		elseif ($code -lt 128) { [void]$builder.Append($character) }
		else {
			# RTF expects a signed 16-bit value; "?" is the fallback character for old readers.
			$signed = if ($code -gt 32767) { $code - 65536 } else { $code }
			[void]$builder.Append(('\u{0}?' -f $signed))
		}
	}
	return $builder.ToString()
}

function ConvertFrom-MarkdownInline {
	<#
		.SYNOPSIS
			Converts inline Markdown of one paragraph into RTF.
	#>
	[CmdletBinding()]
	param(
		[AllowNull()]
		[AllowEmptyString()]
		[string]$Text
	)
	if ([string]::IsNullOrEmpty($Text)) { return '' }
	$builder = New-Object System.Text.StringBuilder
	$position = 0
	foreach ($match in [regex]::Matches($Text, $script:MarkdownInlinePattern)) {
		[void]$builder.Append((ConvertTo-RtfText -Text $Text.Substring($position, $match.Index - $position)))
		if ($match.Groups['bold'].Success) {
			[void]$builder.Append('{\b ').Append((ConvertFrom-MarkdownInline -Text $match.Groups['bold'].Value)).Append('}')
		} elseif ($match.Groups['italic'].Success) {
			[void]$builder.Append('{\i ').Append((ConvertFrom-MarkdownInline -Text $match.Groups['italic'].Value)).Append('}')
		} elseif ($match.Groups['code'].Success) {
			[void]$builder.Append('{\f1 ').Append((ConvertTo-RtfText -Text $match.Groups['code'].Value)).Append('}')
		} elseif ($match.Groups['linktext'].Success) {
			$linkText = $match.Groups['linktext'].Value
			$linkUrl = $match.Groups['linkurl'].Value
			[void]$builder.Append((ConvertFrom-MarkdownInline -Text $linkText))
			if ($linkText -ne $linkUrl) {
				[void]$builder.Append(' (').Append((ConvertTo-RtfText -Text $linkUrl)).Append(')')
			}
		} else {
			[void]$builder.Append((ConvertTo-RtfText -Text ($match.Groups['auto'].Value -replace '^mailto:', '')))
		}
		$position = $match.Index + $match.Length
	}
	[void]$builder.Append((ConvertTo-RtfText -Text $Text.Substring($position)))
	return $builder.ToString()
}

function ConvertFrom-HelpMarkdown {
	<#
		.SYNOPSIS
			Converts the Markdown of the help files into RTF for a RichTextBox.

		.DESCRIPTION
			Supported: headings (#, ##, ###), paragraphs (hard line break with two trailing
			spaces or "\"), lists (-, *, +, 1.), quotes (>), rules (---), fenced code blocks
			and the inline formats of ConvertFrom-MarkdownInline. Links are shown as text,
			so the help cannot open a browser (kiosk).
	#>
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[AllowEmptyString()]
		[string]$Markdown
	)
	$body = New-Object System.Text.StringBuilder
	$paragraph = New-Object System.Collections.Generic.List[string]
	$code = New-Object System.Collections.Generic.List[string]
	$inCode = $false
	$lines = ($Markdown -replace "`r`n", "`n" -replace "`r", "`n") -split "`n"

	foreach ($line in $lines) {
		if ($inCode) {
			if ($line.TrimStart().StartsWith('```')) {
				Add-RtfCodeBlock -Builder $body -Lines $code
				$code.Clear()
				$inCode = $false
			} else {
				$code.Add($line)
			}
			continue
		}
		if ($line.TrimStart().StartsWith('```')) {
			Add-RtfParagraph -Builder $body -Lines $paragraph
			$inCode = $true
			continue
		}
		if ([string]::IsNullOrWhiteSpace($line)) {
			Add-RtfParagraph -Builder $body -Lines $paragraph
			continue
		}
		if ($line -match '^\s{0,3}(#{1,3})\s+(.+?)\s*#*\s*$') {
			Add-RtfParagraph -Builder $body -Lines $paragraph
			$size = @(32, 26, 22)[$Matches[1].Length - 1]
			$spaceBefore = @(0, 240, 180)[$Matches[1].Length - 1]
			[void]$body.AppendFormat('\pard\sb{0}\sa120\b\fs{1} ', $spaceBefore, $size)
			[void]$body.Append((ConvertFrom-MarkdownInline -Text $Matches[2]))
			[void]$body.AppendFormat('\b0\fs{0}\par', $script:RtfBodyFontSize).Append("`r`n")
			continue
		}
		if ($line -match '^\s{0,3}([-*_])(\s*\1){2,}\s*$') {
			Add-RtfParagraph -Builder $body -Lines $paragraph
			[void]$body.Append('\pard\sa120\brdrb\brdrs\brdrw10\brsp40\par').Append("`r`n")
			continue
		}
		if ($line -match '^(\s*)([-*+]|\d+[.)])\s+(.+)$') {
			Add-RtfParagraph -Builder $body -Lines $paragraph
			# Copy the groups first: the -match below would overwrite $Matches.
			$listIndent = $Matches[1]
			$listMarker = $Matches[2]
			$listText = $Matches[3]
			$level = [Math]::Min(3, [int][Math]::Floor($listIndent.Length / 2))
			$indent = 360 + ($level * 360)
			if ($listMarker -match '^\d') {
				[void]$body.Append(('\pard\fi-280\li{0}\tx{0}\sa60 ' -f $indent)).Append((ConvertTo-RtfText -Text $listMarker)).Append('\tab ')
			} else {
				[void]$body.Append('\pard').Append($script:RtfBulletPrefix).Append(('\fi-280\li{0}\sa60 ' -f $indent))
			}
			[void]$body.Append((ConvertFrom-MarkdownInline -Text $listText)).Append('\par').Append("`r`n")
			continue
		}
		if ($line -match '^\s{0,3}>\s?(.*)$') {
			Add-RtfParagraph -Builder $body -Lines $paragraph
			[void]$body.Append('\pard\li360\sa120\i ').Append((ConvertFrom-MarkdownInline -Text $Matches[1])).Append('\i0\par').Append("`r`n")
			continue
		}
		$paragraph.Add($line)
	}
	Add-RtfParagraph -Builder $body -Lines $paragraph
	if ($inCode) { Add-RtfCodeBlock -Builder $body -Lines $code }

	$header = '{\rtf1\ansi\ansicpg1252\deff0{\fonttbl{\f0\fswiss\fcharset0 Segoe UI;}{\f1\fmodern\fcharset0 Consolas;}{\f2\fnil\fcharset2 Symbol;}}' + "`r`n" +
		('\viewkind4\uc1\pard\sa120\f0\fs{0} ' -f $script:RtfBodyFontSize) + "`r`n"
	return $header + $body.ToString() + '}'
}

function Add-RtfParagraph {
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[System.Text.StringBuilder]$Builder,

		[Parameter(Mandatory = $true)]
		[AllowEmptyCollection()]
		[System.Collections.Generic.List[string]]$Lines
	)
	if ($Lines.Count -eq 0) { return }
	[void]$Builder.Append('\pard\sa120 ')
	for ($i = 0; $i -lt $Lines.Count; $i++) {
		$line = $Lines[$i]
		$hardBreak = $line.EndsWith('  ') -or $line.EndsWith('\')
		[void]$Builder.Append((ConvertFrom-MarkdownInline -Text ($line.Trim() -replace '\\$', '')))
		if ($i -lt $Lines.Count - 1) {
			if ($hardBreak) { [void]$Builder.Append('\line ') } else { [void]$Builder.Append(' ') }
		}
	}
	[void]$Builder.Append('\par').Append("`r`n")
	$Lines.Clear()
}

function Add-RtfCodeBlock {
	[CmdletBinding()]
	param(
		[Parameter(Mandatory = $true)]
		[System.Text.StringBuilder]$Builder,

		[Parameter(Mandatory = $true)]
		[AllowEmptyCollection()]
		[System.Collections.Generic.List[string]]$Lines
	)
	$escaped = foreach ($line in $Lines) { ConvertTo-RtfText -Text $line }
	[void]$Builder.AppendFormat('\pard\li360\sa120\f1\fs18 {0}\f0\fs{1}\par', ((@($escaped)) -join '\line '), $script:RtfBodyFontSize).Append("`r`n")
}

Export-ModuleMember -Function @(
	'Split-RdpTarget'
	'Resolve-ValidatedRdpTarget'
	'Resolve-ValidatedHost'
	'Get-SafeMstscArgumentsForLog'
	'Get-RdpCertificateCacheKeyName'
	'Get-ThinClientSupportedLanguage'
	'Get-ThinClientResolutionOption'
	'Get-ThinClientAudioPlaybackOption'
	'Get-ThinClientDefaultSettings'
	'Get-ThinClientSettingRange'
	'Get-ThinClientShutdownMinimum'
	'ConvertTo-CertificatePinTable'
	'Get-CertificatePinKey'
	'Test-CertificatePin'
	'ConvertTo-SettingsDictionary'
	'ConvertTo-BooleanSetting'
	'ConvertTo-IntegerSetting'
	'ConvertTo-RecentHostList'
	'Add-RecentHost'
	'ConvertTo-SettingValue'
	'ConvertTo-NormalizedSettings'
	'Read-ThinClientSettings'
	'ConvertTo-ThinClientSettingsJson'
	'Save-ThinClientSettings'
	'Test-AdminPinHashFormat'
	'Test-AdminPinPolicy'
	'New-AdminPinHash'
	'Test-AdminPin'
	'Test-EffectivePublicMode'
	'New-RdpConnectionFileContent'
	'Get-MstscArgumentList'
	'Get-RdpDefaultFileStatePath'
	'Set-RdpDefaultFile'
	'Restore-RdpDefaultFile'
	'ConvertTo-PsLiteral'
	'New-ModuleInvocationScript'
	'ConvertTo-EncodedCommand'
	'Resolve-HelpFilePath'
	'ConvertTo-RtfText'
	'ConvertFrom-MarkdownInline'
	'ConvertFrom-HelpMarkdown'
)
