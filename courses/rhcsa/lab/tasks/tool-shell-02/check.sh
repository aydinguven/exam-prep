#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export D=/opt/rhcsa/tool-shell-02
export E=/root/rhcsa-backup/tool-shell-02

check "vega-section.txt holds the manual section of vega.conf" bash -c '[ "$(tr -d "[:space:]" <"$D/vega-section.txt")" = 5 ]'
check "vega-default.txt holds the default of retention_days from the man page" bash -c '[ "$(tr -d "[:space:]" <"$D/vega-default.txt")" = 45 ]'
check "vega-option.txt holds the vegactl option that verifies the configuration" bash -c '[ "$(tr -d "[:space:]" <"$D/vega-option.txt")" = "--dry-check" ]'
check "vega.conf is an unchanged copy of the example file from /usr/share/doc" bash -c 'cmp -s "$D/vega.conf" /usr/share/doc/vega-tools/examples/vega.conf.example'
check "vega-manpath.txt holds the path of the section 5 man page of passwd" bash -c '[ -s "$E/manpath" ] && [ "$(tr -d "[:space:]" <"$D/vega-manpath.txt")" = "$(cat "$E/manpath")" ]'
