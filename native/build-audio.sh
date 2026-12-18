#!/usr/bin/env bash
# Run from native/ after extracting the pinned godot-vlc archive.
# Ubuntu 24.04 (WSL2). Keep toolchains and build products out of the checkout.
set -euo pipefail
root=$PWD
base="$HOME/.cache/jfvr"
export CARGO_HOME="$base/cargo" RUSTUP_HOME="$base/rustup" RUSTUP_TOOLCHAIN=1.98.1
export ANDROID_NDK_HOME="$base/ndk/android-ndk-r27d"
export PATH="$base/cargo/bin:$base/deps/usr/bin:$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin:$PATH"
export LD_LIBRARY_PATH="$base/deps/usr/lib/x86_64-linux-gnu"
export LIBCLANG_PATH="$LD_LIBRARY_PATH/libclang-18.so.1"
export CARGO_TARGET_X86_64_PC_WINDOWS_GNU_LINKER=x86_64-w64-mingw32-gcc-posix
export CARGO_TARGET_AARCH64_LINUX_ANDROID_LINKER=aarch64-linux-android26-clang
export BINDGEN_EXTRA_CLANG_ARGS_x86_64_pc_windows_gnu="--target=x86_64-w64-mingw32 -isystem $base/deps/usr/x86_64-w64-mingw32/include -isystem $base/deps/usr/lib/llvm-18/lib/clang/18/include"
export CARGO_PROFILE_RELEASE_OPT_LEVEL=1 CARGO_PROFILE_RELEASE_DEBUG=0 CARGO_PROFILE_RELEASE_STRIP=symbols

export CC_aarch64_linux_android=aarch64-linux-android26-clang AR_aarch64_linux_android=llvm-ar
mkdir -p "$base"
cd "$base"
if [[ ! -x "$CARGO_HOME/bin/rustup" ]]; then
    curl -fsSL https://sh.rustup.rs -o rustup.sh
    sh rustup.sh -y --no-modify-path --profile minimal --default-toolchain "$RUSTUP_TOOLCHAIN"
fi
rustup target add x86_64-pc-windows-gnu aarch64-linux-android
if [[ ! -x deps/usr/bin/gendef ]]; then
    apt-get download unzip mingw-w64-tools libclang1-18 libllvm18 libclang-common-18-dev gcc-mingw-w64-x86-64-posix gcc-mingw-w64-x86-64-posix-runtime binutils-mingw-w64-x86-64 mingw-w64-x86-64-dev mingw-w64-common
    for file in *.deb; do dpkg-deb -x "$file" deps; done
fi
ln -sf x86_64-w64-mingw32-gcc-posix deps/usr/bin/x86_64-w64-mingw32-gcc
fetch() {
    if [[ ! -s "$1" ]]; then curl -fLsS --retry 3 "$2" -o "$1"; fi
    echo "$3  $1" | sha256sum -c -
}
fetch ndk.zip https://dl.google.com/android/repository/android-ndk-r27d-linux.zip 601246087a682d1944e1e16dd85bc6e49560fe8b6d61255be2829178c8ed15d9
if [[ ! -x "$ANDROID_NDK_HOME/toolchains/llvm/prebuilt/linux-x86_64/bin/clang" ]]; then
    unzip -oq ndk.zip 'android-ndk-r27d/toolchains/llvm/prebuilt/linux-x86_64/*' -d ndk
fi
fetch vlc.tar.gz https://codeload.github.com/videolan/vlc/tar.gz/546e18e53e b13e6503e0a95b4abdd550ede4cae91100d950df8f0e5ecaf5f854d4b76e43bd
mkdir -p headers
tar -xzf vlc.tar.gz --strip-components=1 -C headers --wildcards '*/include/vlc/*'
if [[ ! -d upstream/.git ]]; then git clone --depth 1 -b v1.4.1 https://github.com/xiSage/godot-vlc upstream; fi
[[ $(git -C upstream rev-parse HEAD) == 0e9fdbfbe5f56c67ae8ed2a7194a126b0c012569 ]]
mkdir -p src
git -C upstream archive HEAD | tar -x -C src
cd src
git apply --ignore-whitespace "$root/spatial.patch"
cp "$root/spatial.rs" src/vlc_media_player/
bin="$root/addons/godot-vlc/bin"
for t in linux-x64 win-x64 android-arm64; do
    dir=thirdparty/vlc/$t
    mkdir -p "$dir/lib"
    ln -sfn "$base/headers/include" "$dir/include"
done
cp "$bin/linux-x64/libvlc.so.12" thirdparty/vlc/linux-x64/lib/libvlc.so
cp "$bin/android-arm64/libvlc.so" thirdparty/vlc/android-arm64/lib/libvlc.so
(
    cd thirdparty/vlc/win-x64/lib
    gendef "$bin/win-x64/libvlc.dll"
    x86_64-w64-mingw32-dlltool -D libvlc.dll -d libvlc.def -l libvlc.dll.a
)
compile() {
    cargo build --locked --release --target "$1"
    cp "target/$1/release/$3.$4" "$bin/$2/$3.$4"
    cp "target/$1/release/$3.$4" "$bin/$2/${3}_debug.$4"
}
compile x86_64-pc-windows-gnu win-x64 godot_vlc dll
compile x86_64-unknown-linux-gnu linux-x64 libgodot_vlc so
compile aarch64-linux-android android-arm64 libgodot_vlc so
