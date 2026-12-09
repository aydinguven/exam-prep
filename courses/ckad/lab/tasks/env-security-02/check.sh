#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=env-security-02
# The securityContext of container web in the Pod template, as a jsonpath prefix.
SC='.spec.template.spec.containers[?(@.name=="web")].securityContext'
MOUNTS='.spec.template.spec.containers[?(@.name=="web")].volumeMounts'

check "Container web sets allowPrivilegeEscalation to false" bash -c "[ \"\$(kubectl -n $NS get deploy storefront -o jsonpath='{$SC.allowPrivilegeEscalation}')\" = 'false' ]"
check "Container web drops ALL capabilities and adds back only NET_BIND_SERVICE" bash -c "[ \"\$(kubectl -n $NS get deploy storefront -o jsonpath='{$SC.capabilities.drop[*]}/{$SC.capabilities.add[*]}')\" = 'ALL/NET_BIND_SERVICE' ]"
check "Container web sets readOnlyRootFilesystem to true" bash -c "[ \"\$(kubectl -n $NS get deploy storefront -o jsonpath='{$SC.readOnlyRootFilesystem}')\" = 'true' ]"
check "The volume mounted at /var/www in container web is an emptyDir" bash -c "n=\$(kubectl -n $NS get deploy storefront -o jsonpath='{$MOUNTS[?(@.mountPath==\"/var/www\")].name}'); [ -n \"\$n\" ] && kubectl -n $NS get deploy storefront -o jsonpath='{.spec.template.spec.volumes[?(@.emptyDir)].name}' | tr ' ' '\n' | grep -qxF -- \"\$n\""
check "The volume mounted at /tmp in container web is an emptyDir" bash -c "n=\$(kubectl -n $NS get deploy storefront -o jsonpath='{$MOUNTS[?(@.mountPath==\"/tmp\")].name}'); [ -n \"\$n\" ] && kubectl -n $NS get deploy storefront -o jsonpath='{.spec.template.spec.volumes[?(@.emptyDir)].name}' | tr ' ' '\n' | grep -qxF -- \"\$n\""
check "Both replicas are updated and Ready, and a write to the root filesystem of a Pod is refused" wait_for 30 bash -c "[ \"\$(kubectl -n $NS get deploy storefront -o jsonpath='{.status.updatedReplicas}/{.status.readyReplicas}/{.status.replicas}')\" = '2/2/2' ] && kubectl -n $NS exec deploy/storefront -c web -- sh -c 'touch /ckad-check 2>&1 && rm -f /ckad-check' | grep -qi 'read-only file system'"
