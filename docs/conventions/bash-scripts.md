# Bash script conventions

Scripts and hooks in this repository are Bash scripts (`.sh`) and follow the toolarium script style. Entry points
that must run from the Windows command prompt additionally get a `.bat` (common-build standard); where batch is not
enough, the `.bat` calls a PowerShell script (`.ps1`) — PowerShell is only ever called through a `.bat` wrapper
(e.g. `bin/agentic-setup.bat`). No Python, no Node.

## Platform rules

- `.sh` scripts must run on Linux, macOS and Windows (Git Bash, which Claude Code uses on Windows).
- Don't use `sed -i`: GNU and BSD/macOS `sed` differ; write to a temporary file and move it.
- Use POSIX tools only (`grep`, `sed`, `awk`, `tr`, `cut`, `head`); don't assume `jq` or other extras.
- Tolerate CRLF line endings in input files (`tr -d '\r'`).
- Accept both Windows (`C:\…`) and POSIX paths where paths come from outside (e.g. hook input).

## File layout

1. Shebang `#!/usr/bin/env bash`, followed by an empty line.
2. Header banner: file name, copyright, project line and the Apache-2.0 license notice.
3. Two empty lines, then a short comment block describing purpose, inputs and outputs.
4. One `#####` banner per function, naming the function (and optionally a short description).
5. A `main` banner followed by the script logic.
6. The `EOF` footer banner.

Sections are separated by two empty lines.

## Style

- Indent with **tabs**.
- **camelCase** for variables and functions (`docFile`, `readHeader`); upper-case only for exported
  environment variables (`CB_LINEHEADER`).
- Prefer the short-circuit idiom for simple guards and defaults:
  `[ -z "$lockFile" ] && lockFile="lockfile"`, `! [ -r "$1" ] && exit 1`.
- Use `if … fi` / `case … esac` when there are several branches.
- Quote variable expansions (`"$1"`, `"$docFile"`).
- Use `$( … )` for command substitution, not backticks.
- Return results via stdout (`echo` / `printf`) and exit codes; keep stderr for diagnostics.

## Skeleton

```bash
#!/usr/bin/env bash

#########################################################################
#
# my-script.sh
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


# Short description: what the script does, its parameters and its output.


#########################################################################
# myFunction: one-line description
#########################################################################
myFunction() {
	inputFile="$1"
	[ -z "$inputFile" ] && inputFile="default.txt"
	! [ -r "$inputFile" ] && return 1

	tr -d '\r' < "$inputFile" | grep "key"
}


#########################################################################
# main
#########################################################################
[ $# -le 0 ] && exit 0
myFunction "$1"


#########################################################################
# EOF
#########################################################################
```

Reference implementation in this repository: [`.claude/hooks/check-doc-header.sh`](../../.claude/hooks/check-doc-header.sh).
