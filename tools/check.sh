#!/usr/bin/env bash
# Alle Tests parallel. Bekannte Fehlschläge stehen mit Fehlerstelle in tests/bekannt.tsv und werden mit ausgegeben.
set -euo pipefail
cd -- "$(dirname -- "${BASH_SOURCE[0]}")/.."
[[ ${1---quick} == --quick || ${1-} == --full ]] || exit 2
export WOW_LUA=${WOW_LUA:-$(command -v luajit || command -v lua5.1 || command -v lua)}
out=$(mktemp -d); export out; trap 'rm -rf -- "$out"' EXIT

jobs() {
    local t c i l m
    for t in tests/test_*.lua; do
        # GitHub's LuaJIT has no Lua 5.2 compatibility: no table.unpack without a fallback.
        case $t in
            # 67 Profile, je Client in fünf Teilen.
            */test_class_roles.lua)
                for c in Retail Forever; do for i in 1 2 3 4 5; do
                    echo "tests/run.lua $c $t $i 5"
                    echo "-e table.unpack=nil tests/run.lua $c $t $i 5"
                done; done ;;
            # Bereinigtes Raster: jeder Fall ein eigener Lauf, die 67 Profile je Client in sechs Teilen.
            */test_class_raster.lua)
                for c in Retail Forever; do
                    for i in formen niedrig rueck still kampf modus sonder; do echo "tests/run.lua $c $t $i"; done
                    for i in 1 2 3 4 5 6; do echo "tests/run.lua $c $t leisten $i 6"; done
                done ;;
            # Wechsel der Spezialisierung, Heiler, Mondkin: jeder Fall ein eigener Lauf.
            */test_class_wechsel.lua)
                for c in Retail Forever; do
                    for i in spez kampf neuladen zurueck rueckwechsel talentpunkt gleichstand undo still modus heiler mondkin bestand login altschema pause spaet rolle warten; do echo "tests/run.lua $c $t $i"; done
                done ;;
            # Prüfen Module, die je Client auseinanderlaufen: ein Lauf je Client mit dessen Fassung.
            */test_bar_assistant.lua|*/test_bootstrap.lua|*/test_class_*.lua|*/test_macro_tools.lua|*/test_nameplate_preset.lua|*/test_rotation_presets.lua|*/test_tartarus*.lua)
                for c in Retail Forever; do
                    echo "tests/run.lua $c $t"
                    echo "-e table.unpack=nil tests/run.lua $c $t"
                done ;;
            *) echo "$t"; echo "-e table.unpack=nil $t" ;;
        esac
    done
    echo "NRF_BAGS_PRESET=1 tests/test_bags_window.lua"
    echo "NRF_BAGS_FOREVER=1 tests/test_bags_window.lua"
    echo "NRF_AXIS=20 tests/test_forever_guide.lua"
    echo "NRF_BAGS_TUTORIAL=1 tests/test_bags_window.lua"
    echo "NRF_BAGS_FOREVER=1 NRF_BAGS_TUTORIAL=1 tests/test_bags_window.lua"
    echo "NRF_BAGS_PRESET=1 NRF_BAGS_FAIL_SKIN=1 tests/test_bags_window.lua"
    for t in tests/forever/*.lua; do echo "tests/run.lua Forever $t ."; done
    for t in tests/retail/*.lua; do
        case $t in
            *_probe.lua|*/retail_shaman.lua) ;; # Teile von test_bootstrap.lua und retail_tartarus_menu.lua
            */retail_tartarus_menu.lua)
                for i in 120107 120200; do for l in enUS deDE; do for m in "" " fresh" " heal" " shaman"; do
                    echo "tests/run.lua Retail $t $i $l$m"
                done; done; done ;;
            # Vergleich mit einem zweiten Stand: NRF_VERGLEICH=<Ordner>, sonst mit sich selbst.
            */retail_assistant_regression.lua) echo "tests/run.lua Retail $t . ${NRF_VERGLEICH:-.}" ;;
            *) echo "tests/run.lua Retail $t ." ;;
        esac
    done
}
job() {
    local id=$1 env=() args=() w code=0
    for w in $2; do if [[ $w == NRF_*=* ]]; then env+=("$w"); else args+=("$w"); fi; done
    timeout 300 env "${env[@]}" "$WOW_LUA" "${args[@]}" >"$out/$id.log" 2>&1 || code=$?
    printf '%s\t%s\n' "$code" "$2" >"$out/$id.res"
}
export -f job
jobs | awk '{printf "%03d%c%s%c", NR, 0, $0, 0}' | xargs -0 -n 2 -P "$(nproc)" bash -c 'job "$1" "$2"' _

ok=0 known=0 bad=0
for res in "$out"/*.res; do
    IFS=$'\t' read -r code name <"$res"
    log=${res%.res}.log
    row=$(awk -F'\t' -v n="${name#-e table.unpack=nil }" '$1==n' tests/bekannt.tsv)
    if [[ -z $row && $code == 0 ]]; then ok=$((ok+1)); continue; fi
    where=$(cut -f2 <<<"$row")
    # Only the noted line is known. Any other failure behind it still counts.
    if [[ -n $row && $code != 0 ]] && grep -aqF -- "$where" "$log" \
        && ! grep -aE '^(NICHT ERFUELLT|ABBRUCH)' "$log" | grep -avqF -- "$where"; then
        known=$((known+1)); echo "BEKANNT  $name  ($where)"; continue
    fi
    bad=$((bad+1)); echo "FEHLER   $name  (Code $code, erwartet: ${where:-ok})"; grep -a 'lua.*:[0-9]*:' "$log" | head -5 || true
done
python3 tools/package.py --check
echo "Läufe: $ok ok, $known bekannte Fehlschläge, $bad Fehler"
[[ $bad == 0 ]]
