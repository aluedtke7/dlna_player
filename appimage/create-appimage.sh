#!/bin/bash
# Creates an AppImage from the Flutter Linux release bundle.
# Expects `flutter build linux --release` to have run already.
set -e
set -x

projectName=DLNA_Player
projectId=de.luedtke.dlna_player
executableName=dlna_player

baseDir=$(cd "$(dirname "$0")" && pwd)
projectDir=$(dirname "$baseDir")
bundleDir=$projectDir/build/linux/x64/release/bundle
appDir=$baseDir/AppDir
toolsDir=$baseDir/tools
resourcesDir=$baseDir/resources

# linuxdeploy and appimagetool are AppImages themselves; avoid the FUSE requirement.
export APPIMAGE_EXTRACT_AND_RUN=1

mkdir -p "$toolsDir"
cd "$toolsDir"
if [ ! -f linuxdeploy-x86_64.AppImage ]; then
    wget -q https://github.com/linuxdeploy/linuxdeploy/releases/download/continuous/linuxdeploy-x86_64.AppImage
fi
if [ ! -f linuxdeploy-plugin-gtk.sh ]; then
    wget -q https://raw.githubusercontent.com/linuxdeploy/linuxdeploy-plugin-gtk/master/linuxdeploy-plugin-gtk.sh
fi
chmod +x linuxdeploy-x86_64.AppImage linuxdeploy-plugin-gtk.sh

# The Flutter executable expects its lib/ and data/ folders next to it,
# so the bundle is copied as a whole.
rm -rf "$appDir" "$resourcesDir"
mkdir -p "$appDir/usr/bin" "$appDir/apprun-hooks" "$resourcesDir"
cp -r "$bundleDir"/. "$appDir/usr/bin/"

# media_kit loads libmpv via dlopen, and the bundled plugin libraries live in
# usr/bin/lib, so both directories have to be on the library path at runtime.
cat > "$appDir/apprun-hooks/library-path.sh" <<'EOF'
export LD_LIBRARY_PATH="$APPDIR/usr/bin/lib:$APPDIR/usr/lib${LD_LIBRARY_PATH:+:$LD_LIBRARY_PATH}"
EOF

cp "$projectDir/flatpak/app.desktop" "$resourcesDir/$projectId.desktop"
cp "$projectDir/assets/linux-logo.png" "$resourcesDir/$projectId.png"

cd "$baseDir"
LD_LIBRARY_PATH="$appDir/usr/bin/lib" \
DEPLOY_GTK_VERSION=3 \
OUTPUT=$projectName-x86_64.AppImage \
"$toolsDir/linuxdeploy-x86_64.AppImage" \
    --appdir "$appDir" \
    --executable "$appDir/usr/bin/$executableName" \
    --library "$(ldconfig -p | grep -m1 'libmpv.so.1 ' | awk '{print $NF}')" \
    --desktop-file "$resourcesDir/$projectId.desktop" \
    --icon-file "$resourcesDir/$projectId.png" \
    --plugin gtk \
    --output appimage
