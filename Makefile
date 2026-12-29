APP      := Buff
DERIVED  := build
# Debug builds are a separate app (see project.yml), so these leave an installed Buff alone.
DEV      := Buff Dev
DEV_PATH := $(DERIVED)/Build/Products/Debug/$(DEV).app

# Extra build settings, e.g. SIGN="CODE_SIGN_IDENTITY=-" where there is no certificate.
SIGN     ?=
# For `make app`: the signing identity (ad-hoc by default) and the version to stamp.
IDENTITY ?= -
VERSION  ?=
# On the command line, so that the resource bundle of KeyboardShortcuts is signed the same way.
DEVELOPER_ID := CODE_SIGN_STYLE=Manual DEVELOPMENT_TEAM=37GC6X887W OTHER_CODE_SIGN_FLAGS=--timestamp

.PHONY: project build test run install app clean

project:
	xcodegen generate --quiet

build: project
	xcodebuild -project $(APP).xcodeproj -scheme $(APP) -configuration Debug \
		-derivedDataPath $(DERIVED) $(SIGN) build -quiet

test: project
	xcodebuild -project $(APP).xcodeproj -scheme $(APP) -configuration Debug \
		-derivedDataPath $(DERIVED) $(SIGN) test -quiet

run: build
	-pkill -x "$(DEV)"
	open "$(DEV_PATH)"

# A stable location keeps the Accessibility permission attached to one copy of the app.
install: build
	-pkill -x "$(DEV)"
	rm -rf ~/Applications/"$(DEV).app"
	mkdir -p ~/Applications
	cp -R "$(DEV_PATH)" ~/Applications/
	open ~/Applications/"$(DEV).app"

# Universal Release build, as scripts/release.sh ships it. Notarization needs a secure
# timestamp and no get-task-allow entitlement.
app: project
	xcodebuild -project $(APP).xcodeproj -scheme $(APP) -configuration Release \
		-destination 'generic/platform=macOS' -derivedDataPath $(DERIVED) \
		ARCHS="arm64 x86_64" ONLY_ACTIVE_ARCH=NO \
		CODE_SIGN_IDENTITY="$(IDENTITY)" CODE_SIGN_INJECT_BASE_ENTITLEMENTS=NO \
		$(if $(filter -,$(IDENTITY)),OTHER_CODE_SIGN_FLAGS=--timestamp=none,$(DEVELOPER_ID)) \
		$(if $(VERSION),MARKETING_VERSION=$(VERSION) CURRENT_PROJECT_VERSION=$(VERSION)) \
		build -quiet

clean:
	rm -rf $(DERIVED) $(APP).xcodeproj
