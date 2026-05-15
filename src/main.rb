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

    if args.command == "validate" || args.command == "lint" || args.command == "inspect"
      scene_file = args.scene_file
      scene = SceneParser.new.parse(scene_file.to_s)
      SceneValidator.new.validate(scene)
      if args.command == "inspect"
        print_scene_inspect(scene)
      elsif args.command == "lint"
        print_scene_lint(scene)
      else
        puts "ok"
      end
      exit(EXIT_SUCCESS)
    end

    if args.is_render || args.is_bench
      scene_file = args.scene_file
      width = args.width
      width = 800 if width <= 0
      height = args.height
      height = 600 if height <= 0
      samples = args.samples
      samples = 1 if samples <= 0
      max_depth = args.max_depth
      max_depth = 1 if max_depth <= 0
      stats = args.stats
      output = args.output
      output = "out.ppm" if output.nil? || output.empty?
      mode = args.mode.to_s
      mode = "ray" if mode.empty?
      output_format = args.output_format.to_s
      output_format = "p3" if output_format.empty?
      shadow_samples = args.shadow_samples
      shadow_samples = 1 if shadow_samples <= 0
      exposure = args.exposure
      exposure = 1.0 if exposure < 0.0
      gamma = args.gamma
      gamma = 2.2 if gamma <= 0.0
      tone_map = args.tone_map.to_s
      tone_map = "linear" if tone_map.empty?
      seed = args.seed
      seed = 1_234_567_890 if seed == 0
      adaptive_threshold = args.adaptive_threshold
      adaptive_threshold = 0.0 if adaptive_threshold < 0.0
      bench_runs = args.bench_runs
      bench_runs = 5 if bench_runs <= 0
      bench_warmups = args.bench_warmups
      bench_warmups = 1 if bench_warmups < 0
      is_render = args.is_render

      scene = SceneParser.new.parse(scene_file.to_s)
      SceneValidator.new.validate_for_render(
        scene,
        width,
        height,
        samples,
        max_depth,
        shadow_samples,
        exposure,
        gamma,
        adaptive_threshold
      )

      if args.is_bench
        run_bench(
          scene, width, height, samples, max_depth, mode, shadow_samples,
          bench_runs, bench_warmups, exposure, gamma,
          tone_map, seed, adaptive_threshold
        )
        exit(EXIT_SUCCESS)
      end

      renderer = RayRenderer.new(
        scene,
        width,
        height,
        samples,
        max_depth,
        mode,
        stats,
        shadow_samples,
        exposure,
        gamma,
        tone_map,
        seed,
        adaptive_threshold
      )

      image = renderer.render
      if is_render
        if !PPMWriter.write(image, output, output_format)
          puts("failed to write output: #{output}")
          exit(EXIT_OUTPUT_ERROR)
        end
      end

      print_stats(renderer, width, height, samples, max_depth, mode, shadow_samples, exposure, gamma, tone_map, adaptive_threshold) if stats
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
    message = e.message.to_s
    if message.start_with?("ARG: ")
      clean = message[5, message.length - 5]
      puts(clean)
      puts parser.print_usage if clean.include?("help") || clean.include?("command")
      exit(EXIT_ARGUMENT_ERROR)
    elsif message.start_with?("FILE: ")
      puts(message[6, message.length - 6])
      exit(EXIT_FILE_ERROR)
    elsif message.start_with?("SCENE: ")
      puts(message[7, message.length - 7])
      exit(EXIT_SCENE_ERROR)
    end
    puts(message)
    exit(EXIT_RENDER_ERROR)
  end

  def self.run_bench(scene, width, height, samples, max_depth, mode, shadow_samples, runs, warmups, exposure, gamma, tone_map, seed, adaptive_threshold)
    i = 0
    while i < warmups
      renderer = RayRenderer.new(scene, width, height, samples, max_depth, mode, true, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold)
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
    total_samples = 0
    total_bvh_nodes = 0
    total_bvh_leaves = 0
    total_hits = 0
    total_pixels = 0
    i = 0
    while i < runs
      renderer = RayRenderer.new(scene, width, height, samples, max_depth, mode, true, shadow_samples, exposure, gamma, tone_map, seed + i, adaptive_threshold)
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
      total_samples += run_stats.samples
      total_bvh_nodes += run_stats.bvh_node_tests
      total_bvh_leaves += run_stats.bvh_leaf_tests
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
    puts "exposure=#{format_float(exposure)}"
    puts "gamma=#{format_float(gamma)}"
    puts "tone_map=#{tone_map}"
    puts "adaptive_threshold=#{format_float(adaptive_threshold)}"
    puts "elapsed_min=#{format_float(elapsed_min)}s"
    puts "elapsed_avg=#{format_float(elapsed_avg)}s"
    puts "elapsed_median=#{format_float(elapsed_median)}s"
    puts "elapsed_max=#{format_float(elapsed_max)}s"
    puts "rays=#{total_rays}"
    puts "primary_rays=#{total_primary}"
    puts "secondary_rays=#{total_secondary}"
    puts "shadow_rays=#{total_shadow}"
    puts "intersections=#{total_intersections}"
    puts "samples_taken=#{total_samples}"
    puts "bvh_node_tests=#{total_bvh_nodes}"
    puts "bvh_leaf_tests=#{total_bvh_leaves}"
    puts "hits=#{total_hits}"
    puts "pixels=#{total_pixels}"
    puts "intersections_per_ray=#{format_float(intersections_per_ray)}"
    puts "ray_rate=#{format_float(rays_per_sec)}"
  end

  def self.print_stats(renderer, width, height, samples, max_depth, mode, shadow_samples, exposure, gamma, tone_map, adaptive_threshold)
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
    puts "exposure=#{format_float(exposure)}"
    puts "gamma=#{format_float(gamma)}"
    puts "tone_map=#{tone_map}"
    puts "adaptive_threshold=#{format_float(adaptive_threshold)}"
    puts "rays=#{stats.rays}"
    puts "primary_rays=#{stats.primary_rays}"
    puts "secondary_rays=#{stats.secondary_rays}"
    puts "shadow_rays=#{stats.shadow_rays}"
    puts "intersections=#{stats.intersections}"
    puts "samples_taken=#{stats.samples}"
    puts "bvh_node_tests=#{stats.bvh_node_tests}"
    puts "bvh_leaf_tests=#{stats.bvh_leaf_tests}"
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

  def self.print_scene_lint(scene)
    puts "ok"
    puts "materials=#{scene.material_count}"
    puts "textures=#{scene.texture_count}"
    puts "spheres=#{scene.spheres.length}"
    puts "planes=#{scene.planes.length}"
    puts "triangles=#{scene.triangles.length}"
    puts "triangle_bvh_nodes=#{scene.triangle_bvh.node_count}"
    puts "lights=#{scene.point_lights.length + scene.directional_lights.length + scene.area_lights.length}"
  end

  def self.print_scene_inspect(scene)
    camera = scene.camera
    puts "camera_origin=#{format_float(camera.origin.x)},#{format_float(camera.origin.y)},#{format_float(camera.origin.z)}"
    puts "camera_target=#{format_float(camera.target.x)},#{format_float(camera.target.y)},#{format_float(camera.target.z)}"
    puts "camera_fov=#{format_float(camera.fov_deg)}"
    puts "camera_aperture=#{format_float(camera.aperture)}"
    puts "camera_focus_distance=#{format_float(camera.focus_distance)}"
    puts "materials=#{scene.material_count}"
    puts "textures=#{scene.texture_count}"
    puts "spheres=#{scene.spheres.length}"
    puts "planes=#{scene.planes.length}"
    puts "triangles=#{scene.triangles.length}"
    puts "triangle_bvh_nodes=#{scene.triangle_bvh.node_count}"
    puts "point_lights=#{scene.point_lights.length}"
    puts "directional_lights=#{scene.directional_lights.length}"
    puts "area_lights=#{scene.area_lights.length}"
  end

end

Main.run_cli
