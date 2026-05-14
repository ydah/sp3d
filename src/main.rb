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
        max_depth: max_depth,
        shadow_samples: args.shadow_samples
      )

      if args.is_bench
        run_bench(scene, width, height, samples, max_depth, args.mode, args.shadow_samples, args.bench_runs, args.bench_warmups)
        exit(EXIT_SUCCESS)
      end

      renderer = RayRenderer.new(
        scene,
        width,
        height,
        samples,
        max_depth,
        args.mode,
        stats,
        args.shadow_samples
      )

      image = renderer.render
      if is_render
        if !PPMWriter.write(image, output, args.output_format)
          puts("failed to write output: #{output}")
          exit(EXIT_OUTPUT_ERROR)
        end
      end

      print_stats(renderer, width, height, samples, max_depth, args.mode, args.shadow_samples) if stats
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

  def self.run_bench(scene, width, height, samples, max_depth, mode, shadow_samples, runs, warmups)
    i = 0
    while i < warmups
      renderer = RayRenderer.new(scene, width, height, samples, max_depth, mode, true, shadow_samples)
      renderer.render
      i += 1
    end

    sorted_times = []
    elapsed_total = 0.0
    elapsed_min = 1.0e100
    elapsed_max = 0.0
    total_rays = 0
    total_primary = 0
    total_secondary = 0
    total_shadow = 0
    total_intersections = 0
    total_hits = 0
    total_pixels = 0
    i = 0
    while i < runs
      renderer = RayRenderer.new(scene, width, height, samples, max_depth, mode, true, shadow_samples)
      renderer.render
      run_stats = RenderStats.new
      run_stats = renderer.stats
      elapsed = run_stats.elapsed
      elapsed_total += elapsed
      elapsed_min = elapsed if elapsed < elapsed_min
      elapsed_max = elapsed if elapsed > elapsed_max
      sorted_times << elapsed
      j = sorted_times.length - 1
      while j > 0 && sorted_times[j - 1] > elapsed
        sorted_times[j] = sorted_times[j - 1]
        j -= 1
      end
      sorted_times[j] = elapsed
      total_rays += run_stats.rays
      total_primary += run_stats.primary_rays
      total_secondary += run_stats.secondary_rays
      total_shadow += run_stats.shadow_rays
      total_intersections += run_stats.intersections
      total_hits += run_stats.hit_count
      total_pixels += width * height
      i += 1
    end

    elapsed_avg = elapsed_total / runs.to_f
    mid = sorted_times.length / 2
    if sorted_times.length % 2 == 1
      elapsed_median = sorted_times[mid]
    else
      elapsed_median = (sorted_times[mid - 1] + sorted_times[mid]) * 0.5
    end
    rays_per_sec = elapsed_total <= 0.0 ? 0.0 : (total_rays.to_f / elapsed_total)
    intersections_per_ray = total_rays <= 0 ? 0.0 : (total_intersections.to_f / total_rays.to_f)

    puts "bench_runs=#{runs}"
    puts "warmup_runs=#{warmups}"
    puts "size=#{width}x#{height}"
    puts "samples=#{samples}"
    puts "mode=#{mode}"
    puts "max_depth=#{max_depth}"
    puts "shadow_samples=#{shadow_samples}"
    puts "elapsed_min=#{format_float(elapsed_min)}s"
    puts "elapsed_avg=#{format_float(elapsed_avg)}s"
    puts "elapsed_median=#{format_float(elapsed_median)}s"
    puts "elapsed_max=#{format_float(elapsed_max)}s"
    puts "rays=#{total_rays}"
    puts "primary_rays=#{total_primary}"
    puts "secondary_rays=#{total_secondary}"
    puts "shadow_rays=#{total_shadow}"
    puts "intersections=#{total_intersections}"
    puts "hits=#{total_hits}"
    puts "pixels=#{total_pixels}"
    puts "intersections_per_ray=#{format_float(intersections_per_ray)}"
    puts "ray_rate=#{format_float(rays_per_sec)}"
  end

  def self.print_stats(renderer, width, height, samples, max_depth, mode, shadow_samples)
    stats = RenderStats.new
    stats = renderer.stats
    elapsed = stats.elapsed
    area = width * height
    area_f = area.to_f

    mp_rays = elapsed <= 0.0 ? 0.0 : (stats.rays.to_f / elapsed / 1_000_000.0)
    mpixels = elapsed <= 0.0 ? 0.0 : (area_f / elapsed / 1_000_000.0)
    rays_per_pixel = area_f <= 0.0 ? 0.0 : (stats.rays.to_f / area_f)
    intersections_per_ray = stats.rays <= 0 ? 0.0 : (stats.intersections.to_f / stats.rays.to_f)
    hit_ratio = stats.rays <= 0 ? 0.0 : (stats.hit_count.to_f / stats.rays.to_f)
    throughput = elapsed <= 0.0 ? 0.0 : (stats.rays.to_f / elapsed)

    puts "size=#{width}x#{height}"
    puts "samples=#{samples}"
    puts "mode=#{mode}"
    puts "max_depth=#{max_depth}"
    puts "shadow_samples=#{shadow_samples}"
    puts "rays=#{stats.rays}"
    puts "primary_rays=#{stats.primary_rays}"
    puts "secondary_rays=#{stats.secondary_rays}"
    puts "shadow_rays=#{stats.shadow_rays}"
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
