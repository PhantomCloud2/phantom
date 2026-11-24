# ==============================================================================
# Phantom / Nano Multi-Brand Flutter Makefile
# ==============================================================================

# Core library release version ("latest" automatically fetches the latest formal GitHub Release)
CORE_VERSION ?= latest
ifeq ($(CORE_VERSION),latest)
	CORE_REPO ?= https://github.com/PhantomCloud2/phantom-core/releases/latest/download
else
	CORE_REPO ?= https://github.com/PhantomCloud2/phantom-core/releases/download/$(CORE_VERSION)
endif

# Brand selection: phantom (default) or nano
BRAND ?= phantom
ifeq ($(BRAND),nano)
	TARGET   := lib/main_nano.dart
	FLAVOR   := nano
	APP_NAME := Nano
else
	TARGET   := lib/main.dart
	FLAVOR   := phantom
	APP_NAME := Phantom
endif

MKDIR := mkdir -p
RM    := rm -rf
SEP   := /

ifeq ($(OS),Windows_NT)
    ifeq ($(IS_GITHUB_ACTIONS),)
		MKDIR := -mkdir
		RM    := rmdir /s /q
		SEP   := \\
	endif
endif

BINDIR      := libcore$(SEP)bin
ANDROID_OUT := android$(SEP)app$(SEP)libs
IOS_OUT     := ios$(SEP)Frameworks
CORE_NAME   := phantom-core
LIB_NAME    := libcore

.PHONY: help get gen translate analyze test switch run clean prepare \
        macos-libs windows-libs android-libs linux-libs ios-libs \
        android-apk-libs android-aab-libs get-geo-assets \
        macos-prepare windows-prepare android-prepare linux-prepare ios-prepare \
        android-apk-prepare android-aab-prepare linux-appimage-prepare linux-rpm-prepare linux-deb-prepare ios-temp-prepare \
        build-macos build-macos-dmg build-windows build-linux build-apk build-apk-split build-aab \
        macos-release windows-release linux-release android-release android-apk-release android-aab-release ios-release \
        macos-install-dependencies linux-install-dependencies windows-install-dependencies android-install-dependencies \
        android-apk-install-dependencies android-aab-install-dependencies ios-install-dependencies \
        icons-phantom icons-nano gen_translations protos release

# ==============================================================================
# Helper / Usage
# ==============================================================================
help:
	@echo "Phantom / Nano Project Automation Commands:"
	@echo ""
	@echo "  [Daily Development]"
	@echo "    make get                         Install Dart & Flutter dependencies"
	@echo "    make gen                         Run build_runner code generation"
	@echo "    make translate                   Run slang translation generation"
	@echo "    make analyze                     Run static analysis checks"
	@echo "    make test                        Run unit test suite"
	@echo "    make switch [BRAND=nano|phantom] Switch native brand assets & icons"
	@echo "    make icons-phantom               Generate all platform icons for Phantom"
	@echo "    make icons-nano                  Generate all platform icons for Nano"
	@echo "    make run [BRAND=nano|phantom]    Run target brand on connected device"
	@echo "    make clean                       Clean build cache"
	@echo ""
	@echo "  [Environment Preparation & Core Download]"
	@echo "    make macos-prepare               Download macOS core & prepare project"
	@echo "    make windows-prepare             Download Windows core & prepare project"
	@echo "    make android-prepare             Download Android core & prepare project"
	@echo "    make linux-prepare               Download Linux core & prepare project"
	@echo "    make ios-prepare                 Download iOS core & pod install"
	@echo ""
	@echo "  [Build & Packaging]"
	@echo "    make build-macos [BRAND=..]      Build macOS release binary"
	@echo "    make build-macos-dmg [BRAND=..]  Build macOS release & package DMG"
	@echo "    make build-windows [BRAND=..]    Build Windows release & package installer"
	@echo "    make build-apk [BRAND=..]        Build universal Android APK"
	@echo "    make build-apk-split [BRAND=..]  Build split-per-ABI Android APKs"
	@echo "    make build-aab [BRAND=..]        Build Android App Bundle"

# ==============================================================================
# Daily Development Tasks
# ==============================================================================
get:
	flutter pub get

gen:
	dart run build_runner build --delete-conflicting-outputs

translate:
	dart run slang

analyze:
	flutter analyze lib/ test/ tool/

test:
	flutter test --no-pub

switch:
	dart run tool/switch_brand.dart $(BRAND)

run: switch
	flutter run -t $(TARGET)

clean:
	flutter clean

icons: icons-phantom icons-nano

icons-phantom:
	@mkdir -p macos/Runner/Assets.xcassets/AppIcon.appiconset
	@cp -f macos/Runner/Assets.xcassets/AppIcon-phantom.appiconset/Contents.json macos/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json 2>/dev/null || true
	dart run flutter_launcher_icons -f flutter_launcher_icons-phantom.yaml
	@if [ -d macos/Runner/Assets.xcassets/AppIcon.appiconset ]; then \
		cp -R macos/Runner/Assets.xcassets/AppIcon.appiconset/ macos/Runner/Assets.xcassets/AppIcon-phantom.appiconset/ && \
		rm -rf macos/Runner/Assets.xcassets/AppIcon.appiconset; \
	fi
	@if [ -f windows/runner/resources/app_icon.ico ]; then \
		mv windows/runner/resources/app_icon.ico windows/runner/resources/app_icon_phantom.ico; \
	fi

icons-nano:
	@mkdir -p macos/Runner/Assets.xcassets/AppIcon.appiconset
	@cp -f macos/Runner/Assets.xcassets/AppIcon-nano.appiconset/Contents.json macos/Runner/Assets.xcassets/AppIcon.appiconset/Contents.json 2>/dev/null || true
	dart run flutter_launcher_icons -f flutter_launcher_icons-nano.yaml
	@if [ -d macos/Runner/Assets.xcassets/AppIcon.appiconset ]; then \
		cp -R macos/Runner/Assets.xcassets/AppIcon.appiconset/ macos/Runner/Assets.xcassets/AppIcon-nano.appiconset/ && \
		rm -rf macos/Runner/Assets.xcassets/AppIcon.appiconset; \
	fi
	@if [ -f windows/runner/resources/app_icon.ico ]; then \
		mv windows/runner/resources/app_icon.ico windows/runner/resources/app_icon_nano.ico; \
	fi

prepare: get gen translate

# ==============================================================================
# Prebuilt Core Download Targets
# ==============================================================================
macos-libs:
	@$(MKDIR) $(BINDIR) || echo "Folder already exists. Skipping..."
	curl -fsSL "$(CORE_REPO)/tunnel-core-macos-universal.tar.gz" | tar xz -C $(BINDIR)/
	@ls -la $(BINDIR)

windows-libs:
	@$(MKDIR) $(BINDIR) || echo "Folder already exists. Skipping..."
	curl -fsSL "$(CORE_REPO)/tunnel-core-windows-amd64.tar.gz" | tar xz -C $(BINDIR)$(SEP)
	@cp $(BINDIR)/libcore.dll . 2>/dev/null || true
	@ls $(BINDIR) || dir $(BINDIR)$(SEP)

android-libs:
	@$(MKDIR) $(ANDROID_OUT) || echo "Folder already exists. Skipping..."
	curl -fsSL "$(CORE_REPO)/tunnel-core-android.tar.gz" | tar xz -C $(ANDROID_OUT)/
	@ls -la $(ANDROID_OUT)

android-apk-libs: android-libs
android-aab-libs: android-libs

linux-libs:
	@$(MKDIR) $(BINDIR) || echo "Folder already exists. Skipping..."
	curl -fsSL "$(CORE_REPO)/tunnel-core-linux-amd64.tar.gz" | tar xz -C $(BINDIR)/
	@ls -la $(BINDIR)

ios-libs:
	@$(MKDIR) $(IOS_OUT) || echo "Folder already exists. Skipping..."
	$(RM) $(IOS_OUT)/Libcore.xcframework
	curl -fsSL "$(CORE_REPO)/tunnel-core-ios.tar.gz" | tar xz -C $(IOS_OUT)/

get-geo-assets:
	@echo "Geo assets handled via phantom-core"

# ==============================================================================
# Preparation Targets (With Backward-Compatible Aliases)
# ==============================================================================
macos-prepare: macos-libs prepare
windows-prepare: windows-libs prepare
android-prepare: android-libs prepare
linux-prepare: linux-libs prepare
ios-prepare: ios-libs prepare
	cd ios && pod repo update && pod install && echo "Done iOS prepare"

android-apk-prepare: android-prepare
android-aab-prepare: android-prepare
linux-appimage-prepare: linux-prepare
linux-rpm-prepare: linux-prepare
linux-deb-prepare: linux-prepare

ios-temp-prepare: ios-prepare
	flutter build ios-framework
	cd ios && pod install

# ==============================================================================
# Local Build & Packaging Tasks
# ==============================================================================
build-macos: switch
	flutter build macos --release -t $(TARGET)
	@if [ -d "build/macos/Build/Products/Release/phantom.app" ] && [ ! -d "build/macos/Build/Products/Release/$(APP_NAME).app" ]; then \
		cp -R "build/macos/Build/Products/Release/phantom.app" "build/macos/Build/Products/Release/$(APP_NAME).app"; \
	fi

build-macos-dmg: build-macos
	cd build/macos/Build/Products/Release && hdiutil create -volname "$(APP_NAME)" -srcfolder "$(APP_NAME).app" -ov -format UDZO "$(APP_NAME)-macOS-universal.dmg"
	@ls -la build/macos/Build/Products/Release/*.dmg

build-windows: switch
	dart run tool/pack_windows.dart --brand=$(BRAND)

build-linux: switch
	flutter build linux --release -t $(TARGET)

build-apk: switch
	flutter build apk --flavor $(FLAVOR) -t $(TARGET) --release

build-apk-split: switch
	flutter build apk --flavor $(FLAVOR) -t $(TARGET) --release --split-per-abi

build-aab: switch
	flutter build appbundle --flavor $(FLAVOR) -t $(TARGET) --release

# Backward-Compatible Release Target Aliases
macos-release: build-macos-dmg
windows-release: build-windows
linux-release: build-linux
android-release: build-apk
android-apk-release: build-apk-split
android-aab-release: build-aab
ios-release:
	flutter build ipa --release -t $(TARGET)

# ==============================================================================
# Source Compilation & Protos (Optional / When Libcore source is present)
# ==============================================================================
protos:
	make -C libcore -f Makefile protos
	protoc --dart_out=grpc:lib/services/singbox/generated --proto_path=libcore/protos libcore/protos/*.proto

build-headers:
	make -C libcore -f Makefile headers && mv $(BINDIR)/$(CORE_NAME)-headers.h $(BINDIR)/libcore.h

build-android-libs:
	make -C libcore -f Makefile android
	mv $(BINDIR)/$(LIB_NAME).aar $(ANDROID_OUT)/

build-windows-libs:
	make -C libcore -f Makefile windows-amd64

build-linux-libs:
	make -C libcore -f Makefile linux-amd64

build-macos-libs:
	make -C libcore -f Makefile macos-universal

build-ios-libs:
	$(RM) $(IOS_OUT)/Libcore.xcframework
	make -C libcore -f Makefile ios
	mv $(BINDIR)/Libcore.xcframework $(IOS_OUT)/Libcore.xcframework

# ==============================================================================
# Environment Setup Helpers & Aliases
# ==============================================================================
gen_translations: translate

macos-install-dependencies:
	brew install create-dmg tree

linux-install-dependencies:
	sudo apt-get update
	sudo apt install -y clang ninja-build pkg-config cmake libgtk-3-dev locate libglib2.0-dev libgio2.0-cil-dev libayatana-appindicator3-dev fuse rpm patchelf file appstream

windows-install-dependencies:
	@echo "Windows dependencies configured"

android-install-dependencies:
	@echo "Android dependencies configured"
android-apk-install-dependencies: android-install-dependencies
android-aab-install-dependencies: android-install-dependencies

ios-install-dependencies:
	brew install create-dmg tree

# ==============================================================================
# Version Release Helper
# ==============================================================================
release:
	@echo "Previous version was $$(git describe --tags $$(git rev-list --tags --max-count=1))"
	@echo "WARNING: This operation will create a version tag and push to GitHub"
	@if [ "$$(curl -o /dev/null -I -s -L -w "%{http_code}" $(CORE_REPO)/tunnel-core-macos-universal.tar.gz)" != "200" ]; then \
		echo "Core $(CORE_VERSION) not found at $(CORE_REPO)"; \
		exit 3; \
	fi
	bash -c '\
	cversion_string=$$(grep -e "^version:" pubspec.yaml | cut -d: -f2-); \
	cstr_version=`echo "$${cversion_string}" | sed -n "s/[ ]*\\([0-9]\\+\\.[0-9]\\+\\.[0-9]\\+\\)+.*/\\1/p"`; \
	[ "$$cversion_string" == "" ] && { echo "getting old version error"; exit 1 ; }; \
	cbuild_number=`echo "$${cversion_string}" | sed -n "s/.*+\\([0-9]\\+\\)/\\1/p"`; \
	echo "Current Version Name:$${cstr_version}   Build Number:$${cbuild_number}"; \
	read -p "new Version? (provide the next x.y.z semver) : " TAG && \
	echo $$TAG && \
	[[ "$$TAG" =~ ^[0-9]{1,2}\.[0-9]{1,2}\.[0-9]{1,2}(\.dev)?$$ ]] || { echo "Incorrect tag. e.g., 1.2.3 or 1.2.3.dev"; exit 1; } && \
	IFS="." read -r -a VERSION_ARRAY <<< "$$TAG" && \
	VERSION_STR="$${VERSION_ARRAY[0]}.$${VERSION_ARRAY[1]}.$${VERSION_ARRAY[2]}" && \
	BUILD_NUMBER=$$(( $${VERSION_ARRAY[0]} * 10000 + $${VERSION_ARRAY[1]} * 100 + $${VERSION_ARRAY[2]} )) && \
	echo "version: $${VERSION_STR}+$${BUILD_NUMBER}" && \
	sed -i "" "s/^version: .*/version: $${VERSION_STR}\+$${BUILD_NUMBER}/g" pubspec.yaml && \
	sed -i "" "s/^AppVersion=.*/AppVersion=$${VERSION_STR}/g" make_exe.iss && \
	sed -i "" "s/^VersionInfoVersion=.*/VersionInfoVersion=$${VERSION_STR}/g" make_exe.iss && \
	sed -i "" "s/CURRENT_PROJECT_VERSION = $${cbuild_number}/CURRENT_PROJECT_VERSION = $${BUILD_NUMBER}/g" ios/Runner.xcodeproj/project.pbxproj && \
	sed -i "" "s/MARKETING_VERSION = $${cstr_version}/MARKETING_VERSION = $${VERSION_STR}/g" ios/Runner.xcodeproj/project.pbxproj && \
	git tag $${TAG} > /dev/null && \
	gitchangelog > HISTORY.md || { git tag -d $${TAG}; echo "Please run pip install gitchangelog pystache mustache markdown"; exit 2; } && \
	git tag -d $${TAG} > /dev/null && \
	git add ios/Runner.xcodeproj/project.pbxproj pubspec.yaml make_exe.iss HISTORY.md && \
	git commit -m "release: version $${TAG}" && \
	echo "creating git tag : v$${TAG}" && \
	git push && \
	git tag v$${TAG} && \
	git push -u origin HEAD --tags && \
	echo "Github Actions will detect the new tag and release the new version."'
