class ArgParseResult
  attr_accessor :command, :help, :scene_file, :width, :height, :samples, :output, :output_format, :max_depth, :mode, :stats, :is_render, :is_bench, :is_lint, :is_inspect, :is_doctor, :is_stitch, :is_package, :is_render_tiles, :is_animate, :bench_runs, :bench_warmups, :shadow_samples, :exposure, :gamma, :tone_map, :seed, :adaptive_threshold, :progress, :sampler, :diffuse_bounces, :accel, :strict_scene, :manifest, :tile_size, :tile_x, :tile_y, :tiles_x, :tiles_y, :jobs, :resume, :verify_package, :lockfile, :max_regression, :frames, :orbit_radius, :start_angle, :end_angle, :frame_template, :start_frame, :end_frame, :camera_path, :denoise, :accumulate, :accumulate_strict, :lint_rules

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
    @is_doctor = false
    @is_stitch = false
    @is_package = false
    @is_render_tiles = false
    @is_animate = false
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
    @accel = "none"
    @strict_scene = false
    @manifest = ""
    @tile_size = 0
    @tile_x = 0
    @tile_y = 0
    @tiles_x = 0
    @tiles_y = 0
    @jobs = 1
    @resume = false
    @verify_package = false
    @lockfile = ""
    @max_regression = -1.0
    @frames = 1
    @orbit_radius = 0.0
    @start_angle = 0.0
    @end_angle = 360.0
    @frame_template = ""
    @start_frame = 0
    @end_frame = -1
    @camera_path = ""
    @denoise = "none"
    @accumulate = ""
    @accumulate_strict = false
    @lint_rules = ""
  end
end
