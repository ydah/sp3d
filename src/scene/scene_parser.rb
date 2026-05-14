class SceneParseError < StandardError
end

class SceneFileError < StandardError
end

class SceneParser
  def parse(path)
    path = path.to_s
    unless File.exist?(path)
      raise SceneFileError, "scene file not found: #{path}"
    end
    text = File.read(path)
    if text.nil?
      raise SceneFileError, "failed to read scene file: #{path}"
    end
    parse_lines(path, text)
  end

  private

  def parse_lines(path, text)
    scene = Scene.new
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
      when "material"
        expect_args!(cmd, path, line_no, arg_count, 6)
        name = parts[1]
        r = parse_float(path, line_no, parts[2])
        g = parse_float(path, line_no, parts[3])
        b = parse_float(path, line_no, parts[4])
        kind_name = parts[5]
        roughness = parse_float(path, line_no, parts[6])
        kind = Material.kind_from_name(kind_name)
        raise SceneParseError, "#{path}:#{line_no}: unknown material kind: #{kind_name}" if kind < 0
        begin
          scene.add_material(name, r, g, b, kind, roughness)
        rescue StandardError => e
          raise SceneParseError, "#{path}:#{line_no}: #{e.message}"
        end
      when "light_point"
        expect_args!(cmd, path, line_no, arg_count, 7)
        px = parse_float(path, line_no, parts[1])
        py = parse_float(path, line_no, parts[2])
        pz = parse_float(path, line_no, parts[3])
        lr = parse_float(path, line_no, parts[4])
        lg = parse_float(path, line_no, parts[5])
        lb = parse_float(path, line_no, parts[6])
        power = parse_float(path, line_no, parts[7])
        scene.add_point_light(PointLight.new(Vec3.new(px, py, pz), Vec3.new(lr, lg, lb), power))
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
      else
        raise SceneParseError, "#{path}:#{line_no}: unknown command: #{cmd}"
      end
    end

    scene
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

  def expect_args!(cmd, path, line_no, arg_count, expected)
    return if arg_count == expected
    raise SceneParseError, "#{path}:#{line_no}: #{cmd} requires #{expected} arguments"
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
end
