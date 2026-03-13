# ┌─────────────────────────────────────────────────────────────┐
# │  Super Marioden — CLI Makefile                             │
# │  Usage:  make run | make build-all | make release V=0.1.0  │
# └─────────────────────────────────────────────────────────────┘

GODOT   := godot
BUTLER  := butler
PROJECT := .
OUT     := exports
NAME    := SuperMarioden
ITCH    := YOUR_ITCH_USER/super-marioden

.PHONY: run edit import build-windows build-linux build-mac build-android \
        build-msix build-all clean deploy-itch deploy-play deploy-msstore \
        release lint format validate

# ── Development ────────────────────────────────────────────────
run:
	$(GODOT) --path $(PROJECT)

run-debug:
	$(GODOT) --path $(PROJECT) --verbose

edit:
	$(GODOT) --path $(PROJECT) --editor

## Headless import — required before first CLI export
import:
	$(GODOT) --path $(PROJECT) --headless --import --quit

## Validate project loads without display (CI smoke test)
validate:
	$(GODOT) --path $(PROJECT) --headless --quit-after 1

# ── Export Builds ──────────────────────────────────────────────
build-windows: import
	@mkdir -p $(OUT)/windows
	$(GODOT) --path $(PROJECT) --headless --export-release "Windows Desktop" $(OUT)/windows/$(NAME).exe
	@echo "✓ Windows → $(OUT)/windows/$(NAME).exe"

build-linux: import
	@mkdir -p $(OUT)/linux
	$(GODOT) --path $(PROJECT) --headless --export-release "Linux" $(OUT)/linux/$(NAME).x86_64
	@echo "✓ Linux → $(OUT)/linux/$(NAME).x86_64"

build-mac: import
	@mkdir -p $(OUT)/macos
	$(GODOT) --path $(PROJECT) --headless --export-release "macOS" $(OUT)/macos/$(NAME).dmg
	@echo "✓ macOS → $(OUT)/macos/$(NAME).dmg"

build-android: import
	@mkdir -p $(OUT)/android
	$(GODOT) --path $(PROJECT) --headless --export-release "Android" $(OUT)/android/$(NAME).apk
	@echo "✓ Android APK → $(OUT)/android/$(NAME).apk"

## Build signed AAB for Google Play (requires keystore)
build-android-aab: import
	@mkdir -p $(OUT)/android
	$(GODOT) --path $(PROJECT) --headless --export-release "Android" $(OUT)/android/$(NAME).aab
	@echo "✓ Android AAB → $(OUT)/android/$(NAME).aab"

## Generate Android signing keystore (one-time)
keygen:
	keytool -genkeypair -v -keystore super-marioden.keystore \
		-alias supermarioden -keyalg RSA -keysize 2048 -validity 10000
	@echo "✓ Keystore created. BACK THIS UP — if lost, you can never update the app."
	@echo "  To encode for CI: base64 -w0 super-marioden.keystore | gh secret set ANDROID_KEYSTORE_BASE64"

## Build MSIX from the Windows .exe export (Windows/pwsh only)
build-msix: build-windows
	@test -n "$(V)" || (echo "Usage: make build-msix V=0.1.0" && exit 1)
	pwsh msix/build-msix.ps1 -Version "$(V).0"
	@echo "✓ MSIX → $(OUT)/msix/$(NAME)-$(V).0.msix"

build-all: build-windows build-linux build-mac build-android

# ── Deployment ─────────────────────────────────────────────────
deploy-itch: build-all
	$(BUTLER) push $(OUT)/windows/ $(ITCH):windows --userversion $(V)
	$(BUTLER) push $(OUT)/linux/   $(ITCH):linux   --userversion $(V)
	$(BUTLER) push $(OUT)/macos/   $(ITCH):macos   --userversion $(V)
	$(BUTLER) push $(OUT)/android/ $(ITCH):android --userversion $(V)
	$(BUTLER) status $(ITCH)
	@echo "✓ All channels pushed to Itch.io as $(V)"

deploy-play:
	cd fastlane && fastlane android deploy

## Submit MSIX to Microsoft Store via msstore-cli
deploy-msstore:
	@test -n "$(V)" || (echo "Usage: make deploy-msstore V=0.1.0" && exit 1)
	msstore publish -i $(OUT)/msix/$(NAME)-$(V).0.msix
	@echo "✓ Submitted to Microsoft Store — check Partner Center for status"

## Full tagged release: git tag → triggers CI pipeline
release:
	@test -n "$(V)" || (echo "Usage: make release V=0.1.0" && exit 1)
	git tag -a "v$(V)" -m "Release v$(V)"
	git push origin "v$(V)"
	@echo "✓ Tag v$(V) pushed — CI will build and deploy to all stores"

# ── Lint (requires: pip install gdtoolkit) ─────────────────────
lint:
	gdlint scripts/

format:
	gdformat scripts/

# ── Cleanup ────────────────────────────────────────────────────
clean:
	rm -rf $(OUT)/*
	@echo "✓ Exports cleaned"
