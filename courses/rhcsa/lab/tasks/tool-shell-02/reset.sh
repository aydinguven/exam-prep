#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

rm -rf /opt/rhcsa/tool-shell-02 /root/rhcsa-backup/tool-shell-02 /usr/share/doc/vega-tools
rm -f /usr/local/share/man/man5/vega.conf.5 /usr/local/share/man/man8/vegactl.8
mandb -q >/dev/null 2>&1 || true
exit 0
