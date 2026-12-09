#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"
DIR=/opt/ckad/des-images-01

check "Image greeter:1.0 exists in the store of user ubuntu" as_user "podman image exists localhost/greeter:1.0"
check "Image greeter:stable is the same image as greeter:1.0" as_user 'a=$(podman image inspect -f "{{.Id}}" localhost/greeter:1.0) && b=$(podman image inspect -f "{{.Id}}" localhost/greeter:stable) && [ "$a" = "$b" ]'
check "The image was built from the given Dockerfile (it starts httpd on port 8080)" as_user 'podman image inspect -f "{{.Config.Cmd}}" localhost/greeter:1.0 | grep -q "httpd -f -p 8080"'
check "/opt/ckad/des-images-01/greeter.tar is an OCI archive" bash -c "tar -tf $DIR/greeter.tar | grep -Eq '^(\./)?index\.json\$'"
