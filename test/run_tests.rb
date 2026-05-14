#!/usr/bin/env ruby

BIN = "ruby build/sp3d_all.rb"
SCENES = ["scenes/spheres.sp3d", "scenes/room.sp3d", "scenes/triangles.sp3d"]
GOLDEN = "out/golden"
OUT = "/tmp/sp3d_out"

def run(cmd)
  status = system(cmd)
  raise "command failed: #{cmd}" unless status
end

def ensure_bundle
  unless File.exist?("build/sp3d_all.rb")
    run("ruby build/bundle.rb > build/sp3d_all.rb")
  end
end

def validate_samples
  SCENES.each do |scene|
    run("#{BIN} validate #{scene}")
  end
end

def render_and_compare
  reference = "#{GOLDEN}/spheres_ref.ppm"
  current = "#{GOLDEN}/spheres_current.ppm"
  ensure_dir(File.dirname(reference))
  ensure_dir(OUT)
  unless File.exist?(reference)
    run("#{BIN} render scenes/spheres.sp3d -o #{reference} -w 64 -h 64 --samples 1")
  end
  run("#{BIN} render scenes/spheres.sp3d -o #{current} -w 64 -h 64 --samples 1")
  run("ruby test/compare_ppm.rb --tolerance 0 #{reference} #{current}")
end

def unit_smoke
  smoke = "#{OUT}/smoke.ppm"
  run("#{BIN} render scenes/spheres.sp3d -o #{smoke} -w 16 -h 16 --samples 1")
  data = File.read(smoke)
  raise "empty output" if data.empty?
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
  render_and_compare
  unit_smoke
  puts "all tests passed"
end

main
