#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
#
# Unit tests for Modules\ThinClient.Core.psm1 (Pester 5).

BeforeAll {
	Import-Module (Join-Path $PSScriptRoot '..\Modules\ThinClient.Core.psm1') -Force
}

Describe 'Split-RdpTarget' {
	It 'parses a host without port' {
		$result = Split-RdpTarget -RdpTarget 'server01'
		$result.Name | Should -Be 'server01'
		$result.Port | Should -Be 3389
		$result.HasExplicitPort | Should -BeFalse
		$result.IsValid | Should -BeTrue
	}

	It 'parses a host with port' {
		$result = Split-RdpTarget -RdpTarget ' rds.example.local:3390 '
		$result.Name | Should -Be 'rds.example.local'
		$result.Port | Should -Be 3390
		$result.HasExplicitPort | Should -BeTrue
		$result.IsValid | Should -BeTrue
	}

	It 'parses a bracketed IPv6 address with port' {
		$result = Split-RdpTarget -RdpTarget '[fe80::1]:3391'
		$result.Name | Should -Be 'fe80::1'
		$result.Port | Should -Be 3391
		$result.IsValid | Should -BeTrue
	}

	It 'accepts a plain IPv6 address' {
		$result = Split-RdpTarget -RdpTarget 'fe80::1'
		$result.Name | Should -Be 'fe80::1'
		$result.Port | Should -Be 3389
		$result.IsValid | Should -BeTrue
	}

	It 'rejects <Target>' -TestCases @(
		@{ Target = 'srv:0' }
		@{ Target = 'srv:65536' }
		@{ Target = 'srv:99999999999' }
		@{ Target = '' }
		@{ Target = '   ' }
		@{ Target = "srv`tname" }
		@{ Target = 'bad host' }
	) {
		param($Target)
		(Split-RdpTarget -RdpTarget $Target).IsValid | Should -BeFalse
	}
}

Describe 'Resolve-ValidatedRdpTarget' {
	It 'returns <FullAddress> for <Target>' -TestCases @(
		@{ Target = 'server01'; FullAddress = 'server01' }
		@{ Target = '192.168.1.10:3390'; FullAddress = '192.168.1.10:3390' }
		@{ Target = '[fe80::1]:3390'; FullAddress = '[fe80::1]:3390' }
		@{ Target = 'fe80::1'; FullAddress = '[fe80::1]' }
		@{ Target = '[fe80::1]'; FullAddress = '[fe80::1]' }
	) {
		param($Target, $FullAddress)
		(Resolve-ValidatedRdpTarget -Target $Target).FullAddress | Should -Be $FullAddress
	}

	It 'returns $null for invalid input' {
		Resolve-ValidatedRdpTarget -Target $null | Should -BeNullOrEmpty
		Resolve-ValidatedRdpTarget -Target ('a' * 256) | Should -BeNullOrEmpty
		Resolve-ValidatedRdpTarget -Target "server`r`n/admin" | Should -BeNullOrEmpty
	}
}

Describe 'Resolve-ValidatedHost' {
	It 'returns the trimmed host or the fallback' {
		Resolve-ValidatedHost -Value ' srv:3390 ' -Fallback 'x' | Should -Be 'srv:3390'
		Resolve-ValidatedHost -Value 'bad host' -Fallback 'x' | Should -Be 'x'
		Resolve-ValidatedHost -Value '' -Fallback 'x' | Should -Be 'x'
	}
}

Describe 'Get-SafeMstscArgumentsForLog' {
	It 'redacts passwords and connection files' {
		$result = Get-SafeMstscArgumentsForLog -Arguments @('"C:\Temp\x.rdp"', '/p:secret', 'password:s:abc', '/admin')
		$result | Should -Be @('<rdp-file>', '<redacted>', '<redacted>', '/admin')
	}

	It 'returns an empty array for no arguments' {
		(Get-SafeMstscArgumentsForLog -Arguments $null).Count | Should -Be 0
	}
}

Describe 'Get-RdpCertificateCacheKeyName' {
	It 'returns name and name:port without duplicates' {
		$result = Get-RdpCertificateCacheKeyName -Names @('srv', 'SRV', 'srv.example.local', $null) -Port 3389
		$result | Should -Be @('srv', 'srv:3389', 'srv.example.local', 'srv.example.local:3389')
	}

	It 'skips names with path separators' {
		(Get-RdpCertificateCacheKeyName -Names @('TERMSRV/srv') -Port 3389).Count | Should -Be 0
	}
}

Describe 'Settings normalization' {
	It 'returns complete defaults' {
		$settings = Get-ThinClientDefaultSettings
		$settings.SchemaVersion | Should -Be 1
		$settings['App']['Language'] | Should -Be 'de'
		$settings['Rdp']['Resolution'] | Should -Be 'Auto'
		$settings['Rdp']['AudioPlayback'] | Should -Be 'Local'
		$settings['Rdp']['RedirectMicrophone'] | Should -BeTrue
		$settings['Rdp']['RedirectCameras'] | Should -BeTrue
		$settings['Security']['AdminPinHash'] | Should -Be ''
	}

	It 'validates the audio playback mode' {
		(ConvertTo-NormalizedSettings -InputSettings @{ Rdp = @{ AudioPlayback = 'remote' } })['Rdp']['AudioPlayback'] | Should -Be 'Remote'
		(ConvertTo-NormalizedSettings -InputSettings @{ Rdp = @{ AudioPlayback = 'Loud' } })['Rdp']['AudioPlayback'] | Should -Be 'Local'
	}

	It 'drops unknown keys and replaces invalid values with defaults' {
		$data = @{
			App     = @{ Language = 'xx'; AutoConnectSeconds = 'abc'; Unknown = 1; DefaultHost = 'bad host' }
			Rdp     = @{ Resolution = '800x600'; Fullscreen = 'no' }
			Unknown = @{ A = 1 }
		}
		$result = ConvertTo-NormalizedSettings -InputSettings $data
		$result.Contains('Unknown') | Should -BeFalse
		$result['App'].Contains('Unknown') | Should -BeFalse
		$result['App']['Language'] | Should -Be 'de'
		$result['App']['AutoConnectSeconds'] | Should -Be 10
		$result['App']['DefaultHost'] | Should -Be ''
		$result['Rdp']['Resolution'] | Should -Be 'Auto'
		$result['Rdp']['Fullscreen'] | Should -BeFalse
	}

	It 'converts booleans from <Value> to <Expected>' -TestCases @(
		@{ Value = 'True'; Expected = $true }
		@{ Value = '1'; Expected = $true }
		@{ Value = 'yes'; Expected = $true }
		@{ Value = 'false'; Expected = $false }
		@{ Value = 0; Expected = $false }
		@{ Value = 'maybe'; Expected = $true }
	) {
		param($Value, $Expected)
		ConvertTo-BooleanSetting -Value $Value -Default $true | Should -Be $Expected
	}

	It 'clamps integers' {
		$result = ConvertTo-NormalizedSettings -InputSettings @{ App = @{ AutoConnectSeconds = 99999; ShutdownSeconds = -5; MinSessionSeconds = 99999 } }
		$result['App']['AutoConnectSeconds'] | Should -Be 3600
		$result['App']['ShutdownSeconds'] | Should -Be 0
		$result['App']['MinSessionSeconds'] | Should -Be 3600
	}

	It 'raises a shutdown countdown of <Value> s to <Expected> s (0 = off, otherwise at least 5)' -TestCases @(
		@{ Value = 0; Expected = 0 }
		@{ Value = 1; Expected = 5 }
		@{ Value = 4; Expected = 5 }
		@{ Value = 5; Expected = 5 }
		@{ Value = 120; Expected = 120 }
	) {
		param($Value, $Expected)
		(ConvertTo-NormalizedSettings -InputSettings @{ App = @{ ShutdownSeconds = $Value } })['App']['ShutdownSeconds'] | Should -Be $Expected
	}

	It 'provides the number ranges for the UI' {
		$range = Get-ThinClientSettingRange -Path 'App.ShutdownSeconds'
		$range | Should -Be @(0, 3600)
		Get-ThinClientSettingRange -Path 'App.Unknown' | Should -BeNullOrEmpty
		Get-ThinClientShutdownMinimum | Should -Be 5
	}

	It 'has the new defaults of 2.4' {
		$settings = Get-ThinClientDefaultSettings
		$settings['App']['MinSessionSeconds'] | Should -Be 60
		$settings['Rdp']['RedirectSmartCards'] | Should -BeTrue
		$settings['Rdp']['RedirectWebAuthn'] | Should -BeTrue
		$settings['Security']['PinnedCertificates'].Count | Should -Be 0
	}

	It 'normalizes the language code' {
		(ConvertTo-NormalizedSettings -InputSettings @{ App = @{ Language = 'ZH-HANS' } })['App']['Language'] | Should -Be 'zh-Hans'
	}

	It 'keeps a valid default host with port' {
		(ConvertTo-NormalizedSettings -InputSettings @{ App = @{ DefaultHost = ' rds01:3390 ' } })['App']['DefaultHost'] | Should -Be 'rds01:3390'
	}

	It 'rejects an invalid PIN hash' {
		(ConvertTo-NormalizedSettings -InputSettings @{ Security = @{ AdminPinHash = 'plain-text' } })['Security']['AdminPinHash'] | Should -Be ''
	}
}

Describe 'Certificate pins (trust on first use)' {
	BeforeAll {
		$thumbprintA = 'A' * 64
		$thumbprintB = 'B' * 64
	}

	It 'keeps valid entries and drops invalid ones' {
		$table = ConvertTo-CertificatePinTable -Value @{
			'RDS01:3389'     = $thumbprintA.ToLowerInvariant()
			'[fe80::1]:3390' = $thumbprintB
			'bad host:3389'  = $thumbprintA
			'rds02:3389'     = 'not-a-thumbprint'
			'rds03'          = $thumbprintA
		}
		@($table.Keys) | Sort-Object | Should -Be @('[fe80::1]:3390', 'rds01:3389')
		$table['rds01:3389'] | Should -Be $thumbprintA
	}

	It 'returns an empty table for other values' {
		(ConvertTo-CertificatePinTable -Value 'text').Count | Should -Be 0
		(ConvertTo-CertificatePinTable -Value $null).Count | Should -Be 0
	}

	It 'builds the key from host and port' {
		Get-CertificatePinKey -TargetInfo (Resolve-ValidatedRdpTarget -Target 'RDS01') | Should -Be 'rds01:3389'
		Get-CertificatePinKey -TargetInfo (Resolve-ValidatedRdpTarget -Target 'fe80::1') | Should -Be '[fe80::1]:3389'
	}

	It 'reports New, Match and Changed' {
		$pins = [ordered]@{ 'rds01:3389' = $thumbprintA }
		Test-CertificatePin -Pins $pins -Key 'rds02:3389' -Thumbprint $thumbprintA | Should -Be 'New'
		Test-CertificatePin -Pins $pins -Key 'rds01:3389' -Thumbprint $thumbprintA.ToLowerInvariant() | Should -Be 'Match'
		Test-CertificatePin -Pins $pins -Key 'rds01:3389' -Thumbprint $thumbprintB | Should -Be 'Changed'
		Test-CertificatePin -Pins $null -Key 'rds01:3389' -Thumbprint $thumbprintA | Should -Be 'New'
	}

	It 'survives saving and loading' {
		$path = Join-Path $TestDrive 'pins.json'
		$settings = Get-ThinClientDefaultSettings
		$settings['Security']['PinnedCertificates']['rds01:3389'] = $thumbprintA
		Save-ThinClientSettings -Path $path -Settings $settings
		$loaded = (Read-ThinClientSettings -Path $path).Settings
		$loaded['Security']['PinnedCertificates']['rds01:3389'] | Should -Be $thumbprintA
	}
}

Describe 'Recent hosts' {
	It 'removes invalid entries and duplicates' {
		$result = ConvertTo-RecentHostList -Value @('a', 'A', 'bad host', 42, 'b:3390')
		$result | Should -Be @('a', 'b:3390')
	}

	It 'puts the new host first and limits the list to 20' {
		$hosts = 1..25 | ForEach-Object { "host$_" }
		$result = Add-RecentHost -RecentHosts $hosts -HostEntry 'host7'
		$result.Count | Should -Be 20
		$result[0] | Should -Be 'host7'
		@($result | Where-Object { $_ -eq 'host7' }).Count | Should -Be 1
	}

	It 'works with an empty list' {
		@(Add-RecentHost -RecentHosts @() -HostEntry 'srv') | Should -Be @('srv')
	}
}

Describe 'Read-ThinClientSettings / Save-ThinClientSettings' {
	It 'uses 15 seconds as default shutdown countdown' {
		(Get-ThinClientDefaultSettings)['App']['ShutdownSeconds'] | Should -Be 15
	}

	It 'reports a missing file' {
		$result = Read-ThinClientSettings -Path (Join-Path $TestDrive 'missing.json')
		$result.Status | Should -Be 'Missing'
		$result.Settings['App']['Language'] | Should -Be 'de'
	}

	It 'round-trips the settings' {
		$path = Join-Path $TestDrive 'settings.json'
		$settings = Get-ThinClientDefaultSettings
		$settings['App']['Language'] = 'en'
		$settings['App']['DefaultHost'] = 'rds01'
		$settings['App']['RecentHosts'] = @('rds01', 'rds02:3390')
		$settings['Rdp']['Resolution'] = '1920x1080'
		Save-ThinClientSettings -Path $path -Settings $settings
		$result = Read-ThinClientSettings -Path $path
		$result.Status | Should -Be 'Loaded'
		$result.Settings['App']['Language'] | Should -Be 'en'
		$result.Settings['App']['DefaultHost'] | Should -Be 'rds01'
		@($result.Settings['App']['RecentHosts']) | Should -Be @('rds01', 'rds02:3390')
		$result.Settings['Rdp']['Resolution'] | Should -Be '1920x1080'
	}

	It 'keeps a single recent host as JSON array' {
		$path = Join-Path $TestDrive 'single.json'
		$settings = Get-ThinClientDefaultSettings
		$settings['App']['RecentHosts'] = @('rds01')
		Save-ThinClientSettings -Path $path -Settings $settings
		(Get-Content -LiteralPath $path -Raw) | Should -Match '"RecentHosts":\s*\[\s*"rds01"\s*\]'
	}

	It 'overwrites an existing file and leaves no temporary files' {
		$path = Join-Path $TestDrive 'overwrite.json'
		Save-ThinClientSettings -Path $path -Settings (Get-ThinClientDefaultSettings)
		$settings = Get-ThinClientDefaultSettings
		$settings['App']['DefaultHost'] = 'rds-overwrite'
		{ Save-ThinClientSettings -Path $path -Settings $settings } | Should -Not -Throw
		(Read-ThinClientSettings -Path $path).Settings['App']['DefaultHost'] | Should -Be 'rds-overwrite'
		@(Get-ChildItem -LiteralPath $TestDrive -Filter 'overwrite.json*').Count | Should -Be 1
	}

	It 'reports an invalid file and keeps a backup' {
		$path = Join-Path $TestDrive 'broken.json'
		Set-Content -LiteralPath $path -Value '{ "App": ' -Encoding UTF8
		$result = Read-ThinClientSettings -Path $path
		$result.Status | Should -Be 'Invalid'
		$result.BackupPath | Should -Not -BeNullOrEmpty
		Test-Path -LiteralPath $result.BackupPath | Should -BeTrue
	}

	It 'reads a file with UTF-8 BOM' {
		$path = Join-Path $TestDrive 'bom.json'
		$json = '{ "App": { "Language": "it" } }'
		[System.IO.File]::WriteAllText($path, $json, (New-Object System.Text.UTF8Encoding($true)))
		(Read-ThinClientSettings -Path $path).Settings['App']['Language'] | Should -Be 'it'
	}
}

Describe 'Admin PIN' {
	It 'creates a verifiable hash' {
		$hash = New-AdminPinHash -Pin '1234' -Iterations 1000
		Test-AdminPinHashFormat -PinHash $hash | Should -BeTrue
		Test-AdminPin -Pin '1234' -PinHash $hash | Should -BeTrue
		Test-AdminPin -Pin '1235' -PinHash $hash | Should -BeFalse
	}

	It 'is case-sensitive' {
		$hash = New-AdminPinHash -Pin 'AbCd' -Iterations 1000
		Test-AdminPin -Pin 'abcd' -PinHash $hash | Should -BeFalse
	}

	It 'uses a random salt' {
		(New-AdminPinHash -Pin '1234' -Iterations 1000) | Should -Not -Be (New-AdminPinHash -Pin '1234' -Iterations 1000)
	}

	It 'uses the default iteration count' {
		(New-AdminPinHash -Pin '1234') | Should -Match '^pbkdf2-sha256\$100000\$'
	}

	It 'rejects PINs that are too short or too long' {
		{ New-AdminPinHash -Pin '123' } | Should -Throw
		Test-AdminPinPolicy -Pin ('1' * 65) | Should -BeFalse
		Test-AdminPinPolicy -Pin '1234' | Should -BeTrue
	}

	It 'rejects tampered or empty hashes' {
		Test-AdminPin -Pin '1234' -PinHash '' | Should -BeFalse
		Test-AdminPin -Pin '1234' -PinHash 'pbkdf2-sha256$10$AAAA$AAAA' | Should -BeFalse
		Test-AdminPin -Pin '1234' -PinHash 'md5$1$a$b' | Should -BeFalse
	}
}

Describe 'New-RdpConnectionFileContent' {
	BeforeAll {
		$target = Resolve-ValidatedRdpTarget -Target 'rds01:3390'
		$baseOptions = @{
			Fullscreen = $true; AdminSession = $false; MultiMonitor = $true; SpanMonitors = $true
			PromptForCredentials = $true; PublicMode = $true; RestrictedAdmin = $false
			IgnoreCertificateErrors = $false; RedirectClipboard = $true; RedirectPrinters = $false; Resolution = '1280x720'
			AudioPlayback = 'Local'; RedirectMicrophone = $true; RedirectCameras = $true
		}
	}

	It 'writes address, port and options' {
		$lines = New-RdpConnectionFileContent -TargetInfo $target -Options $baseOptions
		$lines | Should -Contain 'full address:s:rds01:3390'
		$lines | Should -Contain 'server port:i:3390'
		$lines | Should -Contain 'screen mode id:i:2'
		$lines | Should -Contain 'use multimon:i:1'
		$lines | Should -Contain 'span monitors:i:0'
		$lines | Should -Contain 'redirectclipboard:i:1'
		$lines | Should -Contain 'redirectprinters:i:0'
		$lines | Should -Contain 'authentication level:i:2'
		$lines | Should -Contain 'audiomode:i:0'
		$lines | Should -Contain 'audiocapturemode:i:1'
		$lines | Should -Contain 'camerastoredirect:s:*'
		($lines -join "`n") | Should -Not -Match 'desktopwidth'
		($lines -join "`n") | Should -Not -Match '(?i)password'
	}

	It 'sets all other redirections explicitly' {
		$options = $baseOptions.Clone()
		$options.RedirectSmartCards = $true
		$options.RedirectWebAuthn = $false
		$lines = New-RdpConnectionFileContent -TargetInfo $target -Options $options
		$lines | Should -Contain 'redirectsmartcards:i:1'
		$lines | Should -Contain 'redirectwebauthn:i:0'
		$lines | Should -Contain 'drivestoredirect:s:'
		$lines | Should -Contain 'redirectcomports:i:0'
		$lines | Should -Contain 'devicestoredirect:s:'
		$lines | Should -Contain 'usbdevicestoredirect:s:'
		$lines | Should -Contain 'redirectposdevices:i:0'
	}

	It 'writes IPv6 addresses in brackets' {
		$lines = New-RdpConnectionFileContent -TargetInfo (Resolve-ValidatedRdpTarget -Target 'fe80::1') -Options $baseOptions
		$lines | Should -Contain 'full address:s:[fe80::1]'
	}

	It 'sets the resolution in windowed mode and lowers the authentication level when certificate errors are ignored' {
		$options = $baseOptions.Clone()
		$options.Fullscreen = $false
		$options.IgnoreCertificateErrors = $true
		$lines = New-RdpConnectionFileContent -TargetInfo $target -Options $options
		$lines | Should -Contain 'screen mode id:i:1'
		$lines | Should -Contain 'desktopwidth:i:1280'
		$lines | Should -Contain 'desktopheight:i:720'
		$lines | Should -Contain 'authentication level:i:0'
	}
}

Describe 'Audio and camera redirection' {
	BeforeAll {
		$target = Resolve-ValidatedRdpTarget -Target 'rds01'
	}

	It 'maps audio playback <Mode> to audiomode <Expected>' -TestCases @(
		@{ Mode = 'Local'; Expected = 0 }
		@{ Mode = 'Remote'; Expected = 1 }
		@{ Mode = 'None'; Expected = 2 }
	) {
		param($Mode, $Expected)
		$lines = New-RdpConnectionFileContent -TargetInfo $target -Options @{ AudioPlayback = $Mode }
		$lines | Should -Contain ('audiomode:i:{0}' -f $Expected)
	}

	It 'switches microphone and cameras off' {
		$lines = New-RdpConnectionFileContent -TargetInfo $target -Options @{ AudioPlayback = 'Local'; RedirectMicrophone = $false; RedirectCameras = $false }
		$lines | Should -Contain 'audiocapturemode:i:0'
		($lines -join "`n") | Should -Not -Match 'camerastoredirect'
	}
}

Describe 'Get-MstscArgumentList' {
	BeforeAll {
		$target = Resolve-ValidatedRdpTarget -Target 'rds01:3390'
	}

	It 'connects with /v and never passes an .rdp file' {
		$options = @{ Fullscreen = $true; MultiMonitor = $true; PublicMode = $true; IgnoreCertificateErrors = $false; AdminSession = $true; RestrictedAdmin = $true }
		$arguments = Get-MstscArgumentList -TargetInfo $target -Options $options
		$arguments | Should -Be @('/v:rds01:3390', '/f', '/multimon', '/public', '/admin', '/restrictedAdmin')
		($arguments -join ' ') | Should -Not -Match '(?i)\.rdp'
	}

	It 'sets the window size in windowed mode and spans monitors' {
		$options = @{ Fullscreen = $false; Resolution = '1280x720'; MultiMonitor = $false; SpanMonitors = $true }
		$arguments = Get-MstscArgumentList -TargetInfo (Resolve-ValidatedRdpTarget -Target 'rds01') -Options $options
		$arguments | Should -Be @('/v:rds01', '/w:1280', '/h:720', '/span')
	}

	It 'omits /public while certificate errors are ignored' {
		$options = @{ PublicMode = $true; IgnoreCertificateErrors = $true; AdminSession = $false; RestrictedAdmin = $false }
		Get-MstscArgumentList -TargetInfo $target -Options $options | Should -Be @('/v:rds01:3390')
	}

	It 'brackets IPv6 addresses without a port' {
		$arguments = Get-MstscArgumentList -TargetInfo (Resolve-ValidatedRdpTarget -Target 'fe80::1') -Options @{ Fullscreen = $false }
		$arguments | Should -Be @('/v:[fe80::1]')
	}

	It 'brackets IPv6 addresses with a port' {
		Get-MstscArgumentList -TargetInfo (Resolve-ValidatedRdpTarget -Target '[fe80::1]:3390') -Options @{ Fullscreen = $false } | Should -Be @('/v:[fe80::1]:3390')
	}
}

Describe 'Set-RdpDefaultFile / Restore-RdpDefaultFile' {
	BeforeEach {
		$folder = Join-Path $TestDrive ([Guid]::NewGuid().ToString('N'))
		New-Item -ItemType Directory -Path $folder | Out-Null
		$path = Join-Path $folder 'Default.rdp'
		$state = Get-RdpDefaultFileStatePath -Path $path
	}

	It 'backs up an existing (hidden) Default.rdp and restores it' {
		[System.IO.File]::WriteAllLines($path, [string[]]@('full address:s:original'), [System.Text.Encoding]::Unicode)
		[System.IO.File]::SetAttributes($path, [System.IO.FileAttributes]::Hidden)
		Set-RdpDefaultFile -Path $path -Lines @('full address:s:rds01', 'audiocapturemode:i:1')
		Test-Path -LiteralPath $state.Backup | Should -BeTrue
		[System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::Unicode) | Should -Contain 'audiocapturemode:i:1'
		Restore-RdpDefaultFile -Path $path | Should -Be 'Restored'
		[System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::Unicode) | Should -Be @('full address:s:original')
		Test-Path -LiteralPath $state.Backup | Should -BeFalse
		Test-Path -LiteralPath $state.Created | Should -BeFalse
	}

	It 'removes Default.rdp again when there was none' {
		Set-RdpDefaultFile -Path $path -Lines @('full address:s:rds01')
		Test-Path -LiteralPath $state.Created | Should -BeTrue
		Restore-RdpDefaultFile -Path $path | Should -Be 'Removed'
		Test-Path -LiteralPath $path | Should -BeFalse
		Test-Path -LiteralPath $state.Created | Should -BeFalse
	}

	It 'keeps the original backup when the app crashed and connects again' {
		[System.IO.File]::WriteAllLines($path, [string[]]@('full address:s:original'), [System.Text.Encoding]::Unicode)
		Set-RdpDefaultFile -Path $path -Lines @('full address:s:first')
		Set-RdpDefaultFile -Path $path -Lines @('full address:s:second')
		Restore-RdpDefaultFile -Path $path | Should -Be 'Restored'
		[System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::Unicode) | Should -Be @('full address:s:original')
	}

	It 'does nothing without a backup' {
		[System.IO.File]::WriteAllLines($path, [string[]]@('full address:s:user'), [System.Text.Encoding]::Unicode)
		Restore-RdpDefaultFile -Path $path | Should -Be 'None'
		[System.IO.File]::ReadAllLines($path, [System.Text.Encoding]::Unicode) | Should -Be @('full address:s:user')
	}
}

Describe 'ConvertTo-PsLiteral' {
	It 'converts <Name>' -TestCases @(
		@{ Name = 'string'; Value = "it's"; Expected = "'it''s'" }
		@{ Name = 'typographic quote'; Value = "a$([char]0x2019)b"; Expected = "'a$([char]0x2019)$([char]0x2019)b'" }
		@{ Name = 'true'; Value = $true; Expected = '$true' }
		@{ Name = 'false'; Value = $false; Expected = '$false' }
		@{ Name = 'int'; Value = 42; Expected = '42' }
		@{ Name = 'null'; Value = $null; Expected = '$null' }
	) {
		param($Value, $Expected)
		ConvertTo-PsLiteral -Value $Value | Should -BeExactly $Expected
	}

	It 'converts arrays' {
		ConvertTo-PsLiteral -Value @('a', 1) | Should -BeExactly "@('a', 1)"
	}

	It 'evaluates back to the original value' {
		$value = "C:\Program Files\x'y`$z`"; Remove-Item C:\"
		$literal = ConvertTo-PsLiteral -Value $value
		(& ([scriptblock]::Create($literal))) | Should -BeExactly $value
	}

	It 'throws for unsupported types' {
		{ ConvertTo-PsLiteral -Value @{ a = 1 } } | Should -Throw
	}
}

Describe 'New-ModuleInvocationScript' {
	It 'builds a parseable script with literal parameters' {
		$script = New-ModuleInvocationScript -ModulePath "C:\Tools\it's\Mod.psm1" -FunctionName 'Invoke-Test' -Parameters ([ordered]@{ Interactive = $true; Language = 'de'; Name = "a'b" })
		$script | Should -Match "Import-Module -Name 'C:\\Tools\\it''s\\Mod\.psm1' -Force"
		$script | Should -Match "Invoke-Test -Interactive:\`$true -Language:'de' -Name:'a''b'"
		$tokens = $null
		$errors = $null
		[System.Management.Automation.Language.Parser]::ParseInput($script, [ref]$tokens, [ref]$errors) | Out-Null
		$errors.Count | Should -Be 0
	}

	It 'rejects invalid parameter names' {
		{ New-ModuleInvocationScript -ModulePath 'x' -FunctionName 'Invoke-Test' -Parameters @{ 'a; Remove-Item' = 1 } } | Should -Throw
	}

	It 'rejects invalid function names' {
		{ New-ModuleInvocationScript -ModulePath 'x' -FunctionName 'Invoke-Test; Remove-Item' } | Should -Throw
	}

	It 'encodes the script for -EncodedCommand' {
		$encoded = ConvertTo-EncodedCommand -Script 'Write-Output ''ä'''
		[System.Text.Encoding]::Unicode.GetString([Convert]::FromBase64String($encoded)) | Should -BeExactly 'Write-Output ''ä'''
	}
}

Describe 'Help (Markdown -> RTF)' {
	It 'escapes RTF control characters and non-ASCII text' {
		ConvertTo-RtfText -Text 'a\b{c}' | Should -BeExactly 'a\\b\{c\}'
		ConvertTo-RtfText -Text 'ä€' | Should -BeExactly '\u228?\u8364?'
		ConvertTo-RtfText -Text ([string][char]0xFF21) | Should -BeExactly '\u-223?'
	}

	It 'converts inline formats' {
		ConvertFrom-MarkdownInline -Text 'a **b** *c* `d`' | Should -BeExactly 'a {\b b} {\i c} {\f1 d}'
		ConvertFrom-MarkdownInline -Text '[Web](https://example.com)' | Should -BeExactly 'Web (https://example.com)'
		ConvertFrom-MarkdownInline -Text '<mail@example.com>' | Should -BeExactly 'mail@example.com'
		ConvertFrom-MarkdownInline -Text '2 * 3 = 6' | Should -BeExactly '2 * 3 = 6'
	}

	It 'converts block elements' {
		$markdown = "# Title`n`nFirst line`nsecond line`n`n- item **one**`n  - nested`n1. step`n`n> note`n`n---`n`n" + '```' + "`ncode {x}`n" + '```'
		$rtf = ConvertFrom-HelpMarkdown -Markdown $markdown
		$rtf | Should -Match '^\{\\rtf1'
		$rtf | Should -Match '\\b\\fs32 Title\\b0'
		$rtf | Should -Match 'First line second line\\par'
		$bullet = [regex]::Escape('\pard{\pntext\f2\''B7\tab}{\*\pn\pnlvlblt\pnf2\pnindent0{\pntxtb\''B7}}')
		$rtf | Should -Match ($bullet + '\\fi-280\\li360\\sa60 item \{\\b one\}\\par')
		$rtf | Should -Match ($bullet + '\\fi-280\\li720\\sa60 nested')
		$rtf | Should -Match 'Symbol;'
		$rtf | Should -Match '1\.\\tab step'
		$rtf | Should -Match '\\i note\\i0'
		$rtf | Should -Match '\\brdrb'
		$rtf | Should -Match '\\f1\\fs18 code \\\{x\\\}'
	}

	It 'produces balanced braces' {
		$rtf = ConvertFrom-HelpMarkdown -Markdown "# A {b}`n`ntext } { **x**"
		$depth = 0
		foreach ($character in $rtf.ToCharArray()) {
			if ($character -eq '{') { $depth++ } elseif ($character -eq '}') { $depth-- }
		}
		$escapedOpen = ([regex]::Matches($rtf, '\\\{')).Count
		$escapedClose = ([regex]::Matches($rtf, '\\\}')).Count
		($depth - $escapedOpen + $escapedClose) | Should -Be 0
	}

	It 'resolves the help file with fallback to English' {
		New-Item -ItemType Directory -Path (Join-Path $TestDrive 'Help\en') -Force | Out-Null
		Set-Content -LiteralPath (Join-Path $TestDrive 'Help\en\help.md') -Value '# Help'
		Resolve-HelpFilePath -HelpRoot (Join-Path $TestDrive 'Help') -Language 'it' | Should -BeLike '*en*help.md'
		Resolve-HelpFilePath -HelpRoot (Join-Path $TestDrive 'Help') -Language '..\x' | Should -BeLike '*en*help.md'
		Resolve-HelpFilePath -HelpRoot (Join-Path $TestDrive 'Nothing') -Language 'de' | Should -BeNullOrEmpty
	}
}
