default:
    @just --list

# Full quality gate. The single source of truth for the gates: pre-commit and CI call in
# here rather than listing recipes of their own.
ci: ci-hermetic lint

# The subset that needs neither DankMaterialShell nor a running Quickshell: this is what CI
# runs, because a GitHub runner has no DMS and therefore cannot resolve the QML imports
# (see scripts/qml-import-paths). Naming it here keeps the Justfile the single definition of
# both gates, with the difference between them explicit instead of duplicated in ci.yml.
ci-hermetic: fmt-check check-manifest test

# Formats the QML in place (qmlformat).
fmt:
    @find src -name '*.qml' -print0 2>/dev/null | xargs -0 -r qmlformat -i

# Checks formatting without modifying: fails if a file is not formatted.
fmt-check:
    #!/usr/bin/env bash
    set -euo pipefail
    fail=0
    while IFS= read -r -d '' f; do
        if ! diff -q "$f" <(qmlformat "$f") >/dev/null; then
            echo "not formatted: $f"; fail=1
        fi
    done < <(find src -name '*.qml' -print0 2>/dev/null)
    exit $fail

# Static QML lint (qmllint), with every import resolved through Quickshell's own generated
# VFS — see scripts/qml-import-paths for why `-I` alone cannot resolve DMS's qs.* modules.
# Fails on any finding. Needs DankMaterialShell installed (`dms` on PATH), and starts
# Quickshell for a few seconds when its cache is cold.
lint:
    #!/usr/bin/env bash
    set -euo pipefail
    # A failure here (DMS absent, quickshell absent, VFS unobtainable) aborts the recipe:
    # linting a subset in silence is the defect this whole change exists to remove.
    paths="$(scripts/qml-import-paths)"
    args=()
    while IFS= read -r p; do
        case "$p" in /*) args+=(-I "$p") ;; esac
    done <<<"$paths"
    if [ ${#args[@]} -eq 0 ]; then
        echo "lint: no import path resolved — refusing to lint without them" >&2
        exit 1
    fi
    mapfile -t files < <(find src -name '*.qml' | sort)
    if [ ${#files[@]} -eq 0 ]; then
        echo "lint: no QML file found under src/ — refusing to report a pass" >&2
        exit 1
    fi
    set +e
    raw="$(qmllint "${args[@]}" "${files[@]}" 2>&1)"
    rc=$?
    set -e
    # A non-zero exit means the LINTER failed — missing binary, crash, bad argument — not
    # that it found something. Judging only the output would let that pass green, which is
    # the very shape of bug this gate exists to remove.
    if [ "$rc" -ne 0 ]; then
        printf '%s\n' "$raw" >&2
        printf 'lint: qmllint exited %s — the linter did not run; this is not a pass\n' "$rc" >&2
        exit 1
    fi
    # Conversely qmllint exits 0 whatever it *finds*, so the findings are judged from its
    # output, never from its exit code. Every category qmllint enables by default counts, and
    # no line is filtered out: there is no baseline of tolerated warnings. The one exception
    # is written where it applies, as a `// qmllint disable` comment in the source
    # (CategorySettings.qml, findSettings).
    findings="$(printf '%s\n' "$raw" | grep -E 'Warning:|Error:|Info:' || true)"
    if [ -n "$findings" ]; then
        printf '%s\n' "$findings" >&2
        printf 'lint: %s finding(s) — this gate blocks at zero\n' "$(printf '%s\n' "$findings" | grep -c .)" >&2
        exit 1
    fi
    # Anything else qmllint printed is unexpected too: show it and fail rather than guess.
    if [ -n "$raw" ]; then
        printf '%s\n' "$raw" >&2
        echo "lint: qmllint printed output that is not a recognised finding — not a pass" >&2
        exit 1
    fi
    # Say so on success: a gate that is silent when it passes is indistinguishable from a
    # gate that did not run.
    printf 'lint: 0 findings over %s file(s), %s import path(s)\n' "${#files[@]}" "$(( ${#args[@]} / 2 ))"

# Check plugin.json against DankMaterialShell's published schema (vendored under
# tests/vendor/). The manifest is the only written contract between this plugin and its
# host. Hermetic: jq only, neither DMS nor Quickshell.
check-manifest:
    @scripts/check-manifest

# Golden tests: qmltestrunner runs the JS transforms on fixtures → compares to the goldens.
test:
    #!/usr/bin/env bash
    set -euo pipefail
    if ! find tests -name 'tst_*.qml' 2>/dev/null | grep -q .; then
        echo "no test (tests/tst_*.qml missing)"; exit 0
    fi
    # QtTest (TestCase) imports QtQuick.Window: we point explicitly at qtdeclarative's qml
    # folder (otherwise, in CI without an ambient QML2_IMPORT_PATH, the module is not found).
    qmldir="$(dirname "$(dirname "$(command -v qmltestrunner)")")/lib/qt-6/qml"
    export QML2_IMPORT_PATH="$qmldir${QML2_IMPORT_PATH:+:$QML2_IMPORT_PATH}"
    QT_QPA_PLATFORM=offscreen QML_XHR_ALLOW_FILE_READ=1 qmltestrunner -input tests

# Links the plugin into DMS's plugins folder for testing (then enable it in DMS).
run:
    #!/usr/bin/env bash
    set -euo pipefail
    dir="${XDG_CONFIG_HOME:-$HOME/.config}/dms/plugins"
    mkdir -p "$dir"
    ln -sfn "$PWD" "$dir/Astropath"
    echo "Plugin linked → $dir/Astropath"
    echo "Enable 'Astropath' in DMS (Settings → Plugins). After each change: just reload."

# Starts an *isolated* DMS instance (dedicated config/cache) loading the worktree as the
# « Astropath (dev) » plugin. Tests the in-progress version without touching the daily DMS's
# config. DMS 2.2 runs one instance per session: stop dms.service first.
dev-bar:
    @scripts/astropath-dev "{{justfile_directory()}}"

# Reloads DMS: purges the compiled QML bytecode (otherwise the old rendering sticks) then
# restarts the service. Toggling the plugin alone is not enough.
reload:
    rm -rf "${XDG_CACHE_HOME:-$HOME/.cache}/quickshell/qmlcache"
    systemctl --user restart dms.service

# Regenerates CHANGELOG.md from the Conventional Commits (git-cliff).
changelog:
    git-cliff -o CHANGELOG.md

# Regenerates the goldens from the fixtures (current transform). Review the diff after.
bless:
    QML_XHR_ALLOW_FILE_READ=1 quickshell -p bless.qml
