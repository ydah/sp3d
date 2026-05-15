class ArgParseResult
  attr_accessor :command, :help, :scene_file, :width, :height, :samples, :output, :output_format, :max_depth, :mode, :stats, :is_render, :is_bench, :is_lint, :is_inspect, :bench_runs, :bench_warmups, :shadow_samples, :exposure, :gamma, :tone_map, :seed, :adaptive_threshold, :progress, :sampler, :diffuse_bounces

  def initialize
    @help = false
    @width = 800
    @height = 600
    @samples = 1
    @output = "out.ppm"
    @output_format = "p3"
    @max_depth = 1
    @mode = "ray"
    @stats = false
    @is_render = false
    @is_bench = false
    @is_lint = false
    @is_inspect = false
    @bench_runs = 5
    @bench_warmups = 1
    @shadow_samples = 1
    @exposure = 1.0
    @gamma = 2.2
    @tone_map = "linear"
    @seed = 1_234_567_890
    @adaptive_threshold = 0.0
    @progress = false
    @sampler = "random"
    @diffuse_bounces = 0
  end
end
