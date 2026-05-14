class SceneParseError < StandardError
end

class SceneFileError < StandardError
end

class SceneParser
  def parse(path)
    path = path.to_s
    scene = Scene.new
    parse_file_into(scene, path)
    scene
  end

  private

  def parse_file_into(scene, path)
    unless File.exist?(path)
      raise SceneFileError, "scene file not found: #{path}"
    end
    text = File.read(path)
    if text.nil?
      raise SceneFileError, "failed to read scene file: #{path}"
    end
    parse_lines(scene, path, text)
  end

  def parse_lines(scene, path, text)
    line_no = 0

    text.to_s.each_line do |raw_line|
      line_no += 1
      stripped = strip_inline_comment(raw_line.to_s)
      line = stripped.strip
      next if line.empty?
      next if line.start_with?("#")

      parts = tokenize_line(line)
      cmd = parts[0]
      arg_count = parts.length - 1

      case cmd
      when "include"
        expect_args!(cmd, path, line_no, arg_count, 1)
        parse_file_into(scene, resolve_path(path, parts[1]))
      when "preset"
        expect_args!(cmd, path, line_no, arg_count, 1)
        apply_preset(scene, path, line_no, parts[1])
      when "camera"
        expect_args!(cmd, path, line_no, arg_count, 7)
        ox = parse_float(path, line_no, parts[1])
        oy = parse_float(path, line_no, parts[2])
        oz = parse_float(path, line_no, parts[3])
        tx = parse_float(path, line_no, parts[4])
        ty = parse_float(path, line_no, parts[5])
        tz = parse_float(path, line_no, parts[6])
        fov = parse_float(path, line_no, parts[7])
        scene.camera = Camera.new(Vec3.new(ox, oy, oz), Vec3.new(tx, ty, tz), fov)
      when "background"
        expect_args!(cmd, path, line_no, arg_count, 3)
        scene.background = Vec3.new(
          parse_float(path, line_no, parts[1]),
          parse_float(path, line_no, parts[2]),
          parse_float(path, line_no, parts[3])
        )
      when "sky"
        expect_args!(cmd, path, line_no, arg_count, 6)
        top = Vec3.new(
          parse_float(path, line_no, parts[1]),
          parse_float(path, line_no, parts[2]),
          parse_float(path, line_no, parts[3])
        )
        bottom = Vec3.new(
          parse_float(path, line_no, parts[4]),
          parse_float(path, line_no, parts[5]),
          parse_float(path, line_no, parts[6])
        )
        scene.set_sky(top, bottom)
      when "material"
        expect_args_range!(cmd, path, line_no, arg_count, 6, 7)
        name = parts[1]
        r = parse_float(path, line_no, parts[2])
        g = parse_float(path, line_no, parts[3])
        b = parse_float(path, line_no, parts[4])
        kind_name = parts[5]
        roughness = parse_float(path, line_no, parts[6])
        kind = Material.kind_from_name(kind_name)
        reflectivity = default_reflectivity(kind, roughness)
        reflectivity = parse_float(path, line_no, parts[7]) if arg_count == 7
        raise SceneParseError, "#{path}:#{line_no}: unknown material kind: #{kind_name}" if kind < 0
        begin
          scene.add_material(name, r, g, b, kind, roughness, reflectivity)
        rescue StandardError => e
          raise SceneParseError, "#{path}:#{line_no}: #{e.message}"
        end
      when "light_point"
        expect_args_range!(cmd, path, line_no, arg_count, 7, 8)
        px = parse_float(path, line_no, parts[1])
        py = parse_float(path, line_no, parts[2])
        pz = parse_float(path, line_no, parts[3])
        lr = parse_float(path, line_no, parts[4])
        lg = parse_float(path, line_no, parts[5])
        lb = parse_float(path, line_no, parts[6])
        power = parse_float(path, line_no, parts[7])
        radius = 0.0
        radius = parse_float(path, line_no, parts[8]) if arg_count == 8
        scene.add_point_light(PointLight.new(Vec3.new(px, py, pz), Vec3.new(lr, lg, lb), power, radius))
      when "light_directional"
        expect_args!(cmd, path, line_no, arg_count, 7)
        dx = parse_float(path, line_no, parts[1])
        dy = parse_float(path, line_no, parts[2])
        dz = parse_float(path, line_no, parts[3])
        lr = parse_float(path, line_no, parts[4])
        lg = parse_float(path, line_no, parts[5])
        lb = parse_float(path, line_no, parts[6])
        power = parse_float(path, line_no, parts[7])
        scene.add_directional_light(DirectionalLight.new(Vec3.new(dx, dy, dz).normalize, Vec3.new(lr, lg, lb), power))
      when "sphere"
        expect_args!(cmd, path, line_no, arg_count, 5)
        cx = parse_float(path, line_no, parts[1])
        cy = parse_float(path, line_no, parts[2])
        cz = parse_float(path, line_no, parts[3])
        radius = parse_float(path, line_no, parts[4])
        material = scene.material_index(parts[5])
        raise SceneParseError, "#{path}:#{line_no}: material not found: #{parts[5]}" if material < 0
        scene.add_sphere(Sphere.new(cx, cy, cz, radius, material))
      when "plane"
        expect_args!(cmd, path, line_no, arg_count, 7)
        nx = parse_float(path, line_no, parts[1])
        ny = parse_float(path, line_no, parts[2])
        nz = parse_float(path, line_no, parts[3])
        px = parse_float(path, line_no, parts[4])
        py = parse_float(path, line_no, parts[5])
        pz = parse_float(path, line_no, parts[6])
        material = scene.material_index(parts[7])
        raise SceneParseError, "#{path}:#{line_no}: material not found: #{parts[7]}" if material < 0
        scene.add_plane(Plane.new(nx, ny, nz, px, py, pz, material))
      when "triangle"
        expect_args!(cmd, path, line_no, arg_count, 10)
        x0 = parse_float(path, line_no, parts[1])
        y0 = parse_float(path, line_no, parts[2])
        z0 = parse_float(path, line_no, parts[3])
        x1 = parse_float(path, line_no, parts[4])
        y1 = parse_float(path, line_no, parts[5])
        z1 = parse_float(path, line_no, parts[6])
        x2 = parse_float(path, line_no, parts[7])
        y2 = parse_float(path, line_no, parts[8])
        z2 = parse_float(path, line_no, parts[9])
        material = scene.material_index(parts[10])
        raise SceneParseError, "#{path}:#{line_no}: material not found: #{parts[10]}" if material < 0
        scene.add_triangle(Triangle.new(x0, y0, z0, x1, y1, z1, x2, y2, z2, material))
      when "mesh_obj"
        expect_args!(cmd, path, line_no, arg_count, 6)
        obj_path = resolve_path(path, parts[1])
        material = scene.material_index(parts[2])
        raise SceneParseError, "#{path}:#{line_no}: material not found: #{parts[2]}" if material < 0
        scale = parse_float(path, line_no, parts[3])
        tx = parse_float(path, line_no, parts[4])
        ty = parse_float(path, line_no, parts[5])
        tz = parse_float(path, line_no, parts[6])
        parse_obj_file(scene, obj_path, material, scale, tx, ty, tz, path, line_no)
      else
        raise SceneParseError, "#{path}:#{line_no}: unknown command: #{cmd}"
      end
    end
  end

  def strip_inline_comment(line)
    s = line.to_s
    index = s.index("#")
    return s if index.nil? || index < 0
    s[0, index]
  end

  def tokenize_line(line)
    line.split(" ")
  end

  def apply_preset(scene, path, line_no, name)
    case name
    when "studio"
      scene.add_point_light(PointLight.new(Vec3.new(2.5, 4.0, 2.0), Vec3.new(1.0, 0.95, 0.9), 28.0, 0.25))
      scene.add_directional_light(DirectionalLight.new(Vec3.new(-0.5, -1.0, -0.4).normalize, Vec3.new(0.6, 0.7, 0.9), 0.7))
      return true
    when "sky_day"
      scene.set_sky(Vec3.new(0.48, 0.68, 0.95), Vec3.new(0.92, 0.95, 1.0))
      return true
    else
      raise SceneParseError, "#{path}:#{line_no}: unknown preset: #{name}"
    end
  end

  def parse_obj_file(scene, obj_path, material, scale, tx, ty, tz, source_path, source_line)
    unless File.exist?(obj_path)
      raise SceneFileError, "obj file not found: #{obj_path}"
    end

    text = File.read(obj_path)
    vertices = []
    line_no = 0
    text.to_s.each_line do |raw_line|
      line_no += 1
      line = strip_inline_comment(raw_line.to_s).strip
      next if line.empty?

      parts = tokenize_line(line)
      cmd = parts[0]
      if cmd == "v"
        if parts.length < 4
          raise SceneParseError, "#{obj_path}:#{line_no}: vertex requires 3 values"
        end
        x = parse_float(obj_path, line_no, parts[1]) * scale + tx
        y = parse_float(obj_path, line_no, parts[2]) * scale + ty
        z = parse_float(obj_path, line_no, parts[3]) * scale + tz
        vertices << Vec3.new(x, y, z)
      elsif cmd == "f"
        if parts.length < 4
          raise SceneParseError, "#{obj_path}:#{line_no}: face requires at least 3 vertices"
        end
        indices = []
        i = 1
        while i < parts.length
          indices << parse_obj_index(obj_path, line_no, parts[i], vertices.length)
          i += 1
        end
        i = 1
        while i + 1 < indices.length
          i0 = indices[0]
          i1 = indices[i]
          i2 = indices[i + 1]
          v0 = vertices[i0]
          v1 = vertices[i1]
          v2 = vertices[i2]
          scene.add_triangle(Triangle.new(v0.x, v0.y, v0.z, v1.x, v1.y, v1.z, v2.x, v2.y, v2.z, material))
          i += 1
        end
      end
    end
  end

  def parse_obj_index(path, line_no, token, vertex_count)
    head = token.split("/")[0]
    idx = parse_int(path, line_no, head)
    if idx < 0
      idx = vertex_count + idx + 1
    end
    idx -= 1
    if idx < 0 || idx >= vertex_count
      raise SceneParseError, "#{path}:#{line_no}: face index out of range: #{token}"
    end
    idx
  end

  def resolve_path(base_path, child)
    return child if child.start_with?("/")
    dir = parent_dir(base_path)
    return child if dir.empty?
    dir + "/" + child
  end

  def parent_dir(path)
    idx = path.rindex("/")
    return "" if idx.nil? || idx < 0
    return "/" if idx == 0
    path[0, idx]
  end

  def expect_args!(cmd, path, line_no, arg_count, expected)
    return if arg_count == expected
    raise SceneParseError, "#{path}:#{line_no}: #{cmd} requires #{expected} arguments"
  end

  def expect_args_range!(cmd, path, line_no, arg_count, min_expected, max_expected)
    return if arg_count >= min_expected && arg_count <= max_expected
    raise SceneParseError, "#{path}:#{line_no}: #{cmd} requires #{min_expected}..#{max_expected} arguments"
  end

  def default_reflectivity(kind, roughness)
    return 0.0 if kind != Material::KIND_MIRROR
    value = 1.0 - roughness
    value = 0.0 if value < 0.0
    value = 1.0 if value > 1.0
    value
  end

  def parse_float(path, line_no, token)
    str = token.to_s
    begin
      value = Float(str)
    rescue StandardError
      raise SceneParseError, "#{path}:#{line_no}: invalid number: #{token}"
    end
    value
  end

  def parse_int(path, line_no, token)
    str = token.to_s
    begin
      value = Integer(str)
    rescue StandardError
      raise SceneParseError, "#{path}:#{line_no}: invalid integer: #{token}"
    end
    value
  end
end
