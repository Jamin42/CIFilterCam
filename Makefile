# FlipCam (CIFilterCam fork) — build & install helpers. macOS + Xcode only.
#   make configure TEAM_ID=AB12CD34EF PREFIX=com.yourname
#   make install   # builds Release, copies to /Applications, opens it
PROJECT  := CIFilterCam.xcodeproj
SCHEME   := CIFilterCam
BUILD    := build
APP      := $(BUILD)/Build/Products/Release/CIFilterCam.app

.PHONY: configure build install logs clean

configure:
	scripts/configure.sh $(TEAM_ID) $(PREFIX)

build:
	xcodebuild -project $(PROJECT) -scheme $(SCHEME) -configuration Release \
	  -derivedDataPath $(BUILD) -allowProvisioningUpdates build

# System extensions only activate from /Applications.
install: build
	rm -rf /Applications/CIFilterCam.app
	cp -R $(APP) /Applications/
	open /Applications/CIFilterCam.app

logs:
	log stream --predicate 'eventMessage CONTAINS "FlipCam"' --level info

clean:
	rm -rf $(BUILD)
