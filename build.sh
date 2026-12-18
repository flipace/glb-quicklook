#!/bin/bash
set -euo pipefail
cd "$(dirname "$0")"

version=0.5.15
checksum=9d0c338282acce4986494aa02a5f1495278f56c60d43f31453fefea6875b4928
archive=".build/GLTFKit2-$version.zip"
mkdir -p .build
if [[ ! -f "$archive" ]] || ! echo "$checksum  $archive" | shasum -a 256 -c -; then
    curl -fsSL --retry 3 "https://github.com/warrenm/GLTFKit2/releases/download/$version/GLTFKit2.xcframework.zip" \
        -o "$archive.part"
    echo "$checksum  $archive.part" | shasum -a 256 -c -
    mv "$archive.part" "$archive"
fi
ditto -x -k "$archive" .build

xcodegen generate
xcodebuild -quiet -project GLBQuickLook.xcodeproj -scheme GLBQuickLook -configuration Release \
    -destination "platform=macOS,arch=$(uname -m)" -derivedDataPath .build/xcode build

products="$PWD/.build/xcode/Build/Products/Release"
codesign --verify --deep --strict "$products/GLBQuickLook.app"
echo "$products/GLBQuickLook.app"

if [[ ${1:-} == test ]]; then
    xcrun swiftc -F "$products" -Xlinker -rpath -Xlinker "$products" \
        Shared/*.swift Tests/*.swift -o .build/model-tests
    .build/model-tests
fi
