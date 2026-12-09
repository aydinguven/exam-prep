#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
export NS=mb-10
export RES=deliverywindows.mb10.example.com

check "A DeliveryWindow named hamburg-late exists in namespace mb-10" bash -c '[ "$(kubectl -n "$NS" get "$RES" hamburg-late -o jsonpath="{.kind}/{.metadata.name}")" = "DeliveryWindow/hamburg-late" ]'
check "Its depot is hamburg-3 and its largest vehicle is truck" bash -c '[ "$(kubectl -n "$NS" get "$RES" hamburg-late -o jsonpath="{.spec.depot}/{.spec.vehicle}")" = "hamburg-3/truck" ]'
check "It opens at hour 18, closes at hour 22 and accepts express deliveries" bash -c '[ "$(kubectl -n "$NS" get "$RES" hamburg-late -o jsonpath="{.spec.opensAt}-{.spec.closesAt}/{.spec.express}")" = "18-22/true" ]'
