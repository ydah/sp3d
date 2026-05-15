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
BENCH_BASELINE ?= out/bench_baseline.tsv
BENCH_MAX_REGRESSION ?= 25
SPINEL_ADVANCED_TOLERANCE ?= 32
SPINEL_ADVANCED_BASELINE ?= out/spinel_advanced_baseline.tsv

.PHONY: bundle native spinel-compile-check spinel-compat spinel-compat-report run self-check gallery test-cruby test-cruby-bvh test-json-cli test-malformed-inputs test-spinel test-spinel-p6 test-spinel-cli spinel-advanced-diff spinel-advanced-baseline spinel-advanced-check compare-spheres validate-scenes test-suite golden-check golden-update spinel-golden ci ci-cruby ci-spinel ci-release ci-performance full-check clean check-vendor check release release-signed release-check bench-suite bench-history bench-baseline bench-check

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

native: check-vendor
	SP3D_BUILD_INFO="runtime=spinel,spinel=$(VENDOR)" ruby build/bundle.rb > $(BUNDLE)
	script/spinel_no_warnings $(VENDOR) $(BUNDLE) -o sp3d

spinel-compile-check: check-vendor
	SP3D_BUILD_INFO="runtime=spinel,spinel=$(VENDOR)" ruby build/bundle.rb > $(BUNDLE)
	script/spinel_no_warnings $(VENDOR) -c $(BUNDLE)

spinel-compat:
	SPINEL_BIN="$(VENDOR)" script/check_spinel_compat

spinel-compat-report:
	SPINEL_BIN="$(VENDOR)" script/spinel_compat_report

run:
	mkdir -p out
	./sp3d render scenes/spheres.sp3d -o out/spheres.ppm

self-check: bundle
	ruby $(BUNDLE) self-check

gallery:
	script/gallery

test-cruby:
	mkdir -p out
	ruby $(BUNDLE) render scenes/spheres.sp3d -o out/cruby.ppm

test-cruby-bvh: bundle
	mkdir -p out/bvh
	ruby $(BUNDLE) render scenes/triangles.sp3d -o out/bvh/triangles_none.ppm -w 32 -h 32 --samples 1 --max-depth 1 --shadow-samples 1 --accel none
	ruby $(BUNDLE) render scenes/triangles.sp3d -o out/bvh/triangles_bvh.ppm -w 32 -h 32 --samples 1 --max-depth 1 --shadow-samples 1 --accel bvh
	$(COMPARE) --tolerance $(CHECK_TOLERANCE) out/bvh/triangles_none.ppm out/bvh/triangles_bvh.ppm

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

test-spinel-cli: native
	mkdir -p out/spinel_cli
	./sp3d doctor > out/spinel_cli/doctor.txt
	./sp3d schema > out/spinel_cli/schema.txt
	./sp3d examples > out/spinel_cli/examples.txt
	./sp3d validate scenes/spheres.sp3d --strict-scene
	./sp3d inspect scenes/advanced.sp3d > out/spinel_cli/inspect.txt
	./sp3d explain-scene scenes/advanced.sp3d > out/spinel_cli/explain.txt
	printf '%s\n' 'disable=unused_material' > out/spinel_cli/lint_rules.txt
	./sp3d lint scenes/advanced.sp3d --lint-rules out/spinel_cli/lint_rules.txt > out/spinel_cli/lint.txt
	./sp3d bench scenes/spheres.sp3d -w 8 -h 8 --runs 1 --warmup 0 --stats > out/spinel_cli/bench.txt
	ruby $(BUNDLE) render-tiles scenes/spheres.sp3d -o out/cruby.tiles.ppm -w 18 -h 10 --samples 1 --tile-size 8 --manifest out/cruby.tiles.manifest.txt
	./sp3d render-tiles scenes/spheres.sp3d -o out/spinel.tiles.ppm -w 18 -h 10 --samples 1 --tile-size 8 --manifest out/spinel.tiles.manifest.txt
	$(COMPARE) --tolerance $(CHECK_TOLERANCE) out/cruby.tiles.ppm out/spinel.tiles.ppm
	./sp3d manifest out/spinel.tiles.manifest.txt > out/spinel_cli/tiles_manifest.txt
	./sp3d package scenes/advanced.sp3d -o out/spinel_cli/package --verify
	./sp3d verify-package out/spinel_cli/package
	./sp3d animate scenes/spheres.sp3d --frames 2 --frame-template out/spinel_cli/anim_%f.ppm -w 8 -h 8 --samples 1 --manifest out/spinel_cli/anim.manifest.txt --resume
	./sp3d manifest out/spinel_cli/anim.manifest.txt > out/spinel_cli/anim_manifest.txt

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

test-json-cli: bundle
	ruby test/json_cli_tests.rb

test-malformed-inputs: bundle
	ruby test/malformed_inputs_tests.rb

golden-check: bundle
	script/golden check

golden-update: bundle
	script/golden update

spinel-golden: native
	SP3D_BIN=./sp3d script/golden check test/spinel_golden_manifest.txt

spinel-advanced-diff: native
	SPINEL_ADVANCED_TOLERANCE=$(SPINEL_ADVANCED_TOLERANCE) script/spinel_advanced_diff

spinel-advanced-baseline: native
	SPINEL_ADVANCED_TOLERANCE=$(SPINEL_ADVANCED_TOLERANCE) script/spinel_advanced_diff --update-baseline $(SPINEL_ADVANCED_BASELINE)

spinel-advanced-check: native
	@if [ ! -f "$(SPINEL_ADVANCED_BASELINE)" ]; then \
		echo "Spinel advanced baseline not found: $(SPINEL_ADVANCED_BASELINE)"; \
		echo "Create one with: make spinel-advanced-baseline SPINEL_ADVANCED_BASELINE=$(SPINEL_ADVANCED_BASELINE)"; \
		exit 2; \
	fi
	SPINEL_ADVANCED_TOLERANCE=$(SPINEL_ADVANCED_TOLERANCE) script/spinel_advanced_diff --baseline $(SPINEL_ADVANCED_BASELINE)

ci-cruby: bundle
	$(MAKE) test-suite
	$(MAKE) test-json-cli
	$(MAKE) test-malformed-inputs
	$(MAKE) self-check
	$(MAKE) test-cruby-bvh
	$(MAKE) golden-check

ci: ci-cruby

ci-spinel:
	$(MAKE) full-check

ci-release:
	$(MAKE) release
	$(MAKE) release-check

ci-performance:
	$(MAKE) bench-check
	$(MAKE) spinel-advanced-check

full-check:
	$(MAKE) bundle
	$(MAKE) spinel-compile-check
	$(MAKE) validate-scenes
	$(MAKE) test-spinel
	$(MAKE) test-spinel-p6
	$(MAKE) test-spinel-cli
	$(MAKE) compare-spheres
	$(MAKE) spinel-golden
	$(MAKE) spinel-advanced-diff

check:
	script/check

release:
	script/release

release-signed:
	SIGN_RELEASE=1 script/release

release-check:
	script/release_check

bench-suite:
	script/bench_suite

bench-history:
	script/bench_suite --output out/bench_current.tsv --history out/bench_history.tsv

bench-baseline:
	script/bench_suite --update-baseline $(BENCH_BASELINE)

bench-check:
	@if [ ! -f "$(BENCH_BASELINE)" ]; then \
		echo "Benchmark baseline not found: $(BENCH_BASELINE)"; \
		echo "Create one with: make bench-baseline BENCH_BASELINE=$(BENCH_BASELINE)"; \
		exit 2; \
	fi
	script/bench_suite --baseline $(BENCH_BASELINE) --output out/bench_current.tsv --max-regression $(BENCH_MAX_REGRESSION)

clean:
	rm -f $(BUNDLE) sp3d
	rm -rf out
