# sp3d

`sp3d` is a small CPU ray tracer written in Ruby. It renders `.sp3d` scene files to PPM images and can be bundled into a single Ruby file or compiled with Spinel.

## Features

- Sphere, plane, and triangle rendering
- Lambert, mirror, metal, glass, and emissive materials
- Point, directional, and rectangular area lights
- Soft shadows, reflections, refraction, tone mapping, denoise, and accumulation
- OBJ/MTL import, PPM textures, environment maps, alpha maps, normal maps, and bump maps
- Tiled rendering, animation, manifests, packaging, benchmark tooling, and release checks
- Optional BVH acceleration for CRuby; Spinel builds use safe direct traversal by default
- Text PPM (`P3`) and binary PPM (`P6`) output

## Requirements

- Ruby
- `make` for the common workflows
- Spinel only when building a native binary

## Quickstart

```bash
ruby build/bundle.rb > build/sp3d_all.rb
ruby build/sp3d_all.rb doctor
ruby build/sp3d_all.rb render scenes/spheres.sp3d -o out/spheres.ppm -w 800 -h 600
```

The output is a PPM image. Use `script/convert_ppm` or any PPM-capable viewer to inspect it.

## Usage

Render a scene:

```bash
ruby build/sp3d_all.rb render scenes/advanced.sp3d -o out/advanced.ppm -w 800 -h 600 --samples 8 --max-depth 4 --shadow-samples 8 --tone-map reinhard --sampler stratified --seed 42 --manifest out/advanced.manifest.txt
```

Replay a render from a manifest:

```bash
ruby build/sp3d_all.rb render-from-manifest out/advanced.manifest.txt -o out/advanced_replay.ppm
```

Render tiles and stitch them:

```bash
ruby build/sp3d_all.rb render-tiles scenes/advanced.sp3d -o out/advanced_tiled.ppm -w 800 -h 600 --tile-size 256 --resume --manifest out/advanced_tiles.manifest.txt
```

Animate a scene:

```bash
ruby build/sp3d_all.rb animate scenes/spheres.sp3d --frames 120 --frame-template out/frame_%f.ppm -w 800 -h 600 --samples 4
```

Inspect and validate scenes:

```bash
ruby build/sp3d_all.rb validate scenes/spheres.sp3d
ruby build/sp3d_all.rb lint scenes/advanced.sp3d
ruby build/sp3d_all.rb inspect scenes/advanced.sp3d --json
```

Useful diagnostic commands:

```bash
ruby build/sp3d_all.rb doctor --json
ruby build/sp3d_all.rb capabilities --json
ruby build/sp3d_all.rb schema --json
ruby build/sp3d_all.rb self-check
```

## CLI commands

- `render`: render a scene
- `render-from-manifest`: replay render settings from a manifest
- `render-lock`: write render settings and dependency checksums
- `render-tiles`: render and stitch tiled output
- `animate`: render a frame sequence
- `validate`, `lint`, `inspect`, `explain-scene`: scene diagnostics
- `package`, `verify-package`: copy scenes and dependencies into a portable package
- `manifest`, `verify-manifest`: inspect and verify render manifests
- `stitch`: stitch tile images
- `bench`: run render benchmarks
- `doctor`, `capabilities`, `self-check`, `schema`, `examples`, `version`: tooling and diagnostics

## Scene format

Scene files are plain text, one command per line.

```text
format_version 1
camera px py pz tx ty tz fov [aperture focus_distance]
background r g b
sky top_r top_g top_b bottom_r bottom_g bottom_b
material name r g b kind roughness [reflectivity] [ior] [emission]
sphere x y z radius material_name
plane nx ny nz px py pz material_name
triangle x0 y0 z0 x1 y1 z1 x2 y2 z2 material_name
light_point x y z r g b power [radius]
light_directional x y z r g b power
light_area px py pz ux uy uz vx vy vz r g b power
texture_checker name r1 g1 b1 r2 g2 b2 scale
texture_ppm name relative_p3_or_p6_ppm_path scale [filter wrap]
environment_ppm relative_ppm_path scale
material_texture material_name texture_name
material_alpha material_name alpha
material_alpha_texture material_name texture_name cutoff
material_normal material_name texture_name strength
material_bump material_name texture_name strength
include relative_scene_path
preset studio
preset sky_day
mesh_obj relative_obj_path fallback_material_name scale tx ty tz
mesh_obj_transform relative_obj_path fallback_material_name sx sy sz rx ry rz tx ty tz
```

Material kinds are `lambert`, `mirror`, `metal`, `glass`, and `emissive`.

## Sample scenes

- `scenes/spheres.sp3d`
- `scenes/room.sp3d`
- `scenes/triangles.sp3d`
- `scenes/reflections.sp3d`
- `scenes/mesh.sp3d`
- `scenes/advanced.sp3d`

## Examples

Additional focused examples are available in `examples/`:

- `examples/minimal_lit_spheres.sp3d`: starter scene with soft area lighting
- `examples/material_gallery.sp3d`: diffuse, mirror, metal, glass, and emissive materials
- `examples/cornell_triangles.sp3d`: Cornell-box style triangle scene
- `examples/mesh_showcase.sp3d`: bundled OBJ mesh with glass and metal spheres

Render one:

```bash
ruby build/sp3d_all.rb render examples/material_gallery.sp3d -o out/material_gallery.ppm -w 320 -h 240 --samples 2 --max-depth 3 --shadow-samples 2 --tone-map reinhard --sampler stratified
```

Use lower settings first for previews. Large CRuby renders can look stalled because progress is only printed after the render finishes.

Generate a simple HTML gallery:

```bash
make gallery
```

## Spinel native build

Build with an explicit Spinel binary:

```bash
SPINEL_BIN=../spinel/spinel make native
./sp3d render scenes/spheres.sp3d -o out/spinel.ppm -w 800 -h 600
```

Common Spinel checks:

```bash
SPINEL_BIN=../spinel/spinel make spinel-compile-check
SPINEL_BIN=../spinel/spinel make full-check
```

Spinel is discovered in this order:

- `SPINEL_BIN`
- `vendor/spinel/spinel`
- `../spinel/spinel`
- `spinel` in `PATH`

## Development

Run the CRuby checks:

```bash
make ci-cruby
```

Run the full Spinel-oriented check suite:

```bash
SPINEL_BIN=../spinel/spinel make full-check
```

Other useful targets:

```bash
make test-suite
make test-json-cli
make test-malformed-inputs
make golden-check
make self-check
make bench-suite
make bench-history
```

## Benchmarking

```bash
script/bench_suite --output out/bench.tsv
script/bench_suite --output out/bench_current.tsv --history out/bench_history.tsv
script/bench_suite --update-baseline out/bench_baseline.tsv
script/bench_suite --baseline out/bench_baseline.tsv --output out/bench_current.tsv --max-regression 10
```

## Release

Create Spinel release artifacts:

```bash
SPINEL_BIN=../spinel/spinel script/release 0.1.0
make release-check
```

Create signed artifacts:

```bash
SIGN_RELEASE=1 SIGN_TOOL=gpg SPINEL_BIN=../spinel/spinel script/release 0.1.0
```

Use `SOURCE_DATE_EPOCH` for reproducible release metadata where supported:

```bash
SOURCE_DATE_EPOCH=1700000000 SPINEL_BIN=../spinel/spinel script/release 0.1.0
```

## Exit codes

- `0`: success
- `1`: argument error
- `2`: file error
- `3`: scene parse or validation error
- `4`: render/runtime error
- `5`: output error

## Troubleshooting

```bash
ruby build/sp3d_all.rb doctor
ruby build/sp3d_all.rb self-check
ruby build/sp3d_all.rb verify-manifest out/advanced.manifest.txt
```

If a Spinel build fails, confirm `SPINEL_BIN` points to the intended binary and run:

```bash
SPINEL_BIN=../spinel/spinel make spinel-compile-check
```
