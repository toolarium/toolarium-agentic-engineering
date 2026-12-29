#########################################################################
#
# agentic-setup.ps1
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Windows variant of agentic-setup.sh for machines without Git Bash; called
# only through agentic-setup.bat. Same result as the .sh version (rules,
# permissions incl. the deny/ask rules of all organization configs found,
# skills, agents), except that no hooks are registered (their scripts need Bash)
# and managed hooks from an earlier run are removed. Without hooks, the
# organization layer (rules, skills, project types, hooks) is not active:
# the hooks resolve it per project.
# Known differences to the awk parser: Windows PowerShell's ConvertFrom-Json
# is lenient (accepts e.g. single-quoted strings) and rejects keys that
# differ only by case; numbers and string escapes are normalized on write
# (e.g. 1e3 -> 1000), which can cause one extra backup.
#
# Usage: agentic-setup.bat [--claude-dir <dir>] [--organization <dir>]... [--reviewer-model <model>] [--fixer-model <model>] [--help]


$ErrorActionPreference = 'Stop'
$lineHeader = if ($env:CB_LINEHEADER) { $env:CB_LINEHEADER } else { '.: ' }
$blockBegin = '<!-- toolarium-agentic-engineering:begin (managed by agentic-setup.sh, do not edit) -->'
$blockEnd = '<!-- toolarium-agentic-engineering:end -->'
$hookMarkers = @('hooks/block-credential-access.sh', 'hooks/block-git-write.sh', 'hooks/block-gradle.sh', 'hooks/check-temp-script.sh', 'hooks/check-project-boundary.sh', 'hooks/check-override-recorded.sh', 'hooks/project-type-context.sh', 'hooks/data-privacy-pre-tool-use.sh', 'hooks/data-privacy-post-tool-use.sh', 'hooks/organization-hooks.sh')
$timestamp = Get-Date -Format 'yyyyMMdd-HHmmss'
$utf8 = New-Object System.Text.UTF8Encoding($false)


#########################################################################
# file helpers: UTF-8 without BOM, LF line endings
#########################################################################
function Read-Text($path) {
	return ([IO.File]::ReadAllText($path, $utf8)) -replace "`r", ''
}

function Write-Text($path, $content) {
	[IO.File]::WriteAllText($path, $content, $utf8)
}

function Backup-File($path) {
	if (Test-Path -LiteralPath $path -PathType Leaf) {
		Copy-Item -LiteralPath $path -Destination "$path.$timestamp.bak"
		Write-Host "${lineHeader}Backup: $path.$timestamp.bak"
	}
}

function Set-IfChanged($path, $content) {
	if ((Test-Path -LiteralPath $path -PathType Leaf) -and ([IO.File]::ReadAllText($path, $utf8) -ceq $content)) {
		Write-Host "${lineHeader}Unchanged: $path"
		return
	}
	Backup-File $path
	Write-Text $path $content
	Write-Host "${lineHeader}Updated: $path"
}


#########################################################################
# Get-Version: reads the version from the VERSION file
#########################################################################
function Get-Version($file) {
	$values = @{}
	foreach ($line in ((Read-Text $file) -split "`n")) {
		if ($line -match '^\s*([^=]+?)\s*=\s*(.*?)\s*$') { $values[$Matches[1]] = $Matches[2] }
	}
	$version = $values['major.number'] + '.' + $values['minor.number'] + '.' + $values['revision.number']
	if ($values['qualifier']) { $version += '-' + $values['qualifier'] }
	return $version
}


#########################################################################
# JSON serializer: 2-space indentation like settings-merge.awk
#########################################################################
function ConvertTo-JsonString([string]$text) {
	$result = New-Object System.Text.StringBuilder
	[void]$result.Append('"')
	foreach ($c in $text.ToCharArray()) {
		if ($c -eq [char]'"') { [void]$result.Append('\"') }
		elseif ($c -eq [char]'\') { [void]$result.Append('\\') }
		elseif ($c -eq [char]"`n") { [void]$result.Append('\n') }
		elseif ($c -eq [char]"`r") { [void]$result.Append('\r') }
		elseif ($c -eq [char]"`t") { [void]$result.Append('\t') }
		elseif ([int]$c -lt 32) { [void]$result.Append(('\u{0:x4}' -f [int]$c)) }
		else { [void]$result.Append($c) }
	}
	[void]$result.Append('"')
	return $result.ToString()
}

function ConvertTo-PrettyJson($value, [int]$indent) {
	if ($null -eq $value) { return 'null' }
	if ($value -is [string]) { return ConvertTo-JsonString $value }
	if ($value -is [bool]) { if ($value) { return 'true' } else { return 'false' } }
	$padding = ' ' * $indent
	$childPadding = ' ' * ($indent + 2)
	if ($value -is [System.Collections.IList]) {
		if ($value.Count -eq 0) { return '[]' }
		$items = foreach ($item in $value) { $childPadding + (ConvertTo-PrettyJson $item ($indent + 2)) }
		return "[`n" + ($items -join ",`n") + "`n$padding]"
	}
	if ($value.GetType().FullName -eq 'System.Management.Automation.PSCustomObject') {
		$properties = @($value.PSObject.Properties)
		if ($properties.Count -eq 0) { return '{}' }
		$items = foreach ($property in $properties) {
			$childPadding + (ConvertTo-JsonString $property.Name) + ': ' + (ConvertTo-PrettyJson $property.Value ($indent + 2))
		}
		return "{`n" + ($items -join ",`n") + "`n$padding}"
	}
	return [string]::Format([Globalization.CultureInfo]::InvariantCulture, '{0}', $value)
}


#########################################################################
# settings helpers
#########################################################################
function Test-IsObject($value) {
	return ($null -ne $value) -and ($value.GetType().FullName -eq 'System.Management.Automation.PSCustomObject')
}

function Get-Child($object, $name, $default) {
	$property = $object.PSObject.Properties[$name]
	if ($property) { return ,$property.Value }
	$object | Add-Member -NotePropertyName $name -NotePropertyValue $default
	return ,$default
}

function Set-Child($object, $name, $value) {
	$property = $object.PSObject.Properties[$name]
	if ($property) { $property.Value = $value }
	else { $object | Add-Member -NotePropertyName $name -NotePropertyValue $value }
}

# prints the non-comment lines of a file; callers collect them with @(...)
function Read-RuleLines($file) {
	if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return }
	(Read-Text $file) -split "`n" | Where-Object { $_ -notmatch '^\s*(#|$)' }
}

function ConvertTo-Rules($lines) {
	$rules = @()
	foreach ($line in $lines) {
		if ($line -match '^(\S+)\s+(.*)$') { $rules += ,@($Matches[1], $Matches[2]) }
	}
	return ,$rules
}

# folder of the version cb currently uses of a cb config folder: the version of the newest <date>.tsp, else
# version= of lastCheck.properties (older versions stay on disk)
function Get-CurrentConfigVersion([string]$configPath) {
	$version = ''
	$tspFile = Get-ChildItem -LiteralPath $configPath -File -Filter '*.tsp' | Sort-Object Name | Select-Object -Last 1
	if ($tspFile) {
		$firstLine = @(Get-Content -LiteralPath $tspFile.FullName)[0]
		if ($firstLine) { $version = ($firstLine.Trim() -split '\s+')[0] }
	} elseif (Test-Path -LiteralPath "$configPath/lastCheck.properties" -PathType Leaf) {
		foreach ($line in (Get-Content -LiteralPath "$configPath/lastCheck.properties")) {
			if ($line -match '^version=(.*)$') { $version = $Matches[1].Trim(); break }
		}
	}
	if ($version -and (Test-Path -LiteralPath "$configPath/$version" -PathType Container)) { return "$configPath/$version" }
	return ''
}

# agentic/ folders of all organization configs found and of the general configs they inherit (parent/agentic),
# without duplicates
function Find-OrganizationDirs {
	$userHome = if ($env:HOME) { $env:HOME } else { $HOME }
	$candidates = @()
	foreach ($dir in $organizationDirs) { if ($dir) { $candidates += $dir; $candidates += "$dir/../parent/agentic" } }
	$configDirs = @()
	if ($env:CB_CUSTOM_RUNTIME_CONFIG_PATH) { $configDirs += $env:CB_CUSTOM_RUNTIME_CONFIG_PATH }
	$commonBuildConf = "$userHome/.common-build/conf"
	if (Test-Path -LiteralPath $commonBuildConf -PathType Container) {
		foreach ($config in (Get-ChildItem -LiteralPath $commonBuildConf -Directory | Sort-Object Name)) {
			$current = Get-CurrentConfigVersion $config.FullName
			if ($current) { $configDirs += $current }
		}
	}
	foreach ($configDir in $configDirs) { $candidates += "$configDir/agentic"; $candidates += "$configDir/parent/agentic" }
	$found = @()
	foreach ($candidate in $candidates) {
		if (-not $candidate -or -not (Test-Path -LiteralPath $candidate -PathType Container)) { continue }
		$path = (Resolve-Path -LiteralPath $candidate).ProviderPath -replace '\\', '/'
		if ($found -cnotcontains $path) { $found += $path }
	}
	return ,$found
}

# managed rules: the base rules plus the deny and ask rules of all organization configs
function Get-ManagedRuleLines {
	$lines = @(Read-RuleLines "$agenticHome/user-setup/permissions.txt")
	foreach ($orgDir in $foundOrganizationDirs) {
		foreach ($line in (Read-RuleLines "$orgDir/permissions.txt")) {
			if ($line -cmatch '^(deny|ask)\s') { if ($lines -cnotcontains $line) { $lines += $line } }
			else { [Console]::Error.WriteLine("${lineHeader}Ignored organization rule (only deny and ask are allowed): $line") }
		}
	}
	return ,$lines
}

function Test-ManagedHook($group, $markers) {
	$serialized = ConvertTo-PrettyJson $group 0
	foreach ($marker in $markers) { if ($marker -and $serialized.Contains($marker)) { return $true } }
	return $false
}

# organization folder that earlier setups recorded (organization=), so the hooks they registered for it can be removed
function Get-PreviousOrganizationDir {
	$propertiesFile = "$claudeDir/toolarium-agentic-engineering.properties"
	if (-not (Test-Path -LiteralPath $propertiesFile -PathType Leaf)) { return '' }
	foreach ($line in ((Read-Text $propertiesFile) -split "`n")) {
		if ($line.StartsWith('organization=')) { return $line.Substring('organization='.Length) }
	}
	return ''
}


#########################################################################
# Update-Settings: merges managed rules into settings.json
#########################################################################
function Update-Settings {
	$settingsFile = "$claudeDir/settings.json"
	$managedFile = "$claudeDir/toolarium-agentic-engineering.managed"
	try {
		$text = ''
		if (Test-Path -LiteralPath $settingsFile -PathType Leaf) { $text = Read-Text $settingsFile }
		if ([string]::IsNullOrWhiteSpace($text)) { $root = New-Object PSObject } else { $root = $text | ConvertFrom-Json }
		if (-not (Test-IsObject $root)) { throw 'settings.json must contain a JSON object' }
		$attributionProperty = $root.PSObject.Properties['attribution']
		if ($attributionProperty -and -not (Test-IsObject $attributionProperty.Value)) { throw '"attribution" has an unexpected type' }
		$permissionsProperty = $root.PSObject.Properties['permissions']
		if ($permissionsProperty) {
			if (-not (Test-IsObject $permissionsProperty.Value)) { throw '"permissions" has an unexpected type' }
			foreach ($list in @('allow', 'ask', 'deny')) {
				$listProperty = $permissionsProperty.Value.PSObject.Properties[$list]
				if ($listProperty -and -not ($listProperty.Value -is [System.Collections.IList])) { throw "`"$list`" has an unexpected type" }
			}
		}
		$hooksProperty = $root.PSObject.Properties['hooks']
		if ($hooksProperty -and -not (Test-IsObject $hooksProperty.Value)) { throw '"hooks" has an unexpected type' }
		if ($hooksProperty) {
			foreach ($eventName in @('SessionStart', 'UserPromptSubmit', 'PreToolUse', 'PostToolUse', 'PostToolUseFailure', 'Stop')) {
				$eventProperty = $hooksProperty.Value.PSObject.Properties[$eventName]
				if ($eventProperty -and -not ($eventProperty.Value -is [System.Collections.IList])) { throw "`"$eventName`" has an unexpected type" }
			}
		}
	} catch {
		[Console]::Error.WriteLine("${lineHeader}Could not merge $settingsFile, nothing changed. $($_.Exception.Message)")
		return $false
	}

	$managedLines = Get-ManagedRuleLines
	$newRules = ConvertTo-Rules $managedLines
	$oldRules = ConvertTo-Rules @(Read-RuleLines $managedFile)
	$permissions = Get-Child $root 'permissions' (New-Object PSObject)
	Set-Child $permissions 'disableBypassPermissionsMode' 'disable'
	Set-Child $permissions 'disableAutoMode' 'disable'
	# no agent attribution in commits and pull requests: only the user is the author
	$attribution = Get-Child $root 'attribution' (New-Object PSObject)
	Set-Child $attribution 'commit' ''
	Set-Child $attribution 'pr' ''
	foreach ($list in @('allow', 'ask', 'deny')) {
		$newForList = @($newRules | Where-Object { $_[0] -ceq $list } | ForEach-Object { $_[1] })
		$oldForList = @($oldRules | Where-Object { $_[0] -ceq $list } | ForEach-Object { $_[1] })
		$property = $permissions.PSObject.Properties[$list]
		if (-not $property -and $newForList.Count -eq 0) { continue }
		$existing = @()
		if ($property) { $existing = @($property.Value) }
		$kept = @($existing | Where-Object { ($oldForList -cnotcontains $_) -and ($newForList -cnotcontains $_) })
		Set-Child $permissions $list (@($kept) + @($newForList))
	}

	# managed hooks are removed (no Bash), also those an earlier setup registered for an organization
	$markers = @($hookMarkers) + @(Get-PreviousOrganizationDir)
	$hooks = Get-Child $root 'hooks' (New-Object PSObject)
	foreach ($property in @($hooks.PSObject.Properties)) {
		if ($property.Value -is [System.Collections.IList]) {
			$property.Value = @($property.Value | Where-Object { -not (Test-ManagedHook $_ $markers) })
		}
	}

	Set-IfChanged $settingsFile ((ConvertTo-PrettyJson $root 0) + "`n")
	$managedContent = ''
	if ($managedLines.Count -gt 0) { $managedContent = ($managedLines -join "`n") + "`n" }
	Write-Text $managedFile $managedContent
	return $true
}


#########################################################################
# Update-ClaudeMd: writes the managed import block into CLAUDE.md
#########################################################################
function Update-ClaudeMd {
	$claudeMd = "$claudeDir/CLAUDE.md"
	$import = '@' + ("$agenticHome/user-setup/rules.md" -replace ' ', '\ ')
	$text = ''
	if (Test-Path -LiteralPath $claudeMd -PathType Leaf) { $text = Read-Text $claudeMd }

	if ($text.Contains($blockBegin)) {
		$body = $text
		if ($body.EndsWith("`n")) { $body = $body.Substring(0, $body.Length - 1) }
		$lines = $body -split "`n"
		$skip = $false
		$output = foreach ($line in $lines) {
			if ($line -ceq $blockBegin) { $line; $import; $skip = $true; continue }
			if ($line -ceq $blockEnd) { $skip = $false }
			if (-not $skip) { $line }
		}
		$content = ($output -join "`n") + "`n"
	} else {
		$content = ''
		if ($text.Length -gt 0) { $content = $text + "`n" }
		$content += "$blockBegin`n$import`n$blockEnd`n"
	}
	Set-IfChanged $claudeMd $content
}


#########################################################################
# Install-Skills: copies the guideline skills to <claude-dir>/skills;
# removes skills installed before that are no longer provided (also
# organization skills of earlier versions) and never overwrites a skill
# the user created themselves
#########################################################################
# compares two folders by relative file names and content; relative names come from -Name, so short (8.3) and
# long spellings of the same folder compare equal
function Test-SameFolder($source, $target) {
	$sourceFiles = @(Get-ChildItem -LiteralPath $source -Recurse -File -Name | Sort-Object)
	$targetFiles = @(Get-ChildItem -LiteralPath $target -Recurse -File -Name | Sort-Object)
	if (($sourceFiles -join '|') -cne ($targetFiles -join '|')) { return $false }
	foreach ($file in $sourceFiles) {
		$a = [IO.File]::ReadAllBytes((Join-Path $source $file))
		$b = [IO.File]::ReadAllBytes((Join-Path $target $file))
		if ($a.Length -ne $b.Length -or [Convert]::ToBase64String($a) -cne [Convert]::ToBase64String($b)) { return $false }
	}
	return $true
}

function Install-Skills {
	$skillsDir = "$claudeDir/skills"
	$skillsManifest = "$claudeDir/toolarium-agentic-engineering.skills"
	$oldManifest = @(Read-RuleLines $skillsManifest)
	$newManifest = @()
	$installed = 0; $unchanged = 0; $removed = 0
	New-Item -ItemType Directory -Force -Path $skillsDir | Out-Null

	foreach ($skillSource in (Get-ChildItem -LiteralPath "$agenticHome/skills" -Directory | Sort-Object Name)) {
		$skillName = $skillSource.Name
		if (-not (Test-Path -LiteralPath "$($skillSource.FullName)/SKILL.md" -PathType Leaf)) { continue }
		$target = Join-Path $skillsDir $skillName
		if ((Test-Path -LiteralPath $target) -and ($oldManifest -cnotcontains $skillName)) {
			[Console]::Error.WriteLine("${lineHeader}Skipped skill ${skillName}: a skill with this name already exists and is not managed by the setup.")
			continue
		}
		$newManifest += $skillName
		if ((Test-Path -LiteralPath $target -PathType Container) -and (Test-SameFolder $skillSource.FullName (Resolve-Path -LiteralPath $target).ProviderPath)) {
			$unchanged++
			continue
		}
		if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force }
		Copy-Item -LiteralPath $skillSource.FullName -Destination $target -Recurse
		$installed++
	}

	foreach ($skillName in $oldManifest) {
		if ($newManifest -ccontains $skillName) { continue }
		$target = Join-Path $skillsDir $skillName
		if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Recurse -Force; $removed++ }
	}
	$manifestContent = ''
	if ($newManifest.Count -gt 0) { $manifestContent = ($newManifest -join "`n") + "`n" }
	Write-Text $skillsManifest $manifestContent
	Write-Host "${lineHeader}Skills in ${skillsDir}: $installed installed or updated, $unchanged unchanged, $removed removed"
}


#########################################################################
# Install-Agents: copies the subagents (user-setup/agents/*.md) to
# <claude-dir>/agents; removes agents installed before that are no longer
# provided and never overwrites an agent the user created themselves
#########################################################################
function Install-Agents {
	$agentsDir = "$claudeDir/agents"
	$agentsManifest = "$claudeDir/toolarium-agentic-engineering.agents"
	$oldManifest = @(Read-RuleLines $agentsManifest)
	$newManifest = @()
	$installed = 0; $unchanged = 0; $removed = 0
	New-Item -ItemType Directory -Force -Path $agentsDir | Out-Null

	$agentSources = @()
	if (Test-Path -LiteralPath "$agenticHome/user-setup/agents" -PathType Container) {
		$agentSources = @(Get-ChildItem -LiteralPath "$agenticHome/user-setup/agents" -File -Filter '*.md' | Sort-Object Name)
	}
	foreach ($agentSource in $agentSources) {
		$agentFile = $agentSource.Name
		$target = Join-Path $agentsDir $agentFile
		if ((Test-Path -LiteralPath $target) -and ($oldManifest -cnotcontains $agentFile)) {
			[Console]::Error.WriteLine("${lineHeader}Skipped agent ${agentFile}: an agent with this name already exists and is not managed by the setup.")
			continue
		}
		$newManifest += $agentFile
		$a = [IO.File]::ReadAllBytes($agentSource.FullName)
		$agentModel = 'inherit'
		if ($agentFile -ceq 'reviewer.md') { $agentModel = $reviewerModel }
		if ($agentFile -ceq 'fixer.md') { $agentModel = $fixerModel }
		if ($agentModel -cne 'inherit') {
			$text = [Text.RegularExpressions.Regex]::Replace($utf8.GetString($a), '(?m)^model: [^\r\n]*', "model: $agentModel")
			$a = $utf8.GetBytes($text)
		}
		if (Test-Path -LiteralPath $target -PathType Leaf) {
			$b = [IO.File]::ReadAllBytes((Resolve-Path -LiteralPath $target).ProviderPath)
			if ($a.Length -eq $b.Length -and [Convert]::ToBase64String($a) -ceq [Convert]::ToBase64String($b)) { $unchanged++; continue }
		}
		[IO.File]::WriteAllBytes($target, $a)
		$installed++
	}

	foreach ($agentFile in $oldManifest) {
		if ($newManifest -ccontains $agentFile) { continue }
		$target = Join-Path $agentsDir $agentFile
		if (Test-Path -LiteralPath $target) { Remove-Item -LiteralPath $target -Force; $removed++ }
	}
	$manifestContent = ''
	if ($newManifest.Count -gt 0) { $manifestContent = ($newManifest -join "`n") + "`n" }
	Write-Text $agentsManifest $manifestContent
	Write-Host "${lineHeader}Agents in ${agentsDir}: $installed installed or updated, $unchanged unchanged, $removed removed"
}


#########################################################################
# Write-Usage
#########################################################################
function Write-Usage {
	Write-Host 'Usage: agentic-setup.bat [--claude-dir <dir>] [--organization <dir>]... [--reviewer-model <model>] [--fixer-model <model>] [--help]'
	Write-Host ''
	Write-Host 'Installs or updates the toolarium agentic-engineering setup in the'
	Write-Host 'Claude Code user folder (default: $CLAUDE_CONFIG_DIR or ~/.claude).'
	Write-Host '--organization adds the deny/ask rules of an organization agentic/'
	Write-Host 'folder to those of the organization configs found automatically.'
	Write-Host '--reviewer-model and --fixer-model set the model of the reviewer and'
	Write-Host 'the fixer subagent (inherit, sonnet, opus, haiku or a model ID; default'
	Write-Host 'inherit); they are kept for later runs until changed.'
}


#########################################################################
# main
#########################################################################
$claudeDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
$organizationDirs = @()
$reviewerModel = ''
$fixerModel = ''
for ($i = 0; $i -lt $args.Count; $i++) {
	switch -CaseSensitive ($args[$i]) {
		'--claude-dir' { $i++; $claudeDir = $args[$i] }
		'--reviewer-model' {
			$i++
			if ("$($args[$i])" -cnotmatch '^[A-Za-z0-9][A-Za-z0-9.-]*$') { [Console]::Error.WriteLine("${lineHeader}Invalid reviewer model: $($args[$i]) (e.g. inherit, sonnet, opus, haiku or a model ID)"); exit 1 }
			$reviewerModel = $args[$i]
		}
		'--fixer-model' {
			$i++
			if ("$($args[$i])" -cnotmatch '^[A-Za-z0-9][A-Za-z0-9.-]*$') { [Console]::Error.WriteLine("${lineHeader}Invalid fixer model: $($args[$i]) (e.g. inherit, sonnet, opus, haiku or a model ID)"); exit 1 }
			$fixerModel = $args[$i]
		}
		'--organization' {
			$i++
			if (-not (Test-Path -LiteralPath $args[$i] -PathType Container)) { [Console]::Error.WriteLine("${lineHeader}Organization folder not found: $($args[$i])"); exit 1 }
			$organizationDirs += $args[$i]
		}
		{ $_ -cin '-h', '--help' } { Write-Usage; exit 0 }
		default { [Console]::Error.WriteLine("${lineHeader}Unknown parameter: $($args[$i])"); Write-Usage; exit 1 }
	}
}

$agenticHome = (Resolve-Path -LiteralPath (Join-Path $PSScriptRoot '..')).ProviderPath -replace '\\', '/'
if (-not (Test-Path -LiteralPath "$agenticHome/VERSION")) { [Console]::Error.WriteLine("${lineHeader}Invalid installation folder: $agenticHome"); exit 1 }
$agenticVersion = Get-Version "$agenticHome/VERSION"
New-Item -ItemType Directory -Force -Path $claudeDir | Out-Null
if (-not $reviewerModel) {
	foreach ($line in (Read-RuleLines "$claudeDir/toolarium-agentic-engineering.properties")) {
		if ($line -cmatch '^reviewerModel=(.+)$') { $reviewerModel = $Matches[1].Trim(); break }
	}
}
if (-not $reviewerModel) { $reviewerModel = 'inherit' }
if (-not $fixerModel) {
	foreach ($line in (Read-RuleLines "$claudeDir/toolarium-agentic-engineering.properties")) {
		if ($line -cmatch '^fixerModel=(.+)$') { $fixerModel = $Matches[1].Trim(); break }
	}
}
if (-not $fixerModel) { $fixerModel = 'inherit' }
$foundOrganizationDirs = Find-OrganizationDirs

Write-Host "${lineHeader}Set up toolarium agentic-engineering $agenticVersion in $claudeDir (without hooks: Git Bash not found)"
foreach ($orgDir in $foundOrganizationDirs) { Write-Host "${lineHeader}Organization deny/ask rules from: $orgDir" }
if (-not (Update-Settings)) { exit 1 }
Update-ClaudeMd
Install-Skills
Install-Agents
Write-Text "$claudeDir/toolarium-agentic-engineering.properties" "version=$agenticVersion`nhome=$agenticHome`ninstalled=$timestamp`nreviewerModel=$reviewerModel`nfixerModel=$fixerModel`n"
exit 0


#########################################################################
# EOF
#########################################################################
