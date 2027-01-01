#!/bin/bash
# notify_updates.sh
#
# Turns check_updates.sh's results into GitHub issues and auto-builds. Run by check_recipe_updates.yml
# after the updated recipes are pushed, so the builds see them.
#
#   - One open issue per updated port (label upstream-update, assigned to the repo owner, so GitHub
#     emails it), titled "<port>: <old> → <new>". A newer version while it is open retitles it and
#     adds a comment. Close it by hand once the port is submitted to PortMaster-New or skipped.
#   - One rolling "Recipe check errors" issue (label check-errors), rewritten each run, with a comment
#     when a port starts failing, and closed when no errors are left.
#   - Dispatches build_recipe.yml with auto_build=true (published as prereleases) for every port
#     that is updated today or has an open issue, and has no release of its current version yet.
#     A port whose issue carries auto-build-failed is not retried until it is rebuilt by hand
#     (a successful build removes the label). Ports that follow a branch or rolling tag (version
#     commit:<sha> or <tag>-YYYY-MM-DD) build at most once every 7 days: they wait until their
#     last release is a week old.
#   - A port that fails lint_recipes.sh (no build.sh, no port folder, ...) is not built; the issue
#     says why.
#   - First run (no upstream-update label yet): opens issues for the ports with an upstream update
#     or ahead of PortMaster (🔵 in README.md) and builds nothing.
#
# Usage: notify_updates.sh RESULTS_FILE [--dry-run]
#   RESULTS_FILE  written by check_updates.sh (RESULTS_FILE=...): one line per port,
#                 port|status|pending|old version|version|port_url|PortMaster version|PortMaster date
#   --dry-run     print the calls that would change issues or start builds instead of making them
#
# Needs gh (GH_TOKEN) and jq; GITHUB_REPOSITORY (and GITHUB_RUN_ID for links) from Actions.

set -uo pipefail

RESULTS="${1:?usage: notify_updates.sh RESULTS_FILE [--dry-run]}"
DRY_RUN=false
[[ "${2:-}" == --dry-run ]] && DRY_RUN=true
REPO="${GITHUB_REPOSITORY:?GITHUB_REPOSITORY not set}"
SERVER="${GITHUB_SERVER_URL:-https://github.com}"
RUN_URL="$SERVER/$REPO/actions/runs/${GITHUB_RUN_ID:-}"
OWNER="${REPO%%/*}"
WORKFLOW=".github/workflows/build_recipe.yml"
UPDATE_LABEL="upstream-update"
ERROR_LABEL="check-errors"
ERROR_TITLE="Recipe check errors"
WEEK=$((7 * 24 * 3600))
NOW=$(date +%s)

[[ -f "$RESULTS" ]] || { echo "Results file not found: $RESULTS"; exit 1; }

# Run a command that changes something on GitHub, or only print it on a dry run
act() {
    if [[ "$DRY_RUN" == true ]]; then
        printf '[dry-run]'; printf ' %q' "$@"; echo
    else
        "$@"
    fi
}

# Versions that follow a branch (commit:<sha>) or a rolling tag stored as <tag>-YYYY-MM-DD
is_branch() { [[ "$1" == commit:* || "$1" =~ -[0-9]{4}-[0-9]{2}-[0-9]{2}$ ]]; }

# Release tag of a port version, as build_recipe.yml names it
tag_of() { echo "$1-${2//:/-}"; }

# owner/repo of a GitHub port_url, or nothing
gh_repo() {
    if [[ ! "$1" =~ ^https?:// ]]; then echo "$1"
    elif [[ "$1" =~ ^https://github\.com/([^/]+/[^/]+) ]]; then echo "${BASH_REMATCH[1]}"
    fi
}

# Where to read what changed: release notes, or a compare/commits page for branch ports
changes_link() {                                # args: port_url old new
    local repo; repo=$(gh_repo "$1")
    if [[ -z "$repo" ]]; then echo "$1"
    elif [[ "$3" == commit:* && "$2" == commit:* ]]; then echo "https://github.com/$repo/compare/${2#commit:}...${3#commit:}"
    elif [[ "$3" == commit:* ]]; then echo "https://github.com/$repo/commits/${3#commit:}"
    elif is_branch "$3"; then echo "https://github.com/$repo/releases/tag/${3%-????-??-??}"
    else echo "https://github.com/$repo/releases/tag/$3"
    fi
}

# ─── State from GitHub ────────────────────────────────────────────────────────

first_run=false
grep -qx "$UPDATE_LABEL" <<< "$(gh label list --limit 500 --json name -q '.[].name')" || first_run=true
if [[ "$first_run" == true ]]; then
    echo "First run: opening issues for pending ports, no builds"
    act gh label create "$UPDATE_LABEL" --color 1d76db --description "New upstream version of a port" --force
    act gh label create "auto-build-failed" --color d73a4a --description "The auto-build of this update failed" --force
    act gh label create "$ERROR_LABEL" --color e99695 --description "check_updates.sh could not check a recipe" --force
fi

issues=$(gh issue list --label "$UPDATE_LABEL" --state open --limit 500 --json number,title,labels 2>/dev/null) || issues='[]'
releases=$(gh release list --limit 1000 --json tagName,createdAt) || { echo "Could not list releases"; exit 1; }

# Open issue number, title and whether its last auto-build failed, of a port ("<port>: ..."), or nothing
issue_of() {
    jq -r --arg p "$1: " 'first(.[] | select(.title | startswith($p)))
        | "\(.number)\t\(.title)\t\(any(.labels[]; .name == "auto-build-failed"))"' <<< "$issues"
}
has_release() { jq -e --arg t "$(tag_of "$1" "$2")" 'any(.[]; .tagName == $t)' <<< "$releases" > /dev/null; }
# Epoch of the port's newest release, 0 if none
last_release() {
    jq -r --arg p "$1-" '[.[] | select(.tagName | startswith($p)) | .createdAt | fromdateiso8601] | max // 0' <<< "$releases"
}

# ─── Issues and builds ────────────────────────────────────────────────────────

builds=()
errors=()

while IFS='|' read -r -u 3 port status pending old version url pm_version pm_date; do
    [[ -n "$port" ]] || continue
    if [[ "$status" == ERROR ]]; then errors+=("$port|$url"); continue; fi
    [[ "$status" =~ ^(OK|UPDATE)$ ]] || continue

    IFS=$'\t' read -r issue title failed <<< "$(issue_of "$port")"
    updated=false
    [[ "$status" == UPDATE ]] && updated=true
    [[ "$first_run" == true && "$pending" == 1 && -z "$issue" ]] && updated=true
    # Nothing new and no open issue: nothing to report or build
    [[ "$updated" == true || -n "$issue" ]] || continue

    # Build decision
    build="not started: first run, dispatch Build Recipe by hand if wanted"
    if [[ "$first_run" == false ]]; then
        last=$(last_release "$port")
        if has_release "$port" "$version"; then
            build="not needed: release $(tag_of "$port" "$version") exists"
        elif [[ "$failed" == true && "$updated" == false ]]; then
            build="not retried: the last auto-build failed, dispatch Build Recipe by hand"
        elif is_branch "$version" && (( NOW - last < WEEK )); then
            build="waiting: branch port, builds at most weekly (next on or after $(date -ud "@$((last + WEEK))" +%Y-%m-%d))"
        elif ! lint=$(env -u GITHUB_ACTIONS "$(dirname "$0")/lint_recipes.sh" "$port"); then
            build="not started: the recipe cannot build yet (lint_recipes.sh): $(grep -v '^lint_recipes:' <<< "$lint" | sed "s/^$port: //" | paste -sd ';' | sed 's/;/; /g')"
        else
            builds+=("$port")
            build="started as a prerelease: $SERVER/$REPO/actions/workflows/build_recipe.yml (the result is posted here)"
        fi
    fi
    echo "$port: $version -- build $build"
    [[ "$updated" == true ]] || continue

    # Issue
    # Ports in PortMaster without a version.json there go by their PortMaster date
    pm="not in PortMaster"
    [[ -n "$pm_date" ]] && pm="${pm_version:-no version.json}, updated $pm_date"
    if [[ -z "$old" ]]; then
        old="${pm_version:-new}"
        [[ -z "$pm_version" && -n "$pm_date" ]] && old="PortMaster $pm_date"
    fi
    body="**$port**: \`$old\` → \`$version\`

- Changes: $(changes_link "$url" "$old" "$version")
- PortMaster version: $pm
- Recipe: $SERVER/$REPO/blob/main/recipes/ports/$port/recipe.json
- Check run: $RUN_URL
- Auto-build: $build

Test the prerelease on devices, promote it with **Promote Release**, and close this issue once the port is submitted to PortMaster-New (or skipped)."
    if [[ -n "$issue" ]]; then
        # Keep the version the issue started from: the title shows everything since then
        since="${title#"$port: "}"; since="${since%% → *}"
        act gh issue edit "$issue" --title "$port: $since → $version"
        act gh issue comment "$issue" --body "New upstream version.

$body"
    else
        act gh issue create --title "$port: $old → $version" --label "$UPDATE_LABEL" --assignee "$OWNER" --body "$body"
    fi
done 3< "$RESULTS"

# ─── Check errors issue ───────────────────────────────────────────────────────

err_issue=$(gh issue list --label "$ERROR_LABEL" --state open --limit 1 --json number,body 2>/dev/null) || err_issue='[]'
err_num=$(jq -r '.[0].number // empty' <<< "$err_issue")
if (( ${#errors[@]} )); then
    list=""; new=()
    known=$(jq -r '.[0].body // ""' <<< "$err_issue")
    for e in "${errors[@]}"; do
        list+="- \`${e%%|*}\`: ${e#*|}"$'\n'
        grep -qF -- "- \`${e%%|*}\`:" <<< "$known" || new+=("${e%%|*}")
    done
    body="check_updates.sh could not check these recipes on $(date -u +%Y-%m-%d) (download or API call failed):

$list
Check run: $RUN_URL

This issue is rewritten on every check and closed when all recipes check again."
    if [[ -n "$err_num" ]]; then
        act gh issue edit "$err_num" --body "$body"
        (( ${#new[@]} )) && act gh issue comment "$err_num" --body "Now failing too: ${new[*]}"
    else
        act gh issue create --title "$ERROR_TITLE" --label "$ERROR_LABEL" --assignee "$OWNER" --body "$body"
    fi
elif [[ -n "$err_num" ]]; then
    act gh issue close "$err_num" --comment "All recipes checked without errors: $RUN_URL"
fi

# ─── Dispatch ─────────────────────────────────────────────────────────────────

(( ${#builds[@]} )) || { echo "No builds to start"; exit 0; }
# recipe_file must be one of the dropdown's choices; a recipe added since the list was last synced
# can only go in more_recipes
first=""
for p in "${builds[@]}"; do
    grep -qx "          - '$p'" "$WORKFLOW" && { first="$p"; break; }
done
if [[ -z "$first" ]]; then
    echo "::warning::None of ${builds[*]} is in the recipe_file list yet; start the build by hand"
    exit 0
fi
more=()
for p in "${builds[@]}"; do [[ "$p" == "$first" ]] || more+=("$p"); done
echo "Starting build: $first ${more[*]}"
act gh workflow run build_recipe.yml --ref "${GITHUB_REF_NAME:-main}" \
    -f recipe_file="$first" -f more_recipes="${more[*]}" -f auto_build=true
