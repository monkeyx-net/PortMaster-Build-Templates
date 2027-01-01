#!/bin/bash
# report_issue.sh
#
# Posts a build or promotion result on the port's open upstream-update issue (opened by
# notify_updates.sh). Does nothing when the port has no open issue.
#
# Usage: report_issue.sh <port> success|failure|promoted [prerelease]
#   success   links the release of the recipe's version and quotes new_ports/<port>/check.md;
#             removes the auto-build-failed label
#   failure   links the run and adds the auto-build-failed label
#   promoted  says the prerelease is now a release
#   prerelease  (success only) the build was published as a prerelease
#
# Needs gh (GH_TOKEN) and jq; GITHUB_REPOSITORY and GITHUB_RUN_ID from Actions.

set -uo pipefail

port="${1:?usage: report_issue.sh <port> success|failure|promoted [prerelease]}"
result="${2:?usage: report_issue.sh <port> success|failure|promoted [prerelease]}"
REPO="${GITHUB_REPOSITORY:?GITHUB_REPOSITORY not set}"
SERVER="${GITHUB_SERVER_URL:-https://github.com}"
RUN_URL="$SERVER/$REPO/actions/runs/${GITHUB_RUN_ID:-}"

issue=$(gh issue list --label upstream-update --state open --limit 500 --json number,title 2>/dev/null \
    | jq -r --arg p "$port: " 'first(.[] | select(.title | startswith($p))) | .number')
[[ -n "$issue" ]] || { echo "No open upstream-update issue for $port"; exit 0; }

# VERSION (Promote Release's input) overrides the recipe's version
version="${VERSION:-$(jq -r '.source.port_version' "recipes/ports/$port/recipe.json")}"
tag="$port-${version//:/-}"
release="$SERVER/$REPO/releases/tag/$tag"

case "$result" in
    success)
        kind="release"
        [[ "${3:-}" == prerelease ]] && kind="prerelease"
        check="new_ports/$port/check.md"
        summary=""
        if [[ -f "$check" ]]; then
            summary="$(grep -m1 '^\*\*Result:' "$check")

<details><summary>check_port.sh</summary>

$(sed -n '/^## /,$p' "$check")

</details>"
        fi
        gh issue comment "$issue" --body "✅ Built \`$version\` as a $kind: $release

Run: $RUN_URL

$summary"
        gh issue edit "$issue" --remove-label auto-build-failed > /dev/null 2>&1 || true
        ;;
    failure)
        gh issue comment "$issue" --body "❌ Build of \`$version\` failed: $RUN_URL"
        gh issue edit "$issue" --add-label auto-build-failed
        ;;
    promoted)
        gh issue comment "$issue" --body "⬆️ Promoted $release from prerelease to release. Close this issue once the port is submitted to PortMaster-New."
        ;;
    *)
        echo "Unknown result: $result"; exit 1 ;;
esac
