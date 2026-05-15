class PackageWorkflow
  def self.run(args)
    return Main.run_package(args.scene_file.to_s, args.output.to_s, args.strict_scene, args.verify_package, args.lockfile.to_s) if args.command == "package"
    Main.run_verify_package(args.scene_file.to_s, args.strict_scene)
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
    return Main.run_manifest_inspect(args.scene_file.to_s) if args.command == "manifest"
    return Main.run_explain_scene(args.scene_file.to_s, args.strict_scene) if args.command == "explain-scene"
    return Main.run_schema if args.command == "schema"
    Main.run_examples
  end
end
