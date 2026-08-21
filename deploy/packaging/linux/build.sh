#!/bin/bash
# =============================================================================
# Script: build.sh
# Purpose: Builds Thyron Linux binaries and packages them as DEB, RPM,
#          and a portable tarball (.tar.gz)
# 用途: 构建 Thyron Linux 二进制文件，并打包为 DEB、RPM 和便携 tarball (.tar.gz)
#
# Prerequisites / 前置要求:
#   - Rust 1.85+ (https://rustup.rs)
#   - Flutter 3.24+ with Linux desktop support
#   - cargo-deb: cargo install cargo-deb
#   - cargo-rpm: cargo install cargo-generate-rpm (optional / 可选)
#   - dpkg-dev (for DEB), rpm-build (for RPM)
#
# Usage / 用法: ./deploy/packaging/linux/build.sh 0.1.0
# =============================================================================

set -e

VERSION="${1:-0.1.0}"
ROOT="$(cd "$(dirname "$0")/../../.." && pwd)"
OUTDIR="$ROOT/target/release"
STAGE="$OUTDIR/thyron-$VERSION"

echo -e "\033[36mThyron Linux Build v$VERSION\033[0m"

# 1. Build / 构建
echo -e "\033[33m[1/5] Building Rust binaries and Flutter UI...\033[0m"
cd "$ROOT"
cargo build --release \
    -p thyron-control \
    -p thyron-relay \
    -p thyron-stun \
    -p thyron-daemon \
    -p thyron-cli
cd "$ROOT/apps/flutter"
flutter pub get
flutter build linux --release

# 2. Stage / 暂存文件
echo -e "\033[33m[2/5] Staging files...\033[0m"
rm -rf "$STAGE"
mkdir -p "$STAGE/usr/local/bin"
mkdir -p "$STAGE/etc/thyron"
mkdir -p "$STAGE/lib/systemd/system"
mkdir -p "$STAGE/usr/share/doc/thyron"
mkdir -p "$STAGE/opt/thyron"
mkdir -p "$STAGE/DEBIAN"

cp "$OUTDIR/thyron-control"  "$STAGE/usr/local/bin/"
cp "$OUTDIR/thyron-relay"    "$STAGE/usr/local/bin/"
cp "$OUTDIR/thyron-stun"     "$STAGE/usr/local/bin/"
cp "$OUTDIR/thyron-daemon"   "$STAGE/usr/local/bin/"
cp "$OUTDIR/thyron"          "$STAGE/usr/local/bin/"
cp -a "$ROOT/apps/flutter/build/linux/x64/release/bundle/." "$STAGE/opt/thyron/"
ln -s /opt/thyron/thyron "$STAGE/usr/local/bin/thyron-ui"

cp "$ROOT/README.md" "$STAGE/usr/share/doc/thyron/"
cp "$ROOT/LICENSE"   "$STAGE/usr/share/doc/thyron/"
cp "$ROOT/deploy/systemd/thyron-daemon.service" "$STAGE/lib/systemd/system/"

# 3. DEB package / DEB 软件包
echo -e "\033[33m[3/5] Building DEB package...\033[0m"

cat > "$STAGE/DEBIAN/control" << EOF
Package: thyron
Version: $VERSION
Section: net
Priority: optional
Architecture: amd64
Maintainer: Thyron Contributors
Description: Simple, secure cross-platform virtual networking
 Thyron creates a virtual LAN overlay across distributed devices
 with automatic P2P hole punching, end-to-end encryption, and relay fallback.
Depends: libc6 (>= 2.28), libgtk-3-0
EOF

cat > "$STAGE/DEBIAN/postinst" << 'SCRIPT'
#!/bin/bash
set -e
# Enable and start systemd service
if command -v systemctl >/dev/null 2>&1; then
    systemctl daemon-reload
    systemctl enable thyron-daemon 2>/dev/null || true
fi
echo "Thyron installed. Configure at /etc/thyron/"
echo "Start with: systemctl start thyron-daemon"
SCRIPT

cat > "$STAGE/DEBIAN/prerm" << 'SCRIPT'
#!/bin/bash
set -e
if command -v systemctl >/dev/null 2>&1; then
    systemctl stop thyron-daemon 2>/dev/null || true
    systemctl disable thyron-daemon 2>/dev/null || true
fi
SCRIPT

chmod +x "$STAGE/DEBIAN/postinst" "$STAGE/DEBIAN/prerm"

dpkg-deb --build "$STAGE" "$OUTDIR/thyron_${VERSION}_amd64.deb"

# 4. RPM package / RPM 软件包
echo -e "\033[33m[4/5] Building RPM package...\033[0m"
mkdir -p "$STAGE/rpmbuild/SPECS"

cat > "$STAGE/rpmbuild/SPECS/thyron.spec" << EOF
Name:           thyron
Version:        $VERSION
Release:        1%{?dist}
Summary:        Simple, secure cross-platform virtual networking
License:        GPL-3.0-only
URL:            https://github.com/Lightalso/Thyron
BuildArch:      x86_64

%description
Thyron creates a virtual LAN overlay across distributed devices
with automatic P2P hole punching, end-to-end encryption, and relay fallback.

%install
mkdir -p %{buildroot}/usr/local/bin
mkdir -p %{buildroot}/lib/systemd/system
cp -a $STAGE/usr/local/bin/* %{buildroot}/usr/local/bin/
cp -a $STAGE/lib/systemd/system/* %{buildroot}/lib/systemd/system/

%post
systemctl daemon-reload 2>/dev/null || true
systemctl enable thyron-daemon 2>/dev/null || true

%preun
systemctl stop thyron-daemon 2>/dev/null || true
systemctl disable thyron-daemon 2>/dev/null || true

%files
/usr/local/bin/thyron-control
/usr/local/bin/thyron-relay
/usr/local/bin/thyron-stun
/usr/local/bin/thyron-daemon
/usr/local/bin/thyron
/usr/local/bin/thyron-ui
/opt/thyron
/lib/systemd/system/thyron-daemon.service
EOF

if command -v rpmbuild >/dev/null 2>&1; then
    rpmbuild -bb --define "_topdir $STAGE/rpmbuild" "$STAGE/rpmbuild/SPECS/thyron.spec"
    cp "$STAGE/rpmbuild/RPMS/x86_64/"*.rpm "$OUTDIR/" 2>/dev/null || true
    echo "RPM: $OUTDIR/thyron-${VERSION}-1.x86_64.rpm"
else
    echo "rpmbuild not found — skipping RPM"
fi

# 5. Tarball / Tarball 压缩包
echo -e "\033[33m[5/5] Creating tarball...\033[0m"
tar -czf "$OUTDIR/thyron-${VERSION}-linux-x86_64.tar.gz" \
    -C "$STAGE" usr etc lib

echo ""
echo -e "\033[32mBuild complete!\033[0m"
echo "  DEB : $OUTDIR/thyron_${VERSION}_amd64.deb"
echo "  TGZ : $OUTDIR/thyron-${VERSION}-linux-x86_64.tar.gz"
