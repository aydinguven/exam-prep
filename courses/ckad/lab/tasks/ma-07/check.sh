#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/ma-07

check "Image bookshelf:2.4 exists in the store of user ubuntu" as_user "podman image exists localhost/bookshelf:2.4"
check "The image was built from the given Dockerfile (it starts httpd on port 8081)" as_user 'podman image inspect -f "{{.Config.Cmd}}" localhost/bookshelf:2.4 | grep -q "httpd -f -p 8081"'
check "/opt/ckad/ma-07/bookshelf.tar is a Docker archive that holds bookshelf:2.4" bash -c "tar -xOf $DIR/bookshelf.tar manifest.json | jq -e '.[0].RepoTags | index(\"localhost/bookshelf:2.4\")'"
