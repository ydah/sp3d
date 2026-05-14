module Sp3d
  VERSION = "0.1.0"
end

class Main
  EXIT_SUCCESS = 0
  EXIT_ARGUMENT_ERROR = 1
  EXIT_FILE_ERROR = 2
  EXIT_SCENE_ERROR = 3
  EXIT_RENDER_ERROR = 4
  EXIT_OUTPUT_ERROR = 5

  def self.run_cli
    parser = ArgParser.new
    args = parser.parse

    if args.help
      puts parser.print_usage
      return EXIT_SUCCESS
    end

    if args.command == "version"
      puts "sp3d #{Sp3d::VERSION}"
      exit(EXIT_SUCCESS)
    end

    if args.command == "validate"
      scene_file = args.scene_file
      scene = SceneParser.new.parse(scene_file.to_s)
      SceneValidator.new.validate(scene)
      puts "ok"
      exit(EXIT_SUCCESS)
    end

    if args.is_render || args.is_bench
      scene_file = args.scene_file
      width = args.width
      height = args.height
      samples = args.samples
      max_depth = args.max_depth
      stats = args.stats
      output = args.output
      output = "out.ppm" if output.nil? || output.empty?
      is_render = args.is_render

      scene = SceneParser.new.parse(scene_file.to_s)
      SceneValidator.new.validate(
        scene,
        width: width,
        height: height,
        samples: samples,
        max_depth: max_depth
      )

      renderer = RayRenderer.new(
        scene,
        width,
        height,
        samples,
        max_depth,
        args.mode,
        stats
      )

      image = renderer.render
      if is_render
        begin
          PPMWriter.write(image, output)
        rescue PPMWriter::OutputError
          puts("failed to write output: #{output}")
          exit(EXIT_OUTPUT_ERROR)
        end
      end

      print_stats(renderer, args) if stats
      exit(EXIT_SUCCESS)
    end

    puts parser.print_usage
    exit(EXIT_ARGUMENT_ERROR)
  rescue ArgParseError => e
    puts(e.message)
    puts parser.print_usage if e.message.include?("help") || e.message.include?("command")
    exit(EXIT_ARGUMENT_ERROR)
  rescue SceneFileError => e
    puts(e.message)
    exit(EXIT_FILE_ERROR)
  rescue SceneParseError => e
    puts(e.message)
    exit(EXIT_SCENE_ERROR)
  rescue SceneValidationError => e
    puts(e.message)
    exit(EXIT_SCENE_ERROR)
  rescue StandardError => e
    puts(e.message)
    exit(EXIT_RENDER_ERROR)
  end

  def self.print_stats(renderer, args)
    stats = renderer.stats
    elapsed = stats.elapsed
    width = args.width
    height = args.height
    samples = args.samples
    max_depth = args.max_depth
    mode = args.mode
    area = width * height
    area_f = area.to_f

    mp_rays = elapsed <= 0.0 ? 0.0 : (stats.rays.to_f / elapsed / 1_000_000.0)
    mpixels = elapsed <= 0.0 ? 0.0 : (area_f / elapsed / 1_000_000.0)
    rays_per_pixel = area_f <= 0.0 ? 0.0 : (stats.rays.to_f / area_f)
    intersections_per_ray = stats.rays <= 0 ? 0.0 : (stats.intersections.to_f / stats.rays.to_f)
    hit_ratio = area_f <= 0.0 ? 0.0 : (stats.hit_count.to_f / area_f)
    throughput = elapsed <= 0.0 ? 0.0 : (stats.rays.to_f / elapsed)

    puts "size=#{width}x#{height}"
    puts "samples=#{samples}"
    puts "mode=#{mode}"
    puts "max_depth=#{max_depth}"
    puts "rays=#{stats.rays}"
    puts "intersections=#{stats.intersections}"
    puts "hits=#{stats.hit_count}"
    puts "pixels=#{stats.pixels}"
    puts "elapsed=#{format_float(elapsed)}s"
    puts "mrays_per_sec=#{format_float(mp_rays)}"
    puts "intersections_per_ray=#{format_float(intersections_per_ray)}"
    puts "rays_per_pixel=#{format_float(rays_per_pixel)}"
    puts "hit_ratio=#{format_float(hit_ratio)}"
    puts "mpixels_per_sec=#{format_float(mpixels)}"
    puts "ray_rate=#{format_float(throughput)}"
  end

  def self.format_float(v)
    sprintf("%.6f", v)
  end

end

Main.run_cli
