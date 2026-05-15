class PackageWorkflow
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
    verify_package_lock(path, values)
    detect_include_cycles(path, scene_path)
    Main.verify_packaged_scene(scene_path, strict_scene)
    verify_packaged_dependencies(path, scene_path, strict_scene)
    puts "ok"
    Main::EXIT_SUCCESS
  end

  def self.verify_package_lock(path, values)
    entry_scene = values["entry_scene"].to_s
    raise "FILE: package lock missing entry_scene" if entry_scene.empty?
    raise "FILE: package lock has unsafe entry_scene: #{entry_scene}" if unsafe_package_path?(entry_scene)
    verify_locked_file(path, entry_scene, values["entry_scene_checksum"].to_s, "entry scene")
    count = values["dependencies"].to_i
    i = 0
    while i < count
      dependency_path = values["dependency_#{i}_path"].to_s
      dependency_checksum = values["dependency_#{i}_checksum"].to_s
      raise "FILE: package lock has unsafe dependency path: #{dependency_path}" if unsafe_package_path?(dependency_path)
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

  def self.verify_packaged_dependencies(package_dir, scene_path, strict_scene)
    scene = SceneParser.new.parse(scene_path, strict_scene)
    root = normalize_package_path(package_dir)
    parent = Main.parent_dir(scene_path)
    seen = []
    duplicate_count = 0
    i = 0
    while i < scene.dependency_count
      dependency = scene.dependency_path(i).to_s
      raise "FILE: packaged dependency path is empty" if dependency.empty?
      full_path = dependency
      if !dependency.start_with?("/") && !File.exist?(full_path)
        full_path = parent.empty? ? dependency : parent + "/" + dependency
      end
      normalized = normalize_package_path(full_path)
      if normalized != root && !normalized.start_with?(root + "/")
        raise "FILE: packaged dependency escapes package: #{dependency}"
      end
      raise "FILE: packaged dependency not found: #{full_path}" if !File.exist?(full_path)
      if seen.include?(normalized)
        duplicate_count += 1
      else
        seen << normalized
      end
      i += 1
    end
    puts "duplicate_dependencies=#{duplicate_count}" if duplicate_count > 0
    true
  end

  def self.detect_include_cycles(package_dir, scene_path)
    visit_scene_includes(package_dir, scene_path, [])
    true
  end

  def self.visit_scene_includes(package_dir, scene_path, stack)
    root = normalize_package_path(package_dir)
    normalized = normalize_package_path(scene_path)
    if normalized != root && !normalized.start_with?(root + "/")
      raise "FILE: packaged include escapes package: #{scene_path}"
    end
    raise "FILE: packaged scene not found: #{scene_path}" if !File.exist?(scene_path)
    if stack.include?(normalized)
      raise "SCENE: include cycle detected: #{(stack + [normalized]).join(" -> ")}"
    end
    stack << normalized
    parent = Main.parent_dir(scene_path)
    text = File.read(scene_path)
    text.to_s.each_line do |raw|
      line = strip_package_comment(raw.to_s).strip
      next if line.empty?
      next if !line.start_with?("include ")
      parts = line.split(" ")
      next if parts.length < 2
      child = parts[1].to_s
      child_path = child
      if !child.start_with?("/")
        child_path = parent.empty? ? child : parent + "/" + child
      end
      visit_scene_includes(package_dir, child_path, stack)
    end
    stack.pop
    true
  end

  def self.strip_package_comment(line)
    idx = line.index("#")
    return line if idx.nil?
    line[0, idx]
  end

  def self.unsafe_package_path?(path)
    value = path.to_s
    return true if value.empty?
    return true if value.start_with?("/")
    parts = value.split("/")
    i = 0
    while i < parts.length
      part = parts[i]
      return true if part == ".."
      i += 1
    end
    false
  end

  def self.normalize_package_path(path)
    absolute = path.to_s.start_with?("/")
    raw = path.to_s.split("/")
    parts = []
    i = 0
    while i < raw.length
      part = raw[i]
      if part.empty? || part == "."
        i += 1
        next
      end
      if part == ".."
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
    prefix = absolute ? "/" : ""
    prefix + parts.join("/")
  end
end

class RenderWorkflow
  def self.run_command(scene_file, width, height, samples, output, output_format, max_depth, mode, stats, is_bench, bench_runs, bench_warmups, shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold, progress, sampler, diffuse_bounces, strict_scene, manifest, tile_size, tile_x, tile_y, denoise, accumulate, accumulate_strict, accel)
    width = 800 if width <= 0
    height = 600 if height <= 0
    samples = 1 if samples <= 0
    max_depth = 1 if max_depth <= 0
    output = "out.ppm" if output.nil? || output.empty?
    mode = mode.to_s
    mode = "ray" if mode.empty?
    output_format = output_format.to_s
    output_format = "p3" if output_format.empty?
    shadow_samples = 1 if shadow_samples <= 0
    exposure = 1.0 if exposure < 0.0
    gamma = 2.2 if gamma <= 0.0
    tone_map = tone_map.to_s
    tone_map = "linear" if tone_map.empty?
    seed = 1_234_567_890 if seed == 0
    adaptive_threshold = 0.0 if adaptive_threshold < 0.0
    sampler = sampler.to_s
    sampler = "random" if sampler.empty?
    diffuse_bounces = 0 if diffuse_bounces < 0
    manifest = manifest.to_s
    if tile_size > 0
      if tile_x * tile_size >= width || tile_y * tile_size >= height
        puts "tile is outside image"
        return Main::EXIT_ARGUMENT_ERROR
      end
    end
    bench_runs = 5 if bench_runs <= 0
    bench_warmups = 1 if bench_warmups < 0

    scene = SceneParser.new.parse(scene_file.to_s, strict_scene)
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
    scene.build_acceleration(Main.effective_accel(accel))

    if is_bench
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
      accumulate.to_s,
      denoise.to_s,
      accumulate_strict,
      Main.render_signature(
        scene_file.to_s, width, height, samples, max_depth, mode, output_format,
        shadow_samples, exposure, gamma, tone_map, seed, adaptive_threshold,
        sampler, diffuse_bounces, tile_size, tile_x, tile_y, accel, denoise.to_s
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
        renderer,
        accel,
        denoise.to_s,
        accumulate.to_s,
        accumulate_strict
      )
    end

    if Main.json_output_requested?
      values = {
        "ok" => true,
        "scene" => scene_file.to_s,
        "output" => output,
        "output_checksum" => Main.file_checksum(output),
        "manifest" => manifest,
        "runtime" => Main.spinel_runtime? ? "spinel" : "ruby",
        "accel" => accel,
        "effective_accel" => Main.effective_accel(accel),
        "width" => width,
        "height" => height,
        "samples" => samples,
        "rays" => renderer.stats.rays,
        "intersections" => renderer.stats.intersections,
        "elapsed" => renderer.stats.elapsed
      }
      puts Main.json_value(values)
    end

    Main.print_stats(renderer, width, height, samples, max_depth, mode, shadow_samples, exposure, gamma, tone_map, adaptive_threshold, sampler, diffuse_bounces) if stats
    Main::EXIT_SUCCESS
  end
end

class TileWorkflow
end

class AnimationWorkflow
end

class ManifestWorkflow
  def self.run_explain_scene(path, strict_scene)
    scene = SceneParser.new.parse(path, strict_scene)
    SceneValidator.new.validate_scene(scene, strict_scene)
    puts "scene=#{path}"
    Main.print_scene_inspect(scene)
    Main.print_lint_warnings(scene)
    Main::EXIT_SUCCESS
  end
end
