class RayRenderer
  AMBIENT = 0.12
  EPSILON = 1e-6
  NO_HIT_T = 1.0e100
  RAY_BIAS = 1e-4

  def initialize(
    scene, width, height, samples, max_depth, mode, _stats_enabled = false,
    shadow_samples = 1, exposure = 1.0, gamma = 2.2, tone_map = "linear",
    seed = 1_234_567_890, adaptive_threshold = 0.0, progress = false,
    sampler = "random", diffuse_bounces = 0, tile_size = 0, tile_x = 0, tile_y = 0
  )
    @scene = scene
    @width = width.to_i
    @width = 800 if @width <= 0
    @height = height.to_i
    @height = 600 if @height <= 0
    @output_width = @width
    @output_height = @height
    @tile_origin_x = 0
    @tile_origin_y = 0
    if tile_size.to_i > 0
      @tile_origin_x = tile_x.to_i * tile_size.to_i
      @tile_origin_y = tile_y.to_i * tile_size.to_i
      @output_width = tile_size.to_i
      @output_height = tile_size.to_i
      @output_width = @width - @tile_origin_x if @tile_origin_x + @output_width > @width
      @output_height = @height - @tile_origin_y if @tile_origin_y + @output_height > @height
    end
    @output_width = 1 if @output_width <= 0
    @output_height = 1 if @output_height <= 0
    @samples = samples.to_i
    @samples = 1 if @samples <= 0
    @max_depth = max_depth.to_i
    if @max_depth < 1
      @max_depth = 1
    end
    @mode = mode
    @shadow_samples = shadow_samples.to_i
    @shadow_samples = 1 if @shadow_samples < 1
    @exposure = exposure.to_f
    @gamma = gamma.to_f
    @gamma = 2.2 if @gamma <= 0.0
    @tone_map = tone_map.to_s
    @adaptive_threshold = adaptive_threshold.to_f
    @adaptive_threshold = 0.0 if @adaptive_threshold < 0.0
    @progress = progress
    @sampler = sampler.to_s
    @sampler = "random" if @sampler.empty?
    @diffuse_bounces = diffuse_bounces.to_i
    @diffuse_bounces = 0 if @diffuse_bounces < 0
    @stats = RenderStats.new
    @rng_state = seed.to_i
    @rng_state = 1_234_567_890 if @rng_state == 0
    @camera = scene.camera
    @refract_ok = false
    @color_pipeline = RenderColorPipeline.new(@exposure, @gamma, @tone_map)
  end

  attr_reader :stats

  def render
    @stats.start
    if @mode != "ray"
      raise "unsupported render mode: #{@mode}"
    end

    buffer = ImageBuffer.new(@output_width, @output_height)
    y = 0
    while y < @output_height
      x = 0
      while x < @output_width
        color = Vec3.new(0.0, 0.0, 0.0)
        sample_count = 0
        min_lum = NO_HIT_T
        max_lum = -NO_HIT_T
        s = 0
        while s < @samples
          u = sample_offset_u(s)
          v = sample_offset_v(s)

          lens_u = 0.5
          lens_v = 0.5
          if @camera.aperture > 0.0
            lens_u = next_random
            lens_v = next_random
          end

          full_x = @tile_origin_x + x
          full_y = @tile_origin_y + y
          ray = @camera.generate_ray_sample(full_x + u, full_y + v, @width, @height, lens_u, lens_v)
          sample_color = trace_ray(ray, 0)
          @stats.record_sample
          color = color.add(sample_color)
          lum = sample_color.luminance
          min_lum = lum if lum < min_lum
          max_lum = lum if lum > max_lum
          sample_count += 1
          break if should_stop_adaptive?(sample_count, min_lum, max_lum)
          s += 1
        end

        sample_count = 1 if sample_count <= 0
        color = color.mul_scalar(1.0 / sample_count.to_f)
        color = finish_color(color)
        buffer.set_pixel(x, y, color.clamp01)
        @stats.record_pixel
        x += 1
      end
      report_progress(y + 1)
      y += 1
    end

    @stats.finish
    return buffer
  end

  private

  def should_stop_adaptive?(sample_count, min_lum, max_lum)
    return false if @adaptive_threshold <= 0.0
    return false if @samples <= 4
    return false if sample_count < 4
    (max_lum - min_lum) <= @adaptive_threshold
  end

  def trace_ray(ray, depth)
    @stats.record_ray(depth)
    @trace_hit_t = NO_HIT_T
    @trace_hit_pos = Vec3.new(0.0, 0.0, 0.0)
    @trace_hit_normal = Vec3.new(0.0, 1.0, 0.0)
    @trace_hit_material_index = -1
    @trace_hit_u = 0.0
    @trace_hit_v = 0.0

    trace_spheres(ray)
    trace_planes(ray)
    trace_triangles(ray)

    return background_for(ray) if @trace_hit_material_index < 0
    if material_cutout?(@trace_hit_material_index, @trace_hit_u, @trace_hit_v)
      return background_for(ray) if depth + 1 >= @max_depth
      pass_origin = ray.point_at(@trace_hit_t + RAY_BIAS)
      return trace_ray(Ray.new(pass_origin, ray.dir), depth + 1)
    end

    @stats.record_hit
    return shade(@trace_hit_pos, @trace_hit_normal, @trace_hit_material_index, ray, depth, @trace_hit_u, @trace_hit_v)
  end

  def trace_spheres(ray)
    bvh = @scene.sphere_bvh
    if bvh.ready?
      trace_sphere_bvh(bvh, ray)
      return
    end

    objects = @scene.spheres
    i = 0
    last = objects.length
    while i < last
      obj = objects[i]
      @stats.record_intersection
      t = obj.intersect(ray)
      if t > 0.0
        if t < @trace_hit_t
          @trace_hit_t = t
          @trace_hit_pos = obj.last_hit_pos
          @trace_hit_normal = obj.last_hit_normal
          @trace_hit_material_index = obj.material_index
          @trace_hit_u = obj.last_hit_u
          @trace_hit_v = obj.last_hit_v
        end
      end
      i += 1
    end
  end

  def trace_sphere_bvh(bvh, ray)
    stack = []
    stack << 0
    while stack.length > 0
      node_index = stack.pop
      node = bvh.nodes[node_index]
      @stats.record_sphere_bvh_node_test
      next if !bvh.bounds_hit?(node, ray, @trace_hit_t)

      if node.leaf?
        @stats.record_sphere_bvh_leaf_test
        trace_sphere_bvh_leaf(bvh, node, ray)
      else
        push_ordered_children(stack, bvh, node, ray, @trace_hit_t)
      end
    end
  end

  def trace_sphere_bvh_leaf(bvh, node, ray)
    objects = bvh.objects
    i = node.first
    last = node.first + node.count
    while i < last
      obj = objects[i]
      @stats.record_intersection
      t = obj.intersect(ray)
      if t > 0.0
        if t < @trace_hit_t
          @trace_hit_t = t
          @trace_hit_pos = obj.last_hit_pos
          @trace_hit_normal = obj.last_hit_normal
          @trace_hit_material_index = obj.material_index
          @trace_hit_u = obj.last_hit_u
          @trace_hit_v = obj.last_hit_v
        end
      end
      i += 1
    end
  end

  def trace_planes(ray)
    objects = @scene.planes
    i = 0
    while i < objects.length
      obj = objects[i]
      @stats.record_intersection
      t = obj.intersect(ray)
      if t > 0.0
        if t < @trace_hit_t
          @trace_hit_t = t
          @trace_hit_pos = obj.last_hit_pos
          @trace_hit_normal = obj.last_hit_normal
          @trace_hit_material_index = obj.material_index
          @trace_hit_u = obj.last_hit_u
          @trace_hit_v = obj.last_hit_v
        end
      end
      i += 1
    end
  end

  def trace_triangles(ray)
    bvh = @scene.triangle_bvh
    if bvh.ready?
      trace_triangle_bvh(bvh, ray)
      return
    end

    objects = @scene.triangles
    i = 0
    last = objects.length
    while i < last
      obj = objects[i]
      @stats.record_intersection
      t = obj.intersect(ray)
      if t > 0.0
        if t < @trace_hit_t
          @trace_hit_t = t
          @trace_hit_pos = obj.last_hit_pos
          @trace_hit_normal = obj.last_hit_normal
          @trace_hit_material_index = obj.material_index
          @trace_hit_u = obj.last_hit_u
          @trace_hit_v = obj.last_hit_v
        end
      end
      i += 1
    end
  end

  def trace_triangle_bvh(bvh, ray)
    stack = []
    stack << 0
    while stack.length > 0
      node_index = stack.pop
      node = bvh.nodes[node_index]
      @stats.record_bvh_node_test
      next if !bvh.bounds_hit?(node, ray, @trace_hit_t)

      if node.leaf?
        @stats.record_bvh_leaf_test
        trace_triangle_bvh_leaf(bvh, node, ray)
      else
        push_ordered_children(stack, bvh, node, ray, @trace_hit_t)
      end
    end
  end

  def trace_triangle_bvh_leaf(bvh, node, ray)
    objects = bvh.objects
    i = node.first
    last = node.first + node.count
    while i < last
      obj = objects[i]
      @stats.record_intersection
      t = obj.intersect(ray)
      if t > 0.0
        if t < @trace_hit_t
          @trace_hit_t = t
          @trace_hit_pos = obj.last_hit_pos
          @trace_hit_normal = obj.last_hit_normal
          @trace_hit_material_index = obj.material_index
          @trace_hit_u = obj.last_hit_u
          @trace_hit_v = obj.last_hit_v
        end
      end
      i += 1
    end
  end

  def shade(pos, normal, material_index, ray, depth, hit_u, hit_v)
    material_kind = @scene.material_kind(material_index)
    material_color = material_surface_color(material_index, hit_u, hit_v)
    normal = material_shading_normal(material_index, normal, hit_u, hit_v)
    if material_kind == Material::KIND_EMISSIVE
      return material_color.mul_scalar(@scene.material_emission(material_index))
    end

    color = material_color.mul_scalar(AMBIENT)
    color = shade_point_lights(pos, normal, material_color, color)
    color = shade_area_lights(pos, normal, material_color, color)
    color = shade_directional_lights(pos, normal, material_color, color)

    if material_kind == Material::KIND_GLASS
      return shade_glass(pos, normal, material_color, color, ray, material_index, depth)
    end

    if material_kind == Material::KIND_MIRROR || material_kind == Material::KIND_METAL
      return shade_reflective(pos, normal, material_color, color, ray, material_index, depth)
    end

    if material_kind == Material::KIND_LAMBERT
      color = shade_diffuse_indirect(pos, normal, material_color, color, depth)
    end

    color
  end

  def shade_diffuse_indirect(pos, normal, material_color, color, depth)
    return color if @diffuse_bounces <= 0
    return color if depth + 1 >= @max_depth
    return color if depth >= @diffuse_bounces
    bounce_dir = hemisphere_direction(normal)
    bounce_origin = offset_origin(pos, normal, bounce_dir)
    bounced = trace_ray(Ray.new(bounce_origin, bounce_dir), depth + 1)
    color.add(bounced.mul_vec(material_color).mul_scalar(0.35))
  end

  def material_surface_color(material_index, hit_u, hit_v)
    base = @scene.material_color(material_index)
    texture_index = @scene.material_texture_index(material_index)
    return base if texture_index < 0
    texture_color = @scene.texture(texture_index).sample(hit_u, hit_v)
    base.mul_vec(texture_color)
  end

  def material_opacity(material_index, hit_u, hit_v)
    alpha = @scene.material_alpha(material_index)
    texture_index = @scene.material_alpha_texture_index(material_index)
    if texture_index >= 0
      alpha = alpha * @scene.texture(texture_index).sample(hit_u, hit_v).luminance
    end
    clamp01_scalar(alpha)
  end

  def material_cutout?(material_index, hit_u, hit_v)
    alpha = material_opacity(material_index, hit_u, hit_v)
    return true if alpha <= 0.001
    texture_index = @scene.material_alpha_texture_index(material_index)
    return false if texture_index < 0
    alpha < @scene.material_alpha_cutoff(material_index)
  end

  def shadow_occluder?(material_index, hit_u, hit_v)
    !material_cutout?(material_index, hit_u, hit_v)
  end

  def material_shading_normal(material_index, normal, hit_u, hit_v)
    texture_index = @scene.material_normal_texture_index(material_index)
    return normal if texture_index < 0
    strength = @scene.material_bump_strength(material_index)
    strength = 1.0 if strength <= 0.0
    texel = @scene.texture(texture_index).sample(hit_u, hit_v)
    nx = texel.x * 2.0 - 1.0
    ny = texel.y * 2.0 - 1.0
    nz = texel.z * 2.0 - 1.0
    tangent = Vec3.new(0.0, 0.0, 0.0)
    if normal.x > 0.5 || normal.x < -0.5
      tangent = Vec3.new(0.0, 1.0, 0.0).cross(normal).normalize
    else
      tangent = Vec3.new(1.0, 0.0, 0.0).cross(normal).normalize
    end
    bitangent = normal.cross(tangent).normalize
    perturbed = tangent.mul_scalar(nx * strength).add(bitangent.mul_scalar(ny * strength)).add(normal.mul_scalar(nz)).normalize
    return normal if perturbed.length2 <= 0.0
    perturbed
  end

  def shade_reflective(pos, normal, material_color, color, ray, material_index, depth)
    return color if depth + 1 >= @max_depth

    reflection_weight = clamp01_scalar(@scene.material_reflectivity(material_index))
    return color if reflection_weight <= 0.0

    roughness = @scene.material_roughness(material_index)
    reflect_dir = roughen_direction(reflect(ray.dir, normal).normalize, roughness)
    reflect_origin = offset_origin(pos, normal, reflect_dir)
    reflected = trace_ray(Ray.new(reflect_origin, reflect_dir), depth + 1)
    reflected = reflected.mul_vec(material_color)
    diffuse_weight = 1.0 - reflection_weight

    color.mul_scalar(diffuse_weight).add(reflected.mul_scalar(reflection_weight))
  end

  def shade_glass(pos, normal, material_color, color, ray, material_index, depth)
    return color if depth + 1 >= @max_depth

    ior = @scene.material_ior(material_index)
    reflect_dir = reflect(ray.dir, normal).normalize
    reflect_origin = offset_origin(pos, normal, reflect_dir)
    reflected = trace_ray(Ray.new(reflect_origin, reflect_dir), depth + 1)

    cosine = -ray.dir.dot(normal)
    cosine = -cosine if cosine < 0.0
    fresnel = fresnel_schlick(cosine, ior)
    base_reflect = clamp01_scalar(@scene.material_reflectivity(material_index))
    fresnel = fresnel + base_reflect * (1.0 - fresnel)
    fresnel = clamp01_scalar(fresnel)

    refract_dir = refract_direction(ray.dir, normal, ior)
    if !@refract_ok
      return reflected
    end

    refract_origin = offset_origin(pos, normal, refract_dir)
    refracted = trace_ray(Ray.new(refract_origin, refract_dir), depth + 1).mul_vec(material_color)
    color.mul_scalar(0.05).add(reflected.mul_scalar(fresnel)).add(refracted.mul_scalar(1.0 - fresnel))
  end

  def shade_point_lights(pos, normal, material_color, color)
    lights = @scene.point_lights
    i = 0
    while i < lights.length
      light = lights[i]
      color = shade_one_point_light(pos, normal, material_color, color, light)
      i += 1
    end
    color
  end

  def shade_one_point_light(pos, normal, material_color, color, light)
    samples = @shadow_samples
    samples = 1 if light.radius <= 0.0
    samples = 1 if samples <= 0
    i = 0
    scale = 1.0 / samples.to_f
    light_pos = Vec3.new(0.0, 0.0, 0.0)
    to_light = Vec3.new(0.0, 0.0, 0.0)
    while i < samples
      light_pos = sample_light_position(light, i)
      to_light = light_pos.sub(pos)
      distance2 = to_light.length2
      if distance2 > 0.0
        distance = Math.sqrt(distance2)
        l = to_light.mul_scalar(1.0 / distance)
        ndotl = normal.dot(l)
        if ndotl > 0.0
          if !shadowed?(pos, normal, l, distance - RAY_BIAS)
            light_color = material_color.mul_vec(light.color).mul_scalar(light.power * ndotl * scale)
            color = color.add(light_color)
          end
        end
      end
      i += 1
    end
    color
  end

  def sample_light_position(light, sample_index)
    return light.position if light.radius <= 0.0
    return light.position if @shadow_samples <= 1

    side = 1
    while side * side < @shadow_samples
      side += 1
    end
    sx = sample_index % side
    sy = sample_index / side
    fx = ((sx.to_f + 0.5) / side.to_f - 0.5) * 2.0
    fy = ((sy.to_f + 0.5) / side.to_f - 0.5) * 2.0
    light.position.add(Vec3.new(fx * light.radius, 0.0, fy * light.radius))
  end

  def shade_area_lights(pos, normal, material_color, color)
    lights = @scene.area_lights
    i = 0
    while i < lights.length
      light = lights[i]
      color = shade_one_area_light(pos, normal, material_color, color, light)
      i += 1
    end
    color
  end

  def shade_one_area_light(pos, normal, material_color, color, light)
    samples = @shadow_samples
    samples = 1 if samples <= 0
    i = 0
    scale = 1.0 / samples.to_f
    light_pos = Vec3.new(0.0, 0.0, 0.0)
    to_light = Vec3.new(0.0, 0.0, 0.0)
    while i < samples
      light_pos = sample_area_light_position(light, i)
      to_light = light_pos.sub(pos)
      distance2 = to_light.length2
      if distance2 > 0.0
        distance = Math.sqrt(distance2)
        l = to_light.mul_scalar(1.0 / distance)
        ndotl = normal.dot(l)
        if ndotl > 0.0
          if !shadowed?(pos, normal, l, distance - RAY_BIAS)
            light_color = material_color.mul_vec(light.color).mul_scalar(light.power * ndotl * scale)
            color = color.add(light_color)
          end
        end
      end
      i += 1
    end
    color
  end

  def sample_area_light_position(light, sample_index)
    side = 1
    while side * side < @shadow_samples
      side += 1
    end
    sx = sample_index % side
    sy = sample_index / side
    fx = ((sx.to_f + 0.5) / side.to_f - 0.5)
    fy = ((sy.to_f + 0.5) / side.to_f - 0.5)
    light.position.add(light.u_vec.mul_scalar(fx)).add(light.v_vec.mul_scalar(fy))
  end

  def shade_directional_lights(pos, normal, material_color, color)
    lights = @scene.directional_lights
    i = 0
    while i < lights.length
      light = lights[i]
      l = light.direction
      ndotl = normal.dot(l)
      if ndotl > 0.0
        if !shadowed?(pos, normal, l, NO_HIT_T)
          light_color = material_color.mul_vec(light.color).mul_scalar(light.power * ndotl)
          color = color.add(light_color)
        end
      end
      i += 1
    end
    color
  end

  def shadowed?(pos, normal, dir, max_t)
    return false if max_t <= EPSILON

    @stats.record_shadow_ray
    origin = offset_origin(pos, normal, dir)
    ray = Ray.new(origin, dir)
    return true if shadowed_by_spheres?(ray, max_t)
    return true if shadowed_by_planes?(ray, max_t)
    return true if shadowed_by_triangles?(ray, max_t)
    false
  end

  def shadowed_by_spheres?(ray, max_t)
    bvh = @scene.sphere_bvh
    if bvh.ready?
      return shadowed_by_sphere_bvh?(bvh, ray, max_t)
    end

    objects = @scene.spheres
    i = 0
    last = objects.length
    while i < last
      @stats.record_intersection
      obj = objects[i]
      t = obj.intersect(ray)
      if t > EPSILON
        return true if t < max_t && shadow_occluder?(obj.material_index, obj.last_hit_u, obj.last_hit_v)
      end
      i += 1
    end
    false
  end

  def shadowed_by_sphere_bvh?(bvh, ray, max_t)
    stack = []
    stack << 0
    while stack.length > 0
      node_index = stack.pop
      node = bvh.nodes[node_index]
      @stats.record_sphere_bvh_node_test
      next if !bvh.bounds_hit?(node, ray, max_t)

      if node.leaf?
        @stats.record_sphere_bvh_leaf_test
        return true if shadowed_by_sphere_bvh_leaf?(bvh, node, ray, max_t)
      else
        push_ordered_children(stack, bvh, node, ray, max_t)
      end
    end
    false
  end

  def shadowed_by_sphere_bvh_leaf?(bvh, node, ray, max_t)
    objects = bvh.objects
    i = node.first
    last = node.first + node.count
    while i < last
      @stats.record_intersection
      obj = objects[i]
      t = obj.intersect(ray)
      if t > EPSILON
        return true if t < max_t && shadow_occluder?(obj.material_index, obj.last_hit_u, obj.last_hit_v)
      end
      i += 1
    end
    false
  end

  def shadowed_by_planes?(ray, max_t)
    objects = @scene.planes
    i = 0
    while i < objects.length
      @stats.record_intersection
      obj = objects[i]
      t = obj.intersect(ray)
      if t > EPSILON
        return true if t < max_t && shadow_occluder?(obj.material_index, obj.last_hit_u, obj.last_hit_v)
      end
      i += 1
    end
    false
  end

  def shadowed_by_triangles?(ray, max_t)
    bvh = @scene.triangle_bvh
    if bvh.ready?
      return shadowed_by_triangle_bvh?(bvh, ray, max_t)
    end

    objects = @scene.triangles
    i = 0
    last = objects.length
    while i < last
      @stats.record_intersection
      obj = objects[i]
      t = obj.intersect(ray)
      if t > EPSILON
        return true if t < max_t && shadow_occluder?(obj.material_index, obj.last_hit_u, obj.last_hit_v)
      end
      i += 1
    end
    false
  end

  def shadowed_by_triangle_bvh?(bvh, ray, max_t)
    stack = []
    stack << 0
    while stack.length > 0
      node_index = stack.pop
      node = bvh.nodes[node_index]
      @stats.record_bvh_node_test
      next if !bvh.bounds_hit?(node, ray, max_t)

      if node.leaf?
        @stats.record_bvh_leaf_test
        return true if shadowed_by_triangle_bvh_leaf?(bvh, node, ray, max_t)
      else
        push_ordered_children(stack, bvh, node, ray, max_t)
      end
    end
    false
  end

  def shadowed_by_triangle_bvh_leaf?(bvh, node, ray, max_t)
    objects = bvh.objects
    i = node.first
    last = node.first + node.count
    while i < last
      @stats.record_intersection
      obj = objects[i]
      t = obj.intersect(ray)
      if t > EPSILON
        return true if t < max_t && shadow_occluder?(obj.material_index, obj.last_hit_u, obj.last_hit_v)
      end
      i += 1
    end
    false
  end

  def offset_origin(pos, normal, dir)
    if dir.dot(normal) >= 0.0
      pos.add(normal.mul_scalar(RAY_BIAS))
    else
      pos.sub(normal.mul_scalar(RAY_BIAS))
    end
  end

  def push_ordered_children(stack, bvh, node, ray, max_t)
    left = node.left
    right = node.right
    return if left < 0 && right < 0
    if left < 0
      stack << right
      return
    end
    if right < 0
      stack << left
      return
    end
    left_t = bvh.bounds_entry_t(bvh.nodes[left], ray, max_t)
    right_t = bvh.bounds_entry_t(bvh.nodes[right], ray, max_t)
    if left_t <= right_t
      stack << right if right_t < NO_HIT_T
      stack << left if left_t < NO_HIT_T
    else
      stack << left if left_t < NO_HIT_T
      stack << right if right_t < NO_HIT_T
    end
  end

  def reflect(dir, normal)
    dir.sub(normal.mul_scalar(2.0 * dir.dot(normal)))
  end

  def roughen_direction(dir, roughness)
    return dir if roughness <= 0.0
    jitter = Vec3.new(next_random * 2.0 - 1.0, next_random * 2.0 - 1.0, next_random * 2.0 - 1.0)
    rough = roughness
    rough = 1.0 if rough > 1.0
    dir.add(jitter.mul_scalar(rough)).normalize
  end

  def hemisphere_direction(normal)
    z = next_random
    r = Math.sqrt(1.0 - z * z)
    phi = 6.283185307179586 * next_random
    x = Math.cos(phi) * r
    y = Math.sin(phi) * r
    tangent = Vec3.new(0.0, 0.0, 0.0)
    if normal.x > 0.5 || normal.x < -0.5
      tangent = Vec3.new(0.0, 1.0, 0.0).cross(normal).normalize
    else
      tangent = Vec3.new(1.0, 0.0, 0.0).cross(normal).normalize
    end
    bitangent = normal.cross(tangent).normalize
    tangent.mul_scalar(x).add(bitangent.mul_scalar(y)).add(normal.mul_scalar(z)).normalize
  end

  def refract_direction(dir, normal, ior)
    cosi = clamp_scalar(dir.dot(normal), -1.0, 1.0)
    etai = 1.0
    etat = ior
    n = normal
    if cosi < 0.0
      cosi = -cosi
    else
      tmp = etai
      etai = etat
      etat = tmp
      n = normal.neg
    end
    eta = etai / etat
    k = 1.0 - eta * eta * (1.0 - cosi * cosi)
    if k < 0.0
      @refract_ok = false
      return Vec3.new(0.0, 0.0, 0.0)
    end
    @refract_ok = true
    dir.mul_scalar(eta).add(n.mul_scalar(eta * cosi - Math.sqrt(k))).normalize
  end

  def fresnel_schlick(cosine, ior)
    c = clamp01_scalar(cosine)
    r0 = (1.0 - ior) / (1.0 + ior)
    r0 = r0 * r0
    m = 1.0 - c
    m2 = m * m
    m5 = m2 * m2 * m
    r0 + (1.0 - r0) * m5
  end

  def background_for(ray)
    environment_index = @scene.environment_texture_index
    if environment_index >= 0
      dir = ray.dir.normalize
      u = 0.5 + Math.atan2(dir.z, dir.x) / 6.283185307179586
      y = clamp_scalar(dir.y, -1.0, 1.0)
      v = Math.acos(y) / 3.141592653589793
      return @scene.texture(environment_index).sample(u, v)
    end
    return @scene.background if !@scene.sky_enabled
    t = (ray.dir.y + 1.0) * 0.5
    t = 0.0 if t < 0.0
    t = 1.0 if t > 1.0
    @scene.sky_bottom.mul_scalar(1.0 - t).add(@scene.sky_top.mul_scalar(t))
  end

  def finish_color(color)
    @color_pipeline.finish(color)
  end

  def clamp01_scalar(value)
    clamp_scalar(value, 0.0, 1.0)
  end

  def clamp_scalar(value, min_value, max_value)
    return min_value if value < min_value
    return max_value if value > max_value
    value
  end

  def next_random
    @rng_state = (@rng_state * 1664525 + 1013904223) & 0xffffffff
    ((@rng_state >> 8) & 0xffffff).to_f / 16_777_216.0
  end

  def sample_offset_u(sample_index)
    return 0.5 if @samples == 1
    return next_random if @sampler != "stratified"
    side = stratified_side
    sx = sample_index % side
    (sx.to_f + next_random) / side.to_f
  end

  def sample_offset_v(sample_index)
    return 0.5 if @samples == 1
    return next_random if @sampler != "stratified"
    side = stratified_side
    sy = sample_index / side
    (sy.to_f + next_random) / side.to_f
  end

  def stratified_side
    side = 1
    while side * side < @samples
      side += 1
    end
    side
  end

  def report_progress(done_rows)
    return if !@progress
    step = @output_height / 10
    step = 1 if step < 1
    if done_rows == @output_height || done_rows % step == 0
      percent = (done_rows * 100) / @output_height
      puts "progress=#{percent}% rows=#{done_rows}/#{@output_height}"
    end
  end
end
