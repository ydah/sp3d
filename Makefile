BUNDLE = build/sp3d_all.rb
SPINEL_BIN ?=
VENDOR = $(strip $(SPINEL_BIN))
ifeq ($(VENDOR),)
VENDOR := $(strip $(shell \
	if [ -x "vendor/spinel/spinel" ]; then \
		echo "vendor/spinel/spinel"; \
	elif [ -x "../spinel/spinel" ]; then \
		echo "../spinel/spinel"; \
	elif command -v spinel >/dev/null 2>&1; then \
		command -v spinel; \
	fi))
endif
COMPARE = ruby test/compare_ppm.rb
CHECK_TOLERANCE = 0

.PHONY: bundle native spinel-compile-check spinel-compat run test-cruby test-spinel test-spinel-p6 compare-spheres validate-scenes test-suite golden-check golden-update spinel-golden ci full-check clean check-vendor check release bench-suite

check-vendor:
	@if [ -z "$(VENDOR)" ]; then \
		echo "Spinel binary not found: no executable 'spinel' in PATH, no vendor/spinel/spinel, and no ../spinel/spinel"; \
		echo "Install Spinel and set SPINEL_BIN env, or prepare vendor/spinel as a submodule.";\
		echo "  recommended: git submodule add https://github.com/matz/spinel vendor/spinel && (cd vendor/spinel && make deps && make)"; \
		echo "  fallback: git clone https://github.com/matz/spinel ../spinel && (cd ../spinel && make deps && make)"; \
		echo "  example: SPINEL_BIN=/path/to/spinel make full-check"; \
		exit 2; \
	fi
	@echo "Using Spinel: $(VENDOR)"

bundle:
	ruby build/bundle.rb > $(BUNDLE)

native: bundle check-vendor
	$(VENDOR) $(BUNDLE) -o sp3d

spinel-compile-check: bundle check-vendor
	$(VENDOR) -c $(BUNDLE)

spinel-compat:
	SPINEL_BIN="$(VENDOR)" script/check_spinel_compat

run:
	mkdir -p out
	./sp3d render scenes/spheres.sp3d -o out/spheres.ppm

test-cruby:
	mkdir -p out
	ruby $(BUNDLE) render scenes/spheres.sp3d -o out/cruby.ppm

test-spinel: native
	mkdir -p out
	ruby $(BUNDLE) render scenes/spheres.sp3d -o out/cruby.ppm
	./sp3d render scenes/spheres.sp3d -o out/spinel.ppm
	$(COMPARE) --tolerance $(CHECK_TOLERANCE) out/cruby.ppm out/spinel.ppm

test-spinel-p6: native
	mkdir -p out
	ruby $(BUNDLE) render scenes/spheres.sp3d -o out/cruby.p6.ppm --format p6
	./sp3d render scenes/spheres.sp3d -o out/spinel.p6.ppm --format p6
	$(COMPARE) --tolerance $(CHECK_TOLERANCE) out/cruby.p6.ppm out/spinel.p6.ppm

compare-spheres:
	$(COMPARE) --tolerance $(CHECK_TOLERANCE) out/cruby.ppm out/spinel.ppm

validate-scenes:
	ruby $(BUNDLE) validate scenes/spheres.sp3d
	ruby $(BUNDLE) validate scenes/room.sp3d
	ruby $(BUNDLE) validate scenes/triangles.sp3d
	ruby $(BUNDLE) validate scenes/reflections.sp3d
	ruby $(BUNDLE) validate scenes/mesh.sp3d
	ruby $(BUNDLE) validate scenes/advanced.sp3d

test-suite:
	ruby test/run_tests.rb

golden-check: bundle
	script/golden check

golden-update: bundle
	script/golden update

spinel-golden: native
	SP3D_BIN=./sp3d script/golden check

ci: bundle
	$(MAKE) test-suite
	$(MAKE) golden-check

full-check:
	$(MAKE) bundle
	$(MAKE) spinel-compile-check
	$(MAKE) validate-scenes
	$(MAKE) test-spinel
	$(MAKE) test-spinel-p6
	$(MAKE) compare-spheres

check:
	script/check

release:
	script/release

bench-suite:
	script/bench_suite

clean:
	rm -f $(BUNDLE) sp3d
	rm -rf out
