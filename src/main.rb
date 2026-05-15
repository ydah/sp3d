module Sp3d
  VERSION = "0.1.0"
  BUILD_INFO = "dev"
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
      puts "sp3d #{Sp3d::VERSION} build=#{Sp3d::BUILD_INFO}"
      return EXIT_SUCCESS
    end

    if args.command == "doctor"
      return run_doctor
    end

    if args.command == "capabilities"
      return run_capabilities
    end

    if args.command == "self-check"
      return run_self_check
    end

    if args.command == "schema"
      return run_schema
    end

    if args.command == "examples"
      return run_examples
    end

    if args.command == "validate" || args.command == "lint" || args.command == "inspect"
      scene_file = args.scene_file
      scene = SceneParser.new.parse(scene_file.to_s, args.strict_scene)
      SceneValidator.new.validate_scene(scene, args.strict_scene)
      lint_rules = LintRuleSet.load(args.lint_rules.to_s)
      if args.command == "inspect"
        if json_output_requested?
          print_scene_inspect_json(scene)
        else
          print_scene_inspect(scene)
        end
      elsif args.command == "lint"
        if json_output_requested?
          print_scene_lint_json(scene, lint_rules)
        else
          print_scene_lint(scene, lint_rules)
        end
      else
        if json_output_requested?
          puts json_value({ "ok" => true, "scene" => scene_file.to_s })
        else
          puts "ok"
        end
      end
      return EXIT_SUCCESS
    end

    if args.command == "manifest"
      manifest_path = args.scene_file.to_s
      if manifest_path.empty? || !File.exist?(manifest_path)
        puts "manifest file not found: #{manifest_path}"
        return EXIT_FILE_ERROR
      end
      text = File.read(manifest_path)
      text.to_s.each_line do |line|
        stripped = line.strip
        next if stripped.empty?
        next if stripped.start_with?("#")
        puts stripped
      end
      return EXIT_SUCCESS
    end

    if args.command == "verify-manifest"
      return run_verify_manifest(args.scene_file.to_s)
    end

    if args.command == "render-from-manifest"
      return run_render_from_manifest(args.scene_file.to_s, args.output.to_s)
    end

    if args.command == "explain-scene"
      return ManifestWorkflow.run_explain_scene(args.scene_file.to_s, args.strict_scene)
    end

    if args.command == "package"
      return PackageWorkflow.run_package(args.scene_file.to_s, args.output.to_s, args.strict_scene, args.verify_package, args.lockfile.to_s)
    end

    if args.command == "verify-package"
      return PackageWorkflow.run_verify_package(args.scene_file.to_s, args.strict_scene)
    end

    if args.command == "stitch"
      return run_stitch(args.scene_file.to_s, args.output.to_s, args.tiles_x, args.tiles_y, args.output_format.to_s)
    end

    if args.command == "render-lock"
      return run_render_lock(
        args.scene_file.to_s, args.output.to_s, args.width, args.height, args.samples,
        args.max_depth, args.mode.to_s, args.output_format.to_s, args.shadow_samples,
        args.exposure, args.gamma, args.tone_map.to_s, args.seed, args.adaptive_threshold,
        args.sampler.to_s, args.diffuse_bounces, args.strict_scene, args.accel.to_s,
        args.denoise.to_s, args.accumulate.to_s, args.accumulate_strict
      )
    end

    if args.command == "render-tiles"
      guard_acceleration_supported(args.accel.to_s)
      return run_render_tiles(
        args.scene_file.to_s, args.output.to_s, args.width, args.height, args.samples,
        args.max_depth, args.mode.to_s, args.output_format.to_s, args.shadow_samples,
        args.exposure, args.gamma, args.tone_map.to_s, args.seed, args.adaptive_threshold,
        args.progress, args.sampler.to_s, args.diffuse_bounces, args.tile_size, args.jobs,
        args.resume, args.denoise.to_s, args.accumulate.to_s, args.accumulate_strict,
        args.strict_scene, args.stats, args.manifest.to_s, args.accel.to_s
      )
    end

    if args.command == "animate"
      guard_acceleration_supported(args.accel.to_s)
      return run_animate(
        args.scene_file.to_s, args.frames, args.output.to_s, args.frame_template.to_s,
        args.manifest.to_s, args.camera_path.to_s, args.start_frame, args.end_frame,
        args.orbit_radius, args.start_angle, args.end_angle, args.width, args.height,
        args.samples, args.max_depth, args.mode.to_s, args.output_format.to_s,
        args.shadow_samples, args.exposure, args.gamma, args.tone_map.to_s, args.seed,
        args.adaptive_threshold, args.progress, args.sampler.to_s, args.diffuse_bounces,
        args.stats, args.denoise.to_s, args.accumulate.to_s, args.accumulate_strict,
        args.strict_scene, args.resume, args.accel.to_s
      )
    end

    if args.is_render || args.is_bench
      guard_acceleration_supported(args.accel.to_s)
      return RenderWorkflow.run_command(
        args.scene_file.to_s, args.width, args.height, args.samples, args.output.to_s,
        args.output_format.to_s, args.max_depth, args.mode.to_s, args.stats, args.is_bench,
        args.bench_runs, args.bench_warmups, args.shadow_samples, args.exposure, args.gamma,
        args.tone_map.to_s, args.seed, args.adaptive_threshold, args.progress, args.sampler.to_s,
        args.diffuse_bounces, args.strict_scene, args.manifest.to_s, args.tile_size,
        args.tile_x, args.tile_y, args.denoise.to_s, args.accumulate.to_s,
        args.accumulate_strict, args.accel.to_s
      )
    end

    puts parser.print_usage
    return EXIT_ARGUMENT_ERROR
  rescue ArgParseError => e
    return emit_error(EXIT_ARGUMENT_ERROR, "argument", e.message, parser)
  rescue SceneFileError => e
    return emit_error(EXIT_FILE_ERROR, "file", e.message, parser)
  rescue SceneParseError => e
    return emit_error(EXIT_SCENE_ERROR, "scene", e.message, parser)
  rescue SceneValidationError => e
    return emit_error(EXIT_SCENE_ERROR, "scene", e.message, parser)
  rescue StandardError => e
    message = e.message.to_s
    if message.start_with?("ARG: ")
      clean = message[5, message.length - 5]
      return emit_error(EXIT_ARGUMENT_ERROR, "argument", clean, parser)
    elsif message.start_with?("FILE: ")
      return emit_error(EXIT_FILE_ERROR, "file", message[6, message.length - 6], parser)
    elsif message.start_with?("SCENE: ")
      return emit_error(EXIT_SCENE_ERROR, "scene", message[7, message.length - 7], parser)
    elsif message.start_with?("OUTPUT: ")
      return emit_error(EXIT_OUTPUT_ERROR, "output", message[8, message.length - 8], parser)
    end
    return emit_error(EXIT_RENDER_ERROR, "runtime", message, parser)
  end

  def self.run_bench(scene, width, height, samples, max_depth, mode, shadow_samples, runs, warmups, exposure, gamma, tone_map, seed, adaptive_threshold, sampler, diffuse_bounces)
    i = 0
    while i < warmups
      renderer = RayRenderer.new(scene, width, height, samples, max_depth, mode, true, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, false, sampler, diffuse_bounces)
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
      renderer = RayRenderer.new(scene, width, height, samples, max_depth, mode, true, shadow_samples, exposure, gamma, tone_map, seed + i, adaptive_threshold, false, sampler, diffuse_bounces)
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

    if json_output_requested?
      puts json_value({
        "ok" => true,
        "bench_runs" => runs,
        "warmup_runs" => warmups,
        "width" => width,
        "height" => height,
        "samples" => samples,
        "mode" => mode,
        "max_depth" => max_depth,
        "shadow_samples" => shadow_samples,
        "exposure" => exposure,
        "gamma" => gamma,
        "tone_map" => tone_map,
        "adaptive_threshold" => adaptive_threshold,
        "sampler" => sampler,
        "diffuse_bounces" => diffuse_bounces,
        "elapsed_min" => elapsed_min,
        "elapsed_avg" => elapsed_avg,
        "elapsed_median" => elapsed_median,
        "elapsed_max" => elapsed_max,
        "rays" => total_rays,
        "intersections" => total_intersections,
        "hits" => total_hits,
        "pixels" => total_pixels,
        "intersections_per_ray" => intersections_per_ray,
        "ray_rate" => rays_per_sec
      })
      return
    end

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
    puts "sampler=#{sampler}"
    puts "diffuse_bounces=#{diffuse_bounces}"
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

  def self.run_render_tiles(scene_file, output, width, height, samples, max_depth, mode, output_format, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, progress, sampler, diffuse_bounces, tile_size, jobs, resume, denoise, accumulate, accumulate_strict, strict_scene, stats, manifest, accel)
    scene_file = scene_file.to_s
    output = output.to_s
    mode = mode.to_s
    output_format = output_format.to_s
    tone_map = tone_map.to_s
    sampler = sampler.to_s
    denoise = denoise.to_s
    accumulate = accumulate.to_s
    effective = effective_accel(accel)
    manifest = manifest.to_s
    output = "out.ppm" if output.empty?
    tile_size = 256 if tile_size <= 0
    jobs = 1 if jobs <= 0
    tiles_x = (width + tile_size - 1) / tile_size
    tiles_y = (height + tile_size - 1) / tile_size
    tile_dir = output + ".tiles"
    ensure_dir(tile_dir)
    pattern = tile_dir + "/tile_%x_%y.ppm"

    pending_count = 0
    y = 0
    while y < tiles_y
      x = 0
      while x < tiles_x
        tile = tile_pattern_path(pattern, x, y)
        tile_manifest = tile + ".manifest.txt"
        safe_resume = resume && denoise.to_s == "none" && accumulate.to_s.empty? && file_nonempty?(tile) && File.exist?(tile_manifest)
        if safe_resume
          puts "skip tile #{x},#{y}"
        else
          tile_scene = SceneParser.new.parse(scene_file, strict_scene)
          tile_scene.build_acceleration(effective)
          render_prepared_scene_to_file(
            tile_scene, scene_file, tile, width, height, samples, max_depth, mode, output_format,
            shadow_samples, exposure, gamma, tone_map, seed + y * tiles_x + x,
            adaptive_threshold, progress, sampler, diffuse_bounces, tile_size, x, y,
            stats, tile_manifest, denoise.to_s,
            tile_accumulation_path(accumulate.to_s, tile), accumulate_strict, accel
          )
          pending_count += 1
        end
        x += 1
      end
      y += 1
    end
    puts "jobs_fallback=sequential requested=#{jobs}" if pending_count > 0 && jobs > 1

    status = run_stitch(pattern, output, tiles_x, tiles_y, output_format)
    return status if status != EXIT_SUCCESS
    manifest = output + ".manifest.txt" if manifest.empty?
    write_tile_aggregate_manifest(manifest, scene_file, output, width, height, samples, max_depth, mode, output_format, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, sampler, diffuse_bounces, tile_size, tiles_x, tiles_y, tile_dir, jobs, accel, denoise, accumulate, accumulate_strict, strict_scene)
    EXIT_SUCCESS
  end

  def self.tile_accumulation_path(base, tile)
    return "" if base.empty?
    tile + ".accum.ppm"
  end

  def self.run_animate(scene_file, frames, output_path, frame_template_path, manifest, camera_path_file, start_frame, end_frame, orbit_radius, start_angle, end_angle, width, height, samples, max_depth, mode, output_format, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, progress, sampler, diffuse_bounces, stats, denoise, accumulate_path, accumulate_strict, strict_scene, resume, accel)
    frames = 1 if frames <= 0
    template = animation_template(output_path.to_s, frame_template_path.to_s)
    camera_path = load_camera_path(camera_path_file.to_s)
    effective = effective_accel(accel)
    end_frame = frames - 1 if end_frame < 0 || end_frame >= frames
    frame_paths = []
    i = start_frame
    while i <= end_frame
      scene = SceneParser.new.parse(scene_file, strict_scene)
      if !apply_path_camera(scene, camera_path, i)
        apply_orbit_camera(scene, i, frames, orbit_radius, start_angle, end_angle)
      end
      scene.build_acceleration(effective)
      output = frame_path(template, i)
      if resume && file_nonempty?(output)
        puts "skip frame #{i}"
      else
        accumulation = ""
        accumulation = output + ".accum.ppm" if !accumulate_path.to_s.empty?
        renderer = render_prepared_scene_to_file(
          scene, scene_file, output, width, height, samples, max_depth,
          mode.to_s, output_format.to_s, shadow_samples, exposure, gamma,
          tone_map.to_s, seed + i, adaptive_threshold, progress, sampler.to_s,
          diffuse_bounces, 0, 0, 0, stats, "", denoise.to_s,
          accumulation, accumulate_strict, accel
        )
        print_stats(renderer, width, height, samples, max_depth, mode.to_s, shadow_samples, exposure, gamma, tone_map.to_s, adaptive_threshold, sampler.to_s, diffuse_bounces) if stats
      end
      frame_paths << output
      i += 1
    end
    if !manifest.empty?
      ensure_parent_dir(manifest)
      lines = []
      lines << "sp3d_version=#{Sp3d::VERSION}"
      lines << "build_info=#{Sp3d::BUILD_INFO}"
      lines << "runtime=#{spinel_runtime? ? "spinel" : "ruby"}"
      lines << "scene=#{scene_file}"
      lines << "scene_checksum=#{file_checksum(scene_file)}"
      lines << "template=#{template}"
      lines << "frames=#{frame_paths.length}"
      lines << "width=#{width}"
      lines << "height=#{height}"
      lines << "samples=#{samples}"
      lines << "format=#{output_format}"
      lines << "accel=#{accel}"
      lines << "effective_accel=#{effective_accel(accel)}"
      lines << "denoise=#{denoise}"
      lines << "accumulate=#{accumulate_path}"
      lines << "accumulate_strict=#{accumulate_strict ? "true" : "false"}"
      lines << "orbit_radius=#{format_float(orbit_radius)}"
      lines << "start_angle=#{format_float(start_angle)}"
      lines << "end_angle=#{format_float(end_angle)}"
      j = 0
      while j < frame_paths.length
        frame = frame_paths[j].to_s
        lines << "frame_#{j}=#{frame}"
        lines << "frame_#{j}_checksum=#{file_checksum(frame)}"
        j += 1
      end
      append_dependency_manifest_lines(lines, SceneParser.new.parse(scene_file, strict_scene))
      File.write(manifest, lines.join("\n") + "\n")
    end
    EXIT_SUCCESS
  end

  def self.render_prepared_scene_to_file(scene, scene_file, output, width, height, samples, max_depth, mode, output_format, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, progress, sampler, diffuse_bounces, tile_size, tile_x, tile_y, stats, manifest, denoise = "none", accumulate = "", accumulate_strict = false, accel = "auto")
    width = 800 if width <= 0
    height = 600 if height <= 0
    samples = 1 if samples <= 0
    max_depth = 1 if max_depth <= 0
    mode = "ray" if mode.empty?
    output_format = "p3" if output_format.empty?
    shadow_samples = 1 if shadow_samples <= 0
    exposure = 1.0 if exposure < 0.0
    gamma = 2.2 if gamma <= 0.0
    tone_map = "linear" if tone_map.empty?
    seed = 1_234_567_890 if seed == 0
    adaptive_threshold = 0.0 if adaptive_threshold < 0.0
    sampler = "random" if sampler.empty?
    diffuse_bounces = 0 if diffuse_bounces < 0
    SceneValidator.new.validate_for_render(scene, width, height, samples, max_depth, shadow_samples, exposure, gamma, adaptive_threshold)
    renderer = RayRenderer.new(scene, width, height, samples, max_depth, mode, stats, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, progress, sampler, diffuse_bounces, tile_size, tile_x, tile_y)
    image = renderer.render
    image = post_process_image(
      image,
      accumulate,
      denoise,
      accumulate_strict,
      render_signature(
        scene_file, width, height, samples, max_depth, mode, output_format,
        shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold,
        sampler, diffuse_bounces, tile_size, tile_x, tile_y, accel, denoise
      )
    )
    ensure_parent_dir(output)
    if !PPMWriter.write(image, output, output_format)
      raise "OUTPUT: failed to write output: #{output}"
    end
    if !manifest.empty?
      ensure_parent_dir(manifest)
      write_manifest(manifest, scene_file, output, width, height, samples, max_depth, mode, output_format, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, sampler, diffuse_bounces, tile_size, tile_x, tile_y, renderer, accel, denoise, accumulate, accumulate_strict, scene)
    end
    renderer
  end

  def self.apply_orbit_camera(scene, frame, frames, radius, start_angle, end_angle)
    camera = scene.camera
    return if camera.nil?
    target = camera.target
    delta = camera.origin.sub(target)
    height = delta.y
    base_radius = Math.sqrt(delta.x * delta.x + delta.z * delta.z)
    base_radius = delta.length if base_radius <= 0.0
    base_radius = 1.0 if base_radius <= 0.0
    radius = base_radius if radius <= 0.0
    t = 0.0
    t = frame.to_f / (frames - 1).to_f if frames > 1
    angle = (start_angle + (end_angle - start_angle) * t) * Math::PI / 180.0
    origin = Vec3.new(target.x + Math.cos(angle) * radius, target.y + height, target.z + Math.sin(angle) * radius)
    scene.camera = Camera.new(origin, target, camera.fov_deg, camera.aperture, camera.focus_distance)
  end

  def self.animation_template(output, explicit_template)
    return explicit_template if !explicit_template.empty?
    return output if output.include?("%f")
    return "out/frame_%f.ppm" if output.empty? || output == "out.ppm"
    output + "_%f.ppm"
  end

  def self.frame_path(template, index)
    template.split("%f").join(sprintf("%04d", index))
  end

  def self.load_camera_path(path)
    cameras = {}
    return cameras if path.empty?
    text = File.read(path)
    text.to_s.each_line do |line|
      stripped = line.strip
      next if stripped.empty?
      next if stripped.start_with?("#")
      parts = stripped.split(" ")
      next if parts.length < 8
      frame = parts[0].to_i
      cameras[frame] = parts
    end
    cameras
  end

  def self.apply_path_camera(scene, cameras, frame)
    parts = cameras[frame]
    return false if parts.nil?
    aperture = 0.0
    focus_distance = 0.0
    aperture = parts[8].to_f if parts.length >= 9
    focus_distance = parts[9].to_f if parts.length >= 10
    scene.camera = Camera.new(
      Vec3.new(parts[1].to_f, parts[2].to_f, parts[3].to_f),
      Vec3.new(parts[4].to_f, parts[5].to_f, parts[6].to_f),
      parts[7].to_f,
      aperture,
      focus_distance
    )
    true
  end

  def self.print_stats(renderer, width, height, samples, max_depth, mode, shadow_samples, exposure, gamma, tone_map, adaptive_threshold, sampler, diffuse_bounces)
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
    puts "sampler=#{sampler}"
    puts "diffuse_bounces=#{diffuse_bounces}"
    puts "rays=#{stats.rays}"
    puts "primary_rays=#{stats.primary_rays}"
    puts "secondary_rays=#{stats.secondary_rays}"
    puts "shadow_rays=#{stats.shadow_rays}"
    puts "intersections=#{stats.intersections}"
    puts "samples_taken=#{stats.samples}"
    puts "bvh_node_tests=#{stats.bvh_node_tests}"
    puts "bvh_leaf_tests=#{stats.bvh_leaf_tests}"
    puts "sphere_bvh_node_tests=#{stats.sphere_bvh_node_tests}"
    puts "sphere_bvh_leaf_tests=#{stats.sphere_bvh_leaf_tests}"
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

  def self.print_scene_lint(scene, lint_rules = nil)
    puts "ok"
    puts "format_version=#{scene.format_version}"
    puts "materials=#{scene.material_count}"
    puts "textures=#{scene.texture_count}"
    puts "spheres=#{scene.spheres.length}"
    puts "planes=#{scene.planes.length}"
    puts "triangles=#{scene.triangles.length}"
    puts "triangle_bvh_nodes=#{scene.triangle_bvh.node_count}"
    puts "triangle_bvh_leaves=#{scene.triangle_bvh.leaf_count}"
    puts "triangle_bvh_depth=#{scene.triangle_bvh.max_depth}"
    puts "sphere_bvh_nodes=#{scene.sphere_bvh.node_count}"
    puts "sphere_bvh_leaves=#{scene.sphere_bvh.leaf_count}"
    puts "sphere_bvh_depth=#{scene.sphere_bvh.max_depth}"
    puts "lights=#{scene.point_lights.length + scene.directional_lights.length + scene.area_lights.length}"
    puts "dependencies=#{scene.dependency_count}"
    print_lint_warnings(scene, lint_rules)
  end

  def self.print_scene_lint_json(scene, lint_rules = nil)
    warnings = []
    i = 0
    while i < scene.warning_count
      warning = scene.warning(i)
      rule = warning.split(":")[0]
      warnings << warning if lint_rules.nil? || lint_rules.enabled?(rule)
      i += 1
    end
    puts json_value({
      "ok" => true,
      "format_version" => scene.format_version,
      "materials" => scene.material_count,
      "textures" => scene.texture_count,
      "spheres" => scene.spheres.length,
      "planes" => scene.planes.length,
      "triangles" => scene.triangles.length,
      "lights" => scene.point_lights.length + scene.directional_lights.length + scene.area_lights.length,
      "dependencies" => scene.dependency_count,
      "warnings" => warnings
    })
  end

  def self.print_scene_inspect(scene)
    camera = scene.camera
    puts "format_version=#{scene.format_version}"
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
    puts "triangle_bvh_leaves=#{scene.triangle_bvh.leaf_count}"
    puts "triangle_bvh_depth=#{scene.triangle_bvh.max_depth}"
    puts "sphere_bvh_nodes=#{scene.sphere_bvh.node_count}"
    puts "sphere_bvh_leaves=#{scene.sphere_bvh.leaf_count}"
    puts "sphere_bvh_depth=#{scene.sphere_bvh.max_depth}"
    puts "point_lights=#{scene.point_lights.length}"
    puts "directional_lights=#{scene.directional_lights.length}"
    puts "area_lights=#{scene.area_lights.length}"
    i = 0
    while i < scene.material_count
      puts "material_" + i.to_s + "=" + scene.material_name(i).to_s + ",kind=" + material_kind_name(scene.material_kind(i)).to_s + ",texture=" + scene.material_texture_index(i).to_s
      i += 1
    end
    i = 0
    while i < scene.texture_count
      texture = scene.texture(i)
      puts "texture_" + i.to_s + "=" + texture.name + ",kind=" + texture.kind.to_s + ",size=" + texture.width.to_s + "x" + texture.height.to_s + ",filter=" + texture.filter + ",wrap=" + texture.wrap
      i += 1
    end
    i = 0
    while i < scene.dependency_count
      puts "dependency_" + i.to_s + "=" + scene.dependency_kind(i).to_s + ":" + scene.dependency_path(i).to_s
      i += 1
    end
  end

  def self.print_scene_inspect_json(scene)
    camera = scene.camera
    puts json_value({
      "format_version" => scene.format_version,
      "camera" => {
        "origin" => [camera.origin.x, camera.origin.y, camera.origin.z],
        "target" => [camera.target.x, camera.target.y, camera.target.z],
        "fov" => camera.fov_deg,
        "aperture" => camera.aperture,
        "focus_distance" => camera.focus_distance
      },
      "materials" => scene.material_count,
      "textures" => scene.texture_count,
      "spheres" => scene.spheres.length,
      "planes" => scene.planes.length,
      "triangles" => scene.triangles.length,
      "triangle_bvh_nodes" => scene.triangle_bvh.node_count,
      "sphere_bvh_nodes" => scene.sphere_bvh.node_count,
      "point_lights" => scene.point_lights.length,
      "directional_lights" => scene.directional_lights.length,
      "area_lights" => scene.area_lights.length,
      "dependencies" => scene.dependency_count
    })
  end

  def self.print_lint_warnings(scene, lint_rules = nil)
    rules = lint_rules || LintRuleSet.new
    if scene.format_version != 1
      puts "warning=unsupported_format_version:#{scene.format_version}" if rules.enabled?("unsupported_format_version")
    end
    i = 0
    while i < scene.material_count
      puts "warning=unused_material:" + scene.material_name(i).to_s if !scene.material_used?(i) && rules.enabled?("unused_material")
      i += 1
    end
    i = 0
    while i < scene.texture_count
      puts "warning=unused_texture:" + scene.texture_name(i).to_s if !scene.texture_used?(i) && rules.enabled?("unused_texture")
      i += 1
    end
    i = 0
    while i < scene.warning_count
      warning = scene.warning(i)
      puts "warning=" + warning.to_s if rules.enabled?(lint_warning_rule(warning))
      i += 1
    end
    if scene.point_lights.empty? && scene.directional_lights.empty? && scene.area_lights.empty?
      puts "warning=no_lights" if rules.enabled?("no_lights")
    end
  end

  def self.lint_warning_rule(warning)
    text = warning.to_s
    return "unknown_obj_command" if text.start_with?("unknown_obj_command")
    return "unknown_mtl_command" if text.start_with?("unknown_mtl_command")
    "parser_warning"
  end

  def self.material_kind_name(kind)
    return "lambert" if kind == Material::KIND_LAMBERT
    return "mirror" if kind == Material::KIND_MIRROR
    return "metal" if kind == Material::KIND_METAL
    return "glass" if kind == Material::KIND_GLASS
    return "emissive" if kind == Material::KIND_EMISSIVE
    "unknown"
  end

  def self.run_stitch(pattern, output, tiles_x, tiles_y, output_format)
    if pattern.empty? || output.empty? || tiles_x <= 0 || tiles_y <= 0
      puts "stitch requires TILE_PATTERN, -o OUTPUT, --tiles-x N, and --tiles-y N"
      return EXIT_ARGUMENT_ERROR
    end
    col_widths = [0]
    row_heights = [0]
    y = 0
    while y < tiles_y
      x = 0
      while x < tiles_x
        tile = PPMReader.read(tile_pattern_path(pattern, x, y))
        if y == 0
          col_widths << tile.width
        elsif tile.width != col_widths[x + 1]
          puts "tile width mismatch at #{x},#{y}: #{tile.width} != #{col_widths[x + 1]}"
          return EXIT_FILE_ERROR
        end
        if x == 0
          row_heights << tile.height
        elsif tile.height != row_heights[y + 1]
          puts "tile height mismatch at #{x},#{y}: #{tile.height} != #{row_heights[y + 1]}"
          return EXIT_FILE_ERROR
        end
        x += 1
      end
      y += 1
    end
    result = ImageBuffer.new(sum_dimensions(col_widths), sum_dimensions(row_heights))
    offset_y = 0
    y = 0
    while y < tiles_y
      offset_x = 0
      x = 0
      while x < tiles_x
        tile = PPMReader.read(tile_pattern_path(pattern, x, y))
        copy_tile(result, tile, offset_x, offset_y)
        offset_x += col_widths[x + 1]
        x += 1
      end
      offset_y += row_heights[y + 1]
      y += 1
    end
    ensure_parent_dir(output)
    if !PPMWriter.write(result, output, output_format)
      puts "failed to write stitched output: #{output}"
      return EXIT_OUTPUT_ERROR
    end
    EXIT_SUCCESS
  end

  def self.copy_tile(result, tile, offset_x, offset_y)
    y = 0
    while y < tile.height
      x = 0
      while x < tile.width
        src = (y * tile.width + x) * 3
        color = Vec3.new(tile.pixels[src], tile.pixels[src + 1], tile.pixels[src + 2])
        if offset_x + x < result.width && offset_y + y < result.height
          result.set_pixel(offset_x + x, offset_y + y, color)
        end
        x += 1
      end
      y += 1
    end
  end

  def self.sum_dimensions(values)
    sum = 0
    i = 1
    while i < values.length
      sum += values[i]
      i += 1
    end
    sum
  end

  def self.tile_pattern_path(pattern, x, y)
    pattern.split("%x").join(x.to_s).split("%y").join(y.to_s)
  end

  def self.run_package(scene_file, output_dir, strict_scene, verify_package, lockfile)
    if output_dir.nil? || output_dir.empty? || output_dir == "out.ppm"
      puts "package requires -o PACKAGE_DIR"
      return EXIT_ARGUMENT_ERROR
    end
    scene = SceneParser.new.parse(scene_file, strict_scene)
    ensure_dir(output_dir)
    entry_scene = package_relative_path(scene_file)
    package_scene = output_dir + "/" + entry_scene
    copy_package_dependency(scene_file, package_scene, output_dir)
    i = 0
    while i < scene.dependency_count
      src = scene.dependency_path(i)
      dst = output_dir + "/" + package_relative_path(src)
      copy_package_dependency(src, dst, output_dir)
      i += 1
    end
    File.write(output_dir + "/PACKAGE.txt", package_manifest(scene, scene_file, entry_scene))
    lockfile = output_dir + "/sp3d.lock" if lockfile.empty?
    write_package_lock(lockfile, scene, scene_file, entry_scene, output_dir)
    if verify_package
      verify_packaged_scene(package_scene, strict_scene)
    end
    EXIT_SUCCESS
  end

  def self.package_manifest(scene, scene_file, entry_scene)
    lines = []
    lines << "scene=#{entry_scene}"
    lines << "source_scene=#{scene_file}"
    lines << "source_scene_checksum=#{file_checksum(scene_file)}"
    lines << "dependencies=#{scene.dependency_count}"
    i = 0
    while i < scene.dependency_count
      lines << "#{scene.dependency_kind(i)}=#{package_relative_path(scene.dependency_path(i))}"
      lines << "#{scene.dependency_kind(i)}_checksum=#{file_checksum(scene.dependency_path(i))}"
      i += 1
    end
    lines.join("\n") + "\n"
  end

  def self.write_package_lock(path, scene, scene_file, entry_scene, output_dir)
    ensure_parent_dir(path)
    lines = []
    lines << "sp3d_lock_version=1"
    lines << "sp3d_version=#{Sp3d::VERSION}"
    lines << "build_info=#{Sp3d::BUILD_INFO}"
    lines << "source_scene=#{scene_file}"
    lines << "entry_scene=#{entry_scene}"
    lines << "entry_scene_checksum=#{file_checksum(output_dir + "/" + entry_scene)}"
    lines << "dependencies=#{scene.dependency_count}"
    i = 0
    while i < scene.dependency_count
      packaged = output_dir + "/" + package_relative_path(scene.dependency_path(i))
      lines << "dependency_#{i}_kind=#{scene.dependency_kind(i)}"
      lines << "dependency_#{i}_source=#{scene.dependency_path(i)}"
      lines << "dependency_#{i}_path=#{package_relative_path(scene.dependency_path(i))}"
      lines << "dependency_#{i}_checksum=#{file_checksum(packaged)}"
      i += 1
    end
    File.write(path, lines.join("\n") + "\n")
    true
  end

  def self.verify_packaged_scene(package_scene, strict_scene)
    scene = SceneParser.new.parse(package_scene, strict_scene)
    SceneValidator.new.validate_scene(scene, strict_scene)
    true
  end

  def self.run_verify_package(package_dir, strict_scene)
    if package_dir.nil? || package_dir.empty?
      puts "verify-package requires PACKAGE_DIR"
      return EXIT_ARGUMENT_ERROR
    end
    lockfile = package_dir + "/sp3d.lock"
    if !File.exist?(lockfile)
      puts "package lockfile not found: #{lockfile}"
      return EXIT_FILE_ERROR
    end
    values = read_key_values(lockfile)
    entry_scene = values["entry_scene"].to_s
    if entry_scene.empty?
      puts "package lockfile missing entry_scene"
      return EXIT_FILE_ERROR
    end
    entry_path = package_dir + "/" + entry_scene
    if !verify_checksum(entry_path, values["entry_scene_checksum"].to_s)
      puts "checksum mismatch: #{entry_scene}"
      return EXIT_FILE_ERROR
    end
    count = values["dependencies"].to_i
    i = 0
    while i < count
      dep_path = values["dependency_#{i}_path"].to_s
      dep_checksum = values["dependency_#{i}_checksum"].to_s
      if dep_path.empty? || !verify_checksum(package_dir + "/" + dep_path, dep_checksum)
        puts "checksum mismatch: #{dep_path}"
        return EXIT_FILE_ERROR
      end
      i += 1
    end
    verify_packaged_scene(entry_path, strict_scene)
    puts "ok"
    EXIT_SUCCESS
  end

  def self.verify_checksum(path, expected)
    return false if expected.empty?
    file_checksum(path) == expected
  end

  def self.copy_file(src, dst)
    data = File.read(src)
    raise "FILE: failed to read package dependency: #{src}" if data.nil?
    ensure_parent_dir(dst)
    File.write(dst, data)
    true
  end

  def self.copy_package_dependency(src, dst, output_dir)
    data = File.read(src)
    raise "FILE: failed to read package dependency: #{src}" if data.nil?
    ensure_parent_dir(dst)
    if package_rewritable?(src)
      data = rewrite_package_references(data, src, dst, output_dir)
    end
    File.write(dst, data)
    true
  end

  def self.package_rewritable?(path)
    string_ends_with?(path, ".sp3d") || string_ends_with?(path, ".obj") || string_ends_with?(path, ".mtl")
  end

  def self.rewrite_package_references(data, src, dst, output_dir)
    lines = data.split("\n")
    out = []
    i = 0
    while i < lines.length
      out << rewrite_package_line(lines[i], src, dst, output_dir)
      i += 1
    end
    text = out.join("\n")
    text += "\n" if string_ends_with?(data, "\n")
    text
  end

  def self.rewrite_package_line(line, src, dst, output_dir)
    parts = line.split(" ")
    return line if parts.empty?
    return line if parts[0].start_with?("#")
    if parts[0] == "include" && parts.length >= 2
      parts[1] = package_reference(src, dst, output_dir, parts[1])
      return parts.join(" ")
    end
    if parts[0] == "mesh_obj" && parts.length >= 2
      parts[1] = package_reference(src, dst, output_dir, parts[1])
      return parts.join(" ")
    end
    if parts[0] == "texture_ppm" && parts.length >= 3
      parts[2] = package_reference(src, dst, output_dir, parts[2])
      return parts.join(" ")
    end
    if parts[0] == "environment_ppm" && parts.length >= 2
      parts[1] = package_reference(src, dst, output_dir, parts[1])
      return parts.join(" ")
    end
    if parts[0] == "mtllib" && parts.length >= 2
      parts[1] = package_reference(src, dst, output_dir, parts[1])
      return parts.join(" ")
    end
    if parts[0] == "map_Kd" && parts.length >= 2
      parts[1] = package_reference(src, dst, output_dir, parts[1])
      return parts.join(" ")
    end
    if parts[0] == "map_d" && parts.length >= 2
      parts[1] = package_reference(src, dst, output_dir, parts[1])
      return parts.join(" ")
    end
    if (parts[0] == "map_Bump" || parts[0] == "map_bump" || parts[0] == "bump") && parts.length >= 2
      parts[parts.length - 1] = package_reference(src, dst, output_dir, parts[parts.length - 1])
      return parts.join(" ")
    end
    line
  end

  def self.package_reference(src, dst, output_dir, child)
    resolved = child
    if !absolute_path?(child)
      parent = parent_dir(src)
      if parent.empty?
        resolved = child
      else
        resolved = parent + "/" + child
      end
    end
    packaged = output_dir + "/" + package_relative_path(resolved)
    relative_path(parent_dir(dst), packaged)
  end

  def self.package_relative_path(path)
    return "_external/" + basename(path) if absolute_path?(path)
    clean = clean_relative_path(path)
    return "_external/" + basename(path) if clean == ".." || clean.start_with?("../")
    clean
  end

  def self.absolute_path?(path)
    path.start_with?("/")
  end

  def self.clean_relative_path(path)
    raw = path.split("/")
    parts = []
    i = 0
    while i < raw.length
      part = raw[i]
      if part.empty? || part == "."
      elsif part == ".."
        if parts.length > 0 && parts[parts.length - 1] != ".."
          parts.pop
        else
          parts << part
        end
      else
        parts << part
      end
      i += 1
    end
    parts.join("/")
  end

  def self.relative_path(from_dir, to_path)
    from_parts = split_path_parts(from_dir)
    to_parts = split_path_parts(to_path)
    common = 0
    while common < from_parts.length && common < to_parts.length && from_parts[common] == to_parts[common]
      common += 1
    end
    rel = []
    i = common
    while i < from_parts.length
      rel << ".."
      i += 1
    end
    i = common
    while i < to_parts.length
      rel << to_parts[i]
      i += 1
    end
    return "." if rel.empty?
    rel.join("/")
  end

  def self.split_path_parts(path)
    raw = clean_relative_path(path).split("/")
    parts = []
    i = 0
    while i < raw.length
      part = raw[i]
      parts << part if !part.empty? && part != "."
      i += 1
    end
    parts
  end

  def self.basename(path)
    idx = path.rindex("/")
    return path if idx.nil? || idx < 0
    path[idx + 1, path.length - idx - 1]
  end

  def self.string_ends_with?(text, suffix)
    return false if text.length < suffix.length
    text[text.length - suffix.length, suffix.length] == suffix
  end

  def self.post_process_image(image, accumulate_path, denoise, accumulate_strict = false, signature = "")
    processed = image
    accumulated_frames = 1
    if !accumulate_path.empty? && File.exist?(accumulate_path)
      if accumulate_strict && !progressive_signature_matches?(accumulate_path, signature)
        raise "OUTPUT: accumulation manifest mismatch: #{accumulate_path}"
      end
      previous = PPMReader.read(accumulate_path)
      old_frames = progressive_frame_count(accumulate_path)
      processed = ImageFilters.weighted_average(processed, previous, 1.0, old_frames.to_f)
      accumulated_frames = old_frames + 1
    end
    processed = ImageFilters.box_blur(processed) if denoise == "box"
    if !accumulate_path.empty?
      ensure_parent_dir(accumulate_path)
      PPMWriter.write(processed, accumulate_path, "p3")
      write_progressive_manifest(accumulate_path + ".manifest.txt", accumulate_path, accumulated_frames, signature)
    end
    processed
  end

  def self.render_signature(scene_file, width, height, samples, max_depth, mode, output_format, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, sampler, diffuse_bounces, tile_size, tile_x, tile_y, accel = "auto", denoise = "none")
    parts = []
    parts << "scene_checksum=#{file_checksum(scene_file)}"
    parts << "size=#{width}x#{height}"
    parts << "samples=#{samples}"
    parts << "max_depth=#{max_depth}"
    parts << "mode=#{mode}"
    parts << "format=#{output_format}"
    parts << "shadow_samples=#{shadow_samples}"
    parts << "exposure=#{format_float(exposure)}"
    parts << "gamma=#{format_float(gamma)}"
    parts << "tone_map=#{tone_map}"
    parts << "seed=#{seed}"
    parts << "adaptive_threshold=#{format_float(adaptive_threshold)}"
    parts << "sampler=#{sampler}"
    parts << "diffuse_bounces=#{diffuse_bounces}"
    parts << "accel=#{accel}"
    parts << "effective_accel=#{effective_accel(accel)}"
    parts << "denoise=#{denoise}"
    parts << "tile_size=#{tile_size}"
    parts << "tile_x=#{tile_x}"
    parts << "tile_y=#{tile_y}"
    parts.join("|")
  end

  def self.progressive_signature_matches?(accumulate_path, signature)
    manifest = accumulate_path + ".manifest.txt"
    return false if !File.exist?(manifest)
    values = read_key_values(manifest)
    values["render_signature"].to_s == signature.to_s
  end

  def self.progressive_frame_count(accumulate_path)
    manifest = accumulate_path + ".manifest.txt"
    return 1 if !File.exist?(manifest)
    values = read_key_values(manifest)
    count = values["accumulated_frames"].to_i
    count <= 0 ? 1 : count
  end

  def self.write_progressive_manifest(path, image_path, frames, signature = "")
    lines = []
    lines << "sp3d_version=#{Sp3d::VERSION}"
    lines << "build_info=#{Sp3d::BUILD_INFO}"
    lines << "runtime=#{spinel_runtime? ? "spinel" : "ruby"}"
    lines << "image=#{image_path}"
    lines << "image_checksum=#{file_checksum(image_path)}"
    lines << "accumulated_frames=#{frames}"
    lines << "render_signature=#{signature}" if !signature.empty?
    File.write(path, lines.join("\n") + "\n")
    true
  end

  def self.append_dependency_manifest_lines(lines, scene)
    return if scene.nil?
    lines << "dependencies=#{scene.dependency_count}"
    i = 0
    while i < scene.dependency_count
      path = scene.dependency_path(i).to_s
      lines << "dependency_#{i}_kind=#{scene.dependency_kind(i)}"
      lines << "dependency_#{i}_path=#{path}"
      lines << "dependency_#{i}_checksum=#{file_checksum(path)}"
      i += 1
    end
  end

  def self.run_explain_scene(path, strict_scene)
    scene = SceneParser.new.parse(path, strict_scene)
    SceneValidator.new.validate_scene(scene, strict_scene)
    puts "scene=#{path}"
    print_scene_inspect(scene)
    print_lint_warnings(scene)
    EXIT_SUCCESS
  end

  def self.run_examples
    lines = []
    lines << "ruby build/sp3d_all.rb render scenes/spheres.sp3d -o out/spheres.ppm -w 800 -h 600 --samples 4 --denoise box"
    lines << "ruby build/sp3d_all.rb render scenes/advanced.sp3d -o out/advanced.ppm --manifest out/advanced.manifest.txt --tone-map reinhard --sampler stratified"
    lines << "ruby build/sp3d_all.rb render-tiles scenes/advanced.sp3d -o out/advanced_tiled.ppm --tile-size 256 --resume --manifest out/advanced_tiles.manifest.txt"
    lines << "ruby build/sp3d_all.rb animate scenes/spheres.sp3d --frames 120 --frame-template out/frame_%f.ppm --resume"
    lines << "ruby build/sp3d_all.rb package scenes/advanced.sp3d -o out/package --verify"
    puts lines.join("\n")
    EXIT_SUCCESS
  end

  def self.run_schema
    lines = schema_lines
    if json_output_requested?
      commands = []
      i = 0
      while i < lines.length
        line = lines[i]
        name = line.split(" ")[0]
        commands << { "name" => name, "syntax" => line }
        i += 1
      end
      puts json_value({ "format_version" => 1, "commands" => commands })
      return EXIT_SUCCESS
    end
    puts lines.join("\n")
    EXIT_SUCCESS
  end

  def self.schema_lines
    lines = []
    lines << "format_version 1"
    lines << "camera px py pz tx ty tz fov [aperture focus_distance]"
    lines << "background r g b"
    lines << "sky top_r top_g top_b bottom_r bottom_g bottom_b"
    lines << "environment_ppm relative_ppm_path scale"
    lines << "material name r g b kind roughness [reflectivity] [ior] [emission]"
    lines << "texture_checker name r1 g1 b1 r2 g2 b2 scale [filter wrap]"
    lines << "texture_ppm name relative_ppm_path scale [filter wrap]"
    lines << "texture_sampling texture_name filter wrap"
    lines << "material_texture material_name texture_name"
    lines << "material_alpha material_name alpha"
    lines << "material_alpha_texture material_name texture_name cutoff"
    lines << "material_normal material_name texture_name strength"
    lines << "material_bump material_name texture_name strength"
    lines << "light_point x y z r g b power [radius]"
    lines << "light_directional x y z r g b power"
    lines << "light_area px py pz ux uy uz vx vy vz r g b power"
    lines << "sphere x y z radius material_name"
    lines << "plane nx ny nz px py pz material_name"
    lines << "triangle x0 y0 z0 x1 y1 z1 x2 y2 z2 material_name"
    lines << "include relative_scene_path"
    lines << "preset studio"
    lines << "preset sky_day"
    lines << "mesh_obj relative_obj_path fallback_material_name scale tx ty tz"
    lines << "mesh_obj_transform relative_obj_path fallback_material_name sx sy sz rx ry rz tx ty tz"
    lines
  end

  def self.file_nonempty?(path)
    return false if !File.exist?(path)
    File.read(path).length > 0
  end

  def self.file_checksum(path)
    return "missing" if !File.exist?(path)
    data = File.read(path)
    checksum_data(data)
  end

  def self.read_key_values(path)
    values = {}
    text = File.read(path)
    text.to_s.each_line do |line|
      stripped = line.strip
      next if stripped.empty?
      next if stripped.start_with?("#")
      idx = stripped.index("=")
      next if idx.nil? || idx < 0
      key = stripped[0, idx]
      value = stripped[idx + 1, stripped.length - idx - 1]
      values[key] = value
    end
    values
  end

  def self.run_verify_manifest(path)
    errors = verify_manifest_errors(path)
    if json_output_requested?
      puts json_value({ "ok" => errors.empty?, "manifest" => path, "errors" => errors })
    elsif errors.empty?
      puts "ok" if !quiet_requested?
    else
      i = 0
      while i < errors.length
        puts errors[i] if !quiet_requested?
        i += 1
      end
    end
    errors.empty? ? EXIT_SUCCESS : EXIT_OUTPUT_ERROR
  end

  def self.run_render_from_manifest(path, output_arg)
    values = read_key_values(path)
    scene = values["scene"].to_s
    raise "FILE: manifest missing scene" if scene.empty?
    output = output_arg.to_s
    output = values["output"].to_s if !cli_option_supplied?("-o", "--output")
    output = "out.ppm" if output.empty?
    RenderWorkflow.run_command(
      scene,
      manifest_int(values, "width", size_width(values), 800),
      manifest_int(values, "height", size_height(values), 600),
      manifest_int(values, "samples", 1, 1),
      output,
      manifest_string(values, "format", "p3"),
      manifest_int(values, "max_depth", 1, 1),
      manifest_string(values, "mode", "ray"),
      false,
      false,
      1,
      0,
      manifest_int(values, "shadow_samples", 1, 1),
      manifest_float(values, "exposure", 1.0),
      manifest_float(values, "gamma", 2.2),
      manifest_string(values, "tone_map", "linear"),
      manifest_int(values, "seed", 1_234_567_890, 1_234_567_890),
      manifest_float(values, "adaptive_threshold", 0.0),
      false,
      manifest_string(values, "sampler", "random"),
      manifest_int(values, "diffuse_bounces", 0, 0),
      false,
      "",
      manifest_int(values, "tile_size", 0, 0),
      manifest_int(values, "tile_x", 0, 0),
      manifest_int(values, "tile_y", 0, 0),
      manifest_string(values, "denoise", "none"),
      "",
      false,
      manifest_string(values, "accel", "auto")
    )
  end

  def self.run_render_lock(scene_file, output, width, height, samples, max_depth, mode, output_format, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, sampler, diffuse_bounces, strict_scene, accel, denoise, accumulate, accumulate_strict)
    output = "render.lock" if output.nil? || output.empty? || output == "out.ppm"
    scene = SceneParser.new.parse(scene_file, strict_scene)
    SceneValidator.new.validate_for_render(scene, width, height, samples, max_depth, shadow_samples, exposure, gamma, adaptive_threshold)
    lines = []
    lines << "sp3d_version=#{Sp3d::VERSION}"
    lines << "build_info=#{Sp3d::BUILD_INFO}"
    lines << "runtime=#{spinel_runtime? ? "spinel" : "ruby"}"
    lines << "scene=#{scene_file}"
    lines << "scene_checksum=#{file_checksum(scene_file)}"
    lines << "width=#{width}"
    lines << "height=#{height}"
    lines << "samples=#{samples}"
    lines << "max_depth=#{max_depth}"
    lines << "mode=#{mode}"
    lines << "format=#{output_format}"
    lines << "shadow_samples=#{shadow_samples}"
    lines << "exposure=#{format_float(exposure)}"
    lines << "gamma=#{format_float(gamma)}"
    lines << "tone_map=#{tone_map}"
    lines << "seed=#{seed}"
    lines << "adaptive_threshold=#{format_float(adaptive_threshold)}"
    lines << "sampler=#{sampler}"
    lines << "diffuse_bounces=#{diffuse_bounces}"
    lines << "accel=#{accel}"
    lines << "effective_accel=#{effective_accel(accel)}"
    lines << "denoise=#{denoise}"
    lines << "accumulate=#{accumulate}"
    lines << "accumulate_strict=#{accumulate_strict ? "true" : "false"}"
    append_dependency_manifest_lines(lines, scene)
    ensure_parent_dir(output)
    File.write(output, lines.join("\n") + "\n")
    if json_output_requested?
      puts json_value({ "ok" => true, "lockfile" => output, "dependencies" => scene.dependency_count })
    else
      puts "render_lock=#{output}" if !quiet_requested?
    end
    EXIT_SUCCESS
  end

  def self.verify_manifest_errors(path)
    errors = []
    if path.to_s.empty? || !File.exist?(path)
      errors << "manifest not found: #{path}"
      return errors
    end
    values = read_key_values(path)
    if values.key?("output")
      output = values["output"].to_s
      expected = values["output_checksum"].to_s
      if output.empty? || !File.exist?(output)
        errors << "output not found: #{output}"
      elsif !expected.empty? && expected != "missing" && file_checksum(output) != expected
        errors << "output checksum mismatch: #{output}"
      end
    end
    if values.key?("image")
      image = values["image"].to_s
      expected = values["image_checksum"].to_s
      if image.empty? || !File.exist?(image)
        errors << "image not found: #{image}"
      elsif !expected.empty? && expected != "missing" && file_checksum(image) != expected
        errors << "image checksum mismatch: #{image}"
      end
    end
    effective = values["effective_accel"].to_s
    if !effective.empty? && effective != "none" && effective != "bvh"
      errors << "invalid effective_accel: #{effective}"
    end
    dependency_count = values["dependencies"].to_i
    i = 0
    while i < dependency_count
      dep = values["dependency_#{i}_path"].to_s
      expected = values["dependency_#{i}_checksum"].to_s
      if dep.empty? || !File.exist?(dep)
        errors << "dependency not found: #{dep}"
      elsif !expected.empty? && expected != "missing" && file_checksum(dep) != expected
        errors << "dependency checksum mismatch: #{dep}"
      end
      i += 1
    end
    errors
  end

  def self.manifest_string(values, key, default_value)
    value = values[key].to_s
    value.empty? ? default_value : value
  end

  def self.manifest_int(values, key, default_value, fallback)
    value = values[key].to_s
    return default_value if value.empty?
    parsed = value.to_i
    parsed == 0 && value != "0" ? fallback : parsed
  end

  def self.manifest_float(values, key, default_value)
    value = values[key].to_s
    return default_value if value.empty?
    value.to_f
  end

  def self.size_width(values)
    size = values["size"].to_s
    idx = size.index("x")
    return 800 if idx.nil?
    size[0, idx].to_i
  end

  def self.size_height(values)
    size = values["size"].to_s
    idx = size.index("x")
    return 600 if idx.nil?
    size[idx + 1, size.length - idx - 1].to_i
  end

  def self.cli_option_supplied?(short_name, long_name)
    i = 0
    while i < ARGV.length
      return true if ARGV[i] == short_name || ARGV[i] == long_name
      i += 1
    end
    false
  end

  def self.checksum_data(data)
    hash = 2_166_136_261
    mod = 65_536 * 65_536
    i = 0
    while i < data.length
      hash = (hash * 16_777_619 + data.getbyte(i)) % mod
      i += 1
    end
    "#{data.length}:#{hash}"
  end

  def self.run_doctor
    report = doctor_report
    if json_output_requested?
      print_json_pairs(report[0])
    else
      print_pairs(report[0])
    end
    return EXIT_SUCCESS if report[1]
    EXIT_FILE_ERROR
  end

  def self.doctor_report
    items = []
    found = false
    items << ["sp3d_version", Sp3d::VERSION]
    items << ["build_info", Sp3d::BUILD_INFO]
    items << ["runtime", spinel_runtime? ? "spinel" : "ruby"]
    parent_found = File.exist?("../spinel/spinel")
    items << ["spinel_parent_found", parent_found]
    if parent_found
      items << ["spinel_parent", "../spinel/spinel"]
      found = true
    else
      items << ["spinel_parent", "missing"]
    end
    vendor_found = File.exist?("vendor/spinel/spinel")
    items << ["spinel_vendor_found", vendor_found]
    if vendor_found
      items << ["spinel_vendor", "vendor/spinel/spinel"]
      found = true
    else
      items << ["spinel_vendor", "missing"]
    end
    path_spinel = find_path_spinel
    items << ["spinel_path_found", !path_spinel.empty?]
    if path_spinel.empty?
      items << ["spinel_path", "missing"]
    else
      items << ["spinel_path", path_spinel]
      found = true
    end
    bundle_found = File.exist?("build/sp3d_all.rb")
    release_binary_found = File.exist?("dist/sp3d")
    release_bundle_found = File.exist?("dist/sp3d_all.rb")
    release_checksums_found = File.exist?("dist/SHA256SUMS")
    golden_manifest_found = File.exist?("test/golden_manifest.txt")
    spinel_golden_manifest_found = File.exist?("test/spinel_golden_manifest.txt")
    items << ["bundle", bundle_found ? "found" : "missing"]
    items << ["bundle_found", bundle_found]
    items << ["release_binary", release_binary_found ? "found" : "missing"]
    items << ["release_binary_found", release_binary_found]
    items << ["release_bundle", release_bundle_found ? "found" : "missing"]
    items << ["release_bundle_found", release_bundle_found]
    items << ["release_checksums", release_checksums_found ? "found" : "missing"]
    items << ["release_checksums_found", release_checksums_found]
    items << ["golden_manifest", golden_manifest_found ? "found" : "missing"]
    items << ["golden_manifest_found", golden_manifest_found]
    items << ["spinel_golden_manifest", spinel_golden_manifest_found ? "found" : "missing"]
    items << ["spinel_golden_manifest_found", spinel_golden_manifest_found]
    items << ["accel_default", "auto"]
    items << ["accel_auto", spinel_runtime? ? "none" : "bvh"]
    items << ["accel_bvh", spinel_runtime? ? "disabled" : "available"]
    items << ["p6_output", "enabled"]
    items << ["p6_output_enabled", true]
    items << ["result", found ? "ok" : "missing_spinel"]
    items << ["ok", found]
    [items, found]
  end

  def self.run_capabilities
    items = []
    items << ["runtime", spinel_runtime? ? "spinel" : "ruby"]
    items << ["commands", ["render", "render-tiles", "animate", "validate", "lint", "inspect", "explain-scene", "package", "verify-package", "manifest", "stitch", "bench", "doctor", "capabilities", "schema", "examples", "version"]]
    items << ["output_formats", ["p3", "p6"]]
    items << ["accel_default", "auto"]
    items << ["accel_auto", spinel_runtime? ? "none" : "bvh"]
    items << ["accel_bvh", spinel_runtime? ? "disabled" : "available"]
    items << ["accel_bvh_available", !spinel_runtime?]
    items << ["denoise", ["none", "box"]]
    items << ["samplers", ["random", "stratified"]]
    items << ["tone_maps", ["linear", "reinhard", "aces"]]
    items << ["schema_json", true]
    if json_output_requested?
      print_json_pairs(items)
    else
      print_pairs(items)
    end
    EXIT_SUCCESS
  end

  def self.run_self_check
    output = "out/self_check/spheres.ppm"
    manifest = "out/self_check/spheres.manifest.txt"
    puts "self_check_step=render" if verbose_requested? && !quiet_requested?
    status = RenderWorkflow.run_command(
      "scenes/spheres.sp3d",
      16,
      16,
      1,
      output,
      "p3",
      1,
      "ray",
      false,
      false,
      1,
      0,
      1,
      1.0,
      2.2,
      "linear",
      1_234_567_890,
      0.0,
      false,
      "random",
      0,
      false,
      manifest,
      0,
      0,
      0,
      "none",
      "",
      false,
      "auto"
    )
    return emit_error(status, "self_check", "render failed", nil) if status != EXIT_SUCCESS
    puts "self_check_step=verify_manifest" if verbose_requested? && !quiet_requested?
    errors = verify_manifest_errors(manifest)
    if errors.length > 0
      return emit_error(EXIT_OUTPUT_ERROR, "manifest", errors.join("; "), nil)
    end
    if json_output_requested?
      puts json_value({ "ok" => true, "runtime" => spinel_runtime? ? "spinel" : "ruby", "output" => output, "manifest" => manifest })
    else
      puts "self_check=ok" if !quiet_requested?
    end
    EXIT_SUCCESS
  end

  def self.json_output_requested?
    i = 0
    while i < ARGV.length
      return true if ARGV[i] == "--json"
      i += 1
    end
    false
  end

  def self.quiet_requested?
    i = 0
    while i < ARGV.length
      return true if ARGV[i] == "--quiet"
      i += 1
    end
    false
  end

  def self.verbose_requested?
    i = 0
    while i < ARGV.length
      return true if ARGV[i] == "--verbose"
      i += 1
    end
    false
  end

  def self.emit_error(code, kind, message, parser)
    stable_code = error_code(kind, message)
    if json_output_requested?
      puts json_value({ "ok" => false, "error" => { "kind" => kind, "code" => stable_code, "message" => message }, "exit_code" => code })
    elsif !quiet_requested?
      puts(message)
      puts parser.print_usage if !parser.nil? && (message.include?("help") || message.include?("command"))
    end
    code
  end

  def self.error_code(kind, message)
    text = message.to_s
    return "SP3D_MANIFEST_CHECKSUM_MISMATCH" if text.include?("checksum mismatch")
    return "SP3D_MANIFEST_NOT_FOUND" if text.include?("manifest not found")
    return "SP3D_ARGUMENT_ERROR" if kind == "argument"
    return "SP3D_FILE_ERROR" if kind == "file"
    return "SP3D_SCENE_ERROR" if kind == "scene"
    return "SP3D_OUTPUT_ERROR" if kind == "output"
    return "SP3D_SELF_CHECK_ERROR" if kind == "self_check"
    "SP3D_RUNTIME_ERROR"
  end

  def self.print_pairs(items)
    i = 0
    while i < items.length
      puts "#{items[i][0]}=#{pair_text(items[i][1])}"
      i += 1
    end
  end

  def self.print_json_pairs(items)
    puts json_value(pairs_to_hash(items))
  end

  def self.pairs_to_hash(items)
    values = {}
    i = 0
    while i < items.length
      values[items[i][0]] = items[i][1]
      i += 1
    end
    values
  end

  def self.pair_text(value)
    if value.is_a?(Array)
      return value.join(",")
    end
    value.to_s
  end

  def self.json_value(value)
    if value.nil?
      return "null"
    elsif value == true
      return "true"
    elsif value == false
      return "false"
    elsif value.is_a?(Integer) || value.is_a?(Float)
      return value.to_s
    elsif value.is_a?(Array)
      parts = []
      i = 0
      while i < value.length
        parts << json_value(value[i])
        i += 1
      end
      return "[" + parts.join(",") + "]"
    elsif value.is_a?(Hash)
      parts = []
      value.each do |key, nested|
        parts << "\"" + json_escape(key) + "\":" + json_value(nested)
      end
      return "{" + parts.join(",") + "}"
    end
    "\"" + json_escape(value) + "\""
  end

  def self.json_escape(value)
    text = value.to_s
    escaped = ""
    i = 0
    while i < text.length
      ch = text[i, 1]
      if ch == "\\"
        escaped += "\\\\"
      elsif ch == "\""
        escaped += "\\\""
      elsif ch == "\n"
        escaped += "\\n"
      elsif ch == "\r"
        escaped += "\\r"
      elsif ch == "\t"
        escaped += "\\t"
      else
        escaped += ch
      end
      i += 1
    end
    escaped
  end

  def self.guard_acceleration_supported(accel)
    return if accel.to_s != "bvh"
    return if !spinel_runtime?
    raise "ARG: --accel bvh is disabled in Spinel-built binaries because the current Spinel runtime can crash while traversing BVH nodes. Omit --accel or run the Ruby bundle for BVH experiments."
  end

  def self.effective_accel(accel)
    value = accel.to_s
    return "none" if value == "none"
    return "bvh" if value == "bvh"
    spinel_runtime? ? "none" : "bvh"
  end

  def self.spinel_runtime?
    Sp3d::BUILD_INFO.to_s.include?("runtime=spinel") && !$0.to_s.end_with?(".rb")
  end

  def self.doctor_path(label, path)
    if File.exist?(path)
      puts "#{label}=#{path}"
      return true
    end
    puts "#{label}=missing"
    false
  end

  def self.find_path_spinel
    value = ENV["PATH"]
    return "" if value.nil? || value.empty?
    parts = value.split(":")
    i = 0
    while i < parts.length
      candidate = parts[i] + "/spinel"
      return candidate if File.exist?(candidate)
      i += 1
    end
    ""
  end

  def self.ensure_parent_dir(path)
    parent = parent_dir(path.to_s)
    ensure_dir(parent)
  end

  def self.ensure_dir(path)
    return if path.empty? || path == "."
    return if File.exist?(path)
    ok = system("mkdir -p " + shell_escape_path(path))
    raise "FILE: failed to create directory: #{path}" if !ok
    true
  end

  def self.shell_escape_path(path)
    value = path.to_s
    return "''" if value.empty?
    quoted = "'"
    i = 0
    while i < value.length
      ch = value[i, 1]
      if ch == "'"
        quoted = quoted + %q('\'')
      else
        quoted = quoted + ch
      end
      i += 1
    end
    quoted + "'"
  end

  def self.parent_dir(path)
    idx = path.rindex("/")
    return "" if idx.nil? || idx < 0
    return "/" if idx == 0
    path[0, idx]
  end

  def self.write_manifest(path, scene_file, output, width, height, samples, max_depth, mode, output_format, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, sampler, diffuse_bounces, tile_size, tile_x, tile_y, renderer, accel = "auto", denoise = "none", accumulate = "", accumulate_strict = false, scene = nil)
    stats = renderer.stats
    lines = []
    lines << "sp3d_version=#{Sp3d::VERSION}"
    lines << "build_info=#{Sp3d::BUILD_INFO}"
    lines << "runtime=#{spinel_runtime? ? "spinel" : "ruby"}"
    lines << "scene=#{scene_file}"
    lines << "scene_checksum=#{file_checksum(scene_file)}"
    lines << "output=#{output}"
    lines << "output_checksum=#{file_checksum(output)}"
    lines << "format=#{output_format}"
    lines << "size=#{width}x#{height}"
    lines << "samples=#{samples}"
    lines << "max_depth=#{max_depth}"
    lines << "mode=#{mode}"
    lines << "shadow_samples=#{shadow_samples}"
    lines << "exposure=#{format_float(exposure)}"
    lines << "gamma=#{format_float(gamma)}"
    lines << "tone_map=#{tone_map}"
    lines << "seed=#{seed}"
    lines << "adaptive_threshold=#{format_float(adaptive_threshold)}"
    lines << "sampler=#{sampler}"
    lines << "diffuse_bounces=#{diffuse_bounces}"
    lines << "accel=#{accel}"
    lines << "effective_accel=#{effective_accel(accel)}"
    lines << "denoise=#{denoise}"
    lines << "accumulate=#{accumulate}"
    lines << "accumulate_strict=#{accumulate_strict ? "true" : "false"}"
    lines << "tile_size=#{tile_size}"
    lines << "tile_x=#{tile_x}"
    lines << "tile_y=#{tile_y}"
    lines << "elapsed=#{format_float(stats.elapsed)}"
    lines << "rays=#{stats.rays}"
    lines << "shadow_rays=#{stats.shadow_rays}"
    lines << "intersections=#{stats.intersections}"
    lines << "hits=#{stats.hit_count}"
    lines << "pixels=#{stats.pixels}"
    append_dependency_manifest_lines(lines, scene)
    File.write(path, lines.join("\n") + "\n")
    true
  end

  def self.write_tile_aggregate_manifest(path, scene_file, output, width, height, samples, max_depth, mode, output_format, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, sampler, diffuse_bounces, tile_size, tiles_x, tiles_y, tile_dir, jobs, accel = "auto", denoise = "none", accumulate = "", accumulate_strict = false, strict_scene = false)
    path = path.to_s
    scene_file = scene_file.to_s
    output = output.to_s
    mode = mode.to_s
    output_format = output_format.to_s
    tone_map = tone_map.to_s
    sampler = sampler.to_s
    tile_dir = tile_dir.to_s
    ensure_parent_dir(path)
    lines = []
    lines << "sp3d_version=#{Sp3d::VERSION}"
    lines << "build_info=#{Sp3d::BUILD_INFO}"
    lines << "runtime=#{spinel_runtime? ? "spinel" : "ruby"}"
    lines << "scene=#{scene_file}"
    lines << "scene_checksum=#{file_checksum(scene_file)}"
    lines << "output=#{output}"
    lines << "output_checksum=#{file_checksum(output)}"
    lines << "format=#{output_format}"
    lines << "size=#{width}x#{height}"
    lines << "samples=#{samples}"
    lines << "max_depth=#{max_depth}"
    lines << "mode=#{mode}"
    lines << "shadow_samples=#{shadow_samples}"
    lines << "exposure=#{format_float(exposure)}"
    lines << "gamma=#{format_float(gamma)}"
    lines << "tone_map=#{tone_map}"
    lines << "seed=#{seed}"
    lines << "adaptive_threshold=#{format_float(adaptive_threshold)}"
    lines << "sampler=#{sampler}"
    lines << "diffuse_bounces=#{diffuse_bounces}"
    lines << "accel=#{accel}"
    lines << "effective_accel=#{effective_accel(accel)}"
    lines << "denoise=#{denoise}"
    lines << "accumulate=#{accumulate}"
    lines << "accumulate_strict=#{accumulate_strict ? "true" : "false"}"
    lines << "tile_size=#{tile_size}"
    lines << "tiles_x=#{tiles_x}"
    lines << "tiles_y=#{tiles_y}"
    lines << "jobs=#{jobs}"
    lines << "tile_dir=#{tile_dir}"
    y = 0
    while y < tiles_y
      x = 0
      while x < tiles_x
        tile = tile_dir + "/tile_" + x.to_s + "_" + y.to_s + ".ppm"
        lines << "tile_#{x}_#{y}=#{tile}"
        lines << "tile_#{x}_#{y}_checksum=#{file_checksum(tile)}"
        manifest = tile + ".manifest.txt"
        lines << "tile_#{x}_#{y}_manifest=#{manifest}" if File.exist?(manifest)
        x += 1
      end
      y += 1
    end
    append_dependency_manifest_lines(lines, SceneParser.new.parse(scene_file, strict_scene))
    File.write(path, lines.join("\n") + "\n")
    true
  end

end

exit_code = Main.run_cli
raise "sp3d exited with status #{exit_code}" if exit_code != 0
