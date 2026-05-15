#!/usr/bin/env ruby

files = [
  "src/math/vec3.rb",
  "src/render/ray.rb",
  "src/render/camera.rb",
  "src/render/image_buffer.rb",
  "src/render/stats.rb",
  "src/render/ppm_writer.rb",
  "src/render/ppm_reader.rb",
  "src/render/color_pipeline.rb",
  "src/render/image_filters.rb",
  "src/objects/material.rb",
  "src/objects/material_properties.rb",
  "src/objects/texture.rb",
  "src/objects/light.rb",
  "src/objects/sphere.rb",
  "src/objects/plane.rb",
  "src/objects/triangle.rb",
  "src/objects/bvh.rb",
  "src/scene/scene.rb",
  "src/scene/scene_parser.rb",
  "src/scene/lint_rule_set.rb",
  "src/scene/scene_validator.rb",
  "src/cli/arg_parse_result.rb",
  "src/cli/arg_parser.rb",
  "src/workflows/main_workflows.rb",
  "src/render/ray_renderer.rb",
  "src/main.rb"
]

files.each do |path|
  File.open(path, "r") do |io|
    puts "# Begin #{path}"
    source = io.read
    if path == "src/main.rb"
      build_info = ENV["SP3D_BUILD_INFO"]
      build_info = "dev" if build_info.nil? || build_info.empty?
      build_info = build_info.gsub("\\", "\\\\\\").gsub("\"", "\\\"")
      source = source.gsub('BUILD_INFO = "dev"', "BUILD_INFO = \"#{build_info}\"")
    end
    puts source
    puts "# End #{path}"
    puts
  end
end
