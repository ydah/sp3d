#!/usr/bin/env ruby

ROOT = File.expand_path("..", __dir__)
BUNDLE = File.join(ROOT, "build", "sp3d_all.rb")
OUT = "/tmp/sp3d_malformed"

def assert(condition, message)
  raise message if !condition
end

def run_capture(*args)
  output = IO.popen(["ruby", BUNDLE, *args], err: [:child, :out]) do |io|
    io.read
  end
  [output, $?.exitstatus]
end

def ensure_dir(path)
  return if File.directory?(path)
  parent = File.dirname(path)
  ensure_dir(parent) if parent != path && !File.directory?(parent)
  Dir.mkdir(path)
end

def reject_with_diagnostic(label, *args)
  output, status = run_capture(*args)
  assert(status != 0, "#{label} should fail")
  assert(!output.include?("NoMethodError"), "#{label} leaked NoMethodError")
  assert(!output.include?("undefined method"), "#{label} leaked undefined method")
  assert(!output.include?("backtrace"), "#{label} leaked backtrace")
end

raise "bundle missing: #{BUNDLE}" if !File.exist?(BUNDLE)
ensure_dir(OUT)

bad_scene = File.join(OUT, "bad_scene.sp3d")
File.write(bad_scene, "camera 0 0\n")
reject_with_diagnostic("bad scene", "validate", bad_scene)

bad_obj = File.join(OUT, "bad.obj")
obj_scene = File.join(OUT, "bad_obj_scene.sp3d")
File.write(bad_obj, "f 999 1000 1001\n")
File.write(obj_scene, [
  "format_version 1",
  "camera 0 0 3 0 0 0 45",
  "material default 1 1 1 lambert 0.5",
  "mesh_obj bad.obj default 1 0 0 0"
].join("\n") + "\n")
reject_with_diagnostic("bad obj", "validate", obj_scene)

bad_ppm = File.join(OUT, "bad.ppm")
ppm_scene = File.join(OUT, "bad_ppm_scene.sp3d")
File.write(bad_ppm, "P3\n2 2\n255\n1 2\n")
File.write(ppm_scene, [
  "format_version 1",
  "camera 0 0 3 0 0 0 45",
  "texture_ppm broken bad.ppm 1",
  "material default 1 1 1 lambert 0.5",
  "material_texture default broken",
  "sphere 0 0 0 0.5 default"
].join("\n") + "\n")
reject_with_diagnostic("bad ppm", "validate", ppm_scene)

puts "malformed_inputs_tests=ok"
