#!/usr/bin/env ruby

BIN = "ruby build/sp3d_all.rb"
SCENES = ["scenes/spheres.sp3d", "scenes/room.sp3d", "scenes/triangles.sp3d", "scenes/reflections.sp3d", "scenes/mesh.sp3d", "scenes/advanced.sp3d"]
OUT = "/tmp/sp3d_out"
FIXTURE = "test/fixtures/spheres_16x16.ppm"
ADVANCED_FIXTURE = "test/fixtures/advanced_16x16.ppm"

def run(cmd)
  status = system(cmd)
  raise "command failed: #{cmd}" unless status
end

def run_doctor_smoke
  output = `#{BIN} doctor 2>&1`
  status = $?.exitstatus
  unless [0, 2].include?(status)
    raise "doctor should exit with 0 or 2, got #{status}: #{output}"
  end
  raise "doctor output missing result=: #{output}" unless output.include?("result=")
end

def ensure_bundle
  run("ruby build/bundle.rb > build/sp3d_all.rb")
end

def validate_samples
  SCENES.each do |scene|
    run("#{BIN} validate #{scene}")
  end
end

def reject_unsupported_mode
  status = system("#{BIN} render scenes/spheres.sp3d --mode raster > /tmp/sp3d_raster.out 2>&1")
  raise "raster mode should be rejected" if status
end

def render_and_compare
  reference = FIXTURE
  current = "#{OUT}/spheres_current.ppm"
  ensure_dir(OUT)
  raise "missing fixture: #{reference}" unless File.exist?(reference)
  run("#{BIN} render scenes/spheres.sp3d -o #{current} -w 16 -h 16 --samples 1")
  run("ruby test/compare_ppm.rb --tolerance 0 #{reference} #{current}")

  p6 = "#{OUT}/spheres_current.p6.ppm"
  run("#{BIN} render scenes/spheres.sp3d -o #{p6} -w 16 -h 16 --samples 1 --format p6")
  run("ruby test/compare_ppm.rb --tolerance 0 #{reference} #{p6}")
end

def unit_smoke
  smoke = "#{OUT}/smoke.ppm"
  run("#{BIN} render scenes/spheres.sp3d -o #{smoke} -w 16 -h 16 --samples 1")
  data = File.read(smoke)
  raise "empty output" if data.empty?

  reflection = "#{OUT}/reflection.ppm"
  run("#{BIN} render scenes/reflections.sp3d -o #{reflection} -w 16 -h 16 --samples 1 --max-depth 2 --shadow-samples 4")
  reflected = File.read(reflection)
  raise "empty reflection output" if reflected.empty?

  mesh = "#{OUT}/mesh.ppm"
  run("#{BIN} render scenes/mesh.sp3d -o #{mesh} -w 16 -h 16 --samples 1 --max-depth 2 --shadow-samples 4")
  mesh_data = File.read(mesh)
  raise "empty mesh output" if mesh_data.empty?

  advanced = "#{OUT}/advanced.ppm"
  run("#{BIN} render scenes/advanced.sp3d -o #{advanced} -w 16 -h 16 --samples 4 --max-depth 4 --shadow-samples 4 --tone-map reinhard --adaptive-threshold 0.01 --sampler stratified --diffuse-bounces 1 --seed 42")
  advanced_data = File.read(advanced)
  raise "empty advanced output" if advanced_data.empty?
  if File.exist?(ADVANCED_FIXTURE)
    run("ruby test/compare_ppm.rb --tolerance 0 #{ADVANCED_FIXTURE} #{advanced}")
  end

  tile = "#{OUT}/tile.ppm"
  manifest = "#{OUT}/tile.manifest.txt"
  run("#{BIN} render scenes/spheres.sp3d -o #{tile} -w 16 -h 16 --samples 1 --tile-size 8 --tile-x 1 --tile-y 0 --manifest #{manifest}")
  tile_data = File.read(tile)
  raise "empty tile output" if tile_data.empty?
  manifest_data = File.read(manifest)
  raise "empty manifest output" if manifest_data.empty?
  run("#{BIN} manifest #{manifest}")

  filtered = "#{OUT}/filtered.ppm"
  accumulation = "#{OUT}/accum.ppm"
  run("#{BIN} render scenes/spheres.sp3d -o #{filtered} -w 16 -h 16 --samples 1 --denoise box --accumulate #{accumulation} --accumulate-strict")
  run("#{BIN} render scenes/spheres.sp3d -o #{filtered} -w 16 -h 16 --samples 1 --denoise box --accumulate #{accumulation}")
  raise "empty filtered output" if File.read(filtered).empty?

  feature = "#{OUT}/feature.ppm"
  run("#{BIN} render test/fixtures/feature_scene.sp3d -o #{feature} -w 16 -h 16 --samples 1")
  raise "empty feature output" if File.read(feature).empty?
end

def bench_smoke
  run("#{BIN} bench scenes/spheres.sp3d -w 8 -h 8 --runs 2 --warmup 1 --stats")
end

def inspect_smoke
  run("#{BIN} lint scenes/advanced.sp3d")
  run("#{BIN} inspect scenes/advanced.sp3d")
  run("#{BIN} explain-scene scenes/advanced.sp3d")
  run_doctor_smoke
  run("#{BIN} schema")
  run("#{BIN} examples")
  run("#{BIN} validate scenes/spheres.sp3d --strict-scene")
end

def package_smoke
  package_dir = "#{OUT}/package"
  ensure_dir(package_dir)
  run("#{BIN} package scenes/advanced.sp3d -o #{package_dir} --verify")
  manifest = "#{package_dir}/PACKAGE.txt"
  lockfile = "#{package_dir}/sp3d.lock"
  raise "missing package manifest" unless File.exist?(manifest)
  raise "missing package lockfile" unless File.exist?(lockfile)
  manifest_data = File.read(manifest)
  raise "package manifest missing entry scene" unless manifest_data.include?("scene=scenes/advanced.sp3d")
  raise "package manifest missing checksum" unless manifest_data.include?("checksum=")
  raise "packaged scene did not preserve structure" unless File.exist?("#{package_dir}/scenes/advanced.sp3d")
  run("#{BIN} verify-package #{package_dir}")
end

def stitch_smoke
  y = 0
  while y < 2
    x = 0
    while x < 3
      run("#{BIN} render scenes/spheres.sp3d -o #{OUT}/stitch_#{x}_#{y}.ppm -w 18 -h 10 --samples 1 --tile-size 8 --tile-x #{x} --tile-y #{y}")
      x += 1
    end
    y += 1
  end
  run("#{BIN} stitch #{OUT}/stitch_%x_%y.ppm -o #{OUT}/stitched.ppm --tiles-x 3 --tiles-y 2")
  data = File.read("#{OUT}/stitched.ppm")
  raise "empty stitched output" if data.empty?
end

def parser_warning_smoke
  obj = "#{OUT}/warning.obj"
  scene = "#{OUT}/warning.sp3d"
  File.write(obj, "curv ignored_by_parser\n")
  File.write(scene, [
    "format_version 1",
    "camera 0 0 3 0 0 0 45",
    "background 0 0 0",
    "material default 0.8 0.8 0.8 lambert 0.5",
    "sphere 0 0 0 0.5 default",
    "mesh_obj warning.obj default 1 0 0 0"
  ].join("\n") + "\n")
  lint = `#{BIN} lint #{scene}`
  raise "parser warning missing from lint" unless lint.include?("warning=unknown_obj_command")
  rules = "#{OUT}/lint_rules.txt"
  File.write(rules, "disable=unknown_obj_command\n")
  filtered_lint = `#{BIN} lint #{scene} --lint-rules #{rules}`
  raise "lint rule did not suppress parser warning" if filtered_lint.include?("warning=unknown_obj_command")
  strict_ok = system("#{BIN} validate #{scene} --strict-scene > #{OUT}/warning_strict.out 2>&1")
  raise "strict scene should reject parser warnings" if strict_ok
end

def render_tiles_smoke
  output = "#{OUT}/render_tiles.ppm"
  manifest = "#{OUT}/render_tiles.manifest.txt"
  run("#{BIN} render-tiles scenes/spheres.sp3d -o #{output} -w 18 -h 10 --samples 1 --tile-size 8 --resume --manifest #{manifest}")
  run("#{BIN} render-tiles scenes/spheres.sp3d -o #{output} -w 18 -h 10 --samples 1 --tile-size 8 --resume --manifest #{manifest}")
  raise "empty render-tiles output" if File.read(output).empty?
  data = File.read(manifest)
  raise "render-tiles manifest missing checksum" unless data.include?("output_checksum=")
end

def mesh_transform_smoke
  obj = "#{OUT}/transform.obj"
  scene = "#{OUT}/transform.sp3d"
  File.write(obj, [
    "v -0.5 -0.5 0",
    "v 0.5 -0.5 0",
    "v 0 0.5 0",
    "vn 0 0 1",
    "f 1//1 2//1 3//1"
  ].join("\n") + "\n")
  File.write(scene, [
    "format_version 1",
    "camera 0 0 3 0 0 0 45",
    "background 0 0 0",
    "material default 0.8 0.7 0.6 lambert 0.5",
    "light_point 2 3 2 1 1 1 20",
    "mesh_obj_transform transform.obj default 1 1 1 0 45 0 0 0 0"
  ].join("\n") + "\n")
  run("#{BIN} validate #{scene}")
  run("#{BIN} render #{scene} -o #{OUT}/transform.ppm -w 8 -h 8 --samples 1")
  raise "empty transform output" if File.read("#{OUT}/transform.ppm").empty?
end

def animate_smoke
  manifest = "#{OUT}/anim.manifest.txt"
  camera_path = "#{OUT}/camera.path"
  File.write(camera_path, "1 2 1 3 0 0 0 45\n")
  run("#{BIN} animate scenes/spheres.sp3d --frames 2 --frame-template #{OUT}/anim_%f.ppm -w 8 -h 8 --samples 1 --manifest #{manifest} --camera-path #{camera_path} --start-frame 0 --end-frame 1 --resume")
  raise "missing animation frame" unless File.exist?("#{OUT}/anim_0000.ppm")
  raise "missing animation manifest" unless File.exist?(manifest)
end

def ensure_dir(path)
  return if path == "." || path == "/" || path.empty?
  return if File.directory?(path)
  ensure_dir(File.dirname(path))
  Dir.mkdir(path)
end

def main
  ensure_bundle
  validate_samples
  reject_unsupported_mode
  render_and_compare
  unit_smoke
  bench_smoke
  inspect_smoke
  package_smoke
  stitch_smoke
  parser_warning_smoke
  render_tiles_smoke
  mesh_transform_smoke
  animate_smoke
  puts "all tests passed"
end

main
