#!/usr/bin/env bash

#########################################################################
#
# evaluate-eval.sh
#
# Copyright by toolarium-agentic-engineering, all rights reserved.
#
# This file is part of the toolarium-agentic-engineering.
#
#########################################################################


# Evaluates an output folder of run-eval.sh ($1), per run:
# - setup: whether the skills reached the session in full (A: the session-
#   start hook output lists every target skill with its description, not
#   shortened, no limit warning; B: the session's skill list has them)
# - end: the result of the run (success, or why it stopped)
# - read: Claude read the prompt's skill: a successful Read of its SKILL.md
#   or a successful Skill tool call, also by a subagent
# - followed: the skill's pattern is in the project's src/ outside comments
# - falseRead: an unrelated prompt read any organization skill
# - cost: total_cost_usd of the run
# Runs whose setup failed or that didn't end with success are excluded from
# the rates and counted. Writes <out>/results.csv and <out>/summary.txt and
# prints the summary. Decision rule (README): implicit recall of A at least
# 80 % and at most 10 points below B, with at least 25 implicit runs each.


minRecall=80
maxGap=10
minRunsForDecision=25


#########################################################################
# successfulToolUses: prints "name<tab>input" for every tool call of a
# transcript ($1) whose tool result came back without an error
#########################################################################
successfulToolUses() {
	tr -d '\r' < "$1" | awk '
		function field(text, key,   value) {
			if (!match(text, "\"" key "\": ?\"[^\"]*\"")) return ""
			value = substr(text, RSTART, RLENGTH); sub("^\"" key "\": ?\"", "", value); sub(/"$/, "", value)
			return value
		}
		/"type": ?"assistant"/ {
			n = split($0, parts, /"type": ?"tool_use"/)
			for (i = 2; i <= n; i++) {
				id = field(parts[i], "id"); if (id == "") continue
				order[++count] = id; name[id] = field(parts[i], "name")
				input = parts[i]; gsub(/\t/, " ", input); inputs[id] = input
			}
		}
		/"type": ?"user"/ { # a tool_result block may start with its tool_use_id: split on it, not on "type"
			n = split($0, parts, /"tool_use_id": ?"/)
			for (i = 2; i <= n; i++) {
				id = parts[i]; sub(/".*/, "", id); if (id == "") continue
				ok[id] = (parts[i] ~ /"is_error": ?true/) ? 0 : 1
			}
		}
		END { for (i = 1; i <= count; i++) { id = order[i]; if (ok[id] == 1) print name[id] "\t" inputs[id] } }'
}


#########################################################################
# skillReads: prints the organization skills ($2 = name regex) a
# transcript ($1) read or invoked successfully, one per line
#########################################################################
skillReads() {
	successfulToolUses "$1" | awk -F '\t' -v skill="$2" '
		$1 == "Read" && match($2, "skills[\\\\/]+" skill "[\\\\/]+SKILL\\.md") {
			name = substr($2, RSTART, RLENGTH); sub(/^skills[\\\/]+/, "", name); sub(/[\\\/]+SKILL\.md$/, "", name); print name
		}
		$1 == "Skill" && match($2, "\"skill\": ?\"" skill "\"") {
			name = substr($2, RSTART, RLENGTH); sub(/^"skill": ?"/, "", name); sub(/"$/, "", name); print name
		}' | sort -u
}


#########################################################################
# setupStatus: ok, limited, missing or unknown: whether all target skills
# reached the session of a run ($1 = transcript, $2 = variant) in full
#########################################################################
setupStatus() {
	if [ "$2" = "A" ]; then
		line=$(grep '"hook_response"' "$1")
		[ -z "$line" ] && echo unknown && return
		for target in $targetSkills; do
			printf '%s' "$line" | grep -q -- "- $target: " || { echo missing; return; }
		done
		printf '%s' "$line" | grep -q 'Descriptions are shortened\|Only skill names are listed\|systemMessage\|Warning: toolarium' && echo limited && return
		echo ok
	else
		line=$(grep '"subtype": \{0,1\}"init"' "$1")
		[ -z "$line" ] && echo unknown && return
		! printf '%s' "$line" | grep -q '"skills"' && echo unknown && return
		for target in $targetSkills; do
			printf '%s' "$line" | grep -q "\"$target\"" || { echo missing; return; }
		done
		echo ok
	fi
}


#########################################################################
# runEnd: success, the subtype of a result that is no success, error (an
# API error ended the run) or noResult ($1 = transcript)
#########################################################################
runEnd() {
	line=$(grep '"type": \{0,1\}"result"' "$1" | tail -n 1)
	[ -z "$line" ] && echo noResult && return
	printf '%s' "$line" | grep -q '"is_error": \{0,1\}true' && echo error && return
	subtype=$(printf '%s' "$line" | grep -o '"subtype": \{0,1\}"[^"]*"' | head -n 1 | sed 's/.*"\([^"]*\)"$/\1/')
	printf '%s' "${subtype:-success}"
}


#########################################################################
# patternInCode: true if a fixed text ($1) is in a source tree ($2) on a
# line that is no comment
#########################################################################
patternInCode() {
	grep -rhF -- "$1" "$2" 2>/dev/null | grep -Ev '^[[:space:]]*(//|\*|/\*|#)' | grep -qF -- "$1"
}


#########################################################################
# evaluateRun: prints the CSV line of one run folder ($1)
#########################################################################
evaluateRun() {
	runName=$(basename "$1")
	variant=${runName%%-*}
	rest=${runName#*-}
	id=${rest%-*}
	rep=${rest##*-}
	promptLine=$(tr -d '\r' < "$outDir/prompts.txt" | grep "^$id|" | head -n 1)
	[ -z "$promptLine" ] && return
	kind=$(printf '%s' "$promptLine" | cut -d'|' -f2)
	skill=$(printf '%s' "$promptLine" | cut -d'|' -f3)
	pattern=$(printf '%s' "$promptLine" | cut -d'|' -f4)
	transcript="$1/transcript.jsonl"
	read=0; followed=""; falseRead=""; status="noTranscript"; end="noResult"; cost=""
	if [ -s "$transcript" ]; then
		status=$(setupStatus "$transcript" "$variant")
		end=$(runEnd "$transcript")
		cost=$(grep -o '"total_cost_usd": \{0,1\}[0-9.eE+-]*' "$transcript" | tail -n 1 | sed 's/.*: \{0,1\}//')
		if [ "$kind" = "unrelated" ]; then
			[ -n "$(skillReads "$transcript" 'acme-[a-z0-9-]+')" ] && falseRead=1 || falseRead=0
		else
			skillReads "$transcript" "$skill" | grep -qxF "$skill" && read=1
		fi
	fi
	if [ "$kind" != "unrelated" ]; then
		patternInCode "$pattern" "$1/project/src" && followed=1 || followed=0
	fi
	printf '%s,%s,%s,%s,%s,%s,%s,%s,%s,%s,%s\n' "$variant" "$id" "$kind" "$skill" "$rep" "$status" "$end" "$read" "$followed" "$falseRead" "$cost"
}


#########################################################################
# summary: prints the summary of results.csv ($1)
#########################################################################
summary() {
	awk -F ',' -v minRecall=$minRecall -v maxGap=$maxGap -v minRuns=$minRunsForDecision '
		NR == 1 { next }
		{ runs[$1]++; cost[$1] += $11 }
		$6 != "ok" && $6 != "unknown" { setupExcluded[$1]++; next }
		$7 != "success" { endExcluded[$1]++; next }
		$6 == "unknown" { unknown[$1]++ }
		{
			key = $1 SUBSEP $3; n[key]++
			if ($3 != "unrelated") { read[key] += $8; followed[key] += $9 } else { falseRead[key] += $10 }
		}
		function pct(a, b) { return b == 0 ? "-" : sprintf("%d %%", int(100 * a / b + 0.5)) }
		END {
			split("A B", variants, " "); split("implicit explicit unrelated", kinds, " ")
			for (v = 1; v <= 2; v++) {
				var = variants[v]; if (!(var in runs)) continue
				printf "Variant %s: %d runs, %d excluded for setup, %d excluded for not ending with success, %d setup unknown, cost %.2f USD\n", \
					var, runs[var], setupExcluded[var], endExcluded[var], unknown[var], cost[var]
				for (k = 1; k <= 3; k++) {
					key = var SUBSEP kinds[k]; if (!(key in n)) continue
					if (kinds[k] == "unrelated") printf "  %-9s n=%-3d false reads %s\n", kinds[k], n[key], pct(falseRead[key], n[key])
					else printf "  %-9s n=%-3d recall %-6s rule followed %s\n", kinds[k], n[key], pct(read[key], n[key]), pct(followed[key], n[key])
				}
			}
			a = "A" SUBSEP "implicit"; b = "B" SUBSEP "implicit"
			if (!(a in n) || !(b in n)) { print "Decision rule: no decision, both variants need implicit runs"; exit }
			recallA = 100 * read[a] / n[a]; recallB = 100 * read[b] / n[b]
			verdict = (recallA >= minRecall && recallB - recallA <= maxGap) ? "pass" : "fail"
			text = sprintf("implicit recall A %d %% (minimum %d %%), B %d %% (A at most %d points below)", int(recallA + 0.5), minRecall, int(recallB + 0.5), maxGap)
			if (n[a] < minRuns || n[b] < minRuns) verdict = "no decision (" verdict " so far): " n[a] " and " n[b] " implicit runs, at least " minRuns " each needed"
			printf "Decision rule: %s: %s\n", text, verdict
		}' "$1"
}


#########################################################################
# main
#########################################################################
outDir="$1"
[ -z "$outDir" ] || ! [ -d "$outDir/runs" ] && echo "Usage: evaluate-eval.sh <output folder of run-eval.sh>" >&2 && exit 1
outDir=$(cd "$outDir" && pwd)
targetSkills=$(tr -d '\r' < "$outDir/prompts.txt" | grep -Ev '^[[:space:]]*(#|$)' | cut -d'|' -f2,3 | grep -v '^unrelated|' | cut -d'|' -f2 | sort -u)
{
	echo "variant,id,kind,skill,rep,setup,end,read,followed,falseRead,costUsd"
	for runDir in "$outDir"/runs/[AB]-*; do
		[ -d "$runDir" ] && evaluateRun "$runDir"
	done
} > "$outDir/results.csv"
summary "$outDir/results.csv" | tee "$outDir/summary.txt"
exit 0


#########################################################################
# EOF
#########################################################################
