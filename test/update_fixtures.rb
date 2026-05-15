#!/usr/bin/env ruby

def run(cmd)
  status = system(cmd)
  raise "command failed: #{cmd}" unless status
end

def ensure_bundle
  run("ruby build/bundle.rb > build/sp3d_all.rb")
end

def main
  ensure_bundle
  run("ruby build/sp3d_all.rb render scenes/spheres.sp3d -o test/fixtures/spheres_16x16.ppm -w 16 -h 16 --samples 1")
  run("ruby build/sp3d_all.rb render scenes/advanced.sp3d -o test/fixtures/advanced_16x16.ppm -w 16 -h 16 --samples 4 --max-depth 4 --shadow-samples 4 --tone-map reinhard --adaptive-threshold 0.01 --sampler stratified --diffuse-bounces 1 --seed 42")
  run("ruby build/sp3d_all.rb render scenes/mesh.sp3d -o test/fixtures/mesh_16x16.ppm -w 16 -h 16 --samples 1 --max-depth 2 --shadow-samples 4")
end

main
