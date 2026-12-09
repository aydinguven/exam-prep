# Sourced by install.sh on cp1, as root, with LAB_DIR and LAB_USER set.

# Keep the lab user's session directory (/run/user/<uid>) alive without a login, so checks
# can look into that user's rootless podman image store.
loginctl enable-linger "$LAB_USER" >/dev/null 2>&1 || true
