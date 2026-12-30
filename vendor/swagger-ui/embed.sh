#!/bin/sh
# Writes the Swagger UI files in a folder as Blood constants, because Blood cannot embed files.
# Usage: sh vendor/swagger-ui/embed.sh FOLDER
#   FOLDER holds swagger-ui.css and swagger-ui-bundle.js from the npm package swagger-ui-dist.
# For another version, also change the paths in tasks.blood, the page in docs.blood and the licence
# files here. A test checks that the paths, the hashes and the files agree.
set -eu

out=$(dirname "$0")

embed() {
    if ! [ -f "$1" ]; then
        echo "$1 is missing" >&2
        exit 1
    fi
    if grep -q '"##' "$1"; then
        echo "$1 contains \"##, which would end the raw string" >&2
        exit 1
    fi
    {
        printf '/// Swagger UI, unmodified, under the licence in this folder. Written by `embed.sh`; do not edit.\n'
        printf 'namespace blood_api_demo\n\n'
        printf 'pub const %s: str = r##"' "$2"
        cat "$1"
        printf '"##\n'
    } > "$out/$3"
}

embed "$1/swagger-ui.css" SWAGGER_UI_CSS swagger_ui_css.blood
embed "$1/swagger-ui-bundle.js" SWAGGER_UI_JS swagger_ui_js.blood
