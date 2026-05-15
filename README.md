# sp3d

`sp3d` is a minimal CPU ray tracer written in Ruby and prepared to be compiled with Spinel.

## Quickstart

```bash
ruby build/bundle.rb > build/sp3d_all.rb
ruby build/sp3d_all.rb doctor
ruby build/sp3d_all.rb render scenes/spheres.sp3d -o out/spheres.ppm -w 800 -h 600
```

With Spinel:

```bash
SPINEL_BIN=../spinel/spinel make full-check
SPINEL_BIN=../spinel/spinel make release
```

## Features

- `.sp3d` scene format parser
- CLI commands: `render`, `render-from-manifest`, `render-lock`, `render-tiles`, `animate`, `validate`, `lint`, `inspect`, `explain-scene`, `package`, `verify-package`, `manifest`, `verify-manifest`, `stitch`, `bench`, `doctor`, `capabilities`, `self-check`, `schema`, `examples`, `version`
- sphere/plane/triangle intersections
- pinhole camera and depth of field
- Lambert diffuse shading
- Lambert, mirror, metal, glass, and emissive materials
- hard and sampled soft shadows
- sky gradient backgrounds
- OBJ/MTL import with `v`, `vt`, `vn`, `g`, `o`, `s`, `usemtl`, `mtllib`, polygon triangulation, and `map_Kd`
- external glTF/GLB to OBJ/MTL import helper for triangle meshes, node transforms, and base color textures
- checker and bilinear P3/P6 PPM textures with PNG/JPEG import helper
- environment maps, alpha cutouts, normal/bump maps, and animation camera paths
- optional triangle BVH acceleration with `--accel auto` or `--accel bvh`; Spinel-compatible native rendering automatically uses direct traversal unless `--accel bvh` is requested, which is rejected for safety
- point, directional, and rectangular area lights
- exposure, gamma, Reinhard/ACES tone mapping, deterministic seed, stratified sampling, diffuse bounces, strict accumulation resume, box denoise, progress output, and adaptive sampling
- scene `lint` and `inspect` with optional lint rule suppression
- golden fixture management and optional Spinel parity CI workflow
- structure-preserving dependency packaging with lockfiles, tiled rendering with resume, tile stitching, render manifests, and release scripts
- P3 text PPM output and P6 binary PPM output

## CLI

```bash
ruby build/sp3d_all.rb render scenes/spheres.sp3d -o out/spheres.ppm -w 800 -h 600 --samples 1
ruby build/sp3d_all.rb render scenes/spheres.sp3d -o out/spheres.ppm -w 800 -h 600 --samples 8 --denoise box --accumulate out/spheres.accum.ppm --accumulate-strict
ruby build/sp3d_all.rb render scenes/reflections.sp3d -o out/reflections.ppm -w 800 -h 600 --samples 1 --max-depth 2 --shadow-samples 4
ruby build/sp3d_all.rb render scenes/mesh.sp3d -o out/mesh_bvh.ppm -w 320 -h 240 --samples 1 --accel bvh --stats
ruby build/sp3d_all.rb render scenes/advanced.sp3d -o out/advanced.ppm -w 800 -h 600 --samples 8 --max-depth 4 --shadow-samples 8 --tone-map reinhard --adaptive-threshold 0.01 --sampler stratified --diffuse-bounces 1 --progress --manifest out/advanced.manifest.txt --seed 42
ruby build/sp3d_all.rb render-from-manifest out/advanced.manifest.txt -o out/advanced_replay.ppm
ruby build/sp3d_all.rb render-lock scenes/advanced.sp3d -o out/advanced.render.lock -w 800 -h 600 --samples 8 --max-depth 4 --seed 42
ruby build/sp3d_all.rb render scenes/advanced.sp3d -o out/advanced_tile.ppm -w 800 -h 600 --tile-size 256 --tile-x 1 --tile-y 0
ruby build/sp3d_all.rb render-tiles scenes/advanced.sp3d -o out/advanced_tiled.ppm -w 800 -h 600 --tile-size 256 --jobs 4 --resume --manifest out/advanced_tiles.manifest.txt
ruby build/sp3d_all.rb animate scenes/spheres.sp3d --frames 120 --frame-template out/turntable_%f.ppm -w 800 -h 600 --samples 4 --manifest out/turntable.manifest.txt --resume
ruby build/sp3d_all.rb validate scenes/spheres.sp3d
ruby build/sp3d_all.rb lint scenes/advanced.sp3d --lint-rules config/lint_rules.example.txt
ruby build/sp3d_all.rb inspect scenes/advanced.sp3d
ruby build/sp3d_all.rb explain-scene scenes/advanced.sp3d
ruby build/sp3d_all.rb package scenes/advanced.sp3d -o out/package --verify
ruby build/sp3d_all.rb verify-package out/package
ruby build/sp3d_all.rb manifest out/advanced.manifest.txt
ruby build/sp3d_all.rb verify-manifest out/advanced.manifest.txt
ruby build/sp3d_all.rb verify-manifest out/advanced.manifest.txt --json
ruby build/sp3d_all.rb stitch out/tiles/tile_%x_%y.ppm -o out/final.ppm --tiles-x 4 --tiles-y 3 --format p3
ruby build/sp3d_all.rb bench scenes/spheres.sp3d -w 320 -h 240 --samples 2 --runs 5 --warmup 1
ruby build/sp3d_all.rb doctor
ruby build/sp3d_all.rb doctor --json
ruby build/sp3d_all.rb capabilities
ruby build/sp3d_all.rb capabilities --json
ruby build/sp3d_all.rb self-check --json
ruby build/sp3d_all.rb schema
ruby build/sp3d_all.rb schema --json
ruby build/sp3d_all.rb examples
ruby build/sp3d_all.rb version
```

Release build:

```bash
make release
SPINEL_BIN=../spinel/spinel script/release 0.1.0
SIGN_RELEASE=1 SIGN_TOOL=gpg SPINEL_BIN=../spinel/spinel script/release 0.1.0
SOURCE_DATE_EPOCH=1700000000 SPINEL_BIN=../spinel/spinel script/release 0.1.0
make release-check
```

## Diff compare utility

```bash
ruby test/compare_ppm.rb --tolerance 0 out/cruby.ppm out/spinel.ppm
ruby test/compare_ppm.rb --tolerance 5 --max-mismatch 10 --max-total-diff 1200 out/cruby.ppm out/spinel.ppm
```

## Scene format (one line per command)

```
camera px py pz tx ty tz fov [aperture focus_distance]
format_version 1
background r g b
sky top_r top_g top_b bottom_r bottom_g bottom_b
material name r g b kind roughness [reflectivity] [ior] [emission]
texture_checker name r1 g1 b1 r2 g2 b2 scale
texture_ppm name relative_p3_ppm_path scale [filter wrap]
texture_sampling texture_name filter wrap
environment_ppm relative_ppm_path scale
material_texture material_name texture_name
material_alpha material_name alpha
material_alpha_texture material_name texture_name cutoff
material_normal material_name texture_name strength
material_bump material_name texture_name strength
light_point x y z r g b power [radius]
light_directional x y z r g b power
light_area px py pz ux uy uz vx vy vz r g b power
sphere x y z radius material_name
plane nx ny nz px py pz material_name
triangle x0 y0 z0 x1 y1 z1 x2 y2 z2 material_name
include relative_scene_path
preset studio
preset sky_day
mesh_obj relative_obj_path fallback_material_name scale tx ty tz
mesh_obj_transform relative_obj_path fallback_material_name sx sy sz rx ry rz tx ty tz
```

Unknown scene commands or invalid arguments cause parse errors with line numbers. Unknown OBJ/MTL commands are collected as lint warnings, and `--strict-scene` promotes them to validation errors.
Material `kind` is `lambert`, `mirror`, `metal`, `glass`, or `emissive`.
OBJ import supports `v`, `vt`, `vn`, `g`, `o`, `s`, `usemtl`, `mtllib`, and `f` records, and triangulates polygon faces with a fan. `mesh_obj_transform` applies non-uniform scale, XYZ Euler rotation in degrees, and translation before building triangles. MTL accepts `Ka`, `Kd`, `Ke`, `Ks`, `Ns`, `Ni`, `d`, `Tr`, `Tf`, `illum`, `map_Kd`, `map_d`, `map_Bump`, and `bump`. PPM texture inputs accept P3 and P6. Texture filters are `nearest` or `bilinear`; wrap modes are `repeat`, `clamp`, or `mirror`.

## Build (Spinel)

1. Install Spinel and provide one of:
   - `spinel` in `PATH`, or
   - `SPINEL_BIN` environment variable, or
   - `vendor/spinel/spinel` or `../spinel/spinel` (local clone/submodule).
2. Generate bundle file:

```bash
ruby build/bundle.rb > build/sp3d_all.rb
```

`roughness` and `reflectivity` are `0.0..1.0`. If reflectivity is omitted for mirror/metal, it defaults to `1.0 - roughness`. Glass defaults to IOR `1.5`. Emissive defaults to emission `1.0`.

3. Compile:

```bash
SPINEL_BIN=vendor/spinel/spinel make full-check
```

or when not using a submodule:

```bash
../spinel/spinel build/sp3d_all.rb -o sp3d
```

4. (Optional) check C output:

```bash
../spinel/spinel -c build/sp3d_all.rb
```

5. Render and compare CRuby vs Spinel outputs:

```bash
ruby build/sp3d_all.rb render scenes/spheres.sp3d -o out/cruby.ppm -w 64 -h 64 --samples 1
./sp3d render scenes/spheres.sp3d -o out/spinel.ppm -w 64 -h 64 --samples 1
ruby test/compare_ppm.rb --tolerance 0 out/cruby.ppm out/spinel.ppm
```

P6 output is available with `--format p6` on both CRuby and updated Spinel builds. `make test-spinel-p6` compares CRuby and Spinel P6 output.

With Makefile:

```bash
SPINEL_BIN=vendor/spinel/spinel make spinel-compile-check
SPINEL_BIN=vendor/spinel/spinel make native
SPINEL_BIN=vendor/spinel/spinel make test-spinel
make full-check
```

If Spinel is available in `PATH`, this also works:

```bash
SPINEL_BIN=$(command -v spinel) make full-check
```

If Spinel is cloned beside this repo (`../spinel`), this also works:

```bash
SPINEL_BIN=../spinel/spinel make full-check
```

## Samples

- `scenes/spheres.sp3d`
- `scenes/room.sp3d`
- `scenes/triangles.sp3d`
- `scenes/reflections.sp3d`
- `scenes/mesh.sp3d`
- `scenes/advanced.sp3d`

## Exit codes

- `0` success
- `1` argument error
- `2` scene file read error
- `3` scene parse/validation error
- `4` runtime/render error
- `5` output write error
## Test workflow

```bash
ruby test/compare_ppm.rb --tolerance 0 out/cruby.ppm out/spinel.ppm
ruby test/run_tests.rb
ruby script/golden check
ruby test/update_fixtures.rb
```

Make targets:

```bash
make test-cruby
make test-cruby-bvh
make test-json-cli
make self-check
make validate-scenes
make test-spinel
make test-spinel-p6
make test-suite
make golden-check
make golden-update
make spinel-golden
make spinel-advanced-diff
make spinel-advanced-baseline
make spinel-advanced-check
make spinel-compat-report
make ci
make ci-cruby
make ci-spinel
make ci-release
make ci-performance
make full-check
make check
make release
make release-signed
make release-check
make bench-suite
make bench-history
make bench-baseline
make bench-check
make spinel-compat
make gallery
```

Utility scripts:

```bash
script/render_tiles scenes/advanced.sp3d -o out/advanced_tiled.ppm --tile-size 256 --jobs 4 --resume --manifest out/advanced_tiles.manifest.txt --tone-map reinhard --sampler stratified --seed 42
script/gallery
script/bench_suite --output out/bench.tsv
script/bench_suite --output out/bench_current.tsv --history out/bench_history.tsv
script/bench_suite --update-baseline out/bench_baseline.tsv
script/bench_suite --baseline out/bench_baseline.tsv --output out/bench_current.tsv --max-regression 10
script/spinel_advanced_diff
script/spinel_advanced_diff --update-baseline out/spinel_advanced_baseline.tsv
script/spinel_advanced_diff --baseline out/spinel_advanced_baseline.tsv
script/spinel_compat_report
script/release_check
script/import_gltf assets/model.glb assets/model.obj
script/import_texture assets/source.png assets/textures/source.ppm
script/convert_ppm out/spheres.ppm out/spheres.png
script/preview out/spheres.ppm out/advanced.ppm out/preview.html
script/preview out/advanced.manifest.txt out/preview.html
```

`package` preserves the dependency directory structure under the package directory, rewrites `.sp3d`, `.obj`, and `.mtl` references to remain relative inside the package, writes `sp3d.lock`, and can verify the packaged scene with `--verify`. Package verification rejects unsafe paths, package-external dependencies, and include cycles. Render manifests include requested `accel`, `effective_accel`, output checksum, and dependency checksums for reproducibility. `verify-manifest` checks output and dependency checksums, `render-from-manifest` replays render settings, `render-lock` records render inputs before execution, and `self-check` performs a small render plus manifest verification. `render-tiles` in the Spinel-compatible binary uses safe sequential rendering, while `script/render_tiles` provides CRuby shell-level parallelism with `--jobs`. `stitch` supports smaller edge tiles from non-divisible image sizes.

`script/import_gltf` is a lightweight glTF/GLB-to-OBJ/MTL helper for external `.bin`, data URI, and GLB binary buffers with triangle POSITION/index data. It applies glTF node transforms and writes basic `Kd`, `d`, and `map_Kd` material data when available. It intentionally stays outside the Spinel runtime because JSON and binary glTF handling are toolchain concerns, not renderer core concerns.

Lint rule files support `disable=unused_material`, `disable=unused_texture`, `disable=no_lights`, `disable=unsupported_format_version`, `disable=unknown_obj_command`, `disable=unknown_mtl_command`, and `disable=parser_warning`.

`script/golden check` renders the entries in `test/golden_manifest.txt` and compares them with fixtures. `script/golden update` regenerates those fixtures. Set `SP3D_BIN=./sp3d` or run `make spinel-golden` to run the Spinel-safe subset in `test/spinel_golden_manifest.txt` against a Spinel-built binary. `make spinel-advanced-diff` renders `scenes/advanced.sp3d` with CRuby and Spinel and writes `compare.txt`, `MANIFEST.txt`, `REPORT.md`, and `report.tsv` under `out/spinel_advanced_diff`; tune it with `SPINEL_ADVANCED_TOLERANCE` and `SPINEL_ADVANCED_MAX_MISMATCH`. Use `make spinel-advanced-baseline` to store the current advanced diff TSV and `make spinel-advanced-check` to reject worse mismatch metrics later. `bench/spinel_advanced_baseline.example.tsv` documents the TSV shape.

`script/release` writes `dist/`, records build metadata, and creates both `.tar.gz` and `.zip` archives. Set `SOURCE_DATE_EPOCH` for reproducible build metadata and archive options where supported by the host tar implementation. Set `SIGN_RELEASE=1` with `SIGN_TOOL=gpg` or `SIGN_TOOL=minisign MINISIGN_KEY=...` to create detached signatures for archives and `SHA256SUMS`. `script/release_check` verifies checksums, archives, build metadata, signature records when enabled, and a smoke render.

CI-oriented Make targets are split by responsibility: `make ci-cruby` runs CRuby checks including JSON and malformed-input tests, `make ci-spinel` runs Spinel parity, `make ci-release` builds and verifies release artifacts, and `make ci-performance` checks benchmark and advanced-diff baselines. The default `make ci` remains CRuby-only. GitHub Actions runs the CRuby matrix on Linux/macOS with Ruby 3.2, 3.3, and 3.4; Spinel/release/performance jobs are workflow-dispatch only.

`script/gallery` renders the sample scenes and writes `out/gallery/index.html` with links to PPM outputs and manifests.

`script/bench_suite --output out/bench.tsv` records local benchmark results. Add `--history out/bench_history.tsv` to append timestamp, host, Ruby version, average time, median time, and ray rate across runs. `script/bench_suite --update-baseline out/bench_baseline.tsv` or `make bench-baseline` updates the local baseline, and `BENCH_BASELINE=path/to/baseline.tsv make bench-check` checks current results against it. `bench/baseline.example.tsv` documents the TSV shape; its placeholder values are not intended as a performance gate. Set `BENCH_MAX_REGRESSION` to adjust the allowed percentage regression.

Animation camera path files use one camera per line:

```text
frame ox oy oz tx ty tz fov [aperture focus_distance]
```

## Troubleshooting

- Run `ruby build/sp3d_all.rb doctor` to check bundle and Spinel discovery.
- Run `ruby build/sp3d_all.rb inspect SCENE` to list geometry, materials, textures, BVH stats, and dependencies.
- Run `ruby build/sp3d_all.rb lint SCENE --strict-scene` in CI to reject unsupported scene versions and unused resources.
- See `docs/spinel_issue_reports.md` for Spinel-side issue reports and current sp3d workarounds.
- See `docs/spinel_compatibility_matrix.tsv` for the current Spinel compatibility matrix. Regenerate it with `make spinel-compat-report`.
