#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=des-multi-01
# Short-lived client Pod that fetches the page from the Pod IP. Always cleaned up before the result is compared.
PROBE="kubectl -n $NS delete pod check-client --ignore-not-found --wait=true --timeout=30s >/dev/null 2>&1; ip=\$(kubectl -n $NS get pod landing -o jsonpath='{.status.podIP}'); [ -n \"\$ip\" ] || exit 1; body=\$(timeout 60 kubectl -n $NS run check-client --rm -i --restart=Never --quiet --image=busybox:1.36 -- sh -c \"sleep 2; wget -qO- -T 5 http://\$ip/\" </dev/null 2>/dev/null | head -n 1 | tr -d '\r'); kubectl -n $NS delete pod check-client --ignore-not-found --wait=false >/dev/null 2>&1; [ \"\$body\" = 'hello from the init container' ]"

check "Pod landing has the init container fetch with image busybox:1.36" bash -c "[ \"\$(kubectl -n $NS get pod landing -o jsonpath='{.spec.initContainers[?(@.name==\"fetch\")].image}')\" = 'busybox:1.36' ]"
check "Init container fetch ran to completion" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod landing -o jsonpath='{.status.initContainerStatuses[?(@.name==\"fetch\")].state.terminated.reason}')\" = 'Completed' ]"
check "Volume site is an emptyDir mounted at /work in fetch and at /usr/share/nginx/html in web" bash -c "[ -n \"\$(kubectl -n $NS get pod landing -o jsonpath='{.spec.volumes[?(@.name==\"site\")].emptyDir}')\" ] && [ \"\$(kubectl -n $NS get pod landing -o jsonpath='{.spec.initContainers[?(@.name==\"fetch\")].volumeMounts[?(@.name==\"site\")].mountPath} {.spec.containers[?(@.name==\"web\")].volumeMounts[?(@.name==\"site\")].mountPath}')\" = '/work /usr/share/nginx/html' ]"
check "Container web runs nginx:1.27 and is ready" wait_for 60 bash -c "[ \"\$(kubectl -n $NS get pod landing -o jsonpath='{.spec.containers[?(@.name==\"web\")].image}/{.status.containerStatuses[?(@.name==\"web\")].ready}')\" = 'nginx:1.27/true' ]"
check "A client Pod gets the line \"hello from the init container\" from Pod landing on port 80" bash -c "$PROBE"
