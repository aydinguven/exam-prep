#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
NS=obs-logs-01
DIR=/opt/ckad/obs-logs-01

check "web.log contains the complete log of container web, 12 lines, and nothing else" bash -c "diff <(kubectl -n $NS logs checkout -c web) <(grep . $DIR/web.log) && [ \"\$(grep -c . $DIR/web.log)\" = '12' ]"
check "declined.log contains no line of container web" bash -c "[ -s $DIR/declined.log ] && [ \"\$(grep -c '^web ' $DIR/declined.log)\" = '0' ]"
check "declined.log contains exactly the 3 DECLINED lines of container payments, in log order" bash -c "diff <(kubectl -n $NS logs checkout -c payments | grep DECLINED) <(grep . $DIR/declined.log) && [ \"\$(grep -c . $DIR/declined.log)\" = '3' ]"
