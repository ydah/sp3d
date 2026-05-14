# sp3d

`sp3d` is a minimal CPU ray tracer written in Ruby and prepared to be compiled with Spinel.

## Features (MVP)

- `.sp3d` scene format parser
- CLI commands: `render`, `validate`, `bench`, `version`
- sphere/plane/triangle intersections
- pinhole camera
- Lambert diffuse shading
- mirror materials with bounded recursive reflections
- hard shadows for point and directional lights
- point light + directional light
- PPM output

## CLI

```bash
ruby build/sp3d_all.rb render scenes/spheres.sp3d -o out/spheres.ppm -w 800 -h 600 --samples 1
ruby build/sp3d_all.rb render scenes/reflections.sp3d -o out/reflections.ppm -w 800 -h 600 --samples 1 --max-depth 2
ruby build/sp3d_all.rb validate scenes/spheres.sp3d
ruby build/sp3d_all.rb bench scenes/spheres.sp3d -w 320 -h 240 --samples 2 --stats
ruby build/sp3d_all.rb version
```

## Diff compare utility

```bash
ruby test/compare_ppm.rb --tolerance 0 out/cruby.ppm out/spinel.ppm
ruby test/compare_ppm.rb --tolerance 5 --max-mismatch 10 --max-total-diff 1200 out/cruby.ppm out/spinel.ppm
```

## Scene format (one line per command)

```
camera px py pz tx ty tz fov
background r g b
material name r g b kind roughness
light_point x y z r g b power
light_directional x y z r g b power
sphere x y z radius material_name
plane nx ny nz px py pz material_name
triangle x0 y0 z0 x1 y1 z1 x2 y2 z2 material_name
```

Unknown commands or invalid arguments cause parse errors with line numbers.

## Build (Spinel)

1. Install Spinel and provide one of:
   - `spinel` in `PATH`, or
   - `SPINEL_BIN` environment variable, or
   - `vendor/spinel/spinel` or `../spinel/spinel` (local clone/submodule).
2. Generate bundle file:

```bash
ruby build/bundle.rb > build/sp3d_all.rb
```

Material `kind` is `lambert` or `mirror`. `roughness` is `0.0..1.0`; mirror materials use lower roughness as stronger reflection.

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
```

Make targets:

```bash
make test-cruby
make validate-scenes
make test-spinel
make test-suite
make full-check
```
