class Scene
  attr_accessor :camera, :background
  attr_reader :spheres, :planes, :triangles, :point_lights, :directional_lights, :area_lights
  attr_reader :sky_enabled, :sky_top, :sky_bottom
  attr_reader :triangle_bvh, :sphere_bvh
  attr_reader :format_version

  def initialize
    @camera = nil
    @material_names = []
    @material_r = []
    @material_g = []
    @material_b = []
    @material_kinds = []
    @material_roughnesses = []
    @material_reflectivities = []
    @material_iors = []
    @material_emissions = []
    @material_alphas = []
    @material_texture_indices = []
    @material_alpha_texture_indices = []
    @material_alpha_cutoffs = []
    @material_normal_texture_indices = []
    @material_bump_strengths = []
    @material_index_by_name = {}
    @textures = []
    @texture_index_by_name = {}
    @environment_texture_index = -1
    @dependency_kinds = []
    @dependency_paths = []
    @warnings = []
    @spheres = []
    @planes = []
    @triangles = []
    @point_lights = []
    @directional_lights = []
    @area_lights = []
    @background = Vec3.new(0.0, 0.0, 0.0)
    @sky_enabled = false
    @sky_top = Vec3.new(0.0, 0.0, 0.0)
    @sky_bottom = Vec3.new(0.0, 0.0, 0.0)
    @triangle_bvh = TriangleBvh.new
    @sphere_bvh = SphereBvh.new
    @format_version = 1
  end

  def add_material(name, r, g, b, kind, roughness, reflectivity = 0.0, ior = 1.5, emission = 0.0, alpha = 1.0)
    if @material_index_by_name.key?(name)
      raise "duplicate material: #{name}"
    end
    @material_index_by_name[name] = material_count
    @material_names << name
    @material_r << r.to_f
    @material_g << g.to_f
    @material_b << b.to_f
    @material_kinds << kind.to_i
    @material_roughnesses << roughness.to_f
    @material_reflectivities << reflectivity.to_f
    @material_iors << ior.to_f
    @material_emissions << emission.to_f
    @material_alphas << alpha.to_f
    @material_texture_indices << -1
    @material_alpha_texture_indices << -1
    @material_alpha_cutoffs << 0.5
    @material_normal_texture_indices << -1
    @material_bump_strengths << 0.0
  end

  def has_material?(name)
    @material_index_by_name.key?(name)
  end

  def material_index(name)
    idx = @material_index_by_name[name]
    return idx if !idx.nil?
    -1
  end

  def material_name(index)
    @material_names[index]
  end

  def material_r(index)
    @material_r[index]
  end

  def material_g(index)
    @material_g[index]
  end

  def material_b(index)
    @material_b[index]
  end

  def material_kind(index)
    @material_kinds[index]
  end

  def material_roughness(index)
    @material_roughnesses[index]
  end

  def material_reflectivity(index)
    @material_reflectivities[index]
  end

  def material_ior(index)
    @material_iors[index]
  end

  def material_emission(index)
    @material_emissions[index]
  end

  def material_alpha(index)
    @material_alphas[index]
  end

  def material_texture_index(index)
    @material_texture_indices[index]
  end

  def material_alpha_texture_index(index)
    @material_alpha_texture_indices[index]
  end

  def material_alpha_cutoff(index)
    @material_alpha_cutoffs[index]
  end

  def material_normal_texture_index(index)
    @material_normal_texture_indices[index]
  end

  def material_bump_strength(index)
    @material_bump_strengths[index]
  end

  def material_color(index)
    Vec3.new(material_r(index), material_g(index), material_b(index))
  end

  def material_properties(index)
    MaterialProperties.new(
      material_name(index),
      material_color(index),
      material_kind(index),
      material_roughness(index),
      material_reflectivity(index),
      material_ior(index),
      material_emission(index),
      material_alpha(index),
      material_texture_index(index),
      material_alpha_texture_index(index),
      material_alpha_cutoff(index),
      material_normal_texture_index(index),
      material_bump_strength(index)
    )
  end

  def material_count
    @material_names.length
  end

  def materials
    @material_names
  end

  def set_format_version(version)
    @format_version = version.to_i
  end

  def add_dependency(kind, path)
    @dependency_kinds << kind.to_s
    @dependency_paths << path.to_s
  end

  def dependency_count
    @dependency_paths.length
  end

  def dependency_kind(index)
    @dependency_kinds[index]
  end

  def dependency_path(index)
    @dependency_paths[index]
  end

  def add_warning(message)
    @warnings << message.to_s
  end

  def warning_count
    @warnings.length
  end

  def warning(index)
    @warnings[index]
  end

  def texture_name(index)
    @textures[index].name
  end

  def texture_properties(index)
    @textures[index]
  end

  def material_used?(index)
    i = 0
    while i < @spheres.length
      return true if @spheres[i].material_index == index
      i += 1
    end
    i = 0
    while i < @planes.length
      return true if @planes[i].material_index == index
      i += 1
    end
    i = 0
    while i < @triangles.length
      return true if @triangles[i].material_index == index
      i += 1
    end
    false
  end

  def texture_used?(index)
    i = 0
    while i < @material_texture_indices.length
      return true if @material_texture_indices[i] == index
      return true if @material_alpha_texture_indices[i] == index
      return true if @material_normal_texture_indices[i] == index
      i += 1
    end
    return true if @environment_texture_index == index
    false
  end

  def add_texture(texture)
    if @texture_index_by_name.key?(texture.name)
      raise "duplicate texture: #{texture.name}"
    end
    @texture_index_by_name[texture.name] = @textures.length
    @textures << texture
  end

  def texture_index(name)
    idx = @texture_index_by_name[name]
    return idx if !idx.nil?
    -1
  end

  def texture(index)
    @textures[index]
  end

  def texture_count
    @textures.length
  end

  def set_material_texture(material_name, texture_name)
    material = material_index(material_name)
    raise "material not found: #{material_name}" if material < 0
    texture = texture_index(texture_name)
    raise "texture not found: #{texture_name}" if texture < 0
    @material_texture_indices[material] = texture
  end

  def set_material_alpha(material_name, alpha)
    material = material_index(material_name)
    raise "material not found: #{material_name}" if material < 0
    @material_alphas[material] = alpha.to_f
  end

  def set_material_alpha_texture(material_name, texture_name, cutoff)
    material = material_index(material_name)
    raise "material not found: #{material_name}" if material < 0
    texture = texture_index(texture_name)
    raise "texture not found: #{texture_name}" if texture < 0
    @material_alpha_texture_indices[material] = texture
    @material_alpha_cutoffs[material] = cutoff.to_f
  end

  def set_material_normal_texture(material_name, texture_name, strength)
    material = material_index(material_name)
    raise "material not found: #{material_name}" if material < 0
    texture = texture_index(texture_name)
    raise "texture not found: #{texture_name}" if texture < 0
    @material_normal_texture_indices[material] = texture
    @material_bump_strengths[material] = strength.to_f
  end

  def set_environment_texture(texture_name)
    texture = texture_index(texture_name)
    raise "texture not found: #{texture_name}" if texture < 0
    @environment_texture_index = texture
  end

  def environment_texture_index
    @environment_texture_index
  end

  def add_sphere(sphere)
    @spheres << sphere
  end

  def add_plane(plane)
    @planes << plane
  end

  def add_triangle(triangle)
    @triangles << triangle
  end

  def add_point_light(light)
    @point_lights << light
  end

  def add_directional_light(light)
    @directional_lights << light
  end

  def add_area_light(light)
    @area_lights << light
  end

  def set_sky(top, bottom)
    @sky_enabled = true
    @sky_top = top
    @sky_bottom = bottom
  end

  def max_objects
    @spheres.length + @planes.length + @triangles.length
  end

  def build_acceleration(accel = "auto")
    @triangle_bvh = TriangleBvh.new
    @sphere_bvh = SphereBvh.new
    accel_value = accel.to_s
    if accel_value == "auto" && defined?(Main)
      accel_value = Main.effective_accel(accel_value)
    elsif accel_value == "auto"
      accel_value = defined?(Sp3d) && Sp3d::BUILD_INFO.to_s.include?("runtime=spinel") ? "none" : "bvh"
    end
    return if accel_value != "bvh"
    @triangle_bvh.build(@triangles)
    @sphere_bvh.build(@spheres)
  end
end
