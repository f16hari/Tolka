#!/bin/bash
# Keep all downloads and intermediate files local to the checkout.
set -euo pipefail
cd "$(dirname "$0")/.."
mode=${1:-build}
out=${TOLKA_BUILD_DIR:-"$PWD/.build"}
case "$out" in /*) ;; *) out="$PWD/$out";; esac
cache="$out/downloads"
mkdir -p "$cache"
die() { echo "Tolka: $*" >&2; exit 1; }
[[ "$(uname -s)-$(uname -m)" == Darwin-arm64 ]] || die 'Use a native Apple silicon Mac terminal.'
xcrun --find swiftc >/dev/null || die 'Install Xcode or run xcode-select --install.'
[[ $(sw_vers -productVersion | cut -d. -f1) -ge 15 ]] || die 'macOS 15 or newer required.'
[[ $(xcrun --sdk macosx --show-sdk-version | cut -d. -f1) -ge 15 ]] || die 'Update your macOS developer tools.'
export MACOSX_DEPLOYMENT_TARGET=15.0

verify() { [[ "$(shasum -a 256 "$1" | cut -d' ' -f1)" == "$2" ]]; }
while read -r name digest url; do
    [[ -n "$name" && "$name" != \#* ]] || continue
    file="$cache/$name"
    if [[ ! -f "$file" ]] || ! verify "$file" "$digest"; then
        echo "Fetching $name"
        curl -fL --proto '=https' --proto-redir '=https' --retry 3 --progress-bar "$url" -o "$file.part"
        verify "$file.part" "$digest" || die "Unexpected checksum for $name. Check Scripts/dependencies.txt against upstream."
        mv "$file.part" "$file"
    fi
    case "$name" in
        *.tgz|*.bz2)
            dir="$out/$digest"
            if [[ ! -f "$dir/.ready" ]]; then
                mkdir -p "$dir"
                tar -xf "$file" -C "$dir" --strip-components=1
                touch "$dir/.ready"
            fi
            case "$name" in
                cmake.tgz) cmake="$dir/CMake.app/Contents/bin/cmake" ;;
                whisper.tgz) whisper="$dir" ;;
                runtime.tar.bz2) runtime="$dir" ;;
            esac ;;
    esac
done < Scripts/dependencies.txt

echo 'Building the local speech engine'
native="$whisper/build-mac"
"$cmake" -S "$whisper" -B "$native" -G 'Unix Makefiles' -DCMAKE_BUILD_TYPE=Release -DCMAKE_OSX_DEPLOYMENT_TARGET=15.0 \
    -DBUILD_SHARED_LIBS=OFF -DGGML_METAL_EMBED_LIBRARY=ON -DWHISPER_BUILD_TESTS=OFF \
    -DWHISPER_BUILD_EXAMPLES=OFF -DGGML_OPENMP=OFF -DGGML_NATIVE=OFF -DGIT_EXE=OFF -DCMAKE_DISABLE_FIND_PACKAGE_Git=ON -DGIT_EXECUTABLE=OFF -DGGML_CCACHE=OFF
"$cmake" --build "$native" -j 6
[[ "$mode" != prepare ]] || exit 0

app="$out/Tolka.app"
dest="$app/Contents"
mkdir -p "$dest"/{MacOS,Resources,Frameworks}
cp Assets/Info.plist "$dest/"
cp Assets/Tolka.icns LICENSE Licenses/*.txt "$dest/Resources/"
cp "$cache"/{medium.bin,vad.bin,voice.onnx} "$dest/Resources/"
for lib in libsherpa-onnx-c-api.dylib libonnxruntime.1.20.1.dylib; do
    lipo -thin arm64 "$runtime/lib/$lib" -output "$dest/Frameworks/$lib"
    codesign -f -s - "$dest/Frameworks/$lib"
done

libraries=("$native/src/libwhisper.a" "$native/ggml/src/"*.a "$native/ggml/src/"*/*.a)
compile() {
    xcrun swiftc -target arm64-apple-macosx15.0 -O -swift-version 5 -parse-as-library -module-cache-path "$out/modules" \
        -I "$whisper/ggml/include" -I "$whisper/include" -I "$runtime/include" \
        -import-objc-header Sources/Bridge.h "$@" "${libraries[@]}" -lc++ \
        -framework Metal -framework Accelerate -framework Foundation \
        -L "$dest/Frameworks" -lsherpa-onnx-c-api -Xlinker -rpath -Xlinker "$rpath"
}

echo 'Compiling Tolka'
rpath='@executable_path/../Frameworks'
compile Sources/*.swift -o "$dest/MacOS/Tolka"
codesign --force --sign - --no-strict "$app"
codesign --verify --deep "$app"
echo "Ready at $app"

case "$mode" in
    run) open "$app" ;;
    install)
        target="${TOLKA_INSTALL_DIR:-$HOME/Applications}"
        mkdir -p "$target"
        [[ ! -e "$target/Tolka.app" ]] || die "Already installed. Quit Tolka and move the old copy aside, then retry."
        ditto "$app" "$target/Tolka.app"
        codesign --verify --deep "$target/Tolka.app"
        echo "Installed at $target/Tolka.app" ;;
    test|screenshots)
        rpath="$dest/Frameworks"
        compile -D TESTING Sources/*.swift Tests/*.swift -o "$out/checks"
        "$out/checks" "$mode" "$dest/Resources" ;;
esac
