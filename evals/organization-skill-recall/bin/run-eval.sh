#!/usr/bin/env bash

#########################################################################
#
# run-eval.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Runs the eval "organization skill recall": every prompt of prompts.txt,
# in each variant, as a headless Claude Code run (claude -p) in its own
# copy of the fixture project, and keeps the transcript (stream-json) and
# the changed project per run for evaluate-eval.sh.
# Variants:
#   A  organization skills listed by the installed project-type-context
#      hook (a fake cb on PATH selects the fixture organization config)
#   B  the same skills installed natively in the project's .claude/skills
#      (no organization config)
# Options:
#   --variant A|B|both   default both (A and B alternate per prompt)
#   --repeat <n>         runs per prompt and variant, default 1 (pilot)
#   --prompts <ids>      comma-separated prompt ids, default all
#   --out <dir>          output folder outside any repository, default
#                        $TMPDIR/organization-skill-recall/<timestamp>
#   --budget <usd>       cost limit per run (--max-budget-usd), default 1.00
#   --model <model>      model for the runs (recommended: fix it)
#   --dry-run            prepare and check the setup, don't call claude
# Uses the user's Claude Code installation and ~/.claude (rules, hooks,
# skills), like a real session; every run is billed to the user's account.
# Stops when the first run or three runs in a row fail.


evalDir=$(cd "$(dirname "$0")/.." && pwd)
variants="A B"
repeat=1
promptIds=""
outDir=""
budget="1.00"
model=""
dryRun=""
allowedTools="Read,Edit,Write,Glob,Grep,Skill,Agent"
promptSuffix=" Work autonomously: make the change directly in the code and don't ask questions."
minVersion="0.6.2"


#########################################################################
# usage: prints the options
#########################################################################
usage() {
	sed -n '/^# Runs the eval/,/^# Stops when/p' "$0" | sed 's/^# \{0,1\}//'
}


#########################################################################
# readOptions: reads the command line options
#########################################################################
readOptions() {
	while [ $# -gt 0 ]; do
		case "$1" in
			--variant) [ "$2" = "both" ] && variants="A B" || variants="$2"; shift ;;
			--repeat) repeat="$2"; shift ;;
			--prompts) promptIds=",$2,"; shift ;;
			--out) outDir="$2"; shift ;;
			--budget) budget="$2"; shift ;;
			--model) model="$2"; shift ;;
			--dry-run) dryRun=1 ;;
			-h|--help) usage; exit 0 ;;
			*) echo "Unknown option: $1" >&2; usage >&2; exit 1 ;;
		esac
		shift
	done
	case "$variants" in A|B|"A B") ;; *) echo "Invalid variant: $variants" >&2; exit 1 ;; esac
	case "$repeat" in ''|*[!0-9]*|0) echo "Invalid repeat: $repeat" >&2; exit 1 ;; esac
	[ -z "$outDir" ] && outDir="${TMPDIR:-/tmp}/organization-skill-recall/$(date +%Y%m%d-%H%M%S)"
	return 0
}


#########################################################################
# selectedPrompts: prints the selected lines of prompts.txt
#########################################################################
selectedPrompts() {
	tr -d '\r' < "$evalDir/prompts.txt" | grep -Ev '^[[:space:]]*(#|$)' | while IFS='|' read -r id rest; do
		[ -n "$promptIds" ] && case "$promptIds" in *",$id,"*) ;; *) continue ;; esac
		printf '%s|%s\n' "$id" "$rest"
	done
}


#########################################################################
# insideProjectTree: true if a folder ($1) or one of its parents is a git
# repository or has project instructions that Claude Code would load
#########################################################################
insideProjectTree() {
	dir="$1"
	while [ -n "$dir" ] && [ "$dir" != "/" ]; do
		for marker in .git CLAUDE.md CLAUDE.local.md AGENTS.md; do
			[ -e "$dir/$marker" ] && echo "$dir/$marker" && return 0
		done
		parent=$(dirname "$dir")
		[ "$parent" = "$dir" ] || [ "$parent" = "." ] && break
		dir="$parent"
	done
	return 1
}


#########################################################################
# installedHome: prints the home folder of the installed agentic-engineering
# if its version is at least minVersion, else explains on stderr
#########################################################################
installedHome() {
	propertiesFile="$HOME/.claude/toolarium-agentic-engineering.properties"
	! [ -r "$propertiesFile" ] && echo "toolarium agentic-engineering is not installed in ~/.claude; variant A needs its hooks." >&2 && return 1
	installed=$(tr -d '\r' < "$propertiesFile" | sed -n 's/^version[[:space:]]*=[[:space:]]*//p' | head -n 1)
	home=$(tr -d '\r' < "$propertiesFile" | sed -n 's/^home[[:space:]]*=[[:space:]]*//p' | head -n 1)
	lowest=$(printf '%s\n%s\n' "$installed" "$minVersion" | sort -t. -k1,1n -k2,2n -k3,3n | head -n 1)
	[ "$lowest" != "$minVersion" ] && echo "Installed agentic-engineering is $installed; the eval needs $minVersion or later (session-start context limit)." >&2 && return 1
	printf '%s' "$home"
}


#########################################################################
# prepareSetup: creates the organization config and the fake cb of each
# variant in the output folder
#########################################################################
prepareSetup() {
	mkdir -p "$outDir/runs" "$outDir/org-config/agentic" "$outDir/fakecb-A" "$outDir/fakecb-B"
	outDir=$(cd "$outDir" && pwd) # POSIX form: a C:/ path would break PATH at its colon
	cp -r "$evalDir/fixture/skills" "$outDir/org-config/agentic/skills"
	printf '#!/usr/bin/env bash\nCB_CUSTOM_RUNTIME_CONFIG_PATH="%s"; export CB_CUSTOM_RUNTIME_CONFIG_PATH\n' "$outDir/org-config" > "$outDir/fakecb-A/cb"
	printf '#!/usr/bin/env bash\nCB_CUSTOM_RUNTIME_CONFIG_PATH=""; export CB_CUSTOM_RUNTIME_CONFIG_PATH\n' > "$outDir/fakecb-B/cb"
	chmod +x "$outDir/fakecb-A/cb" "$outDir/fakecb-B/cb"
	cp "$evalDir/prompts.txt" "$outDir/prompts.txt"
	{
		echo "date=$(date '+%Y-%m-%d %H:%M:%S')"
		echo "claude=$(claude --version 2>/dev/null)"
		echo "agentic=$agenticHome"
		echo "model=${model:-default}"
		echo "variants=$variants"
		echo "repeat=$repeat"
		echo "budget=$budget"
	} > "$outDir/run.properties"
}


#########################################################################
# prepareProject: copies the fixture project for one run ($1 = run folder,
# $2 = variant)
#########################################################################
prepareProject() {
	mkdir -p "$1"
	cp -r "$evalDir/fixture/project" "$1/project"
	rm -rf "$1/project/.gradle" "$1/project/build" # IDE or build output in the fixture, not part of it
	if [ "$2" = "B" ]; then
		mkdir -p "$1/project/.claude"
		cp -r "$evalDir/fixture/skills" "$1/project/.claude/skills"
	fi
}


#########################################################################
# checkContext: runs the installed session-start hook for a project ($1)
# of variant A and prints the size of its context and how many fixture
# skills it lists in full
#########################################################################
checkContext() {
	hookOutput=$(echo '{}' | (cd "$1" && unset CB_CUSTOM_RUNTIME_CONFIG_PATH && PATH="$outDir/fakecb-A:$PATH" CLAUDE_PROJECT_DIR="$1" \
		TMPDIR="$outDir" bash "$agenticHome/templates/claude-code/hooks/project-type-context.sh"))
	listed=$(printf '%s' "$hookOutput" | sed 's/\\n/\n/g' | grep -c '^- acme-[a-z0-9-]*: ')
	printf 'Variant A context: %s characters, %s of %s fixture skills listed with description\n' "${#hookOutput}" "$listed" "$(ls "$evalDir/fixture/skills" | wc -l | tr -d ' ')"
}


#########################################################################
# runClaude: one headless run ($1 = run folder, $2 = variant, $3 = prompt);
# true if the run ended with a result
#########################################################################
runClaude() {
	(
		cd "$1/project" || exit 1
		unset CB_CUSTOM_RUNTIME_CONFIG_PATH
		PATH="$outDir/fakecb-$2:$PATH"
		set -- -p "$3$promptSuffix" --output-format stream-json --verbose \
			--allowedTools "$allowedTools" --permission-prompts none --max-budget-usd "$budget"
		[ -n "$model" ] && set -- "$@" --model "$model"
		claude "$@" < /dev/null > "../transcript.jsonl" 2> "../stderr.txt"
		echo "$?" > "../exit-code.txt"
	)
	grep -q '"type": \{0,1\}"result"' "$1/transcript.jsonl" 2>/dev/null
}


#########################################################################
# main
#########################################################################
readOptions "$@"
[ -z "$dryRun" ] && ! command -v claude > /dev/null 2>&1 && echo "claude is not on PATH" >&2 && exit 1
prompts=$(selectedPrompts)
[ -z "$prompts" ] && echo "No prompt selected" >&2 && exit 1
agenticHome=$(installedHome) || exit 1
mkdir -p "$outDir"
marker=$(insideProjectTree "$(cd "$outDir" && { pwd -W 2>/dev/null || pwd; })") && echo "The output folder is inside a project ($marker); Claude would load its instructions. Use --out outside any repository." >&2 && exit 1
total=$(( $(printf '%s\n' "$prompts" | wc -l) * $(echo $variants | wc -w) * repeat ))
prepareSetup
[ -z "$model" ] && echo "Note: no --model given; the runs use the default model of the account." >&2
echo "Output: $outDir"
echo "Runs: $total (budget $budget USD per run)"

if [ -n "$dryRun" ]; then
	prepareProject "$outDir/runs/dry-run-A" A
	checkContext "$outDir/runs/dry-run-A/project"
	echo "Dry run: no claude call."
	exit 0
fi

runCount=0
failedInRow=0
promptFile="$outDir/selected-prompts.txt"
printf '%s\n' "$prompts" > "$promptFile"
rep=1
while [ "$rep" -le "$repeat" ]; do
	while IFS='|' read -r id kind skill pattern prompt; do
		for variant in $variants; do
			runDir="$outDir/runs/$variant-$id-$rep"
			prepareProject "$runDir" "$variant"
			runCount=$((runCount + 1))
			echo "Run $runCount/$total: $variant $id $rep"
			if runClaude "$runDir" "$variant" "$prompt"; then
				failedInRow=0
			else
				failedInRow=$((failedInRow + 1))
				echo "  no result; see $runDir/stderr.txt" >&2
				if [ "$runCount" -eq 1 ] || [ "$failedInRow" -ge 3 ]; then
					echo "Stopped: runs fail. Check $runDir/stderr.txt before running again." >&2
					exit 1
				fi
			fi
		done
	done < "$promptFile"
	rep=$((rep + 1))
done

echo "Done. Evaluate with: bash \"$evalDir/bin/evaluate-eval.sh\" \"$outDir\""
exit 0


#########################################################################
# EOF
#########################################################################
