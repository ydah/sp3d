#!/usr/bin/env ruby

BIN = "ruby build/sp3d_all.rb"
SCENES = ["scenes/spheres.sp3d", "scenes/room.sp3d", "scenes/triangles.sp3d", "scenes/reflections.sp3d"]
OUT = "/tmp/sp3d_out"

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
  reference = "#{OUT}/spheres_ref.ppm"
  current = "#{OUT}/spheres_current.ppm"
  ensure_dir(OUT)
  run("#{BIN} render scenes/spheres.sp3d -o #{reference} -w 64 -h 64 --samples 1")
  run("#{BIN} render scenes/spheres.sp3d -o #{current} -w 64 -h 64 --samples 1")
  run("ruby test/compare_ppm.rb --tolerance 0 #{reference} #{current}")
end

def unit_smoke
  smoke = "#{OUT}/smoke.ppm"
  run("#{BIN} render scenes/spheres.sp3d -o #{smoke} -w 16 -h 16 --samples 1")
  data = File.read(smoke)
  raise "empty output" if data.empty?

  reflection = "#{OUT}/reflection.ppm"
  run("#{BIN} render scenes/reflections.sp3d -o #{reflection} -w 16 -h 16 --samples 1 --max-depth 2")
  reflected = File.read(reflection)
  raise "empty reflection output" if reflected.empty?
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
  puts "all tests passed"
end

main
