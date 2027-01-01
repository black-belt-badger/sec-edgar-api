#!/usr/bin/env bash
set -euo pipefail

fixtures=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
checker="$fixtures/../../package-docs"
policy="$fixtures/policy.json"
responses="$fixtures/responses.json"

if (( $# > 1 )) || [[ $# == 1 && $1 != --live ]]; then
  printf '%s\n' 'Usage: replay.sh [--live]' >&2
  exit 2
fi
if [[ ${1:-} == --live ]]; then
  exec bash "$checker" check-published "$policy" --live
fi
bash "$checker" check-published "$policy" --offline "$responses"

work=$(mktemp -d)
trap 'rm -rf -- "$work"' EXIT

expect_failure() {
  local policy_file=$1 response_file=$2 diagnostic=$3 target=$4 status=0
  bash "$checker" check-published "$policy_file" --offline "$response_file" \
    >"$work/out" 2>"$work/err" || status=$?
  if [[ $status != 1 || -s "$work/out" ]] ||
     ! grep -Fq -- "$diagnostic" "$work/err" ||
     ! grep -Fq -- "$target" "$work/err"; then
    printf 'Expected refusal: %s (%s)\n' "$diagnostic" "$target" >&2
    cat "$work/out" "$work/err" >&2
    exit 1
  fi
}

fragment=interpret-a-recorded-submissions-response
href=$(jq -er --arg suffix "#$fragment" '.links[] | select(.href | endswith($suffix)) | .final' "$policy")
guide=${href%%#*}
anchor="user-content-$fragment"
revision_path=${guide#*/blob/}
stale="${guide%%/blob/*}/blob/0000000000000000000000000000000000000000/${revision_path#*/}"
jq --arg stale "$stale" '.allowed += [$stale]' "$policy" > "$work/stale-policy.json"
# The permitted redirect leads to a different revision with HTTP 200 and the original anchors.
jq --arg guide "$guide" --arg stale "$stale" '
  .[$stale] = .[$guide] | .[$guide] = {status:302,location:$stale}
' "$responses" > "$work/stale-responses.json"
expect_failure "$work/stale-policy.json" "$work/stale-responses.json" 'Unexpected final URL or revision' "$stale"
printf '%s\n' 'PASS stale quickstart revision returning HTTP 200 refused'

jq --arg guide "$guide" --arg anchor "$anchor" '
  .[$guide].body |= sub("id=\""+$anchor+"\""; "id=\"removed-anchor\"")
' "$responses" > "$work/missing-anchor.json"
expect_failure "$policy" "$work/missing-anchor.json" 'Missing rendered anchor' "$anchor"
printf '%s\n' 'PASS missing quickstart anchor refused'
