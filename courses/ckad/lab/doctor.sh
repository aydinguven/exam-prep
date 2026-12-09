# Health checks that belong to this course: the add-ons and tools its tasks rely on.
# Sourced by `ckad doctor` after the checks every course shares (API server, nodes, ssh,
# Calico, metrics-server, local-path). Use doc_ok, doc_warn and doc_fail to report.

  # 7. Traefik (Ingress controller)
  if kubectl -n traefik wait --for=condition=Available deploy/traefik --timeout=2s >/dev/null 2>&1 &&
    kubectl get ingressclass traefik >/dev/null 2>&1; then
    doc_ok "Traefik deployment and IngressClass traefik are ready"
  else
    doc_fail "Traefik deployment or IngressClass traefik is missing/not ready"
  fi

  # 8. CLI tools
  local tool missing_tools=()
  for tool in kubectl helm podman jq; do
    command -v "$tool" >/dev/null 2>&1 || missing_tools+=("$tool")
  done
  if [ "${#missing_tools[@]}" -eq 0 ]; then
    doc_ok "Required CLIs present (kubectl, helm, podman, jq)"
  else
    doc_fail "Missing CLI tools on cp1: ${missing_tools[*]} (run install-addons.sh)"
  fi

  # 9. The lab user's image store (rootless podman)
  if command -v podman >/dev/null 2>&1; then
    if as_user "podman info" >/dev/null 2>&1; then
      doc_ok "podman works for user $LAB_USER"
    else
      doc_warn "podman is installed but 'podman info' fails for user $LAB_USER"
    fi
  fi
