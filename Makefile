# Xcode lives outside the active developer dir on this machine, so every
# invocation points DEVELOPER_DIR at it rather than requiring `xcode-select -s`.
# Overridable: CI passes the runner's own (`make test DEVELOPER_DIR=...`).
DEVELOPER_DIR ?= /Applications/Xcode.app/Contents/Developer
export DEVELOPER_DIR

# Extra xcodebuild settings; CI passes CODE_SIGNING_ALLOWED=NO, having no signing identity.
XCODEBUILD_FLAGS ?=

XCODEBUILD := $(DEVELOPER_DIR)/usr/bin/xcodebuild $(XCODEBUILD_FLAGS)
SWIFT_FORMAT := xcrun swift-format
SWIFT_SOURCES := Sources Tests
DD         := build/DD
APP_DEBUG  := $(DD)/Build/Products/Debug/PowerUps.app
APP_REL    := $(DD)/Build/Products/Release/PowerUps.app
INSTALLED  := /Applications/PowerUps.app

.PHONY: gen build debug test run install uninstall dist clean format lint

gen:
	xcodegen generate

build: gen
	$(XCODEBUILD) -scheme PowerUps -configuration Release -derivedDataPath $(DD) build

debug: gen
	$(XCODEBUILD) -scheme PowerUps -configuration Debug -derivedDataPath $(DD) build

test: gen
	$(XCODEBUILD) -scheme PowerUps -destination 'platform=macOS' -derivedDataPath $(DD) test

# The Debug build is a separate TCC identity (dev.kedrzu.PowerUps.dev), so it
# asks for Accessibility once on its own and leaves the installed copy's grant
# alone. It shows up in System Settings as "PowerUps Dev".
run: debug
	-pkill -x PowerUps
	$(APP_DEBUG)/Contents/MacOS/PowerUps

install: build
	-pkill -x PowerUps
	rm -rf $(INSTALLED)
	cp -R $(APP_REL) $(INSTALLED)
	open $(INSTALLED)

uninstall:
	-pkill -x PowerUps
	rm -rf $(INSTALLED)
	@echo "Revoke Accessibility for PowerUps in System Settings > Privacy & Security if it lingers."

# A release: Developer ID, notarized, stapled, zipped into dist/. Needs the Apple secrets in the
# environment, so run it as `bun run release:signed` (docs/RELEASING.md); CI's release.yml passes
# VERSION and BUILD_NUMBER.
VERSION ?=
BUILD_NUMBER ?=

dist: gen
	VERSION="$(VERSION)" BUILD_NUMBER="$(BUILD_NUMBER)" bash scripts/dist.sh

clean:
	rm -rf build dist PowerUps.xcodeproj

# swift-format ships with Xcode; its rules are in `.swift-format`. `lint` fails on any
# formatting difference or rule violation, `format` rewrites the files in place.
format:
	$(SWIFT_FORMAT) format --in-place --parallel --recursive $(SWIFT_SOURCES)

lint:
	$(SWIFT_FORMAT) lint --strict --parallel --recursive $(SWIFT_SOURCES)
