#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
P="kubectl get pv stor-volumes-02-pv -o"

check "PersistentVolume stor-volumes-02-pv has capacity 2Gi" bash -c "[ \"\$($P jsonpath='{.spec.capacity.storage}')\" = '2Gi' ]"
check "Its only access mode is ReadWriteOnce" bash -c "[ \"\$($P jsonpath='{.spec.accessModes[*]}')\" = 'ReadWriteOnce' ]"
check "Its volume mode is Filesystem" bash -c "[ \"\$($P jsonpath='{.spec.volumeMode}')\" = 'Filesystem' ]"
check "Its reclaim policy is Retain" bash -c "[ \"\$($P jsonpath='{.spec.persistentVolumeReclaimPolicy}')\" = 'Retain' ]"
check "Its storage class name is stor-volumes-02-manual" bash -c "[ \"\$($P jsonpath='{.spec.storageClassName}')\" = 'stor-volumes-02-manual' ]"
check "It is a hostPath volume at /srv/cka/stor-volumes-02" bash -c "[ \"\$($P jsonpath='{.spec.hostPath.path}')\" = '/srv/cka/stor-volumes-02' ]"
check "It is Available" wait_for 10 bash -c "[ \"\$($P jsonpath='{.status.phase}')\" = 'Available' ]"
