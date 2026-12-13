#Requires -Modules @{ ModuleName = 'Pester'; ModuleVersion = '5.0.0' }
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
#
# Project-wide checks (Pester 5): syntax of all scripts, designer compatibility, UI texts and settings.

BeforeDiscovery {
	$projectRoot = Split-Path -Parent $PSScriptRoot
	$scriptFiles = @(Get-ChildItem -Path $projectRoot -Recurse -Include '*.ps1', '*.psm1', '*.psd1' -File |
		# Backups (_Backup_*) are old copies and not part of the product.
		Where-Object { $_.FullName -notmatch '[\\/](\.git|_Backup[^\\/]*)[\\/]' } |
		ForEach-Object { @{ Path = $_.FullName; Name = $_.FullName.Substring($projectRoot.Length + 1) } })
	# Every source file carries the license notice (scripts and batch files).
	$sourceFiles = @(Get-ChildItem -Path $projectRoot -Recurse -Include '*.ps1', '*.psm1', '*.psd1', '*.bat', '*.cmd' -File |
		Where-Object { $_.FullName -notmatch '[\\/](\.git|_Backup[^\\/]*)[\\/]' } |
		ForEach-Object { @{ Path = $_.FullName; Name = $_.FullName.Substring($projectRoot.Length + 1) } })
}

BeforeAll {
	$projectRoot = Split-Path -Parent $PSScriptRoot
	Import-Module (Join-Path $projectRoot 'Modules\ThinClient.Core.psm1') -Force
	$resourceRoot = Join-Path $projectRoot 'MKITS-ThinClient'
	$culture = Import-PowerShellDataFile -Path (Join-Path $resourceRoot 'MKITS-ThinClient_UICultureData.psd1')
	$codeFiles = @(Join-Path $projectRoot 'MKITS-ThinClient.ps1') +
		@(Get-ChildItem -Path (Join-Path $projectRoot 'Modules') -Filter '*.psm1' | ForEach-Object { $_.FullName }) +
		@(Get-ChildItem -Path $resourceRoot -Filter '*.ps1' | ForEach-Object { $_.FullName })
	$designerPath = Join-Path $resourceRoot 'MainForm.designer.ps1'
	$codeBehindPath = Join-Path $resourceRoot 'MainForm.ps1'
	$usedKeys = New-Object System.Collections.Generic.HashSet[string]
	foreach ($file in $codeFiles) {
		$content = Get-Content -LiteralPath $file -Raw
		$patterns = @("Get-UiText(?:Formatted)?\s+\(?'([A-Za-z0-9]+)'", "-(?:Key|TitleKey)\s+'([A-Za-z0-9]+)'")
		foreach ($pattern in $patterns) {
			foreach ($match in [regex]::Matches($content, $pattern)) { [void]$usedKeys.Add($match.Groups[1].Value) }
		}
	}
}

Describe 'Script syntax' {
	It '<Name> has no parse errors' -TestCases $scriptFiles {
		param($Path)
		$tokens = $null
		$errors = $null
		[System.Management.Automation.Language.Parser]::ParseFile($Path, [ref]$tokens, [ref]$errors) | Out-Null
		$errors | Should -BeNullOrEmpty
	}

	It '<Name> is saved as UTF-8 with BOM (Windows PowerShell 5.1 reads files without BOM as ANSI)' -TestCases $scriptFiles {
		param($Path)
		$bytes = [System.IO.File]::ReadAllBytes($Path)
		($bytes.Length -ge 3 -and $bytes[0] -eq 0xEF -and $bytes[1] -eq 0xBB -and $bytes[2] -eq 0xBF) | Should -BeTrue
	}
}

Describe 'UI culture data' {
	It 'contains English' {
		$culture.ContainsKey('en') | Should -BeTrue
	}

	It 'contains every supported language' {
		foreach ($language in (Get-ThinClientSupportedLanguage)) {
			$culture.ContainsKey($language) | Should -BeTrue -Because "language '$language' is selectable"
		}
	}

	It 'has all keys used in the code in English' {
		$missing = @($usedKeys | Where-Object { -not $culture['en'].ContainsKey($_) })
		$missing | Should -BeNullOrEmpty
	}

	It 'has the same keys in every language as in English (Klingon may fall back to English)' {
		$englishKeys = @($culture['en'].Keys)
		foreach ($language in $culture.Keys) {
			$keys = @($culture[$language].Keys)
			$extra = @($keys | Where-Object { $englishKeys -notcontains $_ })
			$extra | Should -BeNullOrEmpty -Because "language '$language' must not contain unknown keys"
			if ($language -ne 'tlh') {
				$missing = @($englishKeys | Where-Object { $keys -notcontains $_ })
				$missing | Should -BeNullOrEmpty -Because "language '$language' must be complete"
			}
		}
	}

	It 'uses the same format placeholders in every language' {
		foreach ($key in $culture['en'].Keys) {
			$englishText = $culture['en'][$key]
			if ($englishText -isnot [string]) { continue }
			$expected = @([regex]::Matches($englishText, '\{\d+\}') | ForEach-Object { $_.Value } | Sort-Object -Unique)
			foreach ($language in $culture.Keys) {
				if (-not $culture[$language].ContainsKey($key)) { continue }
				$actual = @([regex]::Matches([string]$culture[$language][$key], '\{\d+\}') | ForEach-Object { $_.Value } | Sort-Object -Unique)
				($actual -join ',') | Should -Be ($expected -join ',') -Because "$language.$key"
			}
		}
	}

	It 'lists one language option per supported language' {
		# The function returns its array as ONE pipeline object (,$array): do not wrap it in @().
		@($culture['en']['LanguageOptions']).Count | Should -Be (Get-ThinClientSupportedLanguage).Count
	}
}

Describe 'Form designer (PowerShell Pro Tools)' {
	BeforeAll {
		$tokens = $null
		$errors = $null
		$designerAst = [System.Management.Automation.Language.Parser]::ParseFile($designerPath, [ref]$tokens, [ref]$errors)
		$codeBehindAst = [System.Management.Automation.Language.Parser]::ParseFile($codeBehindPath, [ref]$tokens, [ref]$errors)
	}

	It 'uses only constructs the designer can read' {
		# Mirrors FormDesigner/CodeDom/CodeDomAstVisitor.cs of PowerShell Pro Tools:
		# everything else (if, foreach, hashtables, scriptblocks, function calls with
		# expandable strings, negative numbers, ...) makes the designer fail to load.
		$allowed = @(
			'ScriptBlockAst', 'NamedBlockAst', 'StatementBlockAst', 'PipelineAst', 'CommandAst',
			'CommandExpressionAst', 'CommandParameterAst', 'StringConstantExpressionAst',
			'ConstantExpressionAst', 'AssignmentStatementAst', 'ConvertExpressionAst', 'TypeConstraintAst',
			'VariableExpressionAst', 'MemberExpressionAst', 'InvokeMemberExpressionAst', 'TypeExpressionAst',
			'ParenExpressionAst', 'ArrayExpressionAst', 'ArrayLiteralAst', 'BinaryExpressionAst',
			'FunctionDefinitionAst'
		)
		$nodes = $designerAst.FindAll({ $true }, $true)
		$unsupported = @($nodes | Where-Object { $allowed -notcontains $_.GetType().Name } |
			ForEach-Object { '{0} (line {1}): {2}' -f $_.GetType().Name, $_.Extent.StartLineNumber, $_.Extent.Text })
		$unsupported | Should -BeNullOrEmpty
		$operators = @($nodes | Where-Object { $_ -is [System.Management.Automation.Language.BinaryExpressionAst] -and $_.Operator -ne 'Bor' })
		$operators | Should -BeNullOrEmpty
	}

	It 'does not use functions of the application' {
		$commands = @($designerAst.FindAll({ $args[0] -is [System.Management.Automation.Language.CommandAst] }, $true) |
			ForEach-Object { $_.GetCommandName() } | Where-Object { $_ -notin @('New-Object', 'Add-Member', 'InitializeComponent') })
		$commands | Should -BeNullOrEmpty
	}

	It 'wires only event handlers that are defined at the top level of MainForm.ps1' {
		$defined = @($codeBehindAst.FindAll({ $args[0] -is [System.Management.Automation.Language.AssignmentStatementAst] }, $false) |
			Where-Object { $_.Left -is [System.Management.Automation.Language.VariableExpressionAst] } |
			ForEach-Object { $_.Left.VariablePath.UserPath })
		$wired = @($designerAst.FindAll({ $args[0] -is [System.Management.Automation.Language.InvokeMemberExpressionAst] -and $args[0].Member.Value -like 'add_*' }, $true) |
			ForEach-Object { $_.Arguments[0].VariablePath.UserPath } | Sort-Object -Unique)
		$wired.Count | Should -BeGreaterThan 0
		$missing = @($wired | Where-Object { $defined -notcontains $_ })
		$missing | Should -BeNullOrEmpty
	}

	It 'gives every control a Name equal to its variable' {
		$content = Get-Content -LiteralPath $designerPath -Raw
		$fields = [regex]::Matches($content, '(?m)^\[System\.Windows\.Forms\.\w+\]\$(\w+) = \$null') | ForEach-Object { $_.Groups[1].Value }
		foreach ($field in $fields) {
			$content | Should -Match ([regex]::Escape(('${0}.Name = [System.String]''{0}''' -f $field))) -Because $field
		}
	}
}

Describe 'Help files' {
	It 'does not contain the old domain' {
		foreach ($file in Get-ChildItem -Path (Join-Path $resourceRoot 'Help') -Filter 'help.md' -Recurse) {
			(Get-Content -LiteralPath $file.FullName -Raw) | Should -Not -Match 'mk-itsolutions\.biz' -Because $file.FullName
		}
	}

	It 'exists for every supported language and can be rendered' {
		foreach ($language in (Get-ThinClientSupportedLanguage)) {
			$path = Join-Path $resourceRoot ('Help\{0}\help.md' -f $language)
			Test-Path -LiteralPath $path | Should -BeTrue -Because $language
			$rtf = ConvertFrom-HelpMarkdown -Markdown ([System.IO.File]::ReadAllText($path, [System.Text.Encoding]::UTF8))
			$rtf | Should -Match '^\{\\rtf1'
			$rtf | Should -Match '\\b\\fs32 MKITS-ThinClient'
			# RTF is 7-bit: every non-ASCII character must be written as \uN? escape.
			$rtf | Should -Not -Match '[^\x00-\x7F]' -Because $language
		}
	}
}

Describe 'Licensing (PolyForm Noncommercial 1.0.0 or commercial)' {
	It 'ships the PolyForm Noncommercial License 1.0.0 with the required notice as LICENSE' {
		$licensePath = Join-Path $projectRoot 'LICENSE'
		Test-Path -LiteralPath $licensePath | Should -BeTrue
		$text = [System.IO.File]::ReadAllText($licensePath)
		# The license asks the licensor for "Required Notice:" lines that every recipient gets.
		$text | Should -Match '(?m)^Required Notice: Copyright \(c\) 2026 MK-ITSolutions'
		$text | Should -Match '(?m)^# PolyForm Noncommercial License 1\.0\.0'
		$text | Should -Match '(?m)^## Noncommercial Organizations'
		$text | Should -Match '(?m)^## Definitions'
	}

	It 'contains the licensing documents' {
		foreach ($name in @('LICENSING.md', 'COMMERCIAL-LICENSE.md', 'CONTRIBUTING.md', 'CLA.md')) {
			Test-Path -LiteralPath (Join-Path $projectRoot $name) | Should -BeTrue -Because $name
		}
	}

	It '<Name> carries the SPDX license identifier' -TestCases $sourceFiles {
		param($Path)
		(Get-Content -LiteralPath $Path -Raw) | Should -Match 'SPDX-License-Identifier: PolyForm-Noncommercial-1\.0\.0 OR LicenseRef-MKITS-Commercial'
	}

	It 'has no old contact data or GPL/AGPL notice' {
		$files = @(Get-ChildItem -Path $projectRoot -Recurse -Include '*.ps1', '*.psm1', '*.psd1', '*.bat', '*.cmd', '*.md' -File |
			Where-Object { $_.FullName -notmatch '[\\/](\.git|_Backup[^\\/]*)[\\/]' -and $_.Name -ne 'Project.Tests.ps1' })
		foreach ($file in $files) {
			$content = Get-Content -LiteralPath $file.FullName -Raw
			$content | Should -Not -Match 'develop@mk-itsolutions\.com' -Because $file.FullName
			$content | Should -Not -Match 'GNU GPL v3|AGPL|Affero' -Because $file.FullName
		}
	}
}

Describe 'Data files' {

	It 'settings file (if present) is valid' {
		$settingsPath = Join-Path $projectRoot 'MKITS-ThinClient_Settings.json'
		if (-not (Test-Path -LiteralPath $settingsPath)) { Set-ItResult -Skipped -Because 'no settings file'; return }
		(Read-ThinClientSettings -Path $settingsPath).Status | Should -Be 'Loaded'
	}
}
