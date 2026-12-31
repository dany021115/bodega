#!/bin/bash
# build-winemetal.sh SOURCE OUT: builds DXMT's winemetal.so (x86_64) as src/winemetal/unix/meson.build does, without Meson.
# It exists for Macs without the Metal compiler: airconv's three shaders come, compiled, from SHADERS.
#   LLVM     LLVM 15 for x86_64, with its static libraries and headers
#   WINE_LIB folder of the engine that holds winemac.so and ntdll.so
#   SHADERS  air_msad.h, air_samplepos.h and air_tessellation.h, taken from a published library of the same commit
#   HEADERS  DXMT's include/native, with its submodule
set -euo pipefail
: "${LLVM:?}" "${WINE_LIB:?}" "${SHADERS:?}" "${HEADERS:?}"
S=$(cd "$1" && pwd); mkdir -p "$2"; O=$(cd "$2" && pwd); L=$LLVM; W=$WINE_LIB
C="-arch x86_64 -O3 -DNDEBUG -Wimplicit-fallthrough -Wno-unused-parameter -Wno-unused-private-field -Wno-unused-const-variable -Wno-missing-braces -fblocks -DDXMT_PAGE_SIZE=4096 -I$S/include -I$S/libs -mmacosx-version-min=14.0"
A="-std=c++20 -Wno-extern-c-compat -fno-exceptions -funwind-tables -fno-rtti -D_FILE_OFFSET_BITS=64 -D__STDC_CONSTANT_MACROS -D__STDC_FORMAT_MACROS -D__STDC_LIMIT_MACROS -Wno-unnecessary-virtual-specifier -w"
N="-I$HEADERS/windows -I$HEADERS/directx"
rm -f $O/*.o $O/jobs; cd $S/src/airconv
for f in $(sed -n "/^airconv_src = files/,/^\])/p" meson.build | grep -o "[A-Za-z0-9_/]*\.cpp"); do echo "clang++ $C $A $N -I$SHADERS -isystem $L/include -I$S/src/airconv -c -o $O/air_$(basename $f .cpp).o $f" >> $O/jobs; done
for f in DXBCUtils BlobContainer ShaderBinary; do echo "clang++ $C -std=c++20 -w $N -c -o $O/dxbc_$f.o $S/libs/DXBCParser/$f.cpp" >> $O/jobs; done
for f in $(sed -n "/^winemetal_unix_src/,/^\]/p" $S/src/winemetal/unix/meson.build | grep -o "[a-z_]*\.c"); do echo "clang -ObjC $C -w -I$S/src/airconv -c -o $O/unix_${f%.c}.o $S/src/winemetal/unix/$f" >> $O/jobs; done
split -l 1 -a 3 $O/jobs $O/job.; ls $O/job.* | xargs -P 6 -n 1 sh -e; rm -f $O/job.*
D=$(sed -n "/^llvm_deps = \[/,/^\]/p" meson.build | grep -o -- "-lLLVM[A-Za-z0-9]*")
clang++ -arch x86_64 -mmacosx-version-min=14.0 -dynamiclib -o $O/winemetal.so -Wl,-install_name,@rpath/winemetal.so $O/*.o $W/winemac.so $W/ntdll.so \
 -weak_framework CoreFoundation -weak_framework Metal -framework MetalFX -weak_framework Foundation -weak_framework CoreGraphics -weak_framework QuartzCore -weak_framework ColorSync -weak_framework Cocoa \
 -lsqlite3 -L$L/lib -lm -lz -lcurses -lxml2 $D -Wl,-rpath,@loader_path/ -Wl,-rpath,@loader_path/../../
strip -x $O/winemetal.so 2>/dev/null; codesign -f -s - $O/winemetal.so 2>/dev/null; ls -la $O/winemetal.so
