class SceneParseError < StandardError
end

class SceneFileError < StandardError
end

class SceneParser
  OBJ_REF_STRIDE = 1_000_000
  OBJ_REF_STRIDE2 = 1_000_000_000_000

  def parse(path, strict_scene = false)
    path = path.to_s
    @strict_scene = strict_scene
    scene = Scene.new
    parse_file_into(scene, path)
    scene.build_acceleration
    scene
  end

  private

  def parse_file_into(scene, path)
    unless File.exist?(path)
      file_error("scene file not found: #{path}")
    end
    scene.add_dependency("scene", path)
    text = File.read(path)
    if text.nil?
      file_error("failed to read scene file: #{path}")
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
      when "format_version"
        expect_args!(cmd, path, line_no, arg_count, 1)
        version = parse_int(path, line_no, parts[1])
        scene_error("#{path}:#{line_no}: format_version must be greater than 0") if version <= 0
        scene_error("#{path}:#{line_no}: unsupported format_version: #{version}") if @strict_scene && version != 1
        scene.set_format_version(version)
      when "include"
        expect_args!(cmd, path, line_no, arg_count, 1)
        parse_file_into(scene, resolve_path(path, parts[1]))
      when "preset"
        expect_args!(cmd, path, line_no, arg_count, 1)
        apply_preset(scene, path, line_no, parts[1])
      when "camera"
        parse_camera(scene, path, line_no, parts, arg_count)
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
        parse_material(scene, path, line_no, parts, arg_count)
      when "texture_checker"
        parse_texture_checker(scene, path, line_no, parts, arg_count)
      when "texture_ppm"
        expect_args_range!(cmd, path, line_no, arg_count, 3, 5)
        filter = arg_count >= 4 ? parts[4] : "bilinear"
        wrap = arg_count >= 5 ? parts[5] : "repeat"
        add_ppm_texture(scene, parts[1], resolve_path(path, parts[2]), parse_float(path, line_no, parts[3]), path, line_no, filter, wrap)
      when "environment_ppm"
        expect_args!(cmd, path, line_no, arg_count, 2)
        add_ppm_texture(scene, "__environment", resolve_path(path, parts[1]), parse_float(path, line_no, parts[2]), path, line_no)
        scene.set_environment_texture("__environment")
      when "material_texture"
        expect_args!(cmd, path, line_no, arg_count, 2)
        scene_error("#{path}:#{line_no}: material not found: #{parts[1]}") if scene.material_index(parts[1]) < 0
        scene_error("#{path}:#{line_no}: texture not found: #{parts[2]}") if scene.texture_index(parts[2]) < 0
        scene.set_material_texture(parts[1], parts[2])
      when "texture_sampling"
        expect_args!(cmd, path, line_no, arg_count, 3)
        texture_index = scene.texture_index(parts[1])
        scene_error("#{path}:#{line_no}: texture not found: #{parts[1]}") if texture_index < 0
        scene.texture(texture_index).configure_sampling(parts[2], parts[3])
      when "material_alpha"
        expect_args!(cmd, path, line_no, arg_count, 2)
        scene_error("#{path}:#{line_no}: material not found: #{parts[1]}") if scene.material_index(parts[1]) < 0
        scene.set_material_alpha(parts[1], parse_float(path, line_no, parts[2]))
      when "material_alpha_texture"
        expect_args!(cmd, path, line_no, arg_count, 3)
        scene_error("#{path}:#{line_no}: material not found: #{parts[1]}") if scene.material_index(parts[1]) < 0
        scene_error("#{path}:#{line_no}: texture not found: #{parts[2]}") if scene.texture_index(parts[2]) < 0
        scene.set_material_alpha_texture(parts[1], parts[2], parse_float(path, line_no, parts[3]))
      when "material_normal", "material_bump"
        expect_args!(cmd, path, line_no, arg_count, 3)
        scene_error("#{path}:#{line_no}: material not found: #{parts[1]}") if scene.material_index(parts[1]) < 0
        scene_error("#{path}:#{line_no}: texture not found: #{parts[2]}") if scene.texture_index(parts[2]) < 0
        scene.set_material_normal_texture(parts[1], parts[2], parse_float(path, line_no, parts[3]))
      when "light_point"
        parse_point_light(scene, path, line_no, parts, arg_count)
      when "light_directional"
        parse_directional_light(scene, path, line_no, parts, arg_count)
      when "light_area"
        parse_area_light(scene, path, line_no, parts, arg_count)
      when "sphere"
        expect_args!(cmd, path, line_no, arg_count, 5)
        cx = parse_float(path, line_no, parts[1])
        cy = parse_float(path, line_no, parts[2])
        cz = parse_float(path, line_no, parts[3])
        radius = parse_float(path, line_no, parts[4])
        material = scene.material_index(parts[5])
        scene_error("#{path}:#{line_no}: material not found: #{parts[5]}") if material < 0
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
        scene_error("#{path}:#{line_no}: material not found: #{parts[7]}") if material < 0
        scene.add_plane(Plane.new(nx, ny, nz, px, py, pz, material))
      when "triangle"
        parse_triangle(scene, path, line_no, parts, arg_count)
      when "mesh_obj"
        expect_args!(cmd, path, line_no, arg_count, 6)
        obj_path = resolve_path(path, parts[1])
        material = scene.material_index(parts[2])
        scene_error("#{path}:#{line_no}: material not found: #{parts[2]}") if material < 0
        scale = parse_float(path, line_no, parts[3])
        tx = parse_float(path, line_no, parts[4])
        ty = parse_float(path, line_no, parts[5])
        tz = parse_float(path, line_no, parts[6])
        parse_obj_file(scene, obj_path, material, scale, tx, ty, tz, path, line_no)
      when "mesh_obj_transform"
        expect_args!(cmd, path, line_no, arg_count, 11)
        obj_path = resolve_path(path, parts[1])
        material = scene.material_index(parts[2])
        scene_error("#{path}:#{line_no}: material not found: #{parts[2]}") if material < 0
        sx = parse_float(path, line_no, parts[3])
        sy = parse_float(path, line_no, parts[4])
        sz = parse_float(path, line_no, parts[5])
        rx = parse_float(path, line_no, parts[6])
        ry = parse_float(path, line_no, parts[7])
        rz = parse_float(path, line_no, parts[8])
        tx = parse_float(path, line_no, parts[9])
        ty = parse_float(path, line_no, parts[10])
        tz = parse_float(path, line_no, parts[11])
        parse_obj_file_transform(scene, obj_path, material, sx, sy, sz, rx, ry, rz, tx, ty, tz, path, line_no)
      else
        scene_error("#{path}:#{line_no}: unknown command: #{cmd}")
      end
    end
  end

  def parse_camera(scene, path, line_no, parts, arg_count)
    expect_args_range!("camera", path, line_no, arg_count, 7, 9)
    ox = parse_float(path, line_no, parts[1])
    oy = parse_float(path, line_no, parts[2])
    oz = parse_float(path, line_no, parts[3])
    tx = parse_float(path, line_no, parts[4])
    ty = parse_float(path, line_no, parts[5])
    tz = parse_float(path, line_no, parts[6])
    fov = parse_float(path, line_no, parts[7])
    aperture = 0.0
    focus_distance = 0.0
    aperture = parse_float(path, line_no, parts[8]) if arg_count >= 8
    focus_distance = parse_float(path, line_no, parts[9]) if arg_count >= 9
    scene.camera = Camera.new(Vec3.new(ox, oy, oz), Vec3.new(tx, ty, tz), fov, aperture, focus_distance)
  end

  def parse_material(scene, path, line_no, parts, arg_count)
    expect_args_range!("material", path, line_no, arg_count, 6, 9)
    name = parts[1]
    r = parse_float(path, line_no, parts[2])
    g = parse_float(path, line_no, parts[3])
    b = parse_float(path, line_no, parts[4])
    kind_name = parts[5]
    roughness = parse_float(path, line_no, parts[6])
    kind = Material.kind_from_name(kind_name)
    scene_error("#{path}:#{line_no}: unknown material kind: #{kind_name}") if kind < 0
    reflectivity = default_reflectivity(kind, roughness)
    ior = default_ior(kind)
    emission = default_emission(kind)
    reflectivity = parse_float(path, line_no, parts[7]) if arg_count >= 7
    ior = parse_float(path, line_no, parts[8]) if arg_count >= 8
    emission = parse_float(path, line_no, parts[9]) if arg_count >= 9
    scene_error("#{path}:#{line_no}: duplicate material: #{name}") if scene.has_material?(name)
    scene.add_material(name, r, g, b, kind, roughness, reflectivity, ior, emission)
  end

  def parse_texture_checker(scene, path, line_no, parts, arg_count)
    expect_args_range!("texture_checker", path, line_no, arg_count, 8, 10)
    texture = Texture.new(parts[1], Texture::KIND_CHECKER)
    color_a = Vec3.new(
      parse_float(path, line_no, parts[2]),
      parse_float(path, line_no, parts[3]),
      parse_float(path, line_no, parts[4])
    )
    color_b = Vec3.new(
      parse_float(path, line_no, parts[5]),
      parse_float(path, line_no, parts[6]),
      parse_float(path, line_no, parts[7])
    )
    filter = arg_count >= 9 ? parts[9] : "nearest"
    wrap = arg_count >= 10 ? parts[10] : "repeat"
    texture.configure_checker(color_a, color_b, parse_float(path, line_no, parts[8]), filter, wrap)
    scene_error("#{path}:#{line_no}: duplicate texture: #{parts[1]}") if scene.texture_index(parts[1]) >= 0
    scene.add_texture(texture)
  end

  def parse_point_light(scene, path, line_no, parts, arg_count)
    expect_args_range!("light_point", path, line_no, arg_count, 7, 8)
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
  end

  def parse_directional_light(scene, path, line_no, parts, arg_count)
    expect_args!("light_directional", path, line_no, arg_count, 7)
    dx = parse_float(path, line_no, parts[1])
    dy = parse_float(path, line_no, parts[2])
    dz = parse_float(path, line_no, parts[3])
    lr = parse_float(path, line_no, parts[4])
    lg = parse_float(path, line_no, parts[5])
    lb = parse_float(path, line_no, parts[6])
    power = parse_float(path, line_no, parts[7])
    scene.add_directional_light(DirectionalLight.new(Vec3.new(dx, dy, dz).normalize, Vec3.new(lr, lg, lb), power))
  end

  def parse_area_light(scene, path, line_no, parts, arg_count)
    expect_args!("light_area", path, line_no, arg_count, 13)
    pos = Vec3.new(parse_float(path, line_no, parts[1]), parse_float(path, line_no, parts[2]), parse_float(path, line_no, parts[3]))
    u_vec = Vec3.new(parse_float(path, line_no, parts[4]), parse_float(path, line_no, parts[5]), parse_float(path, line_no, parts[6]))
    v_vec = Vec3.new(parse_float(path, line_no, parts[7]), parse_float(path, line_no, parts[8]), parse_float(path, line_no, parts[9]))
    color = Vec3.new(parse_float(path, line_no, parts[10]), parse_float(path, line_no, parts[11]), parse_float(path, line_no, parts[12]))
    power = parse_float(path, line_no, parts[13])
    scene.add_area_light(AreaLight.new(pos, u_vec, v_vec, color, power))
  end

  def parse_triangle(scene, path, line_no, parts, arg_count)
    expect_args!("triangle", path, line_no, arg_count, 10)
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
    scene_error("#{path}:#{line_no}: material not found: #{parts[10]}") if material < 0
    scene.add_triangle(Triangle.new(x0, y0, z0, x1, y1, z1, x2, y2, z2, material))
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
      scene_error("#{path}:#{line_no}: unknown preset: #{name}")
    end
  end

  def parse_obj_file(scene, obj_path, default_material, scale, tx, ty, tz, source_path, source_line)
    parse_obj_file_transform(scene, obj_path, default_material, scale, scale, scale, 0.0, 0.0, 0.0, tx, ty, tz, source_path, source_line)
  end

  def parse_obj_file_transform(scene, obj_path, default_material, sx, sy, sz, rx, ry, rz, tx, ty, tz, source_path, source_line)
    unless File.exist?(obj_path)
      file_error("obj file not found: #{obj_path}")
    end
    scene.add_dependency("obj", obj_path)

    text = File.read(obj_path)
    vertices = []
    normals = []
    uvs = []
    current_material = default_material
    line_no = 0
    text.to_s.each_line do |raw_line|
      line_no += 1
      line = strip_inline_comment(raw_line.to_s).strip
      next if line.empty?

      parts = tokenize_line(line)
      cmd = parts[0]
      if cmd == "v"
        if parts.length < 4
          scene_error("#{obj_path}:#{line_no}: vertex requires 3 values")
        end
        vertices << transform_point(
          parse_float(obj_path, line_no, parts[1]),
          parse_float(obj_path, line_no, parts[2]),
          parse_float(obj_path, line_no, parts[3]),
          sx, sy, sz, rx, ry, rz, tx, ty, tz
        )
      elsif cmd == "vt"
        if parts.length < 3
          scene_error("#{obj_path}:#{line_no}: texture coordinate requires 2 values")
        end
        uvs << Vec3.new(parse_float(obj_path, line_no, parts[1]), parse_float(obj_path, line_no, parts[2]), 0.0)
      elsif cmd == "vn"
        if parts.length < 4
          scene_error("#{obj_path}:#{line_no}: normal requires 3 values")
        end
        normals << transform_normal(
          parse_float(obj_path, line_no, parts[1]),
          parse_float(obj_path, line_no, parts[2]),
          parse_float(obj_path, line_no, parts[3]),
          rx, ry, rz
        )
      elsif cmd == "mtllib"
        if parts.length < 2
          scene_error("#{obj_path}:#{line_no}: mtllib requires path")
        end
        parse_mtl_file(scene, resolve_path(obj_path, parts[1]), source_path, source_line)
      elsif cmd == "usemtl"
        if parts.length < 2
          scene_error("#{obj_path}:#{line_no}: usemtl requires name")
        end
        idx = scene.material_index(parts[1])
        if idx >= 0
          current_material = idx
        elsif @strict_scene
          scene_error("#{obj_path}:#{line_no}: material not found: #{parts[1]}")
        end
      elsif cmd == "f"
        if parts.length < 4
          scene_error("#{obj_path}:#{line_no}: face requires at least 3 vertices")
        end
        packed0 = parse_obj_ref(obj_path, line_no, parts[1], vertices.length, uvs.length, normals.length)
        packed1 = parse_obj_ref(obj_path, line_no, parts[2], vertices.length, uvs.length, normals.length)
        i = 3
        while i < parts.length
          packed2 = parse_obj_ref(obj_path, line_no, parts[i], vertices.length, uvs.length, normals.length)
          vi0 = obj_ref_vertex(packed0)
          vi1 = obj_ref_vertex(packed1)
          vi2 = obj_ref_vertex(packed2)
          ui0 = obj_ref_uv(packed0)
          ui1 = obj_ref_uv(packed1)
          ui2 = obj_ref_uv(packed2)
          ni0 = obj_ref_normal(packed0)
          ni1 = obj_ref_normal(packed1)
          ni2 = obj_ref_normal(packed2)
          v0 = vertices[vi0]
          v1 = vertices[vi1]
          v2 = vertices[vi2]
          has_uv = ui0 >= 0 && ui1 >= 0 && ui2 >= 0
          has_normals = ni0 >= 0 && ni1 >= 0 && ni2 >= 0
          uv0 = Vec3.new(0.0, 0.0, 0.0)
          uv1 = Vec3.new(0.0, 0.0, 0.0)
          uv2 = Vec3.new(0.0, 0.0, 0.0)
          if has_uv
            uv0 = uvs[ui0]
            uv1 = uvs[ui1]
            uv2 = uvs[ui2]
          end
          n0 = Vec3.new(0.0, 0.0, 0.0)
          n1 = Vec3.new(0.0, 0.0, 0.0)
          n2 = Vec3.new(0.0, 0.0, 0.0)
          if has_normals
            n0 = normals[ni0]
            n1 = normals[ni1]
            n2 = normals[ni2]
          end
          scene.add_triangle(Triangle.new(
            v0.x, v0.y, v0.z, v1.x, v1.y, v1.z, v2.x, v2.y, v2.z, current_material,
            n0.x, n0.y, n0.z, n1.x, n1.y, n1.z, n2.x, n2.y, n2.z,
            uv0.x, uv0.y, uv1.x, uv1.y, uv2.x, uv2.y,
            has_normals, has_uv
          ))
          packed1 = packed2
          i += 1
        end
      elsif cmd == "g" || cmd == "o" || cmd == "s"
        # Group, object, and smoothing declarations are accepted for compatibility.
      else
        scene.add_warning("unknown_obj_command:#{obj_path}:#{line_no}:#{cmd}")
      end
    end
  end

  def transform_point(x, y, z, sx, sy, sz, rx, ry, rz, tx, ty, tz)
    p = Vec3.new(x * sx, y * sy, z * sz)
    p = rotate_x(p, rx)
    p = rotate_y(p, ry)
    p = rotate_z(p, rz)
    Vec3.new(p.x + tx, p.y + ty, p.z + tz)
  end

  def transform_normal(x, y, z, rx, ry, rz)
    n = Vec3.new(x, y, z)
    n = rotate_x(n, rx)
    n = rotate_y(n, ry)
    n = rotate_z(n, rz)
    n.normalize
  end

  def rotate_x(v, degrees)
    radians = degrees * Math::PI / 180.0
    c = Math.cos(radians)
    s = Math.sin(radians)
    Vec3.new(v.x, v.y * c - v.z * s, v.y * s + v.z * c)
  end

  def rotate_y(v, degrees)
    radians = degrees * Math::PI / 180.0
    c = Math.cos(radians)
    s = Math.sin(radians)
    Vec3.new(v.x * c + v.z * s, v.y, -v.x * s + v.z * c)
  end

  def rotate_z(v, degrees)
    radians = degrees * Math::PI / 180.0
    c = Math.cos(radians)
    s = Math.sin(radians)
    Vec3.new(v.x * c - v.y * s, v.x * s + v.y * c, v.z)
  end

  def parse_obj_ref(path, line_no, token, vertex_count, uv_count, normal_count)
    fields = token.split("/")
    vertex = parse_obj_index(path, line_no, fields[0], vertex_count)
    uv = -1
    normal = -1
    uv = parse_obj_index(path, line_no, fields[1], uv_count) if fields.length > 1 && !fields[1].empty?
    normal = parse_obj_index(path, line_no, fields[2], normal_count) if fields.length > 2 && !fields[2].empty?
    vertex * OBJ_REF_STRIDE2 + (uv + 1) * OBJ_REF_STRIDE + (normal + 1)
  end

  def obj_ref_vertex(packed)
    packed / OBJ_REF_STRIDE2
  end

  def obj_ref_uv(packed)
    rem = packed - obj_ref_vertex(packed) * OBJ_REF_STRIDE2
    rem / OBJ_REF_STRIDE - 1
  end

  def obj_ref_normal(packed)
    rem = packed - obj_ref_vertex(packed) * OBJ_REF_STRIDE2
    uv_part = rem / OBJ_REF_STRIDE
    rem - uv_part * OBJ_REF_STRIDE - 1
  end

  def parse_obj_index(path, line_no, token, value_count)
    idx = parse_int(path, line_no, token)
    if idx < 0
      idx = value_count + idx + 1
    end
    idx -= 1
    if idx < 0 || idx >= value_count
      scene_error("#{path}:#{line_no}: face index out of range: #{token}")
    end
    idx
  end

  def parse_mtl_file(scene, mtl_path, source_path, source_line)
    unless File.exist?(mtl_path)
      file_error("mtl file not found: #{mtl_path} referenced from #{source_path}:#{source_line}")
    end
    scene.add_dependency("mtl", mtl_path)

    text = File.read(mtl_path)
    current = ""
    kd = Vec3.new(0.8, 0.8, 0.8)
    ke = Vec3.new(0.0, 0.0, 0.0)
    ks = Vec3.new(0.0, 0.0, 0.0)
    ns = 0.0
    ni = 1.5
    alpha = 1.0
    illum = 2
    map_kd = ""
    map_d = ""
    map_bump = ""
    line_no = 0

    text.to_s.each_line do |raw_line|
      line_no += 1
      line = strip_inline_comment(raw_line.to_s).strip
      next if line.empty?

      parts = tokenize_line(line)
      cmd = parts[0]
      if cmd == "newmtl"
        add_current_mtl_material(scene, current, kd, ke, ks, ns, ni, alpha, illum, map_kd, map_d, map_bump, mtl_path, line_no)
        current = parts.length > 1 ? parts[1] : ""
        kd = Vec3.new(0.8, 0.8, 0.8)
        ke = Vec3.new(0.0, 0.0, 0.0)
        ks = Vec3.new(0.0, 0.0, 0.0)
        ns = 0.0
        ni = 1.5
        alpha = 1.0
        illum = 2
        map_kd = ""
        map_d = ""
        map_bump = ""
      elsif cmd == "Ka" && parts.length >= 4
        # Ambient color is accepted for MTL compatibility; direct lighting uses Kd/Ke.
      elsif cmd == "Kd" && parts.length >= 4
        kd = Vec3.new(parse_float(mtl_path, line_no, parts[1]), parse_float(mtl_path, line_no, parts[2]), parse_float(mtl_path, line_no, parts[3]))
      elsif cmd == "Ke" && parts.length >= 4
        ke = Vec3.new(parse_float(mtl_path, line_no, parts[1]), parse_float(mtl_path, line_no, parts[2]), parse_float(mtl_path, line_no, parts[3]))
      elsif cmd == "Ks" && parts.length >= 4
        ks = Vec3.new(parse_float(mtl_path, line_no, parts[1]), parse_float(mtl_path, line_no, parts[2]), parse_float(mtl_path, line_no, parts[3]))
      elsif cmd == "Ns" && parts.length >= 2
        ns = parse_float(mtl_path, line_no, parts[1])
      elsif cmd == "Ni" && parts.length >= 2
        ni = parse_float(mtl_path, line_no, parts[1])
      elsif cmd == "d" && parts.length >= 2
        alpha = parse_float(mtl_path, line_no, parts[1])
      elsif cmd == "Tr" && parts.length >= 2
        alpha = 1.0 - parse_float(mtl_path, line_no, parts[1])
      elsif cmd == "illum" && parts.length >= 2
        illum = parse_int(mtl_path, line_no, parts[1])
      elsif cmd == "Tf" && parts.length >= 4
        # Transmission filter is accepted; glass is approximated through Ni/alpha/illum.
      elsif cmd == "map_Kd" && parts.length >= 2
        map_kd = resolve_path(mtl_path, parts[1])
      elsif cmd == "map_d" && parts.length >= 2
        map_d = resolve_path(mtl_path, parts[1])
      elsif (cmd == "map_Bump" || cmd == "map_bump" || cmd == "bump") && parts.length >= 2
        map_bump = resolve_path(mtl_path, parts[parts.length - 1])
      else
        scene.add_warning("unknown_mtl_command:#{mtl_path}:#{line_no}:#{cmd}")
      end
    end

    add_current_mtl_material(scene, current, kd, ke, ks, ns, ni, alpha, illum, map_kd, map_d, map_bump, mtl_path, line_no)
  end

  def add_current_mtl_material(scene, name, kd, ke, ks, ns, ni, alpha, illum, map_kd, map_d, map_bump, path, line_no)
    return if name.empty?
    return if scene.has_material?(name)

    emission = ke.max_component
    specular = ks.max_component
    kind = Material::KIND_LAMBERT
    if emission > 0.0
      kind = Material::KIND_EMISSIVE
    elsif alpha < 0.999 || illum == 4 || illum == 6 || illum == 7 || illum == 9
      kind = Material::KIND_GLASS
    elsif ns >= 200.0
      kind = Material::KIND_METAL
    elsif specular >= 0.75
      kind = Material::KIND_MIRROR
    end

    roughness = 1.0 - ns / 1000.0
    roughness = 0.0 if roughness < 0.0
    roughness = 1.0 if roughness > 1.0
    reflectivity = specular
    reflectivity = 1.0 - roughness if reflectivity <= 0.0
    reflectivity = 0.0 if kind == Material::KIND_LAMBERT

    scene.add_material(name, kd.x, kd.y, kd.z, kind, roughness, reflectivity, ni, emission, alpha)
    if !map_kd.empty?
      texture_name = name + "_map_Kd"
      add_ppm_texture(scene, texture_name, map_kd, 1.0, path, line_no, "bilinear", "repeat")
      scene.set_material_texture(name, texture_name)
    end
    if !map_d.empty?
      texture_name = name + "_map_d"
      add_ppm_texture(scene, texture_name, map_d, 1.0, path, line_no, "bilinear", "repeat")
      scene.set_material_alpha_texture(name, texture_name, 0.5)
    end
    if !map_bump.empty?
      texture_name = name + "_map_Bump"
      add_ppm_texture(scene, texture_name, map_bump, 1.0, path, line_no, "bilinear", "repeat")
      scene.set_material_normal_texture(name, texture_name, 1.0)
    end
  end

  def add_ppm_texture(scene, name, texture_path, scale, source_path, source_line, filter = "bilinear", wrap = "repeat")
    return true if scene.texture_index(name) >= 0
    unless File.exist?(texture_path)
      file_error("texture file not found: #{texture_path} referenced from #{source_path}:#{source_line}")
    end
    scene.add_dependency("texture", texture_path)

    image = PPMReader.read(texture_path)
    texture = Texture.new(name, Texture::KIND_PPM)
    texture.configure_ppm(image.width, image.height, scale, filter, wrap)
    i = 0
    while i < image.pixels.length
      texture.add_pixel_value(image.pixels[i])
      i += 1
    end

    scene.add_texture(texture)
    true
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
    scene_error("#{path}:#{line_no}: #{cmd} requires #{expected} arguments")
  end

  def expect_args_range!(cmd, path, line_no, arg_count, min_expected, max_expected)
    return if arg_count >= min_expected && arg_count <= max_expected
    scene_error("#{path}:#{line_no}: #{cmd} requires #{min_expected}..#{max_expected} arguments")
  end

  def default_reflectivity(kind, roughness)
    if kind == Material::KIND_MIRROR || kind == Material::KIND_METAL
      value = 1.0 - roughness
      value = 0.0 if value < 0.0
      value = 1.0 if value > 1.0
      return value
    end
    return 0.05 if kind == Material::KIND_GLASS
    0.0
  end

  def default_ior(kind)
    return 1.5 if kind == Material::KIND_GLASS
    1.0
  end

  def default_emission(kind)
    return 1.0 if kind == Material::KIND_EMISSIVE
    0.0
  end

  def parse_float(path, line_no, token)
    str = token.to_s
    begin
      value = Float(str)
    rescue StandardError
      scene_error("#{path}:#{line_no}: invalid number: #{token}")
    end
    value
  end

  def parse_int(path, line_no, token)
    str = token.to_s
    begin
      value = Integer(str)
    rescue StandardError
      scene_error("#{path}:#{line_no}: invalid integer: #{token}")
    end
    value
  end

  def scene_error(message)
    raise "SCENE: #{message}"
  end

  def file_error(message)
    raise "FILE: #{message}"
  end
end
