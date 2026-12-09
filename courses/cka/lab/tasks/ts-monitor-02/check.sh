#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

check "In Deployment ledger, container warmer has a memory limit of 256Mi and container api still has 64Mi" bash -c '[ "$(kubectl -n ts-monitor-02 get deploy ledger -o jsonpath="{.spec.template.spec.containers[?(@.name==\"warmer\")].resources.limits.memory}")" = "256Mi" ] && [ "$(kubectl -n ts-monitor-02 get deploy ledger -o jsonpath="{.spec.template.spec.containers[?(@.name==\"api\")].resources.limits.memory}")" = "64Mi" ]'
check "Deployment ledger has 1 ready replica and the warmer container logged cache warm" wait_for 60 bash -c '[ "$(kubectl -n ts-monitor-02 get deploy ledger -o jsonpath="{.status.readyReplicas}")" = "1" ] && kubectl -n ts-monitor-02 logs -l app=ledger -c warmer --tail=5 | grep -q "cache warm"'
check "No container of the ledger Pod has restarted or been OOMKilled" wait_for 40 bash -c 'p="$(kubectl -n ts-monitor-02 get pods -l app=ledger -o jsonpath="{.items[*].status.containerStatuses[*].restartCount}")"; [ "$p" = "0 0" ]'
