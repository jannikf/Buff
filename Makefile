APP      := Redraft
DERIVED  := build
APP_PATH := $(DERIVED)/Build/Products/Debug/$(APP).app

.PHONY: project build test run install clean

project:
	xcodegen generate --quiet

build: project
	xcodebuild -project $(APP).xcodeproj -scheme $(APP) -configuration Debug \
		-derivedDataPath $(DERIVED) build -quiet

test: project
	xcodebuild -project $(APP).xcodeproj -scheme $(APP) -configuration Debug \
		-derivedDataPath $(DERIVED) test -quiet

run: build
	-pkill -x $(APP)
	open $(APP_PATH)

# A stable location keeps the Accessibility permission attached to one copy of the app.
install: build
	-pkill -x $(APP)
	rm -rf ~/Applications/$(APP).app
	mkdir -p ~/Applications
	cp -R $(APP_PATH) ~/Applications/
	open ~/Applications/$(APP).app

clean:
	rm -rf $(DERIVED) $(APP).xcodeproj
