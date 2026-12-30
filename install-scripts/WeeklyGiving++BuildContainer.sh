#!/bin/bash
# Build Weekly Giving and its .deb package inside an Ubuntu 22.04 container.
# The resulting binary links against glibc 2.35 (Ubuntu 22.04), so it runs on
# both Ubuntu 22.04 and Ubuntu 24.04.
set -e

SCRIPT_DIR="$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)"
PROJECT_DIR="$(cd "$SCRIPT_DIR/.." && pwd)"

SOURCEDIR=${SOURCEDIR:-$HOME/CDist/WeeklyGiving/Release}
DISTDIR=${DISTDIR:-$HOME/CDist/WeeklyGiving/Dist}
PROGRAMNAME=WeeklyGiving
APPID=org.pastorjeremywilson.WeeklyGiving
FRIENDLYNAME="Weekly Giving"
EXECNAME=WeeklyGiving
VERSION=2.0.3
CONTROLSECTION=utils
# Runtime packages that exist on both Ubuntu 22.04 and 24.04 (on 24.04 the
# t64 packages provide the old names).
DEPENDENCIES="libqt6core6, libqt6gui6, libqt6widgets6, libqt6network6, libqt6sql6, libqt6sql6-sqlite, libqt6printsupport6, libqt6svg6"
DESCRIPTION="Weekly giving is a little program that tallies and stores for easy retrieval the giving at a worship service."
MENUSECTION=Applications/Office
TYPE=Application
CATEGORIES="Office"

IMAGE=weeklygiving-build:ubuntu22.04

if ! command -v docker >/dev/null 2>&1; then
    echo "docker is required to run the container build" >&2
    exit 1
fi

echo "Building container image $IMAGE (Ubuntu 22.04)"
TMPCTX=$(mktemp -d)
trap 'rm -rf "$TMPCTX"' EXIT
cat > "$TMPCTX/Dockerfile" <<'DOCKERFILE'
FROM ubuntu:22.04
ENV DEBIAN_FRONTEND=noninteractive
RUN apt-get update && apt-get install -y --no-install-recommends \
        build-essential \
        ninja-build \
        python3-pip \
        qt6-base-dev \
        libqt6svg6-dev \
        libqt6sql6-sqlite \
        libgl1-mesa-dev \
        dpkg-dev \
    && rm -rf /var/lib/apt/lists/* \
    && pip3 install --no-cache-dir cmake==3.27.9
DOCKERFILE
docker build -t "$IMAGE" "$TMPCTX"

mkdir -p "$SOURCEDIR" "$DISTDIR"

echo "Building Weekly Giving in Ubuntu 22.04 container"
docker run --rm -i \
    -v "$PROJECT_DIR":/src:ro \
    -v "$SOURCEDIR":/out/Release \
    -v "$DISTDIR":/out/Dist \
    "$IMAGE" bash -s -- \
        "$VERSION" "$PROGRAMNAME" "$FRIENDLYNAME" "$EXECNAME" \
        "$CONTROLSECTION" "$DEPENDENCIES" "$DESCRIPTION" \
        "$MENUSECTION" "$TYPE" "$CATEGORIES" "$APPID" <<'INNER'
set -e
VERSION=$1
PROGRAMNAME=$2
FRIENDLYNAME=$3
EXECNAME=$4
CONTROLSECTION=$5
DEPENDENCIES=$6
DESCRIPTION=$7
MENUSECTION=$8
TYPE=$9
CATEGORIES=${10}
APPID=${11}

export HOME=/home/build
mkdir -p "$HOME"

cmake -S /src -B "$HOME/build" -G Ninja \
    -DCMAKE_BUILD_TYPE=Release \
    -DWEEKLYGIVING_SYSTEM_QT=ON
cmake --build "$HOME/build" -j"$(nproc)"

RELEASE_DIR="$HOME/CDist/WeeklyGiving/Release"
ICONLOCATION="$RELEASE_DIR/resources/icon.png"
ICON="$PROGRAMNAME.png"

echo "Copying built files"
cp "$RELEASE_DIR/$EXECNAME" /out/Release/
rm -rf /out/Release/resources
cp -r "$RELEASE_DIR/resources" /out/Release/

PKGDIR="$HOME/pkg/$PROGRAMNAME.$VERSION"
rm -rf "$PKGDIR"
echo "Creating package tree"
mkdir -p "$PKGDIR/DEBIAN"
mkdir -p "$PKGDIR/usr/local/$PROGRAMNAME"
mkdir -p "$PKGDIR/usr/share/applications"
mkdir -p "$PKGDIR/usr/share/icons/hicolor/scalable/apps"
mkdir -p "$PKGDIR/usr/share/metainfo"
mkdir -p "$PKGDIR/usr/share/doc/${PROGRAMNAME,,}"

cat > "$PKGDIR/DEBIAN/control" <<EOF
Package: $PROGRAMNAME
Version: $VERSION
Section: $CONTROLSECTION
Priority: optional
Architecture: amd64
License: GPL-3.0-or-later
Replaces: $PROGRAMNAME (<< $VERSION)
Depends: $DEPENDENCIES
Maintainer: Jeremy Wilson pastorjeremywilson@gmail.com
Homepage: https://pastorjeremywilson.github.io
Description: $DESCRIPTION

EOF

cat > "$PKGDIR/DEBIAN/$PROGRAMNAME.menu" <<EOF
Package($PROGRAMNAME): \\
    Section="$MENUSECTION" \\
    Title="$FRIENDLYNAME" \\
    Command="/usr/local/$PROGRAMNAME/$EXECNAME" \\
    Icon="/usr/share/icons/hicolor/scalable/apps/$ICON"
EOF

cat > "$PKGDIR/usr/share/applications/$APPID.desktop" <<EOF
[Desktop Entry]
StartupWMClass=$FRIENDLYNAME
Version=1.0
Exec=/usr/local/$PROGRAMNAME/$EXECNAME
Comment=$DESCRIPTION
Terminal=false
PrefersNonDefaultGPU=false
Icon=/usr/share/icons/hicolor/scalable/apps/$ICON
Type=$TYPE
Name=$FRIENDLYNAME
Categories=$CATEGORIES;

EOF
chmod +x "$PKGDIR/usr/share/applications/$APPID.desktop"

cat > "$PKGDIR/DEBIAN/postinst" <<EOF
#!/bin/bash
set -e
if [ -x /usr/bin/update-icon-caches ]; then
    update-icon-caches /usr/share/icons/hicolor
fi
if [ -x /usr/bin/update-desktop-database ]; then
    update-desktop-database /usr/share/applications
fi
EOF
chmod 0555 "$PKGDIR/DEBIAN/postinst"

cat > "$PKGDIR/DEBIAN/postrm" <<EOF
#!/bin/sh
set -e
if [ -x /usr/bin/update-desktop-database ]; then
    update-desktop-database /usr/share/applications
fi
EOF
chmod 0555 "$PKGDIR/DEBIAN/postrm"

cp "$RELEASE_DIR/$EXECNAME" "$PKGDIR/usr/local/$PROGRAMNAME/$EXECNAME"
cp -r "$RELEASE_DIR/resources" "$PKGDIR/usr/local/$PROGRAMNAME/resources"
cp "$ICONLOCATION" "$PKGDIR/usr/share/icons/hicolor/scalable/apps/$ICON"
cp "/src/install-scripts/$APPID.metainfo.xml" "$PKGDIR/usr/share/metainfo/$APPID.metainfo.xml"
cp "/src/install-scripts/copyright" "$PKGDIR/usr/share/doc/${PROGRAMNAME,,}/copyright"
chmod +x "$PKGDIR/usr/local/$PROGRAMNAME/$EXECNAME"

echo "Building .deb File"
dpkg-deb --build "$PKGDIR" "/out/Dist/$PROGRAMNAME.$VERSION.deb"
INNER

echo "Done."
echo "Program: $SOURCEDIR"
echo "Package: $DISTDIR/$PROGRAMNAME.$VERSION.deb"
