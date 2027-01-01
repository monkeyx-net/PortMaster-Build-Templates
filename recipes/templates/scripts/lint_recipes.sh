#!/bin/bash
# lint_recipes.sh
#
# Static checks that a recipe can build, without building it. Catches what made auto-builds fail
# in the build container: no build.sh, a port_json that does not exist, a build.sh from the old
# layout (new_ports/build/<port>), includes missing from recipes/templates/includes/.
# Runs in lint.yml on every push, and in notify_updates.sh before an auto-build.
#
# Usage (from the repo root):
#   recipes/templates/scripts/lint_recipes.sh              # every recipe
#   recipes/templates/scripts/lint_recipes.sh soh sip2     # these recipes
# Prints one line per problem (as a GitHub error annotation in Actions); exits 1 if any.

set -uo pipefail
shopt -s nullglob

RECIPES_DIR="recipes/ports"
INCLUDES_DIR="recipes/templates/includes"
problems=0

problem() {
    problems=$((problems + 1))
    if [[ -n "${GITHUB_ACTIONS:-}" ]]; then
        echo "::error file=$RECIPES_DIR/$1/recipe.json::$1: $2"
    else
        echo "$1: $2"
    fi
}

lint() {
    local port="$1" dir="$RECIPES_DIR/$1" recipe pj build inc
    recipe="$dir/recipe.json"
    build="$dir/build.sh"
    if ! jq -e . "$recipe" > /dev/null 2>&1; then
        problem "$port" "recipe.json missing or not valid JSON"
        return
    fi
    [[ "$(jq -r '.name // ""' "$recipe")" == "$port.zip" ]] || problem "$port" "recipe name should be \"$port.zip\""

    pj=$(jq -r '.port_json // ""' "$recipe")
    if [[ "$pj" != "new_ports/$port/$port/$port/port.json" ]]; then
        problem "$port" "port_json should be new_ports/$port/$port/$port/port.json (is \"$pj\")"
    elif [[ ! -f "$pj" ]]; then
        problem "$port" "$pj does not exist: create the port folder (new_recipe.sh, or the PortMaster zip)"
    fi

    for key in port_url port_exe; do
        [[ -n "$(jq -r ".source.$key // \"\"" "$recipe")" ]] || problem "$port" "source.$key is empty"
    done

    if [[ ! -f "$build" ]]; then
        problem "$port" "no build.sh"
    else
        bash -n "$build" 2> /dev/null || problem "$port" "build.sh has a syntax error (bash -n)"
        grep -q 'new_ports/build/' "$build" \
            && problem "$port" "build.sh uses the old new_ports/build/<port> folder: the source is in new_ports/\${PORT_FOLDER}/source"
    fi

    while IFS= read -r inc; do
        [[ -z "$inc" || -f "$INCLUDES_DIR/$inc" ]] || problem "$port" "include $inc is not in $INCLUDES_DIR/"
    done < <(jq -r '.includes // [] | .[]' "$recipe")
}

if [[ $# -eq 0 ]]; then
    for d in "$RECIPES_DIR"/*/; do d="${d%/}"; set -- "$@" "${d##*/}"; done
fi
for port in "$@"; do
    lint "$port"
done

(( problems == 0 )) || { echo "lint_recipes: $problems problem(s)"; exit 1; }
echo "lint_recipes: $# recipe(s) ok"
