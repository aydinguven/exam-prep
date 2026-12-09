#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Take the argument out of every boot entry, whatever value it was given.
if command -v grubby >/dev/null 2>&1; then
  grubby --update-kernel=ALL --remove-args="audit_backlog_limit" >/dev/null 2>&1 || true
fi
# And out of the files that feed new entries, in case it was written there by hand.
for f in /etc/default/grub /etc/kernel/cmdline; do
  if [ -f "$f" ] && grep -q 'audit_backlog_limit=' "$f"; then
    sed -i -E 's/[[:space:]]*audit_backlog_limit=[^[:space:]"]*//g' "$f" || true
  fi
done
rm -rf /opt/rhcsa/sys-services-02
exit 0
