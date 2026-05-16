# Examples

These scenes are small, focused starting points for the `sp3d` renderer.

Build the bundled CLI first:

```bash
ruby build/bundle.rb > build/sp3d_all.rb
```

Render an example:

```bash
ruby build/sp3d_all.rb render examples/minimal_lit_spheres.sp3d -o out/minimal_lit_spheres.ppm -w 320 -h 240 --samples 1 --shadow-samples 1
```

Start with preview settings, then increase `-w`, `-h`, `--samples`, `--shadow-samples`, and `--max-depth` for final renders. The CRuby renderer does not print progress while rendering, so large renders can appear frozen until the image is complete.

Available examples:

- `minimal_lit_spheres.sp3d`: a compact starter scene with a floor, soft area light, and three diffuse spheres.
- `material_gallery.sp3d`: compares diffuse, mirror, metal, glass, and emissive materials.
- `cornell_triangles.sp3d`: a Cornell-box style scene built from triangles.
- `mesh_showcase.sp3d`: imports the bundled OBJ panel and combines it with glass and metal spheres.
