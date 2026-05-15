#!/usr/bin/env ruby

require "json"

ROOT = File.expand_path("..", __dir__)
BUNDLE = File.join(ROOT, "build", "sp3d_all.rb")

def assert(condition, message)
  raise message if !condition
end

def run_cli(*args)
  output = IO.popen(["ruby", BUNDLE, *args], err: [:child, :out]) do |io|
    io.read
  end
  [output, $?.exitstatus]
end

def parse_json(output, label)
  JSON.parse(output)
rescue JSON::ParserError => e
  raise "#{label} did not emit JSON: #{e.message}: #{output}"
end

raise "bundle missing: #{BUNDLE}" if !File.exist?(BUNDLE)

output, status = run_cli("capabilities", "--json")
data = parse_json(output, "capabilities")
assert(status == 0, "capabilities failed")
assert(data["commands"].include?("render"), "capabilities missing render command")
assert(data["output_formats"].include?("p6"), "capabilities missing p6")
assert(data["accel_default"] == "auto", "capabilities missing accel default")

output, status = run_cli("schema", "--json")
data = parse_json(output, "schema")
assert(status == 0, "schema failed")
assert(data["format_version"] == 1, "schema format_version mismatch")
assert(data["commands"].any? { |entry| entry["name"] == "mesh_obj_transform" }, "schema missing mesh_obj_transform")

output, _status = run_cli("doctor", "--json")
data = parse_json(output, "doctor")
assert(data.key?("ok"), "doctor JSON missing ok")
assert(data.key?("runtime"), "doctor JSON missing runtime")

output, status = run_cli("render", "--json")
data = parse_json(output, "render error")
assert(status != 0, "render without scene should fail")
assert(data["ok"] == false, "error JSON should set ok=false")
assert(data["error"]["kind"] == "argument", "error JSON should mark argument error")

puts "json_cli_tests=ok"
