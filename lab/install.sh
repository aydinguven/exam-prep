#!/usr/bin/env bash
# Installs the `@@CMD@@` command on cp1. Run from the copied lab folder:
#   sudo bash ~/@@REMOTE_LAB_DIR@@/install.sh
# Every course uses its own names on cp1 (lab folder, /etc/<cmd>-lab.conf, /usr/local/bin/<cmd>,
# /opt/<cmd>), so several courses can be installed next to each other.
set -euo pipefail

[ "$(id -u)" -eq 0 ] || { echo "Run with sudo." >&2; exit 1; }
LAB_DIR="$(cd "$(dirname "$(readlink -f "$0")")" && pwd)"
LAB_USER="${SUDO_USER:-@@LAB_USER@@}"
USER_HOME="$(getent passwd "$LAB_USER" | cut -d: -f6)"

# Files copied from Windows may carry CRLF line endings; scripts need LF.
find "$LAB_DIR" -type f \( -name '*.sh' -o -name '@@CMD@@' \) -exec sed -i 's/\r$//' {} +
chmod +x "$LAB_DIR/@@CMD@@"
find "$LAB_DIR" -type f -name '*.sh' -exec chmod +x {} +

echo "LAB_USER=$LAB_USER" >/etc/@@CMD@@-lab.conf
ln -sf "$LAB_DIR/@@CMD@@" /usr/local/bin/@@CMD@@
mkdir -p /root/.ssh /opt/@@CMD@@
chown "$LAB_USER": /opt/@@CMD@@

# Anything else this course needs on cp1.
if [ -f "$LAB_DIR/install-course.sh" ]; then
  # shellcheck source=/dev/null
  . "$LAB_DIR/install-course.sh"
fi

# Exam-style shell: alias k with completion. Skipped when another course already added it.
if ! grep -Eq '^# [a-z0-9]+-lab shell$' "$USER_HOME/.bashrc"; then
  cat >>"$USER_HOME/.bashrc" <<'EOF'

# @@CMD@@-lab shell
if command -v kubectl >/dev/null; then
  source <(kubectl completion bash)
  alias k=kubectl
  complete -o default -F __start_kubectl k
fi
EOF
fi

echo "Installed. Open a new shell, then try:  @@CMD@@ list"
