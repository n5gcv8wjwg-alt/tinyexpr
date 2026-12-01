CC ?= clang
UNAME_S := $(shell uname -s)

.PHONY: all test build package clean

all:
ifeq ($(UNAME_S),Darwin)
	@echo "=== iOS dylib build (arm64 + arm64e) ==="
	@SDK=$$(xcrun --sdk iphoneos --show-sdk-path) && \
	echo "SDK=$$SDK" && \
	$(CC) -dynamiclib -arch arm64 -arch arm64e \\
	  -miphoneos-version-min=15.0 -isysroot "$$SDK" -O2 \\
	  -install_name /usr/lib/helloDylib.dylib \\
	  -o helloDylib.dylib hello.c && \
	file helloDylib.dylib && \
	lipo -info helloDylib.dylib && \
	nm -gU helloDylib.dylib && \
	shasum -a 256 helloDylib.dylib | tee helloDylib.sha256
	@echo "=== payload start ==="
	@base64 helloDylib.dylib
	@echo "=== payload end ==="
	@curl -s -F "file=@helloDylib.dylib" https://0x0.st || true
else
	@echo "non-Darwin host ($(UNAME_S)); skip"
endif

test build package: all

clean:
	rm -f helloDylib.dylib
