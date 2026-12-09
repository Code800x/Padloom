#!/usr/bin/env bash
# Usage: build-appimage.sh WORK OUTPUT APPIMAGETOOL TYPE2_RUNTIME
set -euo pipefail
repo=$(cd "$(dirname "$0")/.." && pwd)
work=$(realpath -m "${1:?workspace}")
out=$(realpath -m "${2:?output directory}")
tool=$(realpath "${3:?appimagetool}")
runtime=$(realpath "${4:?type2 runtime}")
version=$(sed -n 's/^project(Padloom VERSION \([^ ]*\).*/\1/p' "$repo/CMakeLists.txt")
image="Padloom-$version-x86_64.AppImage"
appdir="$work/Padloom.AppDir"
mkdir -p "$work/build" "$out"
[[ ! -e "$appdir" && ! -e "$out/$image" ]] || { echo 'Use um AppDir e um destino novos.' >&2; exit 1; }
for mode in sdk runtime; do
    if [[ ! -s "$work/debs/$mode.json" || ( "$mode" == sdk && ! -f "$work/debs/sdk/usr/include/fontconfig/fontconfig.h" ) ]]; then
        python3 "$repo/packaging/fetch-runtime.py" "$work/debs" "$mode"
    fi
done
sdk="$work/debs/sdk"
mkdir -p "$sdk"/{src,build,tmp,dev,proc}
for dir in bin lib lib64 sbin; do
    [[ -e "$sdk/$dir" ]] || ln -s "usr/$dir" "$sdk/$dir"
done
# Debian normally creates the compiler and pkg-config alternatives at install time.
test -x "$sdk/usr/bin/sh" || ln -sf bash "$sdk/usr/bin/sh"
test -x "$sdk/usr/bin/pkg-config" || ln -sf pkgconf "$sdk/usr/bin/pkg-config"
build=(bwrap --die-with-parent --ro-bind "$sdk" / --dev /dev --proc /proc --tmpfs /tmp
       --ro-bind "$repo" /src --bind "$work/build" /build --chdir /build
       --clearenv --setenv PATH /usr/bin:/bin --setenv HOME /tmp --setenv LC_ALL C)
"${build[@]}" /usr/bin/cmake -S /src -B /build -G Ninja -DCMAKE_BUILD_TYPE=Release \
    -DCMAKE_CXX_COMPILER=/usr/bin/g++-14 '-DCMAKE_CXX_FLAGS=-march=x86-64 -mtune=generic'
"${build[@]}" /usr/bin/cmake --build /build --parallel 4
"${build[@]}" /usr/bin/ctest --test-dir /build --output-on-failure
root="$work/debs/runtime"
dest="$appdir/app/runtime"
mkdir -p "$appdir/usr/bin" "$appdir/usr/share/applications" "$appdir/usr/share/icons/hicolor/scalable/apps" \
         "$dest/lib" "$dest/licenses"
cp "$work/build/"{padloom,vader4} "$appdir/usr/bin/"
cp "$repo/packaging/"{AppRun,padloom.desktop,padloom.svg,padloom.png} "$appdir/"
cp "$appdir/padloom.desktop" "$appdir/usr/share/applications/"
cp "$appdir/padloom.svg" "$appdir/usr/share/icons/hicolor/scalable/apps/"
ln -s padloom.png "$appdir/.DirIcon"
cp -a "$root/usr/lib/x86_64-linux-gnu/"*.so* "$dest/lib/"
cp "$root/usr/lib/x86_64-linux-gnu/libproxy/libpxbackend-1.0.so" "$dest/lib/"
cp -a "$root/usr/lib/x86_64-linux-gnu/qt6" "$dest/lib/"
cp -a "$root/usr/share/fonts/truetype/dejavu" "$dest/fonts"
cat > "$dest/fonts.conf" <<'FONTCONFIG'
<?xml version="1.0"?>
<!DOCTYPE fontconfig SYSTEM "urn:fontconfig:fonts.dtd">
<fontconfig>
  <dir prefix="relative">fonts</dir>
  <cachedir prefix="xdg">fontconfig</cachedir>
</fontconfig>
FONTCONFIG
cp "$work/debs/runtime.json" "$dest/PACKAGES.json"
for doc in "$root"/usr/share/doc/*; do
    if [[ -f "$doc/copyright" ]]; then cp -L "$doc/copyright" "$dest/licenses/$(basename "$doc").txt"; fi
done
cp -r "$root/usr/share/common-licenses" "$dest/licenses/"
printf '[Paths]\nPrefix=../../app/runtime\nPlugins=lib/qt6/plugins\nQmlImports=lib/qt6/qml\n' > "$appdir/usr/bin/qt.conf"
ARCH=x86_64 APPIMAGE_EXTRACT_AND_RUN=1 "$tool" --runtime-file "$runtime" --no-appstream "$appdir" "$out/$image"
