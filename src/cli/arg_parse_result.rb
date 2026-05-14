class ArgParseResult
  attr_accessor :command, :help, :scene_file, :width, :height, :samples, :output, :output_format, :max_depth, :mode, :stats, :is_render, :is_bench, :bench_runs, :bench_warmups, :shadow_samples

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
    @bench_runs = 5
    @bench_warmups = 1
    @shadow_samples = 1
  end
end
