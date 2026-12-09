#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

on_node w2 "systemctl enable --now kubelet"
