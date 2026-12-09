#!/usr/bin/env bash
source "$LAB_DIR/lib.sh"

# Start clean, then build a local repository with two versions of one package and a second
# package, install the old version, and write a .repo file with one mistake in it.
bash "$LAB_DIR/tasks/sw-rpm-02/reset.sh"

D=/opt/rhcsa/sw-rpm-02
rpm -q rpm-build createrepo_c >/dev/null 2>&1 || dnf -y -q install rpm-build createrepo_c

TOP="$(mktemp -d)"
mkdir -p "$TOP/SPECS" "$TOP/SOURCES" "$TOP/BUILD" "$TOP/RPMS" "$TOP/SRPMS"

# build_rpm <name> <version> <file it installs>
build_rpm() {
  local name="$1" ver="$2" file="$3"
  cat >"$TOP/SPECS/$name-$ver.spec" <<EOF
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
  rpmbuild -bb --quiet --define "_topdir $TOP" "$TOP/SPECS/$name-$ver.spec" >/dev/null
}

build_rpm pulsar 1.0 /usr/bin/pulsar
build_rpm pulsar 2.0 /usr/bin/pulsar
build_rpm magnetar 1.0 /usr/bin/magnetar-scan

mkdir -p "$D/repo"
cp "$TOP"/RPMS/noarch/*.rpm "$D/repo/"
createrepo_c -q "$D/repo"
chmod -R a+rX "$D"
chown "$LAB_USER": "$D"

rpm -i "$TOP"/RPMS/noarch/pulsar-1.0-1*.rpm
rm -rf "$TOP"

# The fault: baseurl names a directory that does not exist (rpms instead of repo).
# skip_if_unavailable keeps dnf usable for everything else while the task is open.
cat >/etc/yum.repos.d/rigel.repo <<'EOF'
[rigel]
name=Rigel local repository
baseurl=file:///opt/rhcsa/sw-rpm-02/rpms
enabled=1
gpgcheck=0
skip_if_unavailable=1
EOF
echo "Ready. The repository rigel is defined but does not work, and pulsar 1.0 is installed."
