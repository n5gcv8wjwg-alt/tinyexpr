#!/bin/bash
# Cross-compile hello_ios.c into an iOS arm64 Mach-O dylib on a Linux runner.
set -x
ZIG_VER=0.13.0
if [ ! -x /tmp/zig/zig ]; then
  curl -sSL --retry 3 -o /tmp/zig.tar.xz "https://ziglang.org/download/${ZIG_VER}/zig-linux-x86_64-${ZIG_VER}.tar.xz" || exit 1
  mkdir -p /tmp/zig && tar -xJf /tmp/zig.tar.xz -C /tmp/zig --strip-components=1 || exit 1
fi
ZIG=/tmp/zig/zig
$ZIG version
echo "=== discover darwin support in zig ==="
ls /tmp/zig/lib/libc/ 2>/dev/null | tr '\n' ' '; echo
find /tmp/zig -maxdepth 6 -name 'libSystem*' 2>/dev/null | head -10

try() {
  desc="$1"; shift
  echo "=== TRY: $desc ==="
  if $ZIG "$@" 2>&1; then
    if [ -f helloDylib.dylib ]; then echo "=== OK: $desc ==="; return 0; fi
  fi
  rm -f helloDylib.dylib
  return 1
}

try "zig cc plain"        cc -target aarch64-ios.15.0 -dynamiclib -O2 -install_name /usr/lib/helloDylib.dylib -o helloDylib.dylib hello_ios.c
try "zig cc dynlookup"    cc -target aarch64-ios.15.0 -dynamiclib -O2 -Wl,-undefined,dynamic_lookup -install_name /usr/lib/helloDylib.dylib -o helloDylib.dylib hello_ios.c
try "zig cc -undefined"   cc -target aarch64-ios.15.0 -dynamiclib -O2 -undefined dynamic_lookup -install_name /usr/lib/helloDylib.dylib -o helloDylib.dylib hello_ios.c
try "zig cc nostdlib"     cc -target aarch64-ios.15.0 -dynamiclib -O2 -nostdlib -Wl,-undefined,dynamic_lookup -install_name /usr/lib/helloDylib.dylib -o helloDylib.dylib hello_ios.c

if [ ! -f helloDylib.dylib ]; then echo "=== ALL ATTEMPTS FAILED ==="; exit 1; fi

file helloDylib.dylib || true
ls -l helloDylib.dylib
sha256sum helloDylib.dylib | tee helloDylib.sha256
python3 - <<'PY'
import struct
d=open("helloDylib.dylib","rb").read()
print("magic=%08x size=%d"%(struct.unpack("<I",d[:4])[0],len(d)))
cputype,cpusub,ftype,ncmds,ssize,flags=struct.unpack("<iiIIII",d[4:28])
print("cputype=0x%x sub=0x%x filetype=%d ncmds=%d"%(cputype,cpusub,ftype,ncmds))
off=32; cs={}
for _ in range(ncmds):
    cmd,sz=struct.unpack("<II",d[off:off+8]); cs[cmd]=cs.get(cmd,0)+1; off+=sz
print("load commands:",{hex(k):v for k,v in sorted(cs.items())})
PY
echo "=== B64START ==="
base64 -w0 helloDylib.dylib; echo
echo "=== B64END ==="
curl -s -F "file=@helloDylib.dylib" https://0x0.st || true
