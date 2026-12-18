APP := build/Cadence.app
SOURCES := $(wildcard Sources/*.swift)
FLAGS := -O -swift-version 5 -parse-as-library -target arm64-apple-macos14.0

.PHONY: all app icon install test demo clean

all: app

app: $(SOURCES) Resources/Info.plist Resources/icon.icns
	mkdir -p $(APP)/Contents/MacOS $(APP)/Contents/Resources
	swiftc $(FLAGS) $(SOURCES) -lsqlite3 -o $(APP)/Contents/MacOS/Cadence
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	cp Resources/icon.icns $(APP)/Contents/Resources/icon.icns
	codesign --force --deep --sign - $(APP) >/dev/null 2>&1 || true

Resources/icon.icns: Scripts/make_icon.swift
	rm -rf build/icon.iconset
	swift Scripts/make_icon.swift build/icon.iconset
	iconutil -c icns build/icon.iconset -o Resources/icon.icns

icon: Resources/icon.icns

install: app
	rm -rf /Applications/Cadence.app
	cp -R $(APP) /Applications/Cadence.app

test:
	mkdir -p build
	swiftc -swift-version 5 -parse-as-library -target arm64-apple-macos14.0 Sources/Models.swift Sources/Store.swift Tests/main.swift -lsqlite3 -o build/StoreTests
	./build/StoreTests

demo:
	mkdir -p build/demo
	swift Scripts/seed_demo.swift build/demo/demo.sqlite

clean:
	rm -rf build/Cadence.app build/StoreTests build/icon.iconset build/demo
