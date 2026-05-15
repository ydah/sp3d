class PackageWorkflow
  def self.run(args)
    return run_package(args.scene_file.to_s, args.output.to_s, args.strict_scene, args.verify_package, args.lockfile.to_s) if args.command == "package"
    run_verify_package(args.scene_file.to_s, args.strict_scene)
  end

  def self.run_package(scene_file, output_dir, strict_scene, verify_package, lockfile)
    if output_dir.nil? || output_dir.empty? || output_dir == "out.ppm"
      puts "package requires -o PACKAGE_DIR"
      return Main::EXIT_ARGUMENT_ERROR
    end
    scene = SceneParser.new.parse(scene_file, strict_scene)
    Main.ensure_dir(output_dir)
    entry_scene = Main.package_relative_path(scene_file)
    package_scene = output_dir + "/" + entry_scene
    Main.copy_package_dependency(scene_file, package_scene, output_dir)
    i = 0
    while i < scene.dependency_count
      src = scene.dependency_path(i)
      dst = output_dir + "/" + Main.package_relative_path(src)
      Main.copy_package_dependency(src, dst, output_dir)
      i += 1
    end
    File.write(output_dir + "/PACKAGE.txt", Main.package_manifest(scene, scene_file, entry_scene))
    lockfile = output_dir + "/sp3d.lock" if lockfile.empty?
    Main.write_package_lock(lockfile, scene, scene_file, entry_scene, output_dir)
    run_verify_package(output_dir, strict_scene) if verify_package
    Main::EXIT_SUCCESS
  end

  def self.run_verify_package(path, strict_scene)
    if path.empty?
      puts "verify-package requires PACKAGE_DIR"
      return Main::EXIT_ARGUMENT_ERROR
    end
    lockfile = path + "/sp3d.lock"
    if !File.exist?(lockfile)
      puts "lockfile not found: #{lockfile}"
      return Main::EXIT_FILE_ERROR
    end
    values = Main.read_key_values(lockfile)
    scene_path = path + "/" + values["entry_scene"].to_s
    Main.verify_packaged_scene(scene_path, strict_scene)
    verify_package_lock(path, values)
    puts "ok"
    Main::EXIT_SUCCESS
  end

  def self.verify_package_lock(path, values)
    entry_scene = values["entry_scene"].to_s
    raise "FILE: package lock missing entry_scene" if entry_scene.empty?
    verify_locked_file(path, entry_scene, values["entry_scene_checksum"].to_s, "entry scene")
    count = values["dependencies"].to_i
    i = 0
    while i < count
      dependency_path = values["dependency_#{i}_path"].to_s
      dependency_checksum = values["dependency_#{i}_checksum"].to_s
      verify_locked_file(path, dependency_path, dependency_checksum, "dependency #{i}")
      i += 1
    end
    true
  end

  def self.verify_locked_file(package_dir, relative_path, expected_checksum, label)
    raise "FILE: package lock missing #{label} path" if relative_path.empty?
    file = package_dir + "/" + relative_path
    raise "FILE: packaged #{label} not found: #{file}" if !File.exist?(file)
    actual = Main.file_checksum(file)
    if !expected_checksum.empty? && actual != expected_checksum
      raise "OUTPUT: packaged #{label} checksum mismatch: #{relative_path}"
    end
    true
  end
end

class RenderWorkflow
  def self.run(args)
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
    progress = args.progress
    sampler = args.sampler.to_s
    sampler = "random" if sampler.empty?
    diffuse_bounces = args.diffuse_bounces
    diffuse_bounces = 0 if diffuse_bounces < 0
    manifest = args.manifest.to_s
    tile_size = args.tile_size
    tile_x = args.tile_x
    tile_y = args.tile_y
    if tile_size > 0
      if tile_x * tile_size >= width || tile_y * tile_size >= height
        puts "tile is outside image"
        return Main::EXIT_ARGUMENT_ERROR
      end
    end
    bench_runs = args.bench_runs
    bench_runs = 5 if bench_runs <= 0
    bench_warmups = args.bench_warmups
    bench_warmups = 1 if bench_warmups < 0

    scene = SceneParser.new.parse(scene_file.to_s, args.strict_scene)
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
      Main.run_bench(
        scene, width, height, samples, max_depth, mode, shadow_samples,
        bench_runs, bench_warmups, exposure, gamma,
        tone_map, seed, adaptive_threshold, sampler, diffuse_bounces
      )
      return Main::EXIT_SUCCESS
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
      adaptive_threshold,
      progress,
      sampler,
      diffuse_bounces,
      tile_size,
      tile_x,
      tile_y
    )

    image = renderer.render
    image = Main.post_process_image(
      image,
      args.accumulate.to_s,
      args.denoise.to_s,
      args.accumulate_strict,
      Main.render_signature(
        scene_file.to_s, width, height, samples, max_depth, mode, output_format,
        shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold,
        sampler, diffuse_bounces, tile_size, tile_x, tile_y
      )
    )
    Main.ensure_parent_dir(output)
    if !PPMWriter.write(image, output, output_format)
      puts("failed to write output: #{output}")
      return Main::EXIT_OUTPUT_ERROR
    end

    if !manifest.empty?
      Main.ensure_parent_dir(manifest)
      Main.write_manifest(
        manifest,
        scene_file.to_s,
        output,
        width,
        height,
        samples,
        max_depth,
        mode,
        output_format,
        shadow_samples,
        exposure,
        gamma,
        tone_map,
        seed,
        adaptive_threshold,
        sampler,
        diffuse_bounces,
        tile_size,
        tile_x,
        tile_y,
        renderer
      )
    end

    Main.print_stats(renderer, width, height, samples, max_depth, mode, shadow_samples, exposure, gamma, tone_map, adaptive_threshold, sampler, diffuse_bounces) if stats
    Main::EXIT_SUCCESS
  end
end

class TileWorkflow
  def self.run(args)
    return Main.run_stitch(args.scene_file.to_s, args.output.to_s, args.tiles_x, args.tiles_y, args.output_format.to_s) if args.command == "stitch"
    Main.run_render_tiles(args)
  end
end

class AnimationWorkflow
  def self.run(args)
    Main.run_animate(args)
  end
end

class ManifestWorkflow
  def self.run(args)
    return run_manifest_inspect(args.scene_file.to_s) if args.command == "manifest"
    return run_explain_scene(args.scene_file.to_s, args.strict_scene) if args.command == "explain-scene"
    return Main.run_schema if args.command == "schema"
    Main.run_examples
  end

  def self.run_manifest_inspect(path)
    Main.run_manifest_inspect(path)
  end

  def self.run_explain_scene(path, strict_scene)
    scene = SceneParser.new.parse(path, strict_scene)
    SceneValidator.new.validate(scene, strict_scene: strict_scene)
    puts "scene=#{path}"
    Main.print_scene_inspect(scene)
    Main.print_lint_warnings(scene)
    Main::EXIT_SUCCESS
  end
end
