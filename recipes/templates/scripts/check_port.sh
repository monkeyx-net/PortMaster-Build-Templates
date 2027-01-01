#!/bin/bash
# check_port.sh
#
# Static checks on a port folder (new_ports/<port>/<port>/) for the problems
# PortMaster-New reviewers reject ports for, including the ERROR rules of their checker
# pmcheck (https://github.com/PortsMaster/pmcheck); the launcher, .gptk/.ini, archive and
# game-licence ones are in check_port_rules.py. Errors fail (exit 1); everything
# else is printed as a ::warning::. package.sh runs it before zipping, so CI
# runs it on every build.
#
# Usage (from the repo root):
#   recipes/templates/scripts/check_port.sh <port> [--fix] [--fix-bloat] [--fix-license] [--test]
#
# package.sh (so every build) runs it with --fix --fix-license (not --fix-bloat: bundled common libs stay, with a warning).
#
# Writes the result to new_ports/<port>/check.md (next to test/, so it is not in the zip).
#
# --test changes nothing in the port: it lists what --fix, --fix-bloat and --fix-license would change
# ("to fix:") and the errors and warnings left for a manual fix, on screen and in check.md.
#
# --fix repairs what can be repaired instead of reporting it (package.sh passes it, so
# builds stay correct): writes the glibc the aarch64 binaries need to attr.min_glibc in
# port.json, letterboxes screenshot.png and cover.png to 640x480 and compresses them to <100 kB,
# and for warnings: sets the launcher to 644, fixes shellcheck SC2188 (bare "> file"),
# drops built-in runtimes from attr.runtime, resets items_opt null to [] and attr.image to null, renames LICENSE_x/LICENSE-x to LICENSE.x.txt
# appends a ## Compile section to README.md if missing and moves README.md to the
# template's ## Notes / ## Controls / ## Compile (other ## sections become ### under Notes),
# and removes libs.<arch>/ libs that build.sh does not copy for that arch (FILES, or named
# elsewhere in build.sh), which older builds leave behind.
#
# --fix-license downloads the license of each bundled lib that has none from license_urls in
# port_rules.json into licenses/LICENSE.<name>.txt (needs network; check the files).
#
# --fix-bloat deletes bundled libs that are in common_libs (the "bloats the port" warning).
# The build removes them every time, so also take them out of FILES in the port's build.sh.

set -uo pipefail

usage="Usage: $0 <port> [--fix] [--fix-bloat] [--fix-license] [--test]"
port="${1:?$usage}"
args="${*:2}"
fix="" bloat="" license=""   # fix: --fix or --test (--test wins); bloat/license: 1 with --fix-bloat/--fix-license
for a in "${@:2}"; do
    case "$a" in
        --fix) [[ "$fix" == --test ]] || fix=--fix ;;
        --test) fix=--test ;;
        --fix-bloat) bloat=1 ;;
        --fix-license) license=1 ;;
        *) echo "$usage"; exit 2 ;;
    esac
done
recipe="recipes/ports/$port/recipe.json"
root="new_ports/$port/$port"        # what goes in <port>.zip
dir="$root/$port"                   # the port's data folder
report="new_ports/$port/check.md"
errors=0 errs=() warns=() notes=()

err() { echo "::error::$port: $*"; errors=$((errors + 1)); errs+=("$*"); }
warn() { echo "::warning::$port: $*"; warns+=("$*"); }
note() { echo "check_port: $port: $*"; notes+=("$*"); }   # what --fix changed, skipped checks

# A repair: fixit FLAG MSG CMD... runs CMD (printing "fixed: MSG"), or with --test only
# collects MSG; the changes are listed at the end grouped by the flag that makes them
fixing() { [[ -n "$fix" ]]; }
declare -A changed=()   # flag -> newline-separated messages
fix_flags=(--fix --fix-bloat --fix-license)
fixit() {
    local flag="$1" msg="$2"; shift 2
    if [[ "$fix" == --test ]]; then changed[$flag]+="$msg"$'\n'; changes=$((changes + 1))
    else "$@" && echo "check_port: $port: fixed: $msg" && changed[$flag]+="$msg"$'\n' && changes=$((changes + 1)); fi
}
changes=0
# "N for --fix, M for --fix-bloat, ..." of the flags with changes
change_counts() {
    local out="" fl n
    for fl in "${fix_flags[@]}"; do
        n=$(printf '%s' "${changed[$fl]:-}" | grep -c .)
        (( n )) && out+="${out:+, }$n for $fl"
    done
    echo "${out:-none}"
}
set_mode_644() { chmod 644 "$1" && git update-index --chmod=-x -- "$1"; }
set_min_glibc() {
    if grep -q '"min_glibc":' "$pj"; then
        sed -i -E "s/(\"min_glibc\":[[:space:]]*)(\"[^\"]*\"|null)/\1\"$1\"/" "$pj"
    else
        jq --indent 2 --arg v "$1" '.attr.min_glibc = $v' "$pj" > "$pj.tmp" && mv "$pj.tmp" "$pj"
    fi
}
drop_runtime() { jq --indent 2 --arg r "$1" '.attr.runtime -= [$r]' "$pj" > "$pj.tmp" && mv "$pj.tmp" "$pj"; }

# the shape PortMaster's JSON generator writes (build_release.py fills in image)
generator_shape() {
    jq --indent 2 'if has("items_opt") and .items_opt == null then .items_opt = [] else . end
        | .attr.image = null' "$pj" > "$pj.tmp" && mv "$pj.tmp" "$pj"
}

# check.md, written on every exit (also the early ones)
write_report() {
    [[ -d "new_ports/$port" ]] || return
    local result="ok" m
    (( errors )) && result="$errors error(s)"
    [[ "$fix" == --test ]] && result="dry run, changes: $(change_counts); $errors error(s) left"
    {
        echo "# check_port: $port"
        echo
        echo "\`check_port.sh $port${args:+ $args}\` on $(date '+%Y-%m-%d %H:%M'), commit $(git rev-parse --short HEAD 2> /dev/null || echo unknown)."
        echo
        echo "**Result: $result, ${#warns[@]} warning(s)**"
        local fl title lines=()
        for section in Errors Warnings "${fix_flags[@]}" Notes; do
            title="$section"
            case $section in
                Errors) lines=("${errs[@]}") ;; Warnings) lines=("${warns[@]}") ;; Notes) lines=("${notes[@]}") ;;
                --*)
                    fl="$section"
                    if [[ "$fix" == --test ]]; then title="To fix with $fl"; else title="Fixed by $fl"; fi
                    mapfile -t lines < <(printf '%s' "${changed[$fl]:-}")
                    ;;
            esac
            (( ${#lines[@]} )) || continue
            printf '\n## %s\n\n' "$title"
            # escape < so tags like <releasedate> are shown, not swallowed as HTML
            for m in "${lines[@]}"; do printf -- '- %s\n' "${m//</\\<}"; done
        done
    } > "$report"
}
trap write_report EXIT

[[ -f "$recipe" ]] || { err "no $recipe"; exit 1; }
# genres, port.json attrs, arches, banned/common/CFW-provided libraries
rules="$(dirname "${BASH_SOURCE[0]}")/port_rules.json"
jq -e . "$rules" > /dev/null 2>&1 || { err "$rules is missing or not valid JSON"; exit 1; }
pj="$dir/port.json"
[[ "$(jq -r .port_json "$recipe")" == "$pj" ]] || err "recipe port_json should be $pj"
jq -e . "$pj" > /dev/null 2>&1 || { err "$pj is missing or not valid JSON"; exit 1; }

# ---------------------------------------------------------------- port.json and the zip root
[[ "$(jq -r .name "$pj")" == "$port.zip" ]] || err "port.json name should be $port.zip"
launcher=$(jq -r '.items[0] // ""' "$pj")
[[ "$launcher" == *.sh ]] || err "port.json items[0] should be the launcher .sh"
[[ "$(jq -r '.items[1] // "" | rtrimstr("/")' "$pj")" == "$port" ]] || err "port.json items[1] should be \"$port\""
while IFS= read -r item; do
    [[ -e "$root/$item" ]] || err "port.json lists \"$item\" but it is not in $root"
done < <(jq -r '.items[]' "$pj")
while IFS= read -r f; do
    jq -e --arg f "$f" '[.items[], (.items_opt // [])[]] | map(rtrimstr("/")) | index($f)' "$pj" > /dev/null \
        || err "\"$f\" is in $root but not in port.json items"
done < <(find "$root" -mindepth 1 -maxdepth 1 ! -name .gitkeep -printf '%f\n')
[[ -d "$dir/$port" ]] && err "nested duplicate folder $dir/$port"
# PortMaster-New's name_cleaner: lowercase letters, digits, _ - and single dots
[[ "$port" =~ ^[a-z0-9_.-]+$ && "$port" != *..* ]] || err "port folder name \"$port\" is not clean (lowercase a-z 0-9 _ - . only)"
[[ -f "$dir/README.md" ]] || err "no README.md in $port/ (PortMaster-New requires one: ## Notes, ## Controls, ## Compile)"
links=$(find "$root" -type l -printf '%P\n' | head -n 5)
[[ -n "$links" ]] && err "symlinks break on FAT/exFAT and in zips, replace them with the real file (libs: one file named after the SONAME): ${links//$'\n'/, }"
while IFS= read -r f; do
    err "$f is $(( $(stat -c%s "$root/$f") >> 20 )) MB: GitHub rejects files over 100 MB, split it"
done < <(find "$root" -type f -size +100M -printf '%P\n')

# attr keys, genres and arches against port_rules.json
while IFS= read -r l; do err "$l"; done < <(jq -r --slurpfile r "$rules" '
    $r[0] as $r | .attr as $a
    | ($r.port_json_attrs[] | select(. as $k | $a | has($k) | not) | "port.json attr.\(.) is missing"),
      (if ($a.genres | type) != "array" or ($a.genres | length) == 0 then "port.json attr.genres must be a non-empty array"
       else $a.genres[] | select(. as $g | $r.genres | index($g) | not)
            | "port.json genre \"\(.)\" is not one of: \($r.genres | join(", "))" end),
      (if ($a.arch | type) != "array" or ($a.arch | length) == 0 then "port.json attr.arch must be a non-empty array"
       else $a.arch[] | select(. as $x | $r.arches | index($x) | not)
            | "port.json arch \"\(.)\" is not one of: \($r.arches | join(", "))" end)' "$pj")
while IFS= read -r k; do warn "port.json attr.$k is not a PortMaster field"; done \
    < <(jq -r --slurpfile r "$rules" '.attr | keys[] | select(. as $k | $r[0].port_json_attrs | index($k) | not)' "$pj")
# fields PortMaster shows or needs (pmcheck port.json.*)
while IFS= read -r l; do err "$l"; done < <(jq -r '.attr as $a
    | (("title", "desc", "inst") | select(($a[.] // "" | tostring | test("\\S")) | not) | "port.json attr.\(.) is empty"),
      (if [$a.porter // [] | if type == "array" then .[] else . end | select(tostring | test("\\S"))] | length == 0
       then "port.json attr.porter is empty" else empty end),
      ($a.store // [] | if type == "array" then .[] else . end
       | select(type != "object" or (has("name") and has("gameurl") | not))
       | "port.json attr.store entries must be objects with name/gameurl/developerurl, got \(tojson)"),
      (if $a.rtr == true and $a.availability == "paid"
       then "port.json attr.rtr is true but availability is \"paid\": the player supplies the game files, so rtr must be false" else empty end)' "$pj")

# items_opt null and a filled in image come from a built ports.json (pmcheck port.json.generator).
# A non-empty items_opt is left alone: it lists real optional items
if fixing && jq -e '(has("items_opt") and .items_opt == null) or .attr.image != null' "$pj" > /dev/null; then
    fixit --fix "port.json: items_opt null -> [], attr.image -> null (as the JSON generator writes them)" generator_shape
fi

# ---------------------------------------------------------------- launcher and .gptk
# the launcher and anything it sources or hands to gptokeyb
while IFS= read -r f; do
    [[ -f "$f" ]] && grep -q $'\r' "$f" && err "CRLF line endings in ${f#"$root"/} (black screen, no log)"
done < <(printf '%s\n' "$root"/*.sh "$dir"/*.sh "$dir"/*.gptk; jq -r --arg d "$dir" '.includes[]? | select(endswith(".txt")) | "\($d)/\(.)"' "$recipe")

sh="$root/$launcher"
if [[ -f "$sh" ]]; then
    code=$(grep -vE '^[[:space:]]*#' "$sh")
    grep -qE '(^|[;&|({[:space:]])sudo[[:space:]]' <<< "$code" && err "$launcher uses sudo: use \$ESUDO"
    grep -qE '(pkill|killall)[^#]*gptokeyb' <<< "$code" && err "$launcher kills gptokeyb itself: pm_finish does that"
    grep -qE '^[[:space:]]*trap[[:space:]]' <<< "$code" && warn "$launcher sets a trap: make sure pm_finish still runs"
    grep -qE '(^|[[:space:]])pm_finish([[:space:]]|$)' <<< "$code" || err "$launcher does not call pm_finish"
    [[ "$(grep -vE '^[[:space:]]*$' <<< "$code" | tail -n 1 | xargs)" == pm_finish ]] \
        || warn "$launcher does not end with pm_finish"
    grep -q 'get_controls' <<< "$code" || warn "$launcher does not call get_controls"
    if [[ "$(git ls-files -s -- "$sh" | cut -c1-6)" == 100755 ]]; then
        if fixing; then
            fixit --fix "set $launcher to 644 (staged in git)" set_mode_644 "$sh"
        else
            warn "$launcher is committed as 755 (PortMaster uses 644; or run with --fix)"
        fi
    fi
    if command -v shellcheck > /dev/null; then
        # SC2188: "> file" with no command, e.g. the template's log truncation; ": > file" is the same
        if fixing; then
            while IFS=: read -r _ line _; do
                fixit --fix "$launcher:$line: change \"> file\" to \": > file\" (SC2188)" sed -i "${line}s/^\([[:space:]]*\)>/\1: >/" "$sh"
            done < <(shellcheck -s bash -i SC2188 -f gcc "$sh")
        fi
        while IFS= read -r l; do err "shellcheck $l"; done < <(shellcheck -s bash -S error -f gcc "$sh")
        # SC1090/1091 sourced files, SC2154 variables from control.txt, SC2164 cd without || exit;
        # SC2188 is listed above as a repair when fixing
        while IFS= read -r l; do warn "shellcheck $l"; done \
            < <(shellcheck -s bash -S warning -e "SC1090,SC1091,SC2154,SC2164,SC2034${fix:+,SC2188}" -f gcc "$sh")
    else
        note "shellcheck not installed, launcher lint skipped"
    fi
else
    err "launcher $launcher not found"
fi

# pmcheck's ERROR rules for every launcher (shebang, header, GAMEDIR, HOME, LD_PRELOAD, libgl, tar -z,
# SDL drivers, pm_message, gptokeyb and its -c file, bash -n), .gptk/.ini key names, archive
# ownership and the game licence of rtr ports: check_port_rules.py, key tables in port_rules.json
while IFS=$'\t' read -r sev msg; do
    case $sev in E) err "$msg" ;; W) warn "$msg" ;; *) note "$msg" ;; esac
done < <(python3 -I "$(dirname "${BASH_SOURCE[0]}")/check_port_rules.py" "$root" "$port" "$rules" \
    || echo $'E\tcheck_port_rules.py failed')

# ---------------------------------------------------------------- binaries and bundled libraries
# Lists in port_rules.json: banned_libs (the CFW ships a device-specific build; error),
# gl_libs (only inside gl4es.<arch>/), common_libs (already on CFWs; warning) and
# cfw_provided (NEEDED entries that need not be bundled).
is_elf() { [[ -f "$1" && "$(head -c 4 "$1" | od -An -c | tr -d ' ')" == '177ELF' ]]; }
mapfile -t banned < <(jq -r '.banned_libs[] | "\(.pattern)\t\(.reason)"' "$rules")
gl_re=$(jq -r .gl_libs "$rules")
common_re=$(jq -r '.common_libs | join("|")' "$rules")
provided_re=$(jq -r '.cfw_provided | join("|")' "$rules")
arches_re="^($(jq -r '.arches | join("|")' "$rules"))$"
declare -A machine_arch=() bundled=() unresolved=()
libfiles=()   # bundled .so files kept (for the license check)
while IFS=$'\t' read -r m a; do machine_arch[$m]=$a; done \
    < <(jq -r '.elf_machine_arch | to_entries[] | "\(.key)\t\(.value)"' "$rules")
port_arches=" $(jq -r '.attr.arch // [] | join(" ")' "$pj") "

# build.sh FILES per arch: the shared FILES=( ) list plus [[ ${ARCH} == "<arch>" ]] && FILES+=( )
# blocks (see soh). Only those statements are run, once per arch.
build="recipes/ports/$port/build.sh"
declare -A files_for=() loaded_name=() used_by_arch=() stale=()
lib_arches=()
for a in $port_arches; do [[ -d "$dir/libs.$a" ]] && lib_arches+=("$a"); done
if [[ -f "$build" ]] && grep -qE '^[[:space:]]*FILES=\(' "$build"; then
    snippet=$(awk '/^[[:space:]]*(\[\[.*\]\][[:space:]]*&&[[:space:]]*)?FILES\+?=\(/ { on = 1 }
                   on { print } on && /\)[[:space:]]*$/ { on = 0 }' "$build")
    for a in "${lib_arches[@]}"; do
        list=$(ARCH="$a" bash -c "set -e"$'\n'"$snippet"$'\nprintf "%s " "${FILES[@]}"' 2> /dev/null) && files_for[$a]=" $list"
    done
    # libs.<arch>/ may only hold what build.sh copies: FILES for that arch, or a lib named (or
    # globbed, liballegro*.so.5.2) elsewhere in build.sh (libs the port builds, see legoisland).
    # Anything else was left by an older build (the tarball extracts over the port folder);
    # --fix removes it, and the checks below treat it as gone.
    mapfile -t named < <(awk '/^[[:space:]]*(\[\[.*\]\][[:space:]]*&&[[:space:]]*)?FILES\+?=\(/ { on = 1 }
                             !on { print } on && /\)[[:space:]]*$/ { on = 0 }' "$build" \
        | grep -oE '[A-Za-z0-9_.*+-]+\.so([.*][A-Za-z0-9_.*]*)?' | sort -u)
    for a in "${lib_arches[@]}"; do
        [[ -n "${files_for[$a]+x}" ]] || continue   # FILES did not evaluate: keep everything
        while IFS= read -r -d '' f; do
            name="${f##*/}" keep=""
            [[ "${files_for[$a]}" == *" $name "* ]] && keep=1
            for p in "${named[@]}"; do
                # shellcheck disable=SC2053  # $p is a glob on purpose
                [[ -z "$keep" && "$name" == $p ]] && keep=1
            done
            [[ -n "$keep" ]] && continue
            stale[$f]=1
            if fixing; then
                fixit --fix "remove libs.$a/$name: build.sh does not copy it for $a (left from an older build)" rm -f "$f"
            else
                warn "libs.$a/$name is not copied by build.sh for $a (left from an older build): remove it (or run with --fix)"
            fi
        done < <(find "$dir/libs.$a" -maxdepth 1 \( -type f -o -type l \) \( -name '*.so' -o -name '*.so.*' \) -print0)
    done
fi

elfs=()
while IFS= read -r -d '' f; do
    rel="${f#"$dir"/}" name="${f##*/}" drop=""
    [[ -n "${stale[$f]:-}" ]] && continue   # reported above (--fix removed it)
    if [[ "$name" == *.so || "$name" == *.so.* ]]; then
        for b in "${banned[@]}"; do
            [[ "$name" =~ ${b%%$'\t'*} ]] && err "bundles $rel: ${b#*$'\t'}"
        done
        [[ "$name" =~ $gl_re && "$rel" != gl4es.*/* ]] && err "bundles $rel: libGL/libEGL only belong in a gl4es.<arch>/ folder"
        [[ "$name" == libSDL3.so* ]] && ! grep -qa SDL3SHIM_ "$f" \
            && err "bundles $rel, upstream SDL3: ship libSDL3.so.0 from the sdl3-sdl2-backend shim (github.com/bmdhacks/SDL/tree/sdl2-backend), which hands video, audio and input to the CFW's SDL2"
        if [[ "$name" =~ $common_re ]]; then
            # --test lists the removal too (as SC2188 above), so it is not also a warning
            if [[ -n "$bloat" || "$fix" == --test ]]; then
                fixit --fix-bloat "remove $rel: CFWs already ship it (also drop it from FILES in build.sh)" rm -f "$f"
                [[ "$fix" == --test ]] || continue
                drop=1   # --test: still checked as a binary, but needs no license
            else
                warn "bundles $rel: CFWs already ship it, bundling only bloats the port (--fix-bloat removes it)"
            fi
        fi
        [[ -n "$drop" ]] || libfiles+=("$rel")
    fi
    is_elf "$f" || continue
    machine=$(readelf -h "$f" 2> /dev/null | sed -n 's/^ *Machine: *//p')
    arch="${machine_arch[$machine]:-}"
    [[ -n "$arch" ]] || { err "$rel is an ELF file for \"$machine\", which PortMaster does not run"; continue; }
    [[ "$port_arches" == *" $arch "* ]] || err "$rel is $arch but port.json attr.arch does not list $arch"
    # the arch named by a .<arch> suffix or a libs.<arch>/ or gl4es.<arch>/ folder must match the ELF
    tag=""
    if [[ "$rel" =~ (^|/)(libs|gl4es)\.([a-z0-9_]+)/ ]]; then
        dirtag="${BASH_REMATCH[3]}"
        [[ "$dirtag" =~ $arches_re ]] && tag="$dirtag"
    fi
    [[ -z "$tag" && "${name##*.}" =~ $arches_re ]] && tag="${name##*.}"
    [[ -n "$tag" && "$tag" != "$arch" ]] && err "$rel is named for $tag but is a $arch binary"
    bundled[$arch/$name]=1
    elfs+=("$arch"$'\t'"$f")
done < <(find "$dir" \( -type f -o -type l \) -print0)

# every bundled library needs licenses/LICENSE.<component>.txt. The component is the lib name
# without lib/.so/version (libSDL2_image-2.0.so.0 -> SDL2_image); it matches a license when
# one name starts with the other (libvorbisfile -> LICENSE.libvorbis.txt), case and
# punctuation ignored, or through license_aliases in port_rules.json (libcrypto -> openssl).
if [[ -d "$dir/licenses" ]]; then
    norm() { local s="${1,,}"; s="${s#lib}"; echo "${s//[^a-z0-9]/}"; }
    declare -A lic_alias=() lic_name=() lic_missing=()
    while IFS=$'\t' read -r k v; do lic_alias[$(norm "$k")]=$(norm "$v"); lic_name[$(norm "$k")]="$v"; done \
        < <(jq -r '.license_aliases // {} | to_entries[] | "\(.key)\t\(.value)"' "$rules")
    lics=()
    while IFS= read -r l; do lics+=("$(norm "$l")"); done \
        < <(find "$dir/licenses" -maxdepth 1 -type f -name 'LICENSE.*.txt' -printf '%f\n' | sed 's/^LICENSE\.\(.*\)\.txt$/\1/')
    for rel in "${libfiles[@]}"; do
        comp="${rel##*/}"; comp="${comp%%.so*}"; comp="${comp#lib}"
        [[ "$comp" =~ ^(.*[^0-9.])-[0-9][0-9.]*$ ]] && comp="${BASH_REMATCH[1]}"
        c=$(norm "$comp"); want_lic="${lic_name[$c]:-$comp}"; c="${lic_alias[$c]:-$c}"
        ok=""
        for l in "${lics[@]}"; do
            if [[ "$c" == "$l" ]] || { (( ${#l} >= 3 )) && [[ "$c" == "$l"* ]]; } || { (( ${#c} >= 3 )) && [[ "$l" == "$c"* ]]; }; then
                ok=1; break
            fi
        done
        [[ -n "$ok" ]] || lic_missing[$want_lic]+=" $rel"
    done
    # license_urls (name -> URL), matched the same way as license file names
    lic_match() { [[ "$1" == "$2" ]] || { (( ${#2} >= 3 )) && [[ "$1" == "$2"* ]]; } || { (( ${#1} >= 3 )) && [[ "$2" == "$1"* ]]; }; }
    mapfile -t lic_urls < <(jq -r '.license_urls // {} | to_entries[] | "\(.key)\t\(.value)"' "$rules")
    fetch_license() {   # url dest: refuse empty files and HTML error pages
        local tmp; tmp=$(mktemp)
        if curl -fsSL --max-time 30 "$1" -o "$tmp" && [[ -s "$tmp" ]] && ! head -c 512 "$tmp" | grep -qiE '<!doctype|<html'; then
            cp "$tmp" "$2" && chmod 644 "$2"; rm -f "$tmp"
        else
            rm -f "$tmp"; return 1
        fi
    }
    for k in "${!lic_missing[@]}"; do
        c=$(norm "$k") name="" url=""
        for e in "${lic_urls[@]}"; do
            lic_match "$c" "$(norm "${e%%$'\t'*}")" && { name="${e%%$'\t'*}"; url="${e#*$'\t'}"; break; }
        done
        if [[ -n "$url" && ( -n "$license" || "$fix" == --test ) ]]; then
            fixit --fix-license "fetch licenses/LICENSE.$name.txt for${lic_missing[$k]} from $url" \
                fetch_license "$url" "$dir/licenses/LICENSE.$name.txt" \
                || warn "could not download $url: add licenses/LICENSE.$name.txt for${lic_missing[$k]} by hand"
        else
            warn "no license for bundled${lic_missing[$k]}: add licenses/LICENSE.${name:-$k}.txt${license:+ (no URL in license_urls)}${url:+ (--fix-license fetches it)}"
        fi
    done
fi

# every NEEDED library should be bundled for that arch or be one the CFWs provide
for e in "${elfs[@]}"; do
    arch="${e%%$'\t'*}" f="${e#*$'\t'}"
    while IFS= read -r n; do
        [[ "$n" =~ $provided_re || -n "${bundled[$arch/$n]:-}" ]] || unresolved[$arch/$n]+=" ${f#"$dir"/}"
    done < <(readelf -d "$f" 2> /dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
done

# which libs.<arch>/ files each arch really loads: follow NEEDED from the binaries (every ELF
# outside libs.<arch>/) through the bundled libs. A lib whose file name or SONAME appears as a
# string in a loaded ELF counts as dlopen'd (e.g. D/derelict bindings); so do dlopen_libs in
# port_rules.json. Copies sharing a SONAME (libbz2.so.1 + libbz2.so.1.0) are loaded together.
dlopen_re=$(jq -r '.dlopen_libs // [] | join("|")' "$rules")
declare -A libat=() soname=() reached=() wanted=()   # wanted: arch/name NEEDED by a loaded ELF
queue=() libs=() loaded=()
for e in "${elfs[@]}"; do
    arch="${e%%$'\t'*}" f="${e#*$'\t'}" rel="${f#"$dir"/}"
    if [[ "$rel" == libs."$arch"/* ]]; then
        libs+=("$e")
        libat[$arch/${f##*/}]+="$f"$'\n'
        so=$(readelf -d "$f" 2> /dev/null | sed -n 's/.*(SONAME).*\[\(.*\)\]/\1/p')
        soname[$f]="$so"
        [[ -n "$so" && "$so" != "${f##*/}" ]] && libat[$arch/$so]+="$f"$'\n'
    else
        queue+=("$e"); loaded+=("$f")
    fi
done
reach() {   # arch name: mark every bundled file with that name/SONAME as loaded
    local lf
    while IFS= read -r lf; do
        [[ -n "$lf" && -z "${reached[$lf]:-}" ]] || continue
        reached[$lf]=1; queue+=("$1"$'\t'"$lf"); loaded+=("$lf")
    done <<< "${libat[$1/$2]:-}"
}
while :; do
    while (( ${#queue[@]} )); do
        e="${queue[0]}"; queue=("${queue[@]:1}")
        arch="${e%%$'\t'*}" f="${e#*$'\t'}"
        [[ -n "${soname[$f]:-}" ]] && reach "$arch" "${soname[$f]}"
        while IFS= read -r n; do wanted[$arch/$n]=1; reach "$arch" "$n"; done \
            < <(readelf -d "$f" 2> /dev/null | sed -n 's/.*(NEEDED).*\[\(.*\)\]/\1/p')
    done
    for e in "${libs[@]}"; do   # dlopen'd: named in a loaded ELF other than itself
        arch="${e%%$'\t'*}" f="${e#*$'\t'}" name="${f##*/}"
        [[ -z "${reached[$f]:-}" ]] || continue
        others=()
        for l in "${loaded[@]}"; do [[ "$l" == "$f" ]] || others+=("$l"); done
        if [[ -n "$dlopen_re" && "$name" =~ $dlopen_re ]] \
            || grep -qaF -e "$name" ${soname[$f]:+-e "${soname[$f]}"} "${others[@]}" 2> /dev/null; then
            reach "$arch" "$name"
        fi
    done
    (( ${#queue[@]} )) || break
done
in_files() { [[ "${files_for[$1]:-}" == *" $2 "* ]]; }   # arch name
for k in "${!unresolved[@]}"; do
    in_files "${k%%/*}" "${k#*/}" && continue   # in FILES: the FILES check below says rebuild
    # a warning: many CFWs have more than cfw_provided lists; test_port.sh's ldd on devices is the proof
    warn "${k#*/} (${k%%/*}) is needed by${unresolved[$k]} but not bundled or in cfw_provided: check ldd on devices"
done

for e in "${libs[@]}"; do
    arch="${e%%$'\t'*}" f="${e#*$'\t'}" name="${f##*/}"
    if [[ -n "${reached[$f]:-}" ]] || [[ -n "$dlopen_re" && "$name" =~ $dlopen_re ]]; then
        loaded_name[$arch/$name]=1 loaded_name[$name]=1
        [[ -n "${reached[$f]:-}" ]] && used_by_arch[$arch]+=" $name"
    fi
done
for e in "${libs[@]}"; do
    arch="${e%%$'\t'*}" f="${e#*$'\t'}" rel="${f#"$dir"/}" name="${f##*/}"
    if [[ -n "${loaded_name[$arch/$name]:-}" ]]; then
        :
    elif in_files "$arch" "$name"; then
        # loaded on another arch: the FILES check below says to move it to that arch's block
        [[ -n "${loaded_name[$name]:-}" ]] && continue
        warn "$rel is not loaded: not NEEDED by or named in the binary or another bundled lib (drop it from FILES for $arch in build.sh, or add it to dlopen_libs if it is dlopen'd)"
    else
        warn "$rel is not loaded: not NEEDED by or named in the binary or another bundled lib, and not in FILES in build.sh (stale from an older build, or copied some other way: remove it, or add it to dlopen_libs if it is dlopen'd)"
    fi
done
for arch in "${!used_by_arch[@]}"; do
    note "$arch loads from libs.$arch:$(tr ' ' '\n' <<< "${used_by_arch[$arch]}" | sort | tr '\n' ' ' | sed 's/ $//')"
done

# FILES entries must be bundled and loaded on every arch that copies them; an entry only one
# arch has or loads belongs in that arch's [[ ${ARCH} == "<arch>" ]] && FILES+=( ) block.
# common_libs are left to the --fix-bloat message.
if (( ${#files_for[@]} )); then
    declare -A seen=()
    for a in "${lib_arches[@]}"; do
        for n in ${files_for[$a]}; do
            [[ -z "${seen[$n]:-}" && ! "$n" =~ $common_re ]] || continue
            seen[$n]=1
            copied=() bundled_in=() used_in=()
            for b in "${lib_arches[@]}"; do
                in_files "$b" "$n" && copied+=("$b")
                [[ -e "$dir/libs.$b/$n" ]] && bundled_in+=("$b")
                [[ -n "${loaded_name[$b/$n]:-}" ]] && used_in+=("$b")
            done
            if (( ${#bundled_in[@]} == 0 && ${#used_in[@]} == 0 )); then
                needed_in=()
                for b in "${copied[@]}"; do
                    [[ -n "${wanted[$b/$n]:-}" ]] || [[ -n "$dlopen_re" && "$n" =~ $dlopen_re ]] && needed_in+=("$b")
                done
                if (( ${#needed_in[@]} )); then
                    warn "build.sh FILES copies $n but no libs.<arch>/ has it although ${needed_in[*]} needs it: rebuild (or it is missing on the builder)"
                else
                    warn "build.sh FILES copies $n for ${copied[*]} but nothing NEEDs it: drop it from FILES"
                fi
                continue
            fi
            for b in "${copied[@]}"; do
                [[ -e "$dir/libs.$b/$n" ]] && continue
                if [[ -n "${wanted[$b/$n]:-}" ]]; then
                    warn "build.sh FILES copies $n for $b and $b NEEDs it, but libs.$b/ has none: rebuild (or it is missing on the $b builder)"
                elif (( ${#used_in[@]} )); then
                    warn "build.sh FILES copies $n for $b but libs.$b/ has none and only ${used_in[*]} loads it: move it to a [[ \${ARCH} == \"${used_in[0]}\" ]] && FILES+=( ) block"
                else
                    warn "build.sh FILES copies $n for $b but $b does not need it: drop it from FILES for $b"
                fi
            done
            if (( ${#copied[@]} > 1 && ${#used_in[@]} == 1 && ${#bundled_in[@]} == ${#copied[@]} )); then
                warn "build.sh FILES copies $n for ${copied[*]} but only ${used_in[0]} loads it: move it to a [[ \${ARCH} == \"${used_in[0]}\" ]] && FILES+=( ) block"
            fi
        done
    done
fi

for f in "$dir"/*.aarch64 "$dir"/*.x86_64; do
    is_elf "$f" || continue
    readelf -W --dyn-syms "$f" 2> /dev/null | awk '$7 != "UND" && $8 == "SDL_Init"' | grep -q . \
        && err "${f#"$dir"/} has SDL2 linked in statically: link against the system libSDL2"
done

# Love2D (love_11.5: settings launcher, extract screen, controls.love) needs libtheoradec, which
# AmberELEC (aarch64) lacks, and Ubuntu's build NEEDS libcairo (X11/xcb), which most CFWs lack.
# The builder image has one without cairo in /usr/lib/aarch64-linux-gnu.
theora="$dir/libs.aarch64/libtheoradec.so.1"
if [[ "$port_arches" == *" aarch64 "* ]] && grep -q 'love_11\.5' "$root/$launcher" 2> /dev/null; then
    if [[ ! -e "$theora" ]]; then
        err "$launcher runs Love2D (love_11.5) but libs.aarch64/libtheoradec.so.1 is missing (AmberELEC lacks it): add it to FILES for aarch64 in build.sh and copy it from /usr/lib/aarch64-linux-gnu"
    elif readelf -d "$theora" 2> /dev/null | grep -qi 'libcairo'; then
        err "libs.aarch64/libtheoradec.so.1 NEEDS libcairo (Ubuntu's build): rebuild to bundle the builder image's own copy without cairo"
    fi
fi

# ---------------------------------------------------------------- glibc
# min_glibc must be the highest GLIBC_x.y any aarch64 binary or bundled lib asks for (blank
# when that is 2.17, the first aarch64 glibc): PortMaster hides the port on older devices.
vle() { [[ "$(printf '%s\n%s\n' "$1" "$2" | sort -V | head -n 1)" == "$1" ]]; }
need="" need_file=""
while IFS= read -r f; do
    is_elf "$f" || continue
    v=$(readelf -W --version-info "$f" 2> /dev/null | grep -o 'GLIBC_[0-9][0-9.]*' | sed 's/GLIBC_//' | sort -uV | tail -n 1)
    [[ -n "$v" ]] && { [[ -z "$need" ]] || ! vle "$v" "$need"; } && { need="$v"; need_file="${f#"$dir"/}"; }
done < <(printf '%s\n' "$dir"/*.aarch64; find "$dir/libs.aarch64" -type f 2> /dev/null)
min=$(jq -r '.attr.min_glibc // ""' "$pj")
if [[ -z "$need" ]]; then
    jq -e '.attr.arch | index("aarch64")' "$pj" > /dev/null && warn "no aarch64 binaries in $dir (not built yet?)"
else
    want="$need"; vle "$need" 2.17 && want=""
    if [[ "$min" != "$want" ]] && fixing; then
        fixit --fix "set attr.min_glibc from \"$min\" to \"$want\" ($need_file needs GLIBC_$need)" set_min_glibc "$want"
    elif [[ "$min" != "$want" ]]; then
        if [[ -n "$min" ]] && vle "$need" "$min"; then
            warn "attr.min_glibc is $min but the aarch64 binaries only need ${want:-nothing above 2.17} (devices in between are excluded)"
        else
            err "attr.min_glibc is ${min:-empty} but $need_file needs GLIBC_$need: set it to \"$want\" (or run with --fix)"
        fi
    fi
fi

# ---------------------------------------------------------------- runtimes
# love_11.5 ships inside PortMaster itself (PortMaster/runtimes/), so it is not a runtimes.json key
builtin_runtimes='love_11.5'
mapfile -t runtimes < <(jq -r '.attr.runtime // [] | if type == "array" then .[] else "NOT_AN_ARRAY" end' "$pj")
if (( ${#runtimes[@]} )); then
    rj=$(curl -sfL --max-time 20 https://raw.githubusercontent.com/PortsMaster/PortMaster-New/main/runtimes/runtimes.json)
    for r in "${runtimes[@]}"; do
        if [[ "$r" == NOT_AN_ARRAY ]]; then err "attr.runtime must be a JSON array"
        elif [[ " $builtin_runtimes " == *" $r "* ]] && fixing; then
            fixit --fix "remove $r from attr.runtime (it ships with PortMaster)" drop_runtime "$r"
        elif [[ " $builtin_runtimes " == *" $r "* ]]; then warn "attr.runtime lists $r, which ships with PortMaster and is not in runtimes.json: remove it (or run with --fix)"
        elif [[ -z "$rj" ]]; then warn "could not download runtimes.json, attr.runtime $r not checked"
        elif ! jq -e --arg r "$r" 'has($r)' <<< "$rj" > /dev/null; then err "attr.runtime $r is not a key in PortMaster's runtimes.json"
        fi
    done
fi

# ---------------------------------------------------------------- JPEG/WebP screenshot and cover
# gameinfo.xml and PortMaster want screenshot.png and cover.png: --fix converts a screenshot/cover
# saved as .jpg/.jpeg/.webp (when there is no .png) and removes the original; the image checks
# further down then letterbox and shrink the PNG.
im=$(command -v magick || command -v convert || true)
to_png() { "$im" "$1" "$2" && rm -f "$1"; }
for img in screenshot cover; do
    [[ -f "$dir/$img.png" ]] && continue
    for src in "$dir/$img".{jpg,jpeg,webp,JPG,JPEG}; do
        [[ -f "$src" ]] || continue
        if fixing && [[ -n "$im" ]]; then
            fixit --fix "convert ${src#"$dir"/} to $img.png" to_png "$src" "$dir/$img.png"
        else
            err "${src#"$dir"/} must be a PNG named $img.png (or run with --fix)"
        fi
        break
    done
done

# ---------------------------------------------------------------- gameinfo.xml
gi="$dir/gameinfo.xml"
if [[ -f "$gi" ]]; then
    while IFS= read -r l; do err "$l"; done < <(python3 -I - "$gi" "$root" "./$launcher" "$(jq -r '.gameinfo_tags | join(" ")' "$rules")" <<'EOF'
import os, re, sys, xml.etree.ElementTree as ET
gi, root, launcher, tags = sys.argv[1:]
try:
    top = ET.parse(gi).getroot()
except ET.ParseError as e:
    sys.exit(print("gameinfo.xml is not valid XML: %s" % e))
if top.tag != "gameList":
    print("gameinfo.xml root element is <%s>, it must be <gameList>" % top.tag)
games = top.findall("game")
for g in games:
    if (g.findtext("path") or "") != launcher:
        print("gameinfo.xml <path> is %r, the launcher is %r" % (g.findtext("path"), launcher))
    missing = [t for t in tags.split() if not (g.findtext(t) or "").strip()]
    if missing:
        print("gameinfo.xml is missing <%s>" % ">, <".join(missing))
    date = (g.findtext("releasedate") or "").strip()
    if date and not re.fullmatch(r"\d{8}T\d{6}", date):
        print("gameinfo.xml <releasedate> is %r, use YYYYMMDDT000000" % date)
    for tag in ("image", "video", "thumbnail", "marquee"):
        v = g.findtext(tag)
        if v and not os.path.exists(os.path.join(root, v)):
            print("gameinfo.xml <%s> %s does not exist" % (tag, v))
if not games:
    print("gameinfo.xml has no <game>")
EOF
)
else
    err "no gameinfo.xml"
fi

# ---------------------------------------------------------------- licenses
if [[ -d "$dir/licenses" ]]; then
    find "$dir/licenses" -mindepth 1 -type d | grep -q . && err "licenses/ has subfolders: keep it flat"
    # --fix renames LICENSE_x(.txt|.md) / LICENSE-x / COPYING_x to LICENSE.x.txt; other names need a component
    odd=""
    while IFS= read -r l; do
        new=""
        [[ "$l" =~ ^(LICEN[SC]E|COPYING)[_-](.+)$ ]] && new="LICENSE.${BASH_REMATCH[2]%.*}.txt"
        [[ -n "$new" && "${BASH_REMATCH[2]}" != *.* ]] && new="LICENSE.${BASH_REMATCH[2]}.txt"
        if fixing && [[ -n "$new" && ! -e "$dir/licenses/$new" ]]; then
            fixit --fix "rename licenses/$l to $new" mv "$dir/licenses/$l" "$dir/licenses/$new"
        else
            odd+="$l "
        fi
    done < <(find "$dir/licenses" -maxdepth 1 -type f ! -name 'LICENSE.*.txt' ! -name .gitkeep -printf '%f\n')
    [[ -n "$odd" ]] && warn "licenses/ names should be LICENSE.<component>.txt: $odd"
    find "$dir/licenses" -maxdepth 1 -type f ! -name .gitkeep | grep -q . || err "licenses/ is empty"
else
    err "no licenses/ folder"
fi

# The game's licence should be upstream's: check_port_rules.py only checks file names, so a
# licence copied from a font or another game passes it. When no file in licenses/ holds (ignoring
# whitespace; a combined file may add other licences) the main licence file (LICENSE, COPYING, ...: not
# a component's LICENSE-x) of upstream's source (top level and one folder down: fetch_source.sh's
# source/, else check_updates.sh's archive), warn. Warning only: the port may need an older text,
# a combined file or the developer's permission instead.
up_tmp=$(mktemp -d)
up_src="new_ports/$port/source"
up_re='^[^/]+(/[^/]+)?/(licen[cs]e|copying|unlicense)(\.(txt|md))?$'
if [[ -d "$up_src" ]]; then
    while IFS= read -r f; do
        mkdir -p "$up_tmp/x/$(dirname "$f")" && cp "$up_src/$f" "$up_tmp/x/$f"
    done < <(cd "$up_src" && find . -maxdepth 2 -type f | sed 's|^\./||' | sed 's|^|x/|' | grep -iE "$up_re" | sed 's|^x/||')
else
    for arc in "new_ports/$port"/source.tar.gz "new_ports/$port"/source.zip; do
        [[ -f "$arc" ]] || continue
        if [[ "$arc" == *.zip ]]; then
            mapfile -t up_files < <(unzip -Z1 "$arc" 2>/dev/null | grep -iE "$up_re")
            (( ${#up_files[@]} )) && unzip -qo "$arc" "${up_files[@]}" -d "$up_tmp" > /dev/null 2>&1
        else
            mapfile -t up_files < <(tar -tzf "$arc" 2>/dev/null | grep -iE "$up_re")
            (( ${#up_files[@]} )) && tar -xzf "$arc" -C "$up_tmp" "${up_files[@]}" 2>/dev/null
        fi
        break
    done
fi
mapfile -t up_lics < <(find "$up_tmp" -type f | sort)
if (( ${#up_lics[@]} )) && [[ -d "$dir/licenses" ]]; then
    squash() { tr -s '[:space:]' ' ' < "$1" | sed 's/^ //; s/ $//'; }
    same=""
    while IFS= read -r f; do
        text=$(squash "$f")
        for u in "${up_lics[@]}"; do
            up=$(squash "$u")
            [[ -n "$up" && "$text" == *"$up"* ]] && { same=1; break 2; }
        done
    done < <(find "$dir/licenses" -maxdepth 1 -type f ! -name .gitkeep)
    [[ -n "$same" ]] || warn "no file in licenses/ matches upstream's licence ($(for f in "${up_lics[@]}"; do printf '%s ' "${f#"$up_tmp"/*/}"; done | sed 's/ $//')): check the game's licence is upstream's current text"
fi
rm -rf "$up_tmp"

# ---------------------------------------------------------------- README.md
# Reviewers want to know how the binary was built: the README ends with a ## Compile
# section (build command, upstream source, recipe folder). Only added when missing.
add_compile_section() {
    local repo build url
    if [[ -n "${GITHUB_SERVER_URL:-}" && -n "${GITHUB_REPOSITORY:-}" ]]; then
        repo="$GITHUB_SERVER_URL/$GITHUB_REPOSITORY"
    else
        repo=$(git remote get-url origin 2> /dev/null | sed -E 's#^git@github\.com:#https://github.com/#; s#://[^/@]*@#://#; s#\.git$##')
    fi
    [[ -n "$repo" ]] || return 1
    build=$(jq -r '.source.port_build // empty' "$recipe" 2> /dev/null)
    url=$(jq -r '.source.port_url // empty' "$recipe" 2> /dev/null)
    local src="upstream source"
    if [[ "$url" =~ ^[A-Za-z0-9_.-]+/[A-Za-z0-9_.-]+$ ]]; then src="[$url](https://github.com/$url)"
    elif [[ -n "$url" ]]; then src="[$url]($url)"; fi
    local rdir="recipes/ports/$port"
    [[ -n "$(tail -c1 "$readme")" ]] && echo >> "$readme"
    [[ -n "$(tail -n1 "$readme")" ]] && echo >> "$readme"
    {
        printf '## Compile\n\n'
        printf 'Built with [PortMaster-Build-Templates](%s) from %s. ' "$repo" "$src"
        printf 'The recipe folder [%s](%s/tree/main/%s) holds `build.sh`, which reads `recipe.json` and applies the patches and files in that folder' "$rdir" "$repo" "$rdir"
        if [[ -n "$build" ]]; then
            printf ' before running the build command:\n\n```sh\n%s\n```\n' "$build"
        else
            printf '. The build steps are in `build.sh`.\n'
        fi
    } >> "$readme"
}
readme="$dir/README.md"
if [[ -f "$readme" ]] && ! grep -qiE '^##[[:space:]]*compile' "$readme"; then
    if fixing; then
        fixit --fix "add ## Compile section to README.md" add_compile_section
    else
        warn "README.md has no ## Compile section (or run with --fix)"
    fi
fi

# README.md layout (readme_sections in port_rules.json): PortMaster-New's template has
# ## Notes, ## Controls, ## Compile in that order and nothing else at that level.
# ## headings inside ``` code blocks are ignored.
# --fix rewrites it in the template's order: text above the first ## stays on top, each
# template section keeps its body (a heading that starts with the name, or Compiling for
# Compile, becomes the name), and every other ## section moves under ## <first> as ### (its own
# ### headings become ####). Missing sections are not invented.
readme_layout() {   # readme_layout FILE: print FILE in the template's layout
    awk -v want="$(IFS=$'\t'; echo "${want[*]}")" '
        function trim(s) { sub(/^([ \t]*\n)+/, "", s); sub(/(\n[ \t]*)+$/, "", s); return s }
        BEGIN { n = split(want, w, "\t"); cur = "pre" }
        /^[[:space:]]*```/ { code = !code }
        !code && /^##[^#]/ {
            h = $0; sub(/^##[[:space:]]*/, "", h); sub(/[[:space:]#]*$/, "", h)
            cur = ""
            lh = tolower(h)
            for (i = 1; i <= n; i++) {
                lw = tolower(w[i])
                if (index(lh, lw) == 1 || lh == substr(lw, 1, length(lw) - 1) "ing") { cur = "w" i; break }
            }
            if (cur == "") { cur = "x" (++nx); head[cur] = h }
            next
        }
        { line = $0; if (!code && cur ~ /^x/ && line ~ /^###/) line = "#" line; body[cur] = body[cur] line "\n" }
        END {
            out = trim(body["pre"])
            for (i = 1; i <= n; i++) {
                if (!(("w" i) in body) && !(i == 1 && nx)) continue
                b = trim(body["w" i])
                if (i == 1) for (j = 1; j <= nx; j++) b = b (b == "" ? "" : "\n\n") "### " head["x" j] "\n\n" trim(body["x" j])
                out = out (out == "" ? "" : "\n\n") "## " w[i] "\n\n" trim(b)
            }
            print out
        }' "$1"
}
readme_headings() {   # the ## headings of stdin, outside code blocks
    awk '/^[[:space:]]*```/ { code = !code; next }
        !code && /^##[^#]/ { sub(/^##[[:space:]]*/, ""); sub(/[[:space:]#]*$/, ""); print }'
}
if [[ -f "$readme" ]]; then
    mapfile -t want < <(jq -r '.readme_sections // [] | .[]' "$rules")
    mapfile -t have < <(readme_headings < "$readme")
    if (( ${#want[@]} )) && fixing; then
        fixed=$(readme_layout "$readme")
        mapfile -t new < <(readme_headings <<< "$fixed")
        # only rewrite when the headings change (not for blank-line differences)
        if [[ "${have[*]}" != "${new[*]}" ]]; then
            fixit --fix "README.md sections: $(printf '## %s, ' "${have[@]}" | sed 's/, $//') -> $(printf '## %s, ' "${new[@]}" | sed 's/, $//')" \
                eval 'printf "%s\n" "$fixed" > "$readme"'
            have=("${new[@]}")
        fi
    fi
    if (( ${#want[@]} )); then
        tmpl="$(printf '## %s / ' "${want[@]}")"; tmpl="${tmpl% / }"
        problems=()
        [[ "${have[0]:-}" == "${want[0]}" ]] \
            || problems+=("it starts with '## ${have[0]:-(no ## heading)}' instead of '## ${want[0]}'")
        missing=() extra=() order=()
        for w in "${want[@]}"; do
            printf '%s\n' "${have[@]}" | grep -qxiF -- "$w" || missing+=("## $w")
        done
        for h in "${have[@]}"; do
            printf '%s\n' "${want[@]}" | grep -qxiF -- "$h" && order+=("$h") || extra+=("## $h")
        done
        (( ${#missing[@]} )) && problems+=("missing $(IFS=,; echo "${missing[*]}" | sed 's/,/, /g')")
        (( ${#extra[@]} )) && problems+=("extra $(IFS=,; echo "${extra[*]}" | sed 's/,/, /g') (merge into ## ${want[0]} or make them ###)")
        # the template's sections that are present must keep the template's order
        expected=()
        for w in "${want[@]}"; do
            for h in "${order[@]}"; do [[ "${h,,}" == "${w,,}" ]] && { expected+=("$h"); break; }; done
        done
        uniq_order=()
        for h in "${order[@]}"; do
            [[ " ${uniq_order[*],,} " == *" ${h,,} "* ]] || uniq_order+=("$h")
        done
        [[ "${uniq_order[*],,}" == "${expected[*],,}" ]] || problems+=("sections are out of order")
        (( ${#problems[@]} )) && warn "README.md doesn't follow the template ($tmpl): $(IFS=';'; echo "${problems[*]}" | sed 's/;/; /g'). https://portmaster.games/tools/markdown-generator/ builds one"
    fi
fi

# ---------------------------------------------------------------- screenshot and cover
# PortMaster wants both under 100 kB and 640x480 (pmcheck errors on either size). --fix letterboxes
# them to 640x480 and re-encodes oversized images with fewer palette colours
# (pngquant if installed, else ImageMagick) until they fit.
max_bytes=100000
png_size() { od -An -tu1 -j16 -N8 "$1" | awk '{printf "%dx%d", $1*16777216+$2*65536+$3*256+$4, $5*16777216+$6*65536+$7*256+$8}'; }
# the trial encodes go to a temp file outside the port; --test only reports the size reached
shrink_png() {
    local f="$1" tmp c
    tmp=$(mktemp --suffix=.png)
    for c in 256 128 64 32 16; do
        if command -v pngquant > /dev/null; then
            pngquant --force --strip --speed 1 --output "$tmp" "$c" -- "$f" || continue
        elif [[ -n "$im" ]]; then
            "$im" "$f" -strip +dither -colors "$c" -define png:compression-level=9 "PNG8:$tmp" || continue
        else
            rm -f "$tmp"; note "pngquant or ImageMagick is needed to shrink ${f#"$dir"/}"; return 1
        fi
        if (( $(stat -c%s "$tmp") < max_bytes )); then
            # cp keeps the PNG's own mode (mktemp files are 600)
            fixit --fix "shrink ${f#"$dir"/} from $(( $(stat -c%s "$f") / 1024 )) to $(( $(stat -c%s "$tmp") / 1024 )) kB ($c colours)" cp "$tmp" "$f"
            rm -f "$tmp"; return 0
        fi
    done
    rm -f "$tmp"
    return 1
}
for img in screenshot.png cover.png; do
    f="$dir/$img"
    if [[ ! -f "$f" ]]; then warn "no $img (make_images.sh creates a placeholder)"; continue; fi
    if [[ "$(png_size "$f")" != 640x480 ]]; then
        if fixing && [[ -n "$im" ]]; then
            fixit --fix "letterbox $img from $(png_size "$f") to 640x480" \
                "$im" "$f" -resize 640x480 -background black -gravity center -extent 640x480 "$f"
        else
            err "$img is $(png_size "$f"), it must be 640x480 (or run with --fix)"
        fi
    fi
    if (( $(stat -c%s "$f") >= max_bytes )); then
        if fixing; then
            shrink_png "$f" || err "$img is still $(( $(stat -c%s "$f") / 1024 )) kB after compression, it must be under 100 kB"
        else
            err "$img is $(( $(stat -c%s "$f") / 1024 )) kB, it must be under 100 kB (or run with --fix)"
        fi
    fi
    if grep -qa 'PortMaster placeholder' "$f"; then
        if [[ "$img" == screenshot.png ]] && jq -e .screenshot "$recipe" > /dev/null; then
            warn "$img is still the placeholder although recipe.json has a screenshot config: the Xvfb capture failed (see Capture screenshot)"
        else
            warn "$img is a generated placeholder: replace it before submitting (test_port.sh --screenshot DEV)"
        fi
    fi
done

# ---------------------------------------------------------------- pmcheck
# PortMaster-New's own checker, when installed (pipx install git+https://github.com/PortsMaster/pmcheck,
# pipx upgrade pmcheck; PMCHECK=/path/to/pmcheck for another copy). Runs after the fixes above, on
# the port folder. Advisory: all its findings (ERROR, WARN, INFO) are warnings here.
pmcheck=${PMCHECK:-$(command -v pmcheck || true)}
if [[ -z "$pmcheck" ]]; then
    note "pmcheck is not installed, skipped (pipx install git+https://github.com/PortsMaster/pmcheck)"
elif json=$("$pmcheck" "$root" --format json --warn-only 2> /dev/null) && jq -e .findings <<< "$json" > /dev/null 2>&1; then
    while IFS= read -r m; do warn "pmcheck $m"; done < <(jq -r '.findings[]
        | "\(.rule) (\(.severity)): "
          + (if .file then .file + (if .line then ":\(.line)" else "" end) + ": " else "" end)
          + (.message | gsub("\\s*\n\\s*"; " "))
          + (if .fix then " Fix: " + (.fix | gsub("\\s*\n\\s*"; " ")) else "" end)' <<< "$json")
else
    warn "pmcheck did not run ($pmcheck)"
fi

if [[ "$fix" == --test ]]; then
    for fl in "${fix_flags[@]}"; do
        [[ -n "${changed[$fl]:-}" ]] || continue
        echo "check_port: $port: to fix with $fl:"
        printf '%s' "${changed[$fl]}" | sed 's/^/    /'
    done
    echo "check_port: $port: --test: changes: $(change_counts); $errors error(s) and ${#warns[@]} warning(s) need a manual fix"
    (( errors )) && exit 1
    exit 0
fi
if (( errors )); then
    echo "check_port: $port: $errors error(s)"
    exit 1
fi
echo "check_port: $port: ok"
