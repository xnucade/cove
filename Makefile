# Cove build entry points. Snapshot/version live in cove.conf.
include cove.conf

ENGINE  ?= $(shell command -v podman 2>/dev/null || command -v docker 2>/dev/null)
IMAGE   := cove-builder:$(subst /,,$(ARCH_SNAPSHOT))
# label=disable: SELinux hosts (Fedora) otherwise block the build's bind mounts.
# COVE_PKGREL / COVE_SIGN_KEY pass through from the environment when set (CI's update channel).
RUNOPTS := --rm --privileged --security-opt label=disable -v $(CURDIR):/cove -e COVE_PKGREL -e COVE_SIGN_KEY

.PHONY: iso builder vm vm-fresh smoke install-test clean

iso: builder
	$(ENGINE) run $(RUNOPTS) $(IMAGE)

builder:
	@test -n "$(ENGINE)" || { echo "need podman or docker"; exit 1; }
	$(ENGINE) build --build-arg ARCH_SNAPSHOT=$(ARCH_SNAPSHOT) -t $(IMAGE) -f Containerfile .

vm:
	scripts/run-vm.sh

vm-fresh:
	scripts/run-vm.sh --fresh

smoke:
	scripts/smoke-test.sh

# Installs the newest ISO onto a disk image (in the builder container) and boots it. Needs KVM.
install-test: builder
	ENGINE=$(ENGINE) IMAGE=$(IMAGE) scripts/install-test.sh

# build/ and out/ are root-owned after a rootful (docker/sudo) build.
clean:
	rm -rf build out || sudo rm -rf build out
