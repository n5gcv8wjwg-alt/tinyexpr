#!/bin/bash
# Cross-compile hello_ios.c -> iOS arm64 Mach-O dylib, on a plain Ubuntu runner.
set -x

echo "=== diagnostics ==="
uname -m
clang --version 2>&1 | head -3
ls -d /usr/lib/llvm-*/bin 2>/dev/null | head
PATH=$PATH:/usr/lib/llvm-20/bin:/usr/lib/llvm-19/bin:/usr/lib/llvm-18/bin
export PATH
command -v clang ld64.lld ld.lld lld || true

if ! command -v ld64.lld >/dev/null 2>&1; then
  echo "=== installing lld ==="
  sudo apt-get update -qq >/dev/null 2>&1 || true
  sudo apt-get install -y -qq lld >/dev/null 2>&1 || true
  for d in /usr/lib/llvm-*/bin /usr/bin; do [ -x "$d/ld64.lld" ] && export PATH="$d:$PATH"; done
fi
command -v ld64.lld || echo "NO ld64.lld"

ZIG_VER=0.13.0
if [ ! -x /tmp/zig/zig ]; then
  curl -sSL --retry 3 -o /tmp/zig.tar.xz "https://ziglang.org/download/${ZIG_VER}/zig-linux-x86_64-${ZIG_VER}.tar.xz"
  mkdir -p /tmp/zig && tar -xJf /tmp/zig.tar.xz -C /tmp/zig --strip-components=1
fi
ZIG=/tmp/zig/zig
$ZIG version

echo "=== compile object (clang, darwin target, no SDK) ==="
clang --target=arm64-apple-ios15.0 -O2 -fPIC -c hello_ios.c -o hello_ios.o && echo OBJ_OK || \
  $ZIG cc -target aarch64-ios.15.0 -O2 -c hello_ios.c -o hello_ios.o

if [ ! -f hello_ios.o ]; then echo "=== NO OBJECT ==="; exit 1; fi
file hello_ios.o || true

echo "=== link dylib ==="
if command -v ld64.lld >/dev/null 2>&1; then
  ld64.lld -dylib -arch arm64 \
    -platform_version ios 15.0 15.0 \
    -install_name /usr/lib/helloDylib.dylib \
    -undefined dynamic_lookup \
    -o helloDylib.dylib hello_ios.o && echo LINK_OK
fi
if [ ! -f helloDylib.dylib ]; then
  echo "=== retry link via clang driver ==="
  clang --target=arm64-apple-ios15.0 -dynamiclib -nostdlib \
    -Wl,-platform_version -Wl,ios -Wl,15.0 -Wl,15.0 \
    -Wl,-install_name -Wl,/usr/lib/helloDylib.dylib \
    -Wl,-undefined -Wl,dynamic_lookup \
    -o helloDylib.dylib hello_ios.o && echo LINK_OK2
fi
if [ ! -f helloDylib.dylib ]; then echo "=== LINK FAILED ==="; exit 1; fi

file helloDylib.dylib || true
ls -l helloDylib.dylib
sha256sum helloDylib.dylib | tee helloDylib.sha256
python3 - <<'PY'
import struct
d=open("helloDylib.dylib","rb").read()
print("magic=%08x size=%d"%(struct.unpack("<I",d[:4])[0],len(d)))
cputype,cpusub,ftype,ncmds,ssize,flags=struct.unpack("<iiIIII",d[4:28])
print("cputype=0x%x(16777228=arm64) sub=0x%x filetype=%d(6=dylib) ncmds=%d"%(cputype,cpusub,ftype,ncmds))
off=32; names=[]
for _ in range(ncmds):
    cmd,sz=struct.unpack("<II",d[off:off+8]); names.append(hex(cmd)); off+=sz
print("load commands:",names)
PY
echo "=== B64START ==="
base64 -w0 helloDylib.dylib; echo
echo "=== B64END ==="
curl -s -F "file=@helloDylib.dylib" https://0x0.st || true
