#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then build tiny packages that exist nowhere else: one to install from its file,
# one installed in an old version with the new version as a file, and one installed to remove.
bash "$LAB_DIR/tasks/sw-rpm-03/reset.sh"

D=/opt/rhcsa/sw-rpm-03
rpm -q rpm-build >/dev/null 2>&1 || dnf -y -q install rpm-build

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

build_rpm tourmaline-utils 1.0 /usr/bin/tourmaline-utils
build_rpm sapphire-docs 1.0 /usr/bin/sapphire-docs
build_rpm amethyst-core 1.0 /usr/bin/amethyst-core
build_rpm amethyst-core 2.0 /usr/bin/amethyst-core

mkdir -p "$D/updates"
cp "$TOP"/RPMS/noarch/tourmaline-utils-1.0-1*.rpm "$D/tourmaline-utils-1.0-1.noarch.rpm"
cp "$TOP"/RPMS/noarch/amethyst-core-2.0-1*.rpm "$D/updates/amethyst-core-2.0-1.noarch.rpm"
chmod a+rx /opt/rhcsa
chmod -R a+rX "$D"

rpm -i "$TOP"/RPMS/noarch/amethyst-core-1.0-1*.rpm
rpm -i "$TOP"/RPMS/noarch/sapphire-docs-1.0-1*.rpm
rm -rf "$TOP"
echo "Ready. The package files are in $D; amethyst-core 1.0 and sapphire-docs are installed."
