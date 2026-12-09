#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then build two tiny packages that exist nowhere else: one goes into a local
# repository, the other is installed so the user can remove it.
bash "$LAB_DIR/tasks/sw-rpm-01/reset.sh"

D=/opt/rhcsa/sw-rpm-01
rpm -q rpm-build createrepo_c >/dev/null 2>&1 || dnf -y -q install rpm-build createrepo_c

TOP="$(mktemp -d)"
mkdir -p "$TOP/SPECS" "$TOP/SOURCES" "$TOP/BUILD" "$TOP/RPMS" "$TOP/SRPMS"

# build_rpm <name> <version> <file it installs>
build_rpm() {
  local name="$1" ver="$2" file="$3"
  cat >"$TOP/SPECS/$name.spec" <<EOF
Name: $name
Version: $ver
Release: 1
Summary: Practice package $name for the RHCSA Trainer lab
License: MIT
BuildArch: noarch

%description
Practice package $name. It installs one small script and nothing else.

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

build_rpm quasar-tools 1.0 /usr/bin/quasar-tools
build_rpm nebula-data 1.0 /usr/bin/nebula-data

mkdir -p "$D/repo"
cp "$TOP"/RPMS/noarch/quasar-tools-1.0-1*.rpm "$D/repo/"
createrepo_c -q "$D/repo"
chmod -R a+rX "$D"

rpm -i "$TOP"/RPMS/noarch/nebula-data-1.0-1*.rpm
rm -rf "$TOP"
echo "Ready. The repository is in $D/repo and the package nebula-data is installed."
