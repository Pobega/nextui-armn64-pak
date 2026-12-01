PAK_NAME ?= $(shell jq -r .name pak.json 2>/dev/null || echo ARMN64)
PLATFORMS ?= tg5040 tg5050 h700

ARMN64_REPO ?= https://github.com/MagnominusGit/armN64.git
ARMN64_COMMIT ?= 79e2213ab4228b07f3702022627ba67fabf2a9d1

CONTAINER_RUNTIME ?= $(shell command -v docker 2>/dev/null || command -v podman 2>/dev/null || (command -v flatpak-spawn >/dev/null 2>&1 && echo "flatpak-spawn --host podman"))
ifeq (,$(CONTAINER_RUNTIME))
$(error Neither docker nor podman found in PATH)
endif

ifneq (,$(findstring podman,$(CONTAINER_RUNTIME)))
CONTAINER_MOUNT_OPTS ?= --security-opt label=disable
else
CONTAINER_MOUNT_OPTS ?=
endif

PUSH_PLATFORM ?= h700
PUSH_SDCARD_PATH ?= /mnt/SDCARD

BUILD_DIR := $(CURDIR)/build
SRC_DIR := $(BUILD_DIR)/armN64
CORES_DIR := $(BUILD_DIR)/cores
DIST_DIR := $(CURDIR)/dist

.PHONY: all src build package release bump-version push clean distclean $(foreach p,$(PLATFORMS),build-$(p))

all: release

src: $(SRC_DIR)/.patched

$(SRC_DIR)/.patched: $(wildcard $(CURDIR)/patches/*.patch)
	@mkdir -p $(BUILD_DIR)
	@if [ ! -d "$(SRC_DIR)/.git" ]; then \
		echo "Cloning $(ARMN64_REPO)..."; \
		git clone $(ARMN64_REPO) $(SRC_DIR); \
	fi
	@echo "Checking out $(ARMN64_COMMIT)..."
	@git -C $(SRC_DIR) checkout -q -- .
	@git -C $(SRC_DIR) clean -fdq
	@git -C $(SRC_DIR) checkout -q $(ARMN64_COMMIT)
	@echo "Applying patches..."
	@for p in $(CURDIR)/patches/*.patch; do \
		[ -f "$$p" ] || continue; \
		if git -C $(SRC_DIR) apply -R --check "$$p" >/dev/null 2>&1; then \
			echo "Patch $$(basename "$$p") already applied"; \
		elif git -C $(SRC_DIR) apply --check "$$p" >/dev/null 2>&1; then \
			echo "Applying patch $$(basename "$$p")"; \
			git -C $(SRC_DIR) apply "$$p"; \
		else \
			echo "Error: Failed to apply patch $$p"; exit 1; \
		fi; \
	done
	@touch $(SRC_DIR)/.patched

build: $(foreach p,$(PLATFORMS),build-$(p))

# Enable armN64's Vulkan backend (vkgl + dma-buf GLES presenter) on PowerVR targets;
# h700 (Mali-G31) has no Vulkan driver and runs full speed on GLES.
VULKAN_tg5040 := ON
VULKAN_tg5050 := ON
VULKAN_h700   := OFF

define BUILD_PLATFORM_RULE
build-$(1): src
	@echo "Building armn64_libretro.so for $(1) (ARMN64_VULKAN=$$(VULKAN_$(1)))..."
	@mkdir -p $(CORES_DIR)/$(1)
	$$(CONTAINER_RUNTIME) run --rm $$(CONTAINER_MOUNT_OPTS) \
		-v $$(CURDIR):/workspace:rw \
		ghcr.io/loveretro/$(1)-toolchain:latest \
		bash -euc '\
			git config --global --add safe.directory "*" && \
			rm -rf /workspace/build/cmake-$(1) && \
			SYSROOT=/opt/aarch64-nextui-linux-gnu/aarch64-nextui-linux-gnu/libc && \
			cmake -S /workspace/build/armN64 -B /workspace/build/cmake-$(1) \
				-DCMAKE_BUILD_TYPE=Release \
				-DCMAKE_SYSTEM_NAME=Linux \
				-DCMAKE_SYSTEM_PROCESSOR=aarch64 \
				-DCMAKE_C_COMPILER=/opt/aarch64-nextui-linux-gnu/bin/aarch64-nextui-linux-gnu-gcc \
				-DCMAKE_CXX_COMPILER=/opt/aarch64-nextui-linux-gnu/bin/aarch64-nextui-linux-gnu-g++ \
				-DCMAKE_AR=/opt/aarch64-nextui-linux-gnu/bin/aarch64-nextui-linux-gnu-ar \
				-DCMAKE_RANLIB=/opt/aarch64-nextui-linux-gnu/bin/aarch64-nextui-linux-gnu-ranlib \
				-DCMAKE_FIND_ROOT_PATH=$$$$SYSROOT \
				-DCMAKE_FIND_ROOT_PATH_MODE_PROGRAM=NEVER \
				-DCMAKE_FIND_ROOT_PATH_MODE_LIBRARY=ONLY \
				-DCMAKE_FIND_ROOT_PATH_MODE_INCLUDE=ONLY \
				-DCMAKE_C_FLAGS="-mcpu=cortex-a53 -mtune=cortex-a53" \
				-DCMAKE_CXX_FLAGS="-mcpu=cortex-a53 -mtune=cortex-a53" \
				-DCMAKE_SHARED_LINKER_FLAGS="-static-libstdc++ -static-libgcc" \
				-DARMN64_VULKAN=$$(VULKAN_$(1)) \
				-DARMN64_TUNE=OFF \
				-DARMN64_APP=OFF && \
			cmake --build /workspace/build/cmake-$(1) --target armn64_libretro -j$$$$(nproc) && \
			mkdir -p /workspace/build/cores/$(1) && \
			cp /workspace/build/cmake-$(1)/armn64_libretro.so /workspace/build/cores/$(1)/armn64_libretro.so && \
			/opt/aarch64-nextui-linux-gnu/bin/aarch64-nextui-linux-gnu-strip --strip-unneeded /workspace/build/cores/$(1)/armn64_libretro.so && \
			chmod 0755 /workspace/build/cores/$(1)/armn64_libretro.so \
		'
endef

$(foreach p,$(PLATFORMS),$(eval $(call BUILD_PLATFORM_RULE,$(p))))

package:
	@echo "Packaging $(PAK_NAME).pak.zip and platform distributions..."
	@mkdir -p $(DIST_DIR)
	@rm -rf $(BUILD_DIR)/staging $(DIST_DIR)/$(PAK_NAME).pak.zip
	@mkdir -p $(BUILD_DIR)/staging/cores/tg5040 $(BUILD_DIR)/staging/cores/tg5050 $(BUILD_DIR)/staging/cores/h700 $(BUILD_DIR)/staging/bin/tg5040 $(BUILD_DIR)/staging/bin/tg5050 $(BUILD_DIR)/staging/bin/h700
	@cp pak.json launch.sh default*.cfg LICENSE README.md $(BUILD_DIR)/staging/
	@chmod 0755 $(BUILD_DIR)/staging/launch.sh
	@cp $(CORES_DIR)/tg5040/armn64_libretro.so $(BUILD_DIR)/staging/cores/tg5040/
	@cp $(CORES_DIR)/tg5050/armn64_libretro.so $(BUILD_DIR)/staging/cores/tg5050/
	@cp $(CORES_DIR)/h700/armn64_libretro.so $(BUILD_DIR)/staging/cores/h700/
	@cp bin/tg5040/minarch.elf $(BUILD_DIR)/staging/bin/tg5040/
	@cp bin/tg5050/minarch.elf $(BUILD_DIR)/staging/bin/tg5050/
	@cp bin/h700/minarch.elf $(BUILD_DIR)/staging/bin/h700/
	@chmod 0755 $(BUILD_DIR)/staging/bin/*/minarch.elf
	@cd $(BUILD_DIR)/staging && zip -r $(DIST_DIR)/$(PAK_NAME).pak.zip .
	@mkdir -p $(DIST_DIR)/Emus/tg5040/$(PAK_NAME).pak $(DIST_DIR)/Emus/tg5050/$(PAK_NAME).pak $(DIST_DIR)/Emus/h700/$(PAK_NAME).pak
	@cp launch.sh $(DIST_DIR)/Emus/tg5040/$(PAK_NAME).pak/
	@chmod 0755 $(DIST_DIR)/Emus/tg5040/$(PAK_NAME).pak/launch.sh
	@cp default-smartpro.cfg $(DIST_DIR)/Emus/tg5040/$(PAK_NAME).pak/default.cfg
	@cp default-smartpro.cfg default-smartpros.cfg default-brick.cfg default-brickpro.cfg $(DIST_DIR)/Emus/tg5040/$(PAK_NAME).pak/
	@cp $(CORES_DIR)/tg5040/armn64_libretro.so $(DIST_DIR)/Emus/tg5040/$(PAK_NAME).pak/
	@cp bin/tg5040/minarch.elf $(DIST_DIR)/Emus/tg5040/$(PAK_NAME).pak/
	@chmod 0755 $(DIST_DIR)/Emus/tg5040/$(PAK_NAME).pak/launch.sh $(DIST_DIR)/Emus/tg5040/$(PAK_NAME).pak/minarch.elf
	@cp launch.sh $(DIST_DIR)/Emus/tg5050/$(PAK_NAME).pak/
	@chmod 0755 $(DIST_DIR)/Emus/tg5050/$(PAK_NAME).pak/launch.sh
	@cp default-smartpros.cfg $(DIST_DIR)/Emus/tg5050/$(PAK_NAME).pak/default.cfg
	@cp $(CORES_DIR)/tg5050/armn64_libretro.so $(DIST_DIR)/Emus/tg5050/$(PAK_NAME).pak/
	@cp bin/tg5050/minarch.elf $(DIST_DIR)/Emus/tg5050/$(PAK_NAME).pak/
	@chmod 0755 $(DIST_DIR)/Emus/tg5050/$(PAK_NAME).pak/launch.sh $(DIST_DIR)/Emus/tg5050/$(PAK_NAME).pak/minarch.elf
	@cp launch.sh $(DIST_DIR)/Emus/h700/$(PAK_NAME).pak/
	@chmod 0755 $(DIST_DIR)/Emus/h700/$(PAK_NAME).pak/launch.sh
	@cp default.cfg $(DIST_DIR)/Emus/h700/$(PAK_NAME).pak/default.cfg
	@cp $(CORES_DIR)/h700/armn64_libretro.so $(DIST_DIR)/Emus/h700/$(PAK_NAME).pak/
	@cp bin/h700/minarch.elf $(DIST_DIR)/Emus/h700/$(PAK_NAME).pak/
	@chmod 0755 $(DIST_DIR)/Emus/h700/$(PAK_NAME).pak/launch.sh $(DIST_DIR)/Emus/h700/$(PAK_NAME).pak/minarch.elf
	@echo "Successfully packaged $(DIST_DIR)/$(PAK_NAME).pak.zip"

release: build package

bump-version:
ifneq ($(strip $(RELEASE_VERSION)),)
	@jq --arg v "$(RELEASE_VERSION)" '.version = ($$v | sub("^v"; ""))' pak.json > pak.json.tmp && mv pak.json.tmp pak.json
	@echo "Version bumped to $$(jq -r .version pak.json)"
endif

push: release
	adb push $(DIST_DIR)/Emus/$(PUSH_PLATFORM)/$(PAK_NAME).pak/. $(PUSH_SDCARD_PATH)/Emus/$(PUSH_PLATFORM)/$(PAK_NAME).pak

clean:
	rm -rf $(BUILD_DIR)/cores $(BUILD_DIR)/staging $(BUILD_DIR)/cmake-* $(DIST_DIR)

distclean: clean
	rm -rf $(BUILD_DIR)
