#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then install the documentation of a made-up tool: two man pages and a
# directory under /usr/share/doc.
bash "$LAB_DIR/tasks/tool-shell-02/reset.sh"

D=/opt/rhcsa/tool-shell-02
E=/root/rhcsa-backup/tool-shell-02
DOC=/usr/share/doc/vega-tools
MAN=/usr/local/share/man

command -v man >/dev/null 2>&1 || dnf -y -q install man-db
# Cloud images are sometimes built without documentation: bring the standard pages back.
man -w 5 passwd >/dev/null 2>&1 || dnf -y -q --setopt=tsflags= reinstall man-pages || true

mkdir -p "$D" "$E" "$DOC/examples" "$MAN/man5" "$MAN/man8"
chmod 700 /root/rhcsa-backup "$E"

cat >"$DOC/README" <<'EOF'
vega-tools 3.2
==============

vega-tools collects telescope status reports. The daemon reads /etc/vega.conf.
See the manual pages for the file format and for the control command.
A commented sample configuration is shipped with this documentation.
EOF

cat >"$DOC/CHANGES" <<'EOF'
3.2  the control command can validate a configuration file
3.1  retention is now counted in days
3.0  first public release
EOF

cat >"$DOC/examples/vega.conf.example" <<'EOF'
# Sample configuration for vega-tools.
# Copy to /etc/vega.conf and adjust.

[collector]
listen_port = 7411
beacon_interval = 90
retention_days = 14

[output]
directory = /var/lib/vega
compress = yes
EOF

cat >"$MAN/man5/vega.conf.5" <<'EOF'
.TH VEGA.CONF 5 "2026-03-01" "vega-tools 3.2" "File formats"
.SH NAME
vega.conf \- configuration file of the vega status collector
.SH DESCRIPTION
The file consists of sections with one
.B key = value
setting per line. Lines that start with # are comments.
.SH OPTIONS
.TP
.B listen_port
TCP port the collector listens on. Default: 7400.
.TP
.B beacon_interval
Seconds between two status beacons. Default: 60.
.TP
.B retention_days
Number of days a report is kept before it is deleted. Default: 45.
.TP
.B compress
Whether stored reports are compressed. Default: no.
.SH SEE ALSO
.BR vegactl (8)
EOF

cat >"$MAN/man8/vegactl.8" <<'EOF'
.TH VEGACTL 8 "2026-03-01" "vega-tools 3.2" "System administration"
.SH NAME
vegactl \- control the vega status collector
.SH SYNOPSIS
.B vegactl
[\fIOPTION\fR]... \fICOMMAND\fR
.SH OPTIONS
.TP
.B \-\-config \fIFILE\fR
Read FILE instead of /etc/vega.conf.
.TP
.B \-\-dry\-check
Verify the configuration file and exit without applying it.
.TP
.B \-\-flush
Write all pending reports to disk.
.TP
.B \-\-verbose
Print what is being done.
.SH SEE ALSO
.BR vega.conf (5)
EOF

chmod -R a+rX "$DOC" "$MAN/man5/vega.conf.5" "$MAN/man8/vegactl.8"
restorecon -R "$DOC" "$MAN" 2>/dev/null || true
mandb -q >/dev/null 2>&1 || true

man -w 5 passwd >"$E/manpath" 2>/dev/null || true
chown -R "$LAB_USER": "$D"
echo "Ready. Work in $D as $LAB_USER."
