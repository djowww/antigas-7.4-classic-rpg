#!/usr/bin/env bash
# Builds "Antigas Map Editor.exe": Remere's Map Editor 3.7 + rme-3.7-antigas.patch,
# cross-compiled for Windows x64 from Linux (or WSL) with MinGW-w64, all libraries static.
#
#   sudo apt install g++-mingw-w64-x86-64-posix cmake make curl xz-utils bzip2 git
#   tools/editors/map-editor/build/build-rme-windows.sh [WORK_DIR]   (default /tmp/rme-antigas)
#
# Result: tools/editors/map-editor/Antigas Map Editor.exe (replaces the committed one).
# The client interface images the editor skin uses are inside the patch (source/antigas_skin_images.h);
# to refresh them from the client: build/gen_skin_images.py <client>/data/images/ui <rme>/source/antigas_skin_images.h
# Takes ~30-60 min the first time (wxWidgets); later runs only rebuild RME.
set -euo pipefail
HERE="$(cd "$(dirname "$0")" && pwd)"
OUT="$(dirname "$HERE")/Antigas Map Editor.exe"
WORK="${1:-/tmp/rme-antigas}"
P="$WORK/prefix"
J="$(nproc)"
mkdir -p "$WORK/src" "$WORK/build" "$P/include/GL"
cd "$WORK/src"
fetch() { [ -f "$(basename "$1")" ] || curl -fsSLO "$1"; }
fetch https://github.com/wxWidgets/wxWidgets/releases/download/v3.1.5/wxWidgets-3.1.5.tar.bz2
fetch https://github.com/boostorg/boost/releases/download/boost-1.83.0/boost-1.83.0.tar.xz
fetch https://github.com/libarchive/libarchive/releases/download/v3.7.2/libarchive-3.7.2.tar.xz
fetch https://github.com/freeglut/freeglut/releases/download/v3.4.0/freeglut-3.4.0.tar.gz
fetch https://github.com/madler/zlib/releases/download/v1.3.1/zlib-1.3.1.tar.gz
[ -d rme ] || git clone --depth 1 --branch v3.7 https://github.com/hjnilsson/rme.git rme
# mimalloc (MIT): fast allocator for the map tiles and items (source/antigas_alloc.cpp)
[ -d mimalloc ] || git clone --depth 1 --branch v2.1.7 https://github.com/microsoft/mimalloc.git mimalloc

cat > "$WORK/tc.cmake" <<TC
set(CMAKE_SYSTEM_NAME Windows)
set(CMAKE_C_COMPILER x86_64-w64-mingw32-gcc)
set(CMAKE_CXX_COMPILER x86_64-w64-mingw32-g++)
set(CMAKE_RC_COMPILER x86_64-w64-mingw32-windres)
set(CMAKE_FIND_ROOT_PATH /usr/x86_64-w64-mingw32 $P)
set(CMAKE_FIND_ROOT_PATH_MODE_PROGRAM NEVER)
set(CMAKE_FIND_ROOT_PATH_MODE_LIBRARY ONLY)
set(CMAKE_FIND_ROOT_PATH_MODE_INCLUDE ONLY)
TC
cd "$WORK/build"
if [ ! -f "$P/lib/libzlibstatic.a" ]; then
  tar xzf ../src/zlib-1.3.1.tar.gz
  cmake -S zlib-1.3.1 -B zlib-b -DCMAKE_TOOLCHAIN_FILE="$WORK/tc.cmake" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$P"
  make -C zlib-b -j"$J" install
  rm -f "$P/lib/libzlib.dll.a"   # libarchive must link the static zlib
fi
if [ ! -f "$P/lib/libfreeglut_static.a" ]; then
  tar xzf ../src/freeglut-3.4.0.tar.gz
  cmake -S freeglut-3.4.0 -B fg-b -DCMAKE_TOOLCHAIN_FILE="$WORK/tc.cmake" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$P" \
    -DFREEGLUT_BUILD_SHARED_LIBS=OFF -DFREEGLUT_BUILD_STATIC_LIBS=ON -DFREEGLUT_BUILD_DEMOS=OFF
  make -C fg-b -j"$J" install
  printf '#include "freeglut.h"\n' > "$P/include/GL/glut.h"
fi
if [ ! -f "$P/lib/libarchive.a" ]; then
  tar xJf ../src/libarchive-3.7.2.tar.xz
  off=""; for f in TEST TAR CPIO CAT UNZIP OPENSSL LZMA ZSTD BZip2 LZ4 LIBXML2 EXPAT ICONV CNG LIBB2 PCREPOSIX PCRE2POSIX ACL XATTR WIN32_XMLLITE; do off="$off -DENABLE_$f=OFF"; done
  cmake -S libarchive-3.7.2 -B la-b -DCMAKE_TOOLCHAIN_FILE="$WORK/tc.cmake" -DCMAKE_BUILD_TYPE=Release -DCMAKE_INSTALL_PREFIX="$P" \
    -DBUILD_SHARED_LIBS=OFF $off -DZLIB_INCLUDE_DIR="$P/include" -DZLIB_LIBRARY="$P/lib/libzlibstatic.a"
  make -C la-b -j"$J" install
fi
if [ ! -d "$P/include/boost" ]; then
  tar xJf ../src/boost-1.83.0.tar.xz
  for d in boost-1.83.0/libs/*/include boost-1.83.0/libs/numeric/*/include; do [ -d "$d/boost" ] && cp -r "$d/boost" "$P/include/"; done
fi
if [ ! -x "$P/bin/wx-config" ]; then
  tar xjf ../src/wxWidgets-3.1.5.tar.bz2
  mkdir -p wxWidgets-3.1.5/bld && cd wxWidgets-3.1.5/bld
  ../configure --host=x86_64-w64-mingw32 --build=x86_64-linux-gnu --prefix="$P" --disable-shared --with-opengl --with-msw \
    --disable-debug --without-libtiff --with-zlib=builtin --with-libpng=builtin --with-libjpeg=builtin \
    --with-expat=builtin --with-regex=builtin --disable-webview --disable-mediactrl
  make -j"$J" && make install
  cd "$WORK/build"
fi

# RME + Antigas patch
cd "$WORK/src/rme"
git checkout -q -- . && git clean -fdq source && git apply "$HERE/rme-3.7-antigas.patch"
OBJ="$WORK/obj"; mkdir -p "$OBJ"
x86_64-w64-mingw32-gcc -O2 -DNDEBUG -DMI_DEBUG=0 -I"$WORK/src/mimalloc/include" -c "$WORK/src/mimalloc/src/static.c" -o "$OBJ/mimalloc.o"
CXXFLAGS="-I$WORK/src/mimalloc/include -O2 -std=gnu++14 -w $("$P/bin/wx-config" --cxxflags gl,aui,html,adv,core,net,base) -I$P/include -DFREEGLUT_STATIC -DLIBARCHIVE_STATIC -D_WIN32_WINNT=0x0601 -DNDEBUG"
grep -o 'CMAKE_CURRENT_LIST_DIR}/[^ ]*\.cpp' source/CMakeLists.txt | sed 's,CMAKE_CURRENT_LIST_DIR}/,,' | grep -v iomap_otmm |
  xargs -P"$J" -I{} sh -c "x86_64-w64-mingw32-g++ $CXXFLAGS -c source/{} -o $OBJ/\$(basename {} .cpp).o"
cp vcproj/Project/rme_icon.ico "$OBJ/"
# antigas.manifest: UTF-8 code page, so paths with accents (C:\Users\Usuario with an accent) open
cp "$HERE/antigas.manifest" "$OBJ/"
printf 'IDI_ICON1 ICON DISCARDABLE "rme_icon.ico"\n#include "wx/msw/wx.rc"\n1 24 "antigas.manifest"\n' > "$OBJ/rme.rc"
(cd "$OBJ" && x86_64-w64-mingw32-windres -DwxUSE_NO_MANIFEST=1 $("$P/bin/wx-config" --rescomp | sed 's/^[^ ]*//') rme.rc -O coff -o rme_rc.o)
x86_64-w64-mingw32-g++ -static -static-libgcc -static-libstdc++ -o "$WORK/RME_x64.exe" "$OBJ"/*.o \
  $("$P/bin/wx-config" --libs gl,aui,html,adv,core,net,base) "$P/lib/libarchive.a" "$P/lib/libzlibstatic.a" \
  "$P/lib/libfreeglut_static.a" -lopengl32 -lglu32 -lws2_32 -lmswsock -lwinmm -lgdi32 -lbcrypt -luxtheme
x86_64-w64-mingw32-strip -o "$OUT" "$WORK/RME_x64.exe"
sha256sum "$OUT"
