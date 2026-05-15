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
    Main.verify_package_lock(path, values)
    puts "ok"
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
