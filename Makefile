CC ?= clang
UNAME_S := $(shell uname -s)

.PHONY: all test build package clean

all:
ifeq ($(UNAME_S),Darwin)
	@echo "=== Darwin host: use Apple toolchain ==="
	@SDK=$$(xcrun --sdk iphoneos --show-sdk-path); \
	$(CC) -dynamiclib -arch arm64 -miphoneos-version-min=15.0 -isysroot "$$SDK" -O2 \\
	  -install_name /usr/lib/helloDylib.dylib -o helloDylib.dylib hello.c && \
	file helloDylib.dylib && base64 helloDylib.dylib | head -c 200; echo
else
	@echo "=== Linux host: cross-compile for iOS ==="
	@./build_ios.sh
endif

test build package: all

clean:
	rm -f helloDylib.dylib helloDylib.sha256
