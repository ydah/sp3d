class SceneValidationError < StandardError
end

class SceneValidator
  DEFAULT_MAX_WIDTH = 8192
  DEFAULT_MAX_HEIGHT = 8192
  DEFAULT_MAX_SAMPLES = 1024
  DEFAULT_MAX_SPHERES = 100_000
  DEFAULT_MAX_PLANES = 100_000
  DEFAULT_MAX_TRIANGLES = 1_000_000
  DEFAULT_MAX_LIGHTS = 1_024
  DEFAULT_MAX_DEPTH = 8

  def validate_for_render(scene, width, height, samples, max_depth, shadow_samples, exposure, gamma, adaptive_threshold)
    @errors = ""

    validate_runtime_limits(
      width,
      height,
      samples,
      max_depth,
      shadow_samples,
      exposure,
      gamma,
      adaptive_threshold,
      DEFAULT_MAX_WIDTH,
      DEFAULT_MAX_HEIGHT,
      DEFAULT_MAX_SAMPLES,
      DEFAULT_MAX_DEPTH
    )
    validate_camera(scene)
    validate_materials(scene)
    validate_geometry(scene, DEFAULT_MAX_SPHERES, DEFAULT_MAX_PLANES, DEFAULT_MAX_TRIANGLES)
    validate_lights(scene, DEFAULT_MAX_LIGHTS)
    validate_object_dependency(scene)
    validate_strict_scene(scene, false)

    if !@errors.empty?
      raise "SCENE: #{@errors}"
    end

    true
  end

  def validate_scene(scene, strict_scene)
    @errors = ""

    validate_camera(scene)
    validate_materials(scene)
    validate_geometry(scene, DEFAULT_MAX_SPHERES, DEFAULT_MAX_PLANES, DEFAULT_MAX_TRIANGLES)
    validate_lights(scene, DEFAULT_MAX_LIGHTS)
    validate_object_dependency(scene)
    validate_strict_scene(scene, strict_scene)

    if !@errors.empty?
      raise "SCENE: #{@errors}"
    end

    true
  end

  def validate(scene, options = {})
    @errors = ""

    width = options[:width]
    height = options[:height]
    samples = options[:samples]
    max_depth = options[:max_depth]
    shadow_samples = options[:shadow_samples]
    exposure = options[:exposure]
    gamma = options[:gamma]
    adaptive_threshold = options[:adaptive_threshold]
    strict_scene = options[:strict_scene]

    max_width = options.key?(:max_width) ? options[:max_width] : DEFAULT_MAX_WIDTH
    max_height = options.key?(:max_height) ? options[:max_height] : DEFAULT_MAX_HEIGHT
    max_samples = options.key?(:max_samples) ? options[:max_samples] : DEFAULT_MAX_SAMPLES
    max_spheres = options.key?(:max_spheres) ? options[:max_spheres] : DEFAULT_MAX_SPHERES
    max_planes = options.key?(:max_planes) ? options[:max_planes] : DEFAULT_MAX_PLANES
    max_triangles = options.key?(:max_triangles) ? options[:max_triangles] : DEFAULT_MAX_TRIANGLES
    max_lights = options.key?(:max_lights) ? options[:max_lights] : DEFAULT_MAX_LIGHTS
    allowed_max_depth = options.key?(:allowed_max_depth) ? options[:allowed_max_depth] : DEFAULT_MAX_DEPTH

    validate_runtime_limits(width, height, samples, max_depth, shadow_samples, exposure, gamma, adaptive_threshold, max_width, max_height, max_samples, allowed_max_depth)
    validate_camera(scene)
    validate_materials(scene)
    validate_geometry(scene, max_spheres, max_planes, max_triangles)
    validate_lights(scene, max_lights)
    validate_object_dependency(scene)
    validate_strict_scene(scene, strict_scene)

    if !@errors.empty?
      raise "SCENE: #{@errors}"
    end

    true
  end

  private

  def add_error(message)
    if @errors.empty?
      @errors = message
    else
      @errors = @errors + "\n" + message
    end
  end

  def validate_runtime_limits(width, height, samples, max_depth, shadow_samples, exposure, gamma, adaptive_threshold, max_width, max_height, max_samples, allowed_max_depth)
    add_error("width exceeds limit: #{width} > #{max_width}") if width && width > max_width
    add_error("width must be greater than 0") if width && width <= 0
    add_error("height exceeds limit: #{height} > #{max_height}") if height && height > max_height
    add_error("height must be greater than 0") if height && height <= 0
    add_error("samples exceeds limit: #{samples} > #{max_samples}") if samples && samples > max_samples
    add_error("samples must be greater than 0") if samples && samples <= 0
    add_error("max_depth exceeds limit: #{max_depth} > #{allowed_max_depth}") if max_depth && max_depth > allowed_max_depth
    add_error("max_depth must be greater than 0") if max_depth && max_depth <= 0
    add_error("shadow_samples exceeds limit: #{shadow_samples} > 64") if shadow_samples && shadow_samples > 64
    add_error("shadow_samples must be greater than 0") if shadow_samples && shadow_samples <= 0
    add_error("exposure must be >= 0") if exposure && exposure < 0.0
    add_error("gamma must be greater than 0") if gamma && gamma <= 0.0
    add_error("adaptive_threshold must be >= 0") if adaptive_threshold && adaptive_threshold < 0.0
  end

  def validate_materials(scene)
    if scene.material_count == 0
      add_error("at least one material is required")
      return
    end

    i = 0
    while i < scene.material_count
      name = scene.material_name(i)
      r = scene.material_r(i)
      g = scene.material_g(i)
      b = scene.material_b(i)
      kind = scene.material_kind(i)
      roughness = scene.material_roughness(i)
      reflectivity = scene.material_reflectivity(i)
      ior = scene.material_ior(i)
      emission = scene.material_emission(i)
      texture_index = scene.material_texture_index(i)
      alpha = scene.material_alpha(i)
      alpha_texture_index = scene.material_alpha_texture_index(i)
      normal_texture_index = scene.material_normal_texture_index(i)

      if !finite_number?(r) || !finite_number?(g) || !finite_number?(b)
        add_error("material #{name} has invalid color values")
      end
      unless valid_color_component?(r) && valid_color_component?(g) && valid_color_component?(b)
        add_error("material #{name} color must be in 0.0..1.0")
      end
      if kind != Material::KIND_LAMBERT &&
          kind != Material::KIND_MIRROR &&
          kind != Material::KIND_METAL &&
          kind != Material::KIND_GLASS &&
          kind != Material::KIND_EMISSIVE
        add_error("unsupported material kind: #{kind}")
      end
      if roughness < 0.0
        add_error("material #{name} roughness must be >= 0")
      end
      if roughness > 1.0
        add_error("material #{name} roughness must be <= 1")
      end
      if reflectivity < 0.0
        add_error("material #{name} reflectivity must be >= 0")
      end
      if reflectivity > 1.0
        add_error("material #{name} reflectivity must be <= 1")
      end
      if ior <= 0.0
        add_error("material #{name} ior must be greater than 0")
      end
      if emission < 0.0
        add_error("material #{name} emission must be >= 0")
      end
      if alpha < 0.0 || alpha > 1.0
        add_error("material #{name} alpha must be in 0.0..1.0")
      end
      if texture_index >= scene.texture_count
        add_error("material #{name} texture index out of range: #{texture_index}")
      end
      if alpha_texture_index >= scene.texture_count
        add_error("material #{name} alpha texture index out of range: #{alpha_texture_index}")
      end
      if normal_texture_index >= scene.texture_count
        add_error("material #{name} normal texture index out of range: #{normal_texture_index}")
      end
      i += 1
    end
    if scene.environment_texture_index >= scene.texture_count
      add_error("environment texture index out of range: #{scene.environment_texture_index}")
    end
  end

  def validate_camera(scene)
    if scene.camera.nil?
      add_error("camera is missing")
      return
    end

    camera = scene.camera
    add_error("camera origin has invalid values") unless valid_vec3?(camera.origin)
    add_error("camera target has invalid values") unless valid_vec3?(camera.target)
    add_error("camera fov is invalid") unless finite_number?(camera.fov_deg)
    add_error("camera fov must be greater than 0") if camera.fov_deg <= 0.0
    add_error("camera fov must be less than 180") if camera.fov_deg >= 180.0
    add_error("camera aperture must be >= 0") if camera.aperture < 0.0
    add_error("camera focus_distance must be greater than 0") if camera.focus_distance <= 0.0

    delta = camera.target.sub(camera.origin)
    add_error("camera origin and target must differ") if delta.length2 <= 0.0
  end

  def validate_geometry(scene, max_spheres, max_planes, max_triangles)
    add_error("background values must be between 0.0 and 1.0") unless valid_color?(scene.background)
    if scene.sky_enabled
      add_error("sky top values must be between 0.0 and 1.0") unless valid_color?(scene.sky_top)
      add_error("sky bottom values must be between 0.0 and 1.0") unless valid_color?(scene.sky_bottom)
    end
    add_error("objects are required (sphere/plane/triangle)") if scene.spheres.empty? && scene.planes.empty? && scene.triangles.empty?

    add_error("sphere count exceeds max_spheres: #{scene.spheres.length} > #{max_spheres}") if scene.spheres.length > max_spheres
    add_error("plane count exceeds max_planes: #{scene.planes.length} > #{max_planes}") if scene.planes.length > max_planes
    add_error("triangle count exceeds max_triangles: #{scene.triangles.length} > #{max_triangles}") if scene.triangles.length > max_triangles

    i = 0
    while i < scene.spheres.length
      sphere = scene.spheres[i]
      add_error("sphere radius must be greater than 0") if sphere.radius <= 0.0
      i += 1
    end

    i = 0
    while i < scene.planes.length
      plane = scene.planes[i]
      add_error("plane normal is zero vector") if plane.normal.length2 <= 0.0
      i += 1
    end

    i = 0
    while i < scene.triangles.length
      triangle = scene.triangles[i]
      add_error("triangle area is zero") if triangle.normal.length2 <= 0.0
      i += 1
    end
  end

  def validate_lights(scene, max_lights)
    total_lights = scene.point_lights.length + scene.directional_lights.length + scene.area_lights.length
    add_error("light count exceeds max_lights: #{total_lights} > #{max_lights}") if total_lights > max_lights

    i = 0
    while i < scene.point_lights.length
      light = scene.point_lights[i]
      add_error("point light #{i} color invalid") unless valid_color?(light.color)
      add_error("point light #{i} power is invalid") unless finite_number?(light.power)
      add_error("point light #{i} power must be >= 0") if light.power < 0.0
      add_error("point light #{i} radius must be >= 0") if light.radius < 0.0
      i += 1
    end

    i = 0
    while i < scene.directional_lights.length
      light = scene.directional_lights[i]
      add_error("directional light #{i} color invalid") unless valid_color?(light.color)
      add_error("directional light #{i} power is invalid") unless finite_number?(light.power)
      add_error("directional light #{i} power must be >= 0") if light.power < 0.0
      add_error("directional light #{i} direction is zero vector") if light.direction.length2 <= 0.0
      i += 1
    end

    i = 0
    while i < scene.area_lights.length
      light = scene.area_lights[i]
      add_error("area light #{i} color invalid") unless valid_color?(light.color)
      add_error("area light #{i} power is invalid") unless finite_number?(light.power)
      add_error("area light #{i} power must be >= 0") if light.power < 0.0
      add_error("area light #{i} u_vec is zero vector") if light.u_vec.length2 <= 0.0
      add_error("area light #{i} v_vec is zero vector") if light.v_vec.length2 <= 0.0
      i += 1
    end
  end

  def validate_object_dependency(scene)
    i = 0
    while i < scene.spheres.length
      sphere = scene.spheres[i]
      add_error("sphere material index out of range: #{sphere.material_index}") unless material_in_range?(scene, sphere.material_index)
      i += 1
    end

    i = 0
    while i < scene.planes.length
      plane = scene.planes[i]
      add_error("plane material index out of range: #{plane.material_index}") unless material_in_range?(scene, plane.material_index)
      i += 1
    end

    i = 0
    while i < scene.triangles.length
      triangle = scene.triangles[i]
      add_error("triangle material index out of range: #{triangle.material_index}") unless material_in_range?(scene, triangle.material_index)
      i += 1
    end
  end

  def validate_strict_scene(scene, strict_scene)
    return if !strict_scene
    add_error("unsupported format_version: #{scene.format_version}") if scene.format_version != 1
    i = 0
    while i < scene.material_count
      add_error("unused material: #{scene.material_name(i)}") if !scene.material_used?(i)
      i += 1
    end
    i = 0
    while i < scene.texture_count
      add_error("unused texture: #{scene.texture_name(i)}") if !scene.texture_used?(i)
      i += 1
    end
    i = 0
    while i < scene.warning_count
      add_error("scene warning: #{scene.warning(i)}")
      i += 1
    end
  end

  def valid_color?(color)
    valid_color_component?(color.x) && valid_color_component?(color.y) && valid_color_component?(color.z)
  end

  def valid_vec3?(vec)
    finite_number?(vec.x) && finite_number?(vec.y) && finite_number?(vec.z)
  end

  def valid_color_component?(value)
    value >= 0.0 && value <= 1.0
  end

  def finite_number?(value)
    limit = 1.0e99
    return false unless value == value
    return false if value > limit
    return false if value < -limit
    true
  end

  def material_in_range?(scene, index)
    index >= 0 && index < scene.material_count
  end
end
