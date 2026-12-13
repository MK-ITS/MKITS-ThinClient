# PSScriptAnalyzerSettings.psd1 - rules for UnitTest\Run-AllTests.cmd
# ----------------------------------------------------------------------------
# Copyright (c) 2026 MK-ITSolutions, Marvin Kamm
# SPDX-License-Identifier: PolyForm-Noncommercial-1.0.0 OR LicenseRef-MKITS-Commercial
# Free for noncommercial use under the PolyForm Noncommercial License 1.0.0
# (see LICENSE); commercial use needs a license from MK-ITSolutions (LICENSING.md).
# ----------------------------------------------------------------------------

@{
	Severity     = @('Error', 'Warning')
	ExcludeRules = @(
		# WinForms UI functions (Set-Language, Set-SettingsToControls, ...) change UI state, not the system.
		'PSUseShouldProcessForStateChangingFunctions'
		# Names such as Set-KioskPolicyValues or Hide-AdminTabs are intentionally plural.
		'PSUseSingularNouns'
		# Event handlers and dialogs use script-scope variables of the main script by design.
		'PSReviewUnusedParameter'
	)
	Rules        = @{
		PSUseCompatibleSyntax = @{
			Enable         = $true
			TargetVersions = @('5.1')
		}
	}
}
