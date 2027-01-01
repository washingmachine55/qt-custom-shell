#!/bin/bash
# This script would get the timer name and total running time of the timer set in barbtils with the longest running time

# taskTime="$(~/.local/bin/barbtils tasks ls --running --json | jq -r '. | .tasks | map(pick(.name, .total_seconds, .total, .running)) | del(.[] | select(.running == false)) | max_by(.total_seconds) | .total')"
# taskName="$(~/.local/bin/barbtils tasks ls --running --json | jq -r '. | .tasks | map(pick(.name, .total_seconds, .total, .running)) | del(.[] | select(.running == false)) | max_by(.total_seconds) | .name')"

sourceData="$(~/.local/bin/barbtils countdown get --json)"
query="$(jq -r '. | map(pick(.name, .result.total_seconds, .result.formatted, .elapsed)) | del(.[] | select(.elapsed == true)) | min_by(.result.total_seconds)' <<< $sourceData)"

eval "$(jq -r '@sh "export taskName=\(.name) taskTime=\(.result.formatted)"' <<< $query)"

echo "$taskName: $taskTime"
