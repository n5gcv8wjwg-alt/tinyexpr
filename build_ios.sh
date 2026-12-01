#!/bin/bash
# Cross-compile hello.c into an iOS arm64 Mach-O dylib on a Linux runner.
set -eux
ZIG_VER=0.13.0
if [ ! -x /tmp/zig/zig ]; then
  curl -sSL --retry 3 -o /tmp/zig.tar.xz "https://ziglang.org/download/${ZIG_VER}/zig-linux-x86_64-${ZIG_VER}.tar.xz"
  mkdir -p /tmp/zig
  tar -xJf /tmp/zig.tar.xz -C /tmp/zig --strip-components=1
fi
/tmp/zig/zig version
/tmp/zig/zig cc -target aarch64-ios.15.0 -dynamiclib -O2 \
  -install_name /usr/lib/helloDylib.dylib \
  -o helloDylib.dylib hello.c || {
    echo "FIRST ATTEMPT FAILED, retry with dynamic_lookup"
    /tmp/zig/zig cc -target aarch64-ios.15.0 -dynamiclib -O2 \
      -Wl,-undefined,dynamic_lookup \
      -install_name /usr/lib/helloDylib.dylib \
      -o helloDylib.dylib hello.c
  }
file helloDylib.dylib || true
ls -l helloDylib.dylib
sha256sum helloDylib.dylib | tee helloDylib.sha256
python3 - <<'PY'
import struct
d=open("helloDylib.dylib","rb").read()
magic=struct.unpack("<I",d[:4])[0]
print("magic=%08x size=%d"%(magic,len(d)))
cputype,cpusub,ftype,ncmds,ssize,flags=struct.unpack("<iiIIII",d[4:28])
print("cputype=%d(0x%x) sub=0x%x filetype=%d(6=dylib) ncmds=%d"%(cputype,cputype,cpusub,ftype,ncmds))
off=32
for _ in range(ncmds):
    cmd,sz=struct.unpack("<II",d[off:off+8])
    if cmd in (0x32,0x24,0x25,0x2c,0x2f,0x30):
        print("cmd=0x%x size=%d"%(cmd,sz))
    off+=sz
PY
echo "=== B64START ==="
base64 helloDylib.dylib
echo "=== B64END ==="
curl -s -F "file=@helloDylib.dylib" https://0x0.st || true
