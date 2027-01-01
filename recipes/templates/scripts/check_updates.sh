#!/bin/bash
# check_updates.sh
#
# Based on templates/scripts/check.sh — applies the same upstream fetch logic
# to every port in recipes/ports/*/recipe.json and reports differences between
# the stored port_version / port_checksum and what's currently upstream.
#
# port_url formats supported (mirrors check.sh):
#   owner/repo                               GitHub repo; checks releases/latest,
#                                            falls back to default-branch archive
#   https://github.com/…/refs/tags/V.ext    Full GitHub tag URL
#   https://github.com/…/refs/heads/B.ext   Full GitHub branch URL
#   https://codeberg.org/owner/repo/…       Codeberg; checks branch API
#   https://…                               Any other direct URL
#
# Status codes:
#   [OK]     stored version & checksum match upstream
#   [INFO]   upstream resolved but recipe fields not yet populated
#   [UPDATE] stored value differs from upstream — recipe needs updating
#   [ERROR]  download or API call failed
#
# Usage:
#   ./check_updates.sh              # check all ports
#   ./check_updates.sh soh shamogu  # check specific ports
#
# RESULTS_FILE=<path> also writes one |-separated line per port for notify_updates.sh:
#   port, status (OK/UPDATE/ERROR/SKIP), pending (1 = newer than the PortMaster version),
#   old version (UPDATE only), version, port_url, PortMaster version, PortMaster date_updated

set -uo pipefail
CURRENT_DIR="$(pwd)"
RECIPES_DIR="$CURRENT_DIR/recipes/ports"
WORK_DIR="$(mktemp -d)"
DOWNLOADS_DIR="$CURRENT_DIR/new_ports"
PM_PORTS_JSON="$WORK_DIR/portmaster_ports.json"
PM_PORTS_URL="https://raw.githubusercontent.com/PortsMaster/PortMaster-Info/main/ports.json"

TOTAL=0; OK=0; UPDATES=0; ERRORS=0; SKIPPED=0
REPORT_ROWS=()

cleanup() { rm -rf "$WORK_DIR"; }
trap cleanup EXIT

for cmd in jq curl wget sha256sum; do
    command -v "$cmd" &>/dev/null || { echo "Missing required tool: $cmd"; exit 1; }
done

# Local runs: use the gh CLI login so GitHub API calls get the authenticated limit
# (5000/hour, not 60). CI passes GITHUB_TOKEN itself.
if [[ -z "${GITHUB_TOKEN:-}" ]] && command -v gh &>/dev/null; then
    GITHUB_TOKEN=$(gh auth token 2>/dev/null) || GITHUB_TOKEN=""
fi
[[ -n "${GITHUB_TOKEN:-}" ]] \
    || echo "Note: no GITHUB_TOKEN or gh login -- GitHub API limited to 60 calls/hour"

# ─── API helpers ─────────────────────────────────────────────────────────────

# API GET (url, then extra curl args). Prints the body on 200 and nothing on 404 (no such
# release); fails on anything else (rate limit, server error, timeout). Callers must treat a
# failure as an error, not as "no release", or a rate-limited run moves tagged recipes to
# branch commits.
# Codeberg answers curl's default User-Agent with 403 "Access denied", so send our own.
api_get() {
    local url="$1" out code
    shift
    out=$(curl -s --max-time 30 -A "recipe-update-checker/1.0" "$@" -w '\n%{http_code}' "$url") || {
        echo "         API error: no response from $url" >&2; return 1; }
    code="${out##*$'\n'}"
    case "$code" in
        200) printf '%s\n' "${out%$'\n'*}" ;;
        404) ;;
        *)   echo "         API error: HTTP $code from $url" >&2; return 1 ;;
    esac
}

# GitHub API GET. Unauthenticated calls get 60 an hour per IP, which shared CI runners use
# up; the workflow passes GITHUB_TOKEN for the authenticated limit (locally the gh login is
# used, see above).
gh_api() {
    if [[ -n "${GITHUB_TOKEN:-}" ]]; then
        api_get "https://api.github.com/$1" -H "Authorization: Bearer ${GITHUB_TOKEN}"
    else
        api_get "https://api.github.com/$1"
    fi
}

# Latest release tag for a GitHub repo, empty string if none; fails if the API call fails.
gh_latest_release() {
    local json
    json=$(gh_api "repos/$1/releases/latest") || return 1
    jq -r '.tag_name // empty' <<< "$json" 2>/dev/null || true
}

# Highest plain version tag (1.2.3 / v1.2.3, no -rc or branch-like tags) for repos without
# GitHub releases. The /tags API is sorted by name, not version, so list all tag refs.
gh_highest_version_tag() {
    local json
    json=$(gh_api "repos/$1/git/matching-refs/tags/") || return 1
    jq -r '.[].ref | sub("^refs/tags/"; "")' <<< "$json" 2>/dev/null \
        | grep -E '^v?[0-9]+(\.[0-9]+)*$' | sort -V | tail -n 1 || true
}

# Default branch name for a GitHub repo (git, not the API: no rate limit).
gh_default_branch() {
    git ls-remote --symref "https://github.com/$1.git" HEAD 2>/dev/null \
        | sed -n 's|^ref: refs/heads/\(.*\)\tHEAD$|\1|p' || true
}

# Full SHA of the HEAD commit on a GitHub branch (git, not the API: no rate limit).
gh_branch_sha() {
    git ls-remote "https://github.com/$1.git" "refs/heads/$2" 2>/dev/null | cut -f1 || true
}

# Full SHA of the HEAD commit on a Codeberg branch (Gitea API); fails if the API call fails.
cb_branch_sha() {                            # args: owner repo branch
    local json
    json=$(api_get "https://codeberg.org/api/v1/repos/$1/$2/branches/$3") || return 1
    jq -r '.commit.id // empty' <<< "$json" 2>/dev/null || true
}

# Latest release (else newest tag) for a Codeberg repo, empty string if none;
# fails if an API call fails.
cb_latest_release() {                        # args: owner repo
    local json tag
    json=$(api_get "https://codeberg.org/api/v1/repos/$1/$2/releases/latest") || return 1
    tag=$(jq -r '.tag_name // empty' <<< "$json" 2>/dev/null) || tag=''
    if [[ -z "$tag" ]]; then
        json=$(api_get "https://codeberg.org/api/v1/repos/$1/$2/tags?limit=1") || return 1
        tag=$(jq -r '.[0].name // empty' <<< "$json" 2>/dev/null) || tag=''
    fi
    echo "$tag"
}

# Download URL to file; return 1 on failure.
# --timeout aborts a stalled connection (wget defaults to 900 s x 20 tries).
fetch() { wget -q --timeout=30 --tries=2 -O "$2" "$1" 2>/dev/null; }

# Look up a port zip name in the cached PortMaster ports.json, download it
# to dest_dir using the source.url field, and print the result.
# Only seeds a new port: an existing port folder is never overwritten.
pm_zip_download() {
    local zip_name="$1" dest_dir="$2"
    local pm_url
    if [[ -d "$dest_dir/$port_name" ]]; then
        echo "         portmaster: $dest_dir/$port_name exists -- not replacing"
        return
    fi
    pm_url=$(jq -r --arg n "$zip_name" '.ports[$n].source.url // empty' "$PM_PORTS_JSON" 2>/dev/null)
    if [[ -z "$pm_url" ]]; then
        echo "         portmaster: $zip_name not found in ports.json"
        return
    fi
    if fetch "$pm_url" "$dest_dir/$zip_name"; then
        echo "         portmaster: saved -> $dest_dir/$zip_name"
        mkdir -p "$dest_dir/$port_name"
        bsdtar -xf "$dest_dir/$zip_name" -C "$dest_dir/$port_name/"
    else
        echo "         portmaster: download failed -- $pm_url"
    fi
}

# Keep the upstream source as an archive only (new_ports/<port>/source.<ext>):
# replace any older archive and drop an expanded source/ folder.
# fetch_source.sh extracts it when a build needs it.
save_source_archive() {
    local port_name="$1" tmpdir="$2"
    compgen -G "$tmpdir/source.*" >/dev/null || return 0
    mkdir -p "$DOWNLOADS_DIR/$port_name"
    rm -rf "$DOWNLOADS_DIR/$port_name"/source.* "$DOWNLOADS_DIR/$port_name/source"
    mv "$tmpdir"/source.* "$DOWNLOADS_DIR/$port_name/"
    echo "         saved -> $DOWNLOADS_DIR/$port_name/$(basename "$DOWNLOADS_DIR/$port_name"/source.*)"
}

# ─── check one port ──────────────────────────────────────────────────────────
check_port() {
    local port_name="$1"
    local recipe="$RECIPES_DIR/$port_name/recipe.json"

    [[ -f "$recipe" ]] || {
        echo "[ERROR]  $port_name -- recipe.json not found"
        REPORT_ROWS+=("${port_name}|ERROR|recipe not found|||")
        ERRORS=$((ERRORS+1)); return
    }
    TOTAL=$((TOTAL+1))

    local port_zip port_url stored_version stored_checksum date_updated
    port_zip=$(jq -r '.name // empty' "$recipe")
    port_url=$(jq -r '.source.port_url // empty' "$recipe")
    stored_version=$(jq -r '.source.port_version // empty' "$recipe")
    stored_checksum=$(jq -r '.source.port_checksum // empty' "$recipe")
    date_updated=$(jq -r '.source.date_updated // empty' "$recipe")

    if [[ -z "$port_url" ]]; then
        echo "[SKIP]   $port_name -- port_url is empty"
        REPORT_ROWS+=("${port_name}|SKIP|${stored_version}|${date_updated}||${port_zip}")
        SKIPPED=$((SKIPPED+1)); return
    fi

    local tmpdir="$WORK_DIR/$port_name"
    mkdir -p "$tmpdir"

    local upstream_version="" upstream_checksum="" upstream_url="" fetch_error=false

    # ── (1) GitHub repo path — owner/repo, no protocol ───────────────────────
    if [[ ! "$port_url" =~ ^https?:// ]]; then
        local repo="$port_url"
        local tag
        if ! tag=$(gh_latest_release "$repo"); then
            # API failed (e.g. rate limit): don't take that as "no releases"
            fetch_error=true
        elif [[ -n "$tag" && "$tag" != "null" ]]; then
            upstream_version="$tag"
            upstream_url="https://github.com/${repo}/archive/refs/tags/${tag}.tar.gz"
            fetch "$upstream_url" "$tmpdir/source.tar.gz" \
                || { fetch_error=true; }
            [[ "$fetch_error" == false ]] \
                && upstream_checksum=$(sha256sum "$tmpdir/source.tar.gz" | cut -d' ' -f1)
        else
            local branch
            branch=$(gh_default_branch "$repo")
            if [[ -z "$branch" ]]; then
                fetch_error=true
            else
                local sha
                sha=$(gh_branch_sha "$repo" "$branch")
                # Pin the download to the commit so later pushes don't change it; without
                # the commit, leave the recipe alone (build.sh may read it from port_download)
                if [[ -z "$sha" ]]; then
                    fetch_error=true
                else
                    upstream_version="commit:${sha:0:7}"
                    upstream_url="https://github.com/${repo}/archive/${sha}.zip"
                    fetch "$upstream_url" "$tmpdir/source.zip" \
                        || { fetch_error=true; }
                    [[ "$fetch_error" == false ]] \
                        && upstream_checksum=$(sha256sum "$tmpdir/source.zip" | cut -d' ' -f1)
                fi
            fi
        fi

    # ── (2) Full GitHub tag URL ───────────────────────────────────────────────
    # e.g. https://github.com/Owner/Repo/archive/refs/tags/v1.2.3.zip
    elif [[ "$port_url" =~ ^https://github\.com/([^/]+/[^/]+)/archive/refs/tags/([^/]+)\.(zip|tar\.gz)$ ]]; then
        local repo="${BASH_REMATCH[1]}"
        local url_tag="${BASH_REMATCH[2]}"
        local ext="${BASH_REMATCH[3]}"

        # Use the tag embedded in the URL as the stored baseline when field is empty
        [[ -z "$stored_version" ]] && stored_version="$url_tag"

        # Check if a newer release exists
        local latest_tag
        if ! latest_tag=$(gh_latest_release "$repo"); then
            fetch_error=true
        elif [[ -z "$latest_tag" || "$latest_tag" == "null" ]] \
            && ! latest_tag=$(gh_highest_version_tag "$repo"); then
            fetch_error=true
        fi

        if [[ "$fetch_error" == false ]]; then
            [[ -n "$latest_tag" ]] && upstream_version="$latest_tag"
            # Verify checksum against the URL that's actually stored (not the latest)
            upstream_url="$port_url"
            fetch "$port_url" "$tmpdir/source.$ext" || { fetch_error=true; }
            [[ "$fetch_error" == false ]] \
                && upstream_checksum=$(sha256sum "$tmpdir/source.$ext" | cut -d' ' -f1)
        fi

    # ── (3) Full GitHub branch URL ────────────────────────────────────────────
    # e.g. https://github.com/Owner/Repo/archive/refs/heads/main.zip
    elif [[ "$port_url" =~ ^https://github\.com/([^/]+/[^/]+)/archive/refs/heads/(.+)\.(zip|tar\.gz)$ ]]; then
        local repo="${BASH_REMATCH[1]}"
        local branch="${BASH_REMATCH[2]}"
        local ext="${BASH_REMATCH[3]}"

        local sha
        sha=$(gh_branch_sha "$repo" "$branch")
        if [[ -z "$sha" ]]; then
            fetch_error=true
        else
            upstream_version="commit:${sha:0:7}"
            upstream_url="https://github.com/${repo}/archive/${sha}.${ext}"
            fetch "$upstream_url" "$tmpdir/source.$ext" || { fetch_error=true; }
            [[ "$fetch_error" == false ]] \
                && upstream_checksum=$(sha256sum "$tmpdir/source.$ext" | cut -d' ' -f1)
        fi

    # ── (4) GitHub tree/branch web URL ───────────────────────────────────────
    # e.g. https://github.com/Owner/Repo/tree/branch-name
    elif [[ "$port_url" =~ ^https://github\.com/([^/]+/[^/]+)/tree/(.+)$ ]]; then
        local repo="${BASH_REMATCH[1]}"
        local branch="${BASH_REMATCH[2]}"

        local sha
        sha=$(gh_branch_sha "$repo" "$branch")
        if [[ -z "$sha" ]]; then
            fetch_error=true
        else
            upstream_version="commit:${sha:0:7}"
            upstream_url="https://github.com/${repo}/archive/${sha}.zip"
            fetch "$upstream_url" "$tmpdir/source.zip" || { fetch_error=true; }
            [[ "$fetch_error" == false ]] \
                && upstream_checksum=$(sha256sum "$tmpdir/source.zip" | cut -d' ' -f1)
        fi

    # ── (6) Codeberg URL ──────────────────────────────────────────────────────
    # e.g. https://codeberg.org/owner/repo/archive/master.zip
    elif [[ "$port_url" =~ ^https://codeberg\.org/([^/]+)/([^/]+)/archive/([^.]+)\.(zip|tar\.gz)$ ]]; then
        local cb_owner="${BASH_REMATCH[1]}"
        local cb_repo="${BASH_REMATCH[2]}"
        local cb_ref="${BASH_REMATCH[3]}"
        local ext="${BASH_REMATCH[4]}"

        local release sha
        if ! release=$(cb_latest_release "$cb_owner" "$cb_repo"); then
            fetch_error=true
        elif [[ -n "$release" && "$release" != 'null' ]]; then
            upstream_version="$release"
            upstream_url="https://codeberg.org/${cb_owner}/${cb_repo}/archive/${release}.${ext}"
            fetch "$upstream_url" "$tmpdir/source.$ext" || { fetch_error=true; }
            [[ "$fetch_error" == false ]] \
                && upstream_checksum=$(sha256sum "$tmpdir/source.$ext" | cut -d' ' -f1)
        elif ! sha=$(cb_branch_sha "$cb_owner" "$cb_repo" "$cb_ref"); then
            fetch_error=true
        else
            [[ -n "$sha" ]] && upstream_version="commit:${sha:0:7}"
            upstream_url="https://codeberg.org/${cb_owner}/${cb_repo}/archive/${sha:-$cb_ref}.${ext}"
            fetch "$upstream_url" "$tmpdir/source.$ext" || { fetch_error=true; }
            [[ "$fetch_error" == false ]] \
                && upstream_checksum=$(sha256sum "$tmpdir/source.$ext" | cut -d' ' -f1)
        fi

    # ── (7) Any other direct URL ──────────────────────────────────────────────
    else
        local clean_url="${port_url%%\?*}"
        local ext="${clean_url##*.}"
        upstream_url="$port_url"
        fetch "$port_url" "$tmpdir/source.$ext" || { fetch_error=true; }
        [[ "$fetch_error" == false ]] \
            && upstream_checksum=$(sha256sum "$tmpdir/source.$ext" | cut -d' ' -f1)
    fi

    # ── Compare stored vs upstream ────────────────────────────────────────────
    local version_diff=false  checksum_diff=false
    local version_unset=false checksum_unset=false

    # Rolling release tags (e.g. "continuous") keep the same name, so compare
    # them on checksum only and store the version as <tag>-<date>.
    local rolling=false
    [[ "$upstream_version" =~ ^(continuous|nightly|latest|rolling)$ ]] && rolling=true

    if [[ -n "$upstream_version" ]]; then
        if [[ -z "$stored_version" ]]; then
            version_unset=true
        elif [[ "$rolling" == true && "$stored_version" == "$upstream_version"* ]]; then
            :
        elif [[ "$upstream_version" != "$stored_version" ]]; then
            version_diff=true
        fi
    fi

    if [[ -n "$upstream_checksum" ]]; then
        if [[ -z "$stored_checksum" ]]; then
            checksum_unset=true
        elif [[ "$upstream_checksum" != "$stored_checksum" ]]; then
            checksum_diff=true
        fi
    fi

    # ── Report ────────────────────────────────────────────────────────────────
    if [[ "$fetch_error" == true ]]; then
        echo "[ERROR]  $port_name"
        echo "         $port_url"
        echo "         download or API call failed"
        REPORT_ROWS+=("${port_name}|ERROR|${stored_version}|${date_updated}|${port_url}|${port_zip}")
        ERRORS=$((ERRORS+1))

    elif [[ "$version_diff" == true || "$checksum_diff" == true || "$version_unset" == true || "$checksum_unset" == true ]]; then
        echo "[UPDATE] $port_name"
        UPDATES=$((UPDATES+1))
        echo "         $port_url"
        if [[ "$version_diff" == true ]]; then
            printf   "         version:  %-40s  (stored)\n"   "$stored_version"
            printf   "                   %-40s  (upstream)\n" "$upstream_version"
        elif [[ "$version_unset" == true ]]; then
            printf   "         version:  %-40s  (unset -- populate recipe)\n" "$upstream_version"
        fi
        if [[ "$checksum_diff" == true ]]; then
            printf   "         checksum: %s  (stored)\n"   "$stored_checksum"
            printf   "                   %s  (upstream)\n" "$upstream_checksum"
        elif [[ "$checksum_unset" == true ]]; then
            printf   "         checksum: %s  (unset -- populate recipe)\n" "$upstream_checksum"
        fi
        save_source_archive "$port_name" "$tmpdir"
        [[ -n "$port_zip" ]] && pm_zip_download "$port_zip" "$DOWNLOADS_DIR/$port_name"
        local today
        today=$(date '+%Y-%m-%d')
        [[ "$rolling" == true ]] && upstream_version="${upstream_version}-${today}"
        jq --arg v "$upstream_version" \
           --arg c "$upstream_checksum" \
           --arg u "$upstream_url" \
           --arg d "$today" \
           '.source.port_version  = (if $v != "" then $v else .source.port_version  end) |
            .source.port_checksum = (if $c != "" then $c else .source.port_checksum end) |
            .source.port_download = (if $u != "" then $u else .source.port_download end) |
            .source.date_updated  = $d' \
           "$recipe" > "$recipe.tmp" && mv "$recipe.tmp" "$recipe"
        echo "         recipe.json updated ($today)"
        REPORT_ROWS+=("${port_name}|UPDATE|${upstream_version:-$stored_version}|${today}|${port_url}|${port_zip}|${stored_version}")
    else
        local detail=""
        [[ "$rolling" == true ]] && upstream_version="$stored_version"
        [[ -n "$upstream_version" ]] && detail="  $upstream_version"
        echo "[OK]     $port_name$detail"
        if [[ -n "$upstream_url" && "$(jq -r '.source.port_download // empty' "$recipe")" != "$upstream_url" ]]; then
            jq --arg u "$upstream_url" '.source.port_download = $u' "$recipe" > "$recipe.tmp" && mv "$recipe.tmp" "$recipe"
        fi
        # Unchanged upstream: keep the archive just downloaded if the port has none yet,
        # and drop a source/ left expanded by fetch_source.sh or a local build.
        compgen -G "$DOWNLOADS_DIR/$port_name/source.*" >/dev/null \
            || save_source_archive "$port_name" "$tmpdir"
        rm -rf "$DOWNLOADS_DIR/$port_name/source"
        REPORT_ROWS+=("${port_name}|OK|${upstream_version:-$stored_version}|${date_updated}|${port_url}|${port_zip}")
        OK=$((OK+1))
    fi
}

# ─── Markdown report ──────────────────────────────────────────────────────────

# Path of a port in PortMaster-New (repo "main") or PortMaster-MV-New
# ("multiverse"): <owner/repo>/main/ports/<port>. Prints nothing if unknown.
pm_port_path() {
    local zip="$1" releases_json="$2" repo
    repo=$(jq -r --arg z "$zip" '.ports[$z].source.repo // empty' "$releases_json")
    case "$repo" in
        main)       echo "PortsMaster/PortMaster-New/main/ports/${zip%.zip}" ;;
        multiverse) echo "PortsMaster-MV/PortMaster-MV-New/main/ports/${zip%.zip}" ;;
    esac
}

# Version from the port's ports/<port>/<folder>/version.json there, or nothing.
pm_version() {
    local zip="$1" releases_json="$2" path="$3" folder
    folder=$(jq -r --arg z "$zip" '.ports[$z].items[1] // empty | rtrimstr("/")' "$releases_json")
    [[ -n "$path" && -n "$folder" ]] || return 0
    curl -sf --max-time 15 "https://raw.githubusercontent.com/${path}/${folder}/version.json" \
        | jq -r '.version // empty' 2>/dev/null || true
}

generate_report() {
    local readme="$CURRENT_DIR/README.md"
    [[ -f "$readme" ]] || return

    local today tmp_report releases_json
    today=$(date '+%Y-%m-%d')
    tmp_report="$WORK_DIR/report.md"
    # Prefer the freshly-fetched PM ports.json (already downloaded at startup);
    # fall back to the local releases/ports.json if it wasn't fetched.
    if [[ -s "$PM_PORTS_JSON" ]]; then
        releases_json="$PM_PORTS_JSON"
    else
        releases_json="$CURRENT_DIR/releases/ports.json"
    fi

    {
        echo "## Port Status"
        echo ""
        echo "_Last checked: ${today}_"
        echo ""
        echo "| Title | Port | Status | Version | Date Updated | PM Version | PM Date Updated |"
        echo "|-------|------|--------|---------|--------------|------------|-----------------|"
        local n_ok=0 n_update=0
        for row in "${REPORT_ROWS[@]}"; do
            IFS='|' read -r r_name r_status r_version r_date r_url r_zip r_old <<< "$row"
            local r_title="" r_pm_date="" r_pm_version="" r_pm_raw="" r_pm_date_cell="" r_pending=0
            if [[ -f "$releases_json" && -n "$r_zip" ]]; then
                r_title=$(jq -r --arg z "$r_zip" '.ports[$z].attr.title // empty' "$releases_json")
                r_pm_date=$(jq -r --arg z "$r_zip" '.ports[$z].source.date_updated // empty' "$releases_json")
                if [[ -n "$r_pm_date" ]]; then
                    local r_pm_path r_pm_url
                    r_pm_path=$(pm_port_path "$r_zip" "$releases_json")
                    r_pm_version=$(pm_version "$r_zip" "$releases_json" "$r_pm_path")
                    r_pm_raw="$r_pm_version"
                    # Link the PM version and date to the port's folder in its PortMaster repo
                    if [[ -n "$r_pm_path" ]]; then
                        r_pm_url="https://github.com/${r_pm_path/\/main\//\/tree\/main\/}"
                        [[ -n "$r_pm_version" ]] && r_pm_version="[${r_pm_version}](${r_pm_url})"
                        r_pm_date_cell="[${r_pm_date}](${r_pm_url})"
                    fi
                fi
            fi
            # Up to date with upstream, but newer than the version in PortMaster
            # (YYYY-MM-DD dates compare as strings): still needs submitting.
            if [[ "$r_status" =~ ^(OK|UPDATE)$ && -n "$r_pm_date" && "$r_date" > "$r_pm_date" ]]; then
                r_pending=1
            fi
            [[ -n "${RESULTS_FILE:-}" ]] && printf '%s|%s|%s|%s|%s|%s|%s|%s\n' \
                "$r_name" "$r_status" "$r_pending" "$r_old" "$r_version" "$r_url" "$r_pm_raw" "$r_pm_date" >> "$RESULTS_FILE"
            [[ "$r_status" == OK && "$r_pending" == 1 ]] && r_status=UPDATE
            case "$r_status" in
                OK)     r_badge="🟢"; n_ok=$((n_ok+1)) ;;
                UPDATE) r_badge="🔵"; n_update=$((n_update+1)) ;;
                SKIP)   r_badge="🟡" ;;
                ERROR)  r_badge="🔴" ;;
                *)      r_badge="$r_status" ;;
            esac
            # Relative links: README.md is at the repo root, so GitHub resolves
            # them to the port and recipe folders on the current branch.
            local r_port="$r_name" r_ver="${r_version:---}"
            [[ -d "$DOWNLOADS_DIR/$r_name" ]] && r_port="[$r_name](new_ports/$r_name)"
            [[ -f "$RECIPES_DIR/$r_name/recipe.json" && -n "$r_version" ]] \
                && r_ver="[$r_version](recipes/ports/$r_name)"
            printf "| %s | %s | %s | %s | %s | %s | %s |\n" \
                "${r_title:---}" "$r_port" "$r_badge" "$r_ver" "${r_date:---}" \
                "${r_pm_version:---}" "${r_pm_date_cell:-${r_pm_date:---}}"
        done
        echo ""
        echo "_Checked: $TOTAL &nbsp; 🟢 OK: $n_ok &nbsp; 🔵 Updates: $n_update &nbsp; 🔴 Errors: $ERRORS &nbsp; 🟡 Skipped: ${SKIPPED}_"
    } > "$tmp_report"

    awk -v reportfile="$tmp_report" '
        /<!-- PORT-STATUS-START -->/ {
            print
            while ((getline line < reportfile) > 0) print line
            skip=1; next
        }
        /<!-- PORT-STATUS-END -->/ { skip=0 }
        !skip { print }
    ' "$readme" > "$readme.tmp" && mv "$readme.tmp" "$readme"

    echo "README.md updated with port status report ($today)"
}

# ─── main ─────────────────────────────────────────────────────────────────────
echo "PortMaster Recipe Update Checker"
echo "=================================================="

[[ -d "$RECIPES_DIR" ]] || { echo "Directory not found: $RECIPES_DIR"; exit 1; }

echo -n "Fetching PortMaster ports.json ... "
if fetch "$PM_PORTS_URL" "$PM_PORTS_JSON"; then
    echo "done"
else
    echo "failed -- PortMaster zip lookup will be skipped"
    echo '{"ports":{}}' > "$PM_PORTS_JSON"
fi

# Default to all ports when no arguments given
if [[ $# -eq 0 ]]; then
    set -- "$RECIPES_DIR"/*/
    set -- "${@%/}"   # strip trailing slashes
    set -- "${@##*/}" # keep only basenames
fi

[[ -n "${RESULTS_FILE:-}" ]] && : > "$RESULTS_FILE"

for port_name in "$@"; do
    check_port "$port_name"
done

generate_report

echo "=================================================="
echo "Checked: $TOTAL  OK: $OK  Updates: $UPDATES  Errors: $ERRORS  Skipped: $SKIPPED"
