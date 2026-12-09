#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then build one tiny package that exists nowhere else and put it in a local
# repository. The repository works without a network.
bash "$LAB_DIR/tasks/qa-02/reset.sh"

D=/opt/rhcsa/qa-02
# dnf takes a lock and other exam setups may hold it: no call when the tools are there, one retry.
rpm -q rpm-build createrepo_c >/dev/null 2>&1 || dnf -y -q install rpm-build createrepo_c || { sleep 20; dnf -y -q install rpm-build createrepo_c; }

TOP="$(mktemp -d)"
mkdir -p "$TOP/SPECS" "$TOP/SOURCES" "$TOP/BUILD" "$TOP/RPMS" "$TOP/SRPMS"

# build_rpm <name> <version> <file it installs>
build_rpm() {
  local name="$1" ver="$2" file="$3"
  cat >"$TOP/SPECS/$name.spec" <<EOF
Name: $name
Version: $ver
Release: 1
Summary: Mock exam package $name for the RHCSA Trainer lab
License: MIT
BuildArch: noarch

%description
Mock exam package $name. It installs one small script and nothing else.

%install
mkdir -p %{buildroot}$(dirname "$file")
echo '#!/bin/sh' > %{buildroot}$file
echo 'echo $name $ver' >> %{buildroot}$file
chmod 755 %{buildroot}$file

%files
$file
EOF
  rpmbuild -bb --quiet --define "_topdir $TOP" "$TOP/SPECS/$name.spec" >/dev/null
}

build_rpm rhine-tools 1.0 /usr/bin/rhine-tools

mkdir -p "$D/repo"
cp "$TOP"/RPMS/noarch/rhine-tools-1.0-1*.rpm "$D/repo/"
createrepo_c -q "$D/repo"
chmod -R a+rX "$D"
rm -rf "$TOP"
echo "Ready. The repository is in $D/repo."
