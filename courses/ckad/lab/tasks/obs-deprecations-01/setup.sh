#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-deprecations-01
DIR=/opt/ckad/obs-deprecations-01

fresh_ns $NS
rm -rf "$DIR"
install -d -o "$LAB_USER" -g "$LAB_USER" "$DIR"

# A manifest written for an old cluster: batch/v1beta1 is no longer served.
cat >"$DIR/cronjob.yaml" <<'YAML'
apiVersion: batch/v1beta1
kind: CronJob
metadata:
  name: report
  labels:
    app: report
spec:
  schedule: "*/15 * * * *"
  concurrencyPolicy: Forbid
  successfulJobsHistoryLimit: 2
  jobTemplate:
    spec:
      template:
        spec:
          restartPolicy: OnFailure
          containers:
          - name: report
            image: busybox:1.36
            command: ["sh", "-c", "date; echo report sent"]
YAML
chown -R "$LAB_USER": "$DIR"
