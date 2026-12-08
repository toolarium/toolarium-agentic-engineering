#########################################################################
#
# agentic-setup.ps1
#
# Copyright by toolarium, all rights reserved.
#
# This file is part of the toolarium agentic-engineering.
#
# Licensed under the Apache License, Version 2.0 (the "License");
# you may not use this file except in compliance with the License.
# You may obtain a copy of the License at
#
#     http://www.apache.org/licenses/LICENSE-2.0
#
# Unless required by applicable law or agreed to in writing, software
# distributed under the License is distributed on an "AS IS" BASIS,
# WITHOUT WARRANTIES OR CONDITIONS OF ANY KIND, either express or implied.
# See the License for the specific language governing permissions and
# limitations under the License.
#
#########################################################################


# Windows variant of agentic-setup.sh for machines without Git Bash; called
# only through agentic-setup.bat. Same result as the .sh version, except
# that no hooks are registered (the hook scripts need Bash) and managed
# hooks from an earlier run are removed.
#
# Usage: agentic-setup.bat [--claude-dir <dir>] [--help]


$ErrorActionPreference = 'Stop'
$lineHeader = if ($env:CB_LINEHEADER) { $env:CB_LINEHEADER } else { '.: ' }
$blockBegin = '<!-- toolarium-agentic-engineering:begin (managed by agentic-setup.sh, do not edit) -->'
$blockEnd = '<!-- toolarium-agentic-engineering:end -->'
$hookMarkers = @('hooks/block-credential-access.sh', 'hooks/check-override-recorded.sh')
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

function Read-Rules($file) {
	$rules = @()
	if (-not (Test-Path -LiteralPath $file -PathType Leaf)) { return ,$rules }
	foreach ($line in ((Read-Text $file) -split "`n")) {
		if ($line -match '^\s*(#|$)') { continue }
		if ($line -match '^(\S+)\s+(.*)$') { $rules += ,@($Matches[1], $Matches[2]) }
	}
	return ,$rules
}

function Test-ManagedHook($group) {
	$serialized = ConvertTo-PrettyJson $group 0
	foreach ($marker in $hookMarkers) { if ($serialized.Contains($marker)) { return $true } }
	return $false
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
		if ($null -eq $root -or $root.GetType().FullName -ne 'System.Management.Automation.PSCustomObject') { throw 'settings.json must contain a JSON object' }
	} catch {
		[Console]::Error.WriteLine("${lineHeader}Could not merge $settingsFile, nothing changed. $($_.Exception.Message)")
		return $false
	}

	$newRules = Read-Rules "$agenticHome/user-setup/permissions.txt"
	$oldRules = Read-Rules $managedFile
	$permissions = Get-Child $root 'permissions' (New-Object PSObject)
	Set-Child $permissions 'disableBypassPermissionsMode' 'disable'
	Set-Child $permissions 'disableAutoMode' 'disable'
	foreach ($list in @('ask', 'deny')) {
		$newForList = @($newRules | Where-Object { $_[0] -ceq $list } | ForEach-Object { $_[1] })
		$oldForList = @($oldRules | Where-Object { $_[0] -ceq $list } | ForEach-Object { $_[1] })
		$property = $permissions.PSObject.Properties[$list]
		if (-not $property -and $newForList.Count -eq 0) { continue }
		$existing = @()
		if ($property) { $existing = @($property.Value) }
		$kept = @($existing | Where-Object { ($oldForList -cnotcontains $_) -and ($newForList -cnotcontains $_) })
		Set-Child $permissions $list (@($kept) + @($newForList))
	}

	$hooks = Get-Child $root 'hooks' (New-Object PSObject)
	foreach ($property in @($hooks.PSObject.Properties)) {
		if ($property.Value -is [System.Collections.IList]) {
			$property.Value = @($property.Value | Where-Object { -not (Test-ManagedHook $_) })
		}
	}

	Set-IfChanged $settingsFile ((ConvertTo-PrettyJson $root 0) + "`n")
	$managed = @((Read-Text "$agenticHome/user-setup/permissions.txt") -split "`n" | Where-Object { $_ -notmatch '^\s*(#|$)' })
	Write-Text $managedFile (($managed -join "`n") + "`n")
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
		$lines = $text.TrimEnd("`n") -split "`n"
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
# main
#########################################################################
$claudeDir = if ($env:CLAUDE_CONFIG_DIR) { $env:CLAUDE_CONFIG_DIR } else { Join-Path $HOME '.claude' }
for ($i = 0; $i -lt $args.Count; $i++) {
	switch ($args[$i]) {
		'--claude-dir' { $i++; $claudeDir = $args[$i] }
		{ $_ -in '-h', '--help' } {
			Write-Host 'Usage: agentic-setup.bat [--claude-dir <dir>] [--help]'
			exit 0
		}
		default { [Console]::Error.WriteLine("${lineHeader}Unknown parameter: $($args[$i])"); exit 1 }
	}
}

$agenticHome = (Resolve-Path (Join-Path $PSScriptRoot '..')).Path -replace '\\', '/'
if (-not (Test-Path -LiteralPath "$agenticHome/VERSION")) { [Console]::Error.WriteLine("${lineHeader}Invalid installation folder: $agenticHome"); exit 1 }
$agenticVersion = Get-Version "$agenticHome/VERSION"
New-Item -ItemType Directory -Force -Path $claudeDir | Out-Null

Write-Host "${lineHeader}Set up toolarium agentic-engineering $agenticVersion in $claudeDir (without hooks: Git Bash not found)"
if (-not (Update-Settings)) { exit 1 }
Update-ClaudeMd
Write-Text "$claudeDir/toolarium-agentic-engineering.properties" "version=$agenticVersion`nhome=$agenticHome`ninstalled=$timestamp`n"
exit 0


#########################################################################
# EOF
#########################################################################
