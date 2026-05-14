class ArgParseResult
  attr_accessor :command, :help, :scene_file, :width, :height, :samples, :output, :max_depth, :mode, :stats, :is_render, :is_bench

  def initialize
    @help = false
    @width = 800
    @height = 600
    @samples = 1
    @output = "out.ppm"
    @max_depth = 1
    @mode = "ray"
    @stats = false
    @is_render = false
    @is_bench = false
  end
end
