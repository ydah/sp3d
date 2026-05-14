class ArgParseError < StandardError
end

class ArgParser
  MAX_WIDTH = 8192
  MAX_HEIGHT = 8192
  MAX_SAMPLES = 1024

  def parse
    raise ArgParseError, "missing command" if ARGV.length == 0

    command = ARGV[0]
    result = ArgParseResult.new
    result.command = command
    if command == "version"
      return result
    end

    if command == "help"
      result.help = true
      return result
    end

    i = 1
    if command == "render" || command == "bench"
      raise ArgParseError, "scene file is required for #{command}" if i >= ARGV.length
      scene_file = ARGV[i]
      raise ArgParseError, "scene file is empty" if scene_file.start_with?("-")
      result.scene_file = scene_file
      is_render = command == "render"
      result.is_render = is_render
      result.is_bench = !is_render
      i += 1
      result.stats = true if result.is_bench
    elsif command == "validate"
      if i >= ARGV.length
        raise ArgParseError, "scene file is required for validate"
      end
      result.scene_file = ARGV[i]
      i += 1
    else
      raise ArgParseError, "unknown command: #{command}"
    end

    while i < ARGV.length
      arg = ARGV[i]
      case arg
      when "--help"
        result.help = true
      when "-o", "--output"
        i += 1
        raise ArgParseError, "-o/--output requires value" if i >= ARGV.length
        result.output = ARGV[i]
      when "-w", "--width"
        i += 1
        raise ArgParseError, "-w/--width requires value" if i >= ARGV.length
        result.width = parse_int(ARGV[i], "width")
        raise ArgParseError, "width must be positive" if result.width <= 0
        raise ArgParseError, "width too large" if result.width > MAX_WIDTH
      when "-h", "--height"
        i += 1
        raise ArgParseError, "-h/--height requires value" if i >= ARGV.length
        result.height = parse_int(ARGV[i], "height")
        raise ArgParseError, "height must be positive" if result.height <= 0
        raise ArgParseError, "height too large" if result.height > MAX_HEIGHT
      when "--samples"
        i += 1
        raise ArgParseError, "--samples requires value" if i >= ARGV.length
        result.samples = parse_int(ARGV[i], "samples")
        raise ArgParseError, "samples must be positive" if result.samples <= 0
        raise ArgParseError, "samples too large" if result.samples > MAX_SAMPLES
      when "--max-depth"
        i += 1
        raise ArgParseError, "--max-depth requires value" if i >= ARGV.length
        result.max_depth = parse_int(ARGV[i], "max-depth")
      when "--mode"
        i += 1
        raise ArgParseError, "--mode requires value" if i >= ARGV.length
        mode = ARGV[i]
        raise ArgParseError, "unsupported mode: #{mode}" unless mode == "ray" || mode == "raster"
        result.mode = mode
      when "--stats"
        result.stats = true
      else
        raise ArgParseError, "unknown option: #{arg}"
      end
      i += 1
    end

    result
  end

  def print_usage
    <<~USAGE
      sp3d render SCENE_FILE [options]
        -o, --output PATH    output ppm file (default: out.ppm)
        -w, --width N        image width (default: 800)
        -h, --height N       image height (default: 600)
        --samples N          samples per pixel (default: 1)
        --max-depth N        max depth (default: 1)
        --mode MODE          ray or raster (default: ray)
        --stats              print rendering statistics

      sp3d validate SCENE_FILE
      sp3d bench SCENE_FILE [options]
      sp3d version
    USAGE
  end

  private

  def parse_int(value, name)
    unless value =~ /\A[+-]?\d+\z/
      raise ArgParseError, "#{name} must be integer: #{value}"
    end
    value.to_i
  end
end
