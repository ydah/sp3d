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
end

def bench_smoke
  run("#{BIN} bench scenes/spheres.sp3d -w 8 -h 8 --runs 2 --warmup 1 --stats")
end

def inspect_smoke
  run("#{BIN} lint scenes/advanced.sp3d")
  run("#{BIN} inspect scenes/advanced.sp3d")
  run("#{BIN} doctor")
  run("#{BIN} validate scenes/spheres.sp3d --strict-scene")
end

def package_smoke
  package_dir = "#{OUT}/package"
  ensure_dir(package_dir)
  run("#{BIN} package scenes/advanced.sp3d -o #{package_dir}")
  raise "missing package manifest" unless File.exist?("#{package_dir}/PACKAGE.txt")
end

def stitch_smoke
  run("#{BIN} render scenes/spheres.sp3d -o #{OUT}/stitch_0_0.ppm -w 16 -h 8 --samples 1 --tile-size 8 --tile-x 0 --tile-y 0")
  run("#{BIN} render scenes/spheres.sp3d -o #{OUT}/stitch_1_0.ppm -w 16 -h 8 --samples 1 --tile-size 8 --tile-x 1 --tile-y 0")
  run("#{BIN} stitch #{OUT}/stitch_%x_%y.ppm -o #{OUT}/stitched.ppm --tiles-x 2 --tiles-y 1")
  data = File.read("#{OUT}/stitched.ppm")
  raise "empty stitched output" if data.empty?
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
  puts "all tests passed"
end

main
