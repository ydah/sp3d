class ArgParseError < StandardError
end

class ArgParser
  MAX_WIDTH = 8192
  MAX_HEIGHT = 8192
  MAX_SAMPLES = 1024
  MAX_BENCH_RUNS = 100
  MAX_SHADOW_SAMPLES = 64
  MAX_DIFFUSE_BOUNCES = 8

  def parse
    arg_error("missing command") if ARGV.length == 0

    command = ARGV[0]
    result = ArgParseResult.new
    apply_defaults(result)
    result.command = command
    if command == "version"
      return result
    end

    if command == "help"
      result.help = true
      return result
    end

    if command == "doctor" || command == "capabilities" || command == "self-check"
      result.is_doctor = command == "doctor"
      return result
    end

    if command == "schema" || command == "examples"
      return result
    end

    i = 1
    if command == "render" || command == "bench" || command == "render-tiles" || command == "animate" || command == "render-lock"
      arg_error("scene file is required for #{command}") if i >= ARGV.length
      scene_file = ARGV[i]
      arg_error("scene file is empty") if scene_file.start_with?("-")
      result.scene_file = scene_file
      is_render = command == "render"
      result.is_render = is_render
      result.is_bench = command == "bench"
      result.is_render_tiles = command == "render-tiles"
      result.is_animate = command == "animate"
      i += 1
      result.stats = true if result.is_bench
    elsif command == "validate" || command == "lint" || command == "inspect" || command == "package" || command == "stitch" || command == "verify-package" || command == "manifest" || command == "verify-manifest" || command == "render-from-manifest" || command == "explain-scene"
      if i >= ARGV.length
        arg_error("scene file is required for #{command}")
      end
      result.scene_file = ARGV[i]
      result.is_lint = command == "lint"
      result.is_inspect = command == "inspect"
      result.is_package = command == "package"
      result.is_stitch = command == "stitch"
      i += 1
    else
      arg_error("unknown command: #{command}")
    end

    while i < ARGV.length
      arg = ARGV[i]
      case arg
      when "--help"
        result.help = true
      when "--json"
        # JSON is consumed by Main through ARGV scanning so parse errors can also be JSON.
      when "--quiet"
        # Quiet is consumed by Main through ARGV scanning.
      when "--verbose"
        # Verbose is consumed by Main through ARGV scanning.
      when "-o", "--output"
        i += 1
        arg_error("-o/--output requires value") if i >= ARGV.length
        result.output = ARGV[i]
      when "--format"
        i += 1
        arg_error("--format requires value") if i >= ARGV.length
        format = ARGV[i]
        arg_error("unsupported format: #{format}") unless format == "p3" || format == "p6"
        result.output_format = format
      when "-w", "--width"
        i += 1
        arg_error("-w/--width requires value") if i >= ARGV.length
        result.width = parse_int(ARGV[i], "width")
        arg_error("width must be positive") if result.width <= 0
        arg_error("width too large") if result.width > MAX_WIDTH
      when "-h", "--height"
        i += 1
        arg_error("-h/--height requires value") if i >= ARGV.length
        result.height = parse_int(ARGV[i], "height")
        arg_error("height must be positive") if result.height <= 0
        arg_error("height too large") if result.height > MAX_HEIGHT
      when "--samples"
        i += 1
        arg_error("--samples requires value") if i >= ARGV.length
        result.samples = parse_int(ARGV[i], "samples")
        arg_error("samples must be positive") if result.samples <= 0
        arg_error("samples too large") if result.samples > MAX_SAMPLES
      when "--max-depth"
        i += 1
        arg_error("--max-depth requires value") if i >= ARGV.length
        result.max_depth = parse_int(ARGV[i], "max-depth")
      when "--shadow-samples"
        i += 1
        arg_error("--shadow-samples requires value") if i >= ARGV.length
        result.shadow_samples = parse_int(ARGV[i], "shadow-samples")
        arg_error("shadow-samples must be positive") if result.shadow_samples <= 0
        arg_error("shadow-samples too large") if result.shadow_samples > MAX_SHADOW_SAMPLES
      when "--exposure"
        i += 1
        arg_error("--exposure requires value") if i >= ARGV.length
        result.exposure = parse_float(ARGV[i], "exposure")
        arg_error("exposure must be >= 0") if result.exposure < 0.0
      when "--gamma"
        i += 1
        arg_error("--gamma requires value") if i >= ARGV.length
        result.gamma = parse_float(ARGV[i], "gamma")
        arg_error("gamma must be positive") if result.gamma <= 0.0
      when "--tone-map"
        i += 1
        arg_error("--tone-map requires value") if i >= ARGV.length
        tone_map = ARGV[i]
        arg_error("unsupported tone-map: #{tone_map}") unless tone_map == "linear" || tone_map == "reinhard" || tone_map == "aces"
        result.tone_map = tone_map
      when "--seed"
        i += 1
        arg_error("--seed requires value") if i >= ARGV.length
        result.seed = parse_int(ARGV[i], "seed")
      when "--adaptive-threshold"
        i += 1
        arg_error("--adaptive-threshold requires value") if i >= ARGV.length
        result.adaptive_threshold = parse_float(ARGV[i], "adaptive-threshold")
        arg_error("adaptive-threshold must be >= 0") if result.adaptive_threshold < 0.0
      when "--sampler"
        i += 1
        arg_error("--sampler requires value") if i >= ARGV.length
        sampler = ARGV[i]
        arg_error("unsupported sampler: #{sampler}") unless sampler == "random" || sampler == "stratified"
        result.sampler = sampler
      when "--diffuse-bounces"
        i += 1
        arg_error("--diffuse-bounces requires value") if i >= ARGV.length
        result.diffuse_bounces = parse_int(ARGV[i], "diffuse-bounces")
        arg_error("diffuse-bounces must be >= 0") if result.diffuse_bounces < 0
        arg_error("diffuse-bounces too large") if result.diffuse_bounces > MAX_DIFFUSE_BOUNCES
      when "--accel"
        i += 1
        arg_error("--accel requires value") if i >= ARGV.length
        accel = ARGV[i]
        arg_error("unsupported accel: #{accel}") unless accel == "none" || accel == "auto" || accel == "bvh"
        result.accel = accel
      when "--progress"
        result.progress = true
      when "--strict-scene"
        result.strict_scene = true
      when "--lint-rules"
        i += 1
        arg_error("--lint-rules requires value") if i >= ARGV.length
        result.lint_rules = ARGV[i]
      when "--manifest"
        i += 1
        arg_error("--manifest requires value") if i >= ARGV.length
        result.manifest = ARGV[i]
      when "--tile-size"
        i += 1
        arg_error("--tile-size requires value") if i >= ARGV.length
        result.tile_size = parse_int(ARGV[i], "tile-size")
        arg_error("tile-size must be >= 0") if result.tile_size < 0
      when "--tile-x"
        i += 1
        arg_error("--tile-x requires value") if i >= ARGV.length
        result.tile_x = parse_int(ARGV[i], "tile-x")
        arg_error("tile-x must be >= 0") if result.tile_x < 0
      when "--tile-y"
        i += 1
        arg_error("--tile-y requires value") if i >= ARGV.length
        result.tile_y = parse_int(ARGV[i], "tile-y")
        arg_error("tile-y must be >= 0") if result.tile_y < 0
      when "--tiles-x"
        i += 1
        arg_error("--tiles-x requires value") if i >= ARGV.length
        result.tiles_x = parse_int(ARGV[i], "tiles-x")
        arg_error("tiles-x must be positive") if result.tiles_x <= 0
      when "--tiles-y"
        i += 1
        arg_error("--tiles-y requires value") if i >= ARGV.length
        result.tiles_y = parse_int(ARGV[i], "tiles-y")
        arg_error("tiles-y must be positive") if result.tiles_y <= 0
      when "--jobs"
        i += 1
        arg_error("--jobs requires value") if i >= ARGV.length
        result.jobs = parse_int(ARGV[i], "jobs")
        arg_error("jobs must be positive") if result.jobs <= 0
      when "--resume"
        result.resume = true
      when "--verify"
        result.verify_package = true
      when "--lockfile"
        i += 1
        arg_error("--lockfile requires value") if i >= ARGV.length
        result.lockfile = ARGV[i]
      when "--max-regression"
        i += 1
        arg_error("--max-regression requires value") if i >= ARGV.length
        result.max_regression = parse_float(ARGV[i], "max-regression")
        arg_error("max-regression must be >= 0") if result.max_regression < 0.0
      when "--frames"
        i += 1
        arg_error("--frames requires value") if i >= ARGV.length
        result.frames = parse_int(ARGV[i], "frames")
        arg_error("frames must be positive") if result.frames <= 0
      when "--orbit-radius"
        i += 1
        arg_error("--orbit-radius requires value") if i >= ARGV.length
        result.orbit_radius = parse_float(ARGV[i], "orbit-radius")
        arg_error("orbit-radius must be >= 0") if result.orbit_radius < 0.0
      when "--start-angle"
        i += 1
        arg_error("--start-angle requires value") if i >= ARGV.length
        result.start_angle = parse_float(ARGV[i], "start-angle")
      when "--end-angle"
        i += 1
        arg_error("--end-angle requires value") if i >= ARGV.length
        result.end_angle = parse_float(ARGV[i], "end-angle")
      when "--frame-template"
        i += 1
        arg_error("--frame-template requires value") if i >= ARGV.length
        result.frame_template = ARGV[i]
      when "--start-frame"
        i += 1
        arg_error("--start-frame requires value") if i >= ARGV.length
        result.start_frame = parse_int(ARGV[i], "start-frame")
        arg_error("start-frame must be >= 0") if result.start_frame < 0
      when "--end-frame"
        i += 1
        arg_error("--end-frame requires value") if i >= ARGV.length
        result.end_frame = parse_int(ARGV[i], "end-frame")
        arg_error("end-frame must be >= 0") if result.end_frame < 0
      when "--camera-path"
        i += 1
        arg_error("--camera-path requires value") if i >= ARGV.length
        result.camera_path = ARGV[i]
      when "--denoise"
        i += 1
        arg_error("--denoise requires value") if i >= ARGV.length
        denoise = ARGV[i]
        arg_error("unsupported denoise: #{denoise}") unless denoise == "none" || denoise == "box"
        result.denoise = denoise
      when "--accumulate"
        i += 1
        arg_error("--accumulate requires value") if i >= ARGV.length
        result.accumulate = ARGV[i]
      when "--accumulate-strict"
        result.accumulate_strict = true
      when "--runs"
        i += 1
        arg_error("--runs requires value") if i >= ARGV.length
        result.bench_runs = parse_int(ARGV[i], "runs")
        arg_error("runs must be positive") if result.bench_runs <= 0
        arg_error("runs too large") if result.bench_runs > MAX_BENCH_RUNS
      when "--warmup"
        i += 1
        arg_error("--warmup requires value") if i >= ARGV.length
        result.bench_warmups = parse_int(ARGV[i], "warmup")
        arg_error("warmup must be >= 0") if result.bench_warmups < 0
        arg_error("warmup too large") if result.bench_warmups > MAX_BENCH_RUNS
      when "--mode"
        i += 1
        arg_error("--mode requires value") if i >= ARGV.length
        mode = ARGV[i]
        arg_error("unsupported mode: #{mode}") unless mode == "ray"
        result.mode = mode
      when "--stats"
        result.stats = true
      else
        arg_error("unknown option: #{arg}")
      end
      i += 1
    end

    result
  end

  def print_usage
    <<~USAGE
      sp3d render SCENE_FILE [options]
        -o, --output PATH    output ppm file (default: out.ppm)
        --format FORMAT      p3 or p6 (default: p3)
        --accel MODE         none, auto, or bvh (default: auto; Spinel auto uses direct traversal)
        -w, --width N        image width (default: 800)
        -h, --height N       image height (default: 600)
        --samples N          samples per pixel (default: 1)
        --max-depth N        max depth (default: 1)
        --shadow-samples N   point light shadow samples (default: 1)
        --exposure N         linear exposure multiplier (default: 1.0)
        --gamma N            gamma correction value (default: 2.2)
        --tone-map MODE      linear, reinhard, or aces (default: linear)
        --seed N             deterministic random seed
        --adaptive-threshold N
                            stop pixel sampling early when luminance range is below N
        --denoise MODE       none or box (default: none)
        --accumulate PATH    average output with previous accumulation image
        --accumulate-strict  require accumulation manifest to match render settings
        --sampler MODE       random or stratified (default: random)
        --diffuse-bounces N  simple diffuse indirect bounces (default: 0)
        --progress           print row progress while rendering
        --manifest PATH      write render manifest text file
        --lint-rules PATH    disable lint rules with lines like disable=unused_material
        --tile-size N        render one NxN tile instead of the full image
        --tile-x N           tile index on X axis
        --tile-y N           tile index on Y axis
        --strict-scene       require supported scene format version and strict OBJ materials
        --mode MODE          ray (default: ray)
        --stats              print rendering statistics

      sp3d render-tiles SCENE_FILE [options]
        -o, --output PATH    stitched ppm file (default: out.ppm)
        --tile-size N        tile size (default: 256 when omitted)
        --jobs N             tile worker count hint (default: 1)
        --resume             skip existing non-empty tile outputs
        --manifest PATH      write aggregate tile manifest

      sp3d animate SCENE_FILE [options]
        --frames N           frame count
        --frame-template P   output template using %f for zero-padded frame number
        --start-frame N      first frame to render
        --end-frame N        last frame to render
        --camera-path PATH   camera keyframe path file
        --resume             skip existing frame outputs
        --orbit-radius N     override camera orbit radius
        --start-angle N      orbit start angle in degrees
        --end-angle N        orbit end angle in degrees

      sp3d validate SCENE_FILE
      sp3d lint SCENE_FILE
      sp3d inspect SCENE_FILE
      sp3d package SCENE_FILE -o PACKAGE_DIR [--strict-scene] [--verify] [--lockfile PATH]
      sp3d verify-package PACKAGE_DIR [--strict-scene]
      sp3d manifest MANIFEST_FILE
      sp3d verify-manifest MANIFEST_FILE [--json]
      sp3d render-from-manifest MANIFEST_FILE [-o OUTPUT]
      sp3d render-lock SCENE_FILE -o LOCKFILE [render options]
      sp3d explain-scene SCENE_FILE
      sp3d stitch TILE_PATTERN -o OUTPUT --tiles-x N --tiles-y N [--format p3|p6]
      sp3d bench SCENE_FILE [options]
        --runs N             measured runs (default: 5)
        --warmup N           warmup runs (default: 1)
        --max-regression N   accepted regression percentage for suite tooling
      sp3d doctor [--json]
      sp3d capabilities [--json]
      sp3d self-check [--json] [--verbose]
      sp3d schema [--json]
      sp3d examples
      sp3d version
    USAGE
  end

  private

  def parse_int(value, name)
    unless value =~ /\A[+-]?\d+\z/
      arg_error("#{name} must be integer: #{value}")
    end
    value.to_i
  end

  def parse_float(value, name)
    begin
      Float(value)
    rescue StandardError
      arg_error("#{name} must be number: #{value}")
    end
  end

  def arg_error(message)
    raise "ARG: #{message}"
  end

  def apply_defaults(result)
    result.help = false
    result.width = 800
    result.height = 600
    result.samples = 1
    result.output = "out.ppm"
    result.output_format = "p3"
    result.max_depth = 1
    result.mode = "ray"
    result.stats = false
    result.is_render = false
    result.is_bench = false
    result.is_lint = false
    result.is_inspect = false
    result.is_doctor = false
    result.is_stitch = false
    result.is_package = false
    result.is_render_tiles = false
    result.is_animate = false
    result.bench_runs = 5
    result.bench_warmups = 1
    result.shadow_samples = 1
    result.exposure = 1.0
    result.gamma = 2.2
    result.tone_map = "linear"
    result.seed = 1_234_567_890
    result.adaptive_threshold = 0.0
    result.progress = false
    result.sampler = "random"
    result.diffuse_bounces = 0
    result.strict_scene = false
    result.manifest = ""
    result.tile_size = 0
    result.tile_x = 0
    result.tile_y = 0
    result.tiles_x = 0
    result.tiles_y = 0
    result.jobs = 1
    result.resume = false
    result.verify_package = false
    result.lockfile = ""
    result.max_regression = -1.0
    result.frames = 1
    result.orbit_radius = 0.0
    result.start_angle = 0.0
    result.end_angle = 360.0
    result.frame_template = ""
    result.start_frame = 0
    result.end_frame = -1
    result.camera_path = ""
    result.denoise = "none"
    result.accumulate = ""
    result.accumulate_strict = false
    result.lint_rules = ""
  end
end
