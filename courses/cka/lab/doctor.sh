# Health checks that belong to this course: the add-ons and tools its tasks rely on.
# Sourced by `cka doctor` after the checks every course shares (API server, nodes, ssh,
# Calico, metrics-server, local-path). Use doc_ok, doc_warn and doc_fail to report.

  # 7. Gateway API CRDs
  if kubectl get crd gateways.gateway.networking.k8s.io httproutes.gateway.networking.k8s.io >/dev/null 2>&1; then
    doc_ok "Gateway API CRDs (Gateway, HTTPRoute) are installed"
  else
    doc_fail "Gateway API CRDs are missing"
  fi

  # 8. Traefik
  if kubectl -n traefik wait --for=condition=Available deploy/traefik --timeout=2s >/dev/null 2>&1 &&
    kubectl get ingressclass traefik >/dev/null 2>&1 &&
    kubectl get gatewayclass traefik >/dev/null 2>&1; then
    doc_ok "Traefik deployment, IngressClass and GatewayClass are ready"
  else
    doc_fail "Traefik deployment, IngressClass or GatewayClass is missing/not ready"
  fi

  # 9. CLI tools
  local tool missing_tools=()
  for tool in kubectl helm etcdctl etcdutl crictl; do
    command -v "$tool" >/dev/null 2>&1 || missing_tools+=("$tool")
  done
  if [ "${#missing_tools[@]}" -eq 0 ]; then
    doc_ok "Required CLIs present (kubectl, helm, etcdctl, etcdutl, crictl)"
  else
    doc_fail "Missing CLI tools on cp1: ${missing_tools[*]} (run install-addons.sh)"
  fi
