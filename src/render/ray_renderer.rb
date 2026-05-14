class RayRenderer
  AMBIENT = 0.12
  EPSILON = 1e-6
  NO_HIT_T = 1.0e100
  RAY_BIAS = 1e-4

  def initialize(scene, width, height, samples, max_depth, mode, _stats_enabled = false, shadow_samples = 1)
    @scene = scene
    @width = width.to_i
    @height = height.to_i
    @samples = samples.to_i
    @max_depth = max_depth.to_i
    if @max_depth < 1
      @max_depth = 1
    end
    @mode = mode
    @shadow_samples = shadow_samples.to_i
    @shadow_samples = 1 if @shadow_samples < 1
    @stats = RenderStats.new
    @rng_state = 1_234_567_890
    @camera = scene.camera
  end

  attr_reader :stats

  def render
    @stats.start
    if @mode != "ray"
      raise "unsupported render mode: #{@mode}"
    end

    buffer = ImageBuffer.new(@width, @height)
    y = 0
    while y < @height
      x = 0
      while x < @width
        color = Vec3.new(0.0, 0.0, 0.0)
        s = 0
        while s < @samples
          if @samples == 1
            u = 0.5
            v = 0.5
          else
            u = next_random
            v = next_random
          end
          ray = @camera.generate_ray(x + u, y + v, @width, @height)
          sample_color = trace_ray(ray, 0)
          color = color.add(sample_color)
          s += 1
        end

        color = color.mul_scalar(1.0 / @samples)
        color = gamma_correct(color)
        buffer.set_pixel(x, y, color.clamp01)
        @stats.record_pixel
        x += 1
      end
      y += 1
    end

    @stats.finish
    return buffer
  end

  private

  def trace_ray(ray, depth)
    @stats.record_ray(depth)
    @trace_hit_t = NO_HIT_T
    @trace_hit_pos = Vec3.new(0.0, 0.0, 0.0)
    @trace_hit_normal = Vec3.new(0.0, 1.0, 0.0)
    @trace_hit_material_index = -1

    trace_spheres(ray)
    trace_planes(ray)
    trace_triangles(ray)

    return background_for(ray) if @trace_hit_material_index < 0

    @stats.record_hit
    return shade(@trace_hit_pos, @trace_hit_normal, @trace_hit_material_index, ray, depth)
  end

  def trace_spheres(ray)
    objects = @scene.spheres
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
        end
      end
      i += 1
    end
  end

  def trace_triangles(ray)
    objects = @scene.triangles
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
        end
      end
      i += 1
    end
  end

  def shade(pos, normal, material_index, ray, depth)
    material_color = @scene.material_color(material_index)
    color = material_color.mul_scalar(AMBIENT)
    color = shade_point_lights(pos, normal, material_color, color)
    color = shade_directional_lights(pos, normal, material_color, color)

    material_kind = @scene.material_kind(material_index)
    return color if material_kind != Material::KIND_MIRROR
    return color if depth + 1 >= @max_depth

    reflection_weight = @scene.material_reflectivity(material_index)
    reflection_weight = 0.0 if reflection_weight < 0.0
    reflection_weight = 1.0 if reflection_weight > 1.0
    return color if reflection_weight <= 0.0

    reflect_dir = reflect(ray.dir, normal).normalize
    reflect_origin = offset_origin(pos, normal, reflect_dir)
    reflected = trace_ray(Ray.new(reflect_origin, reflect_dir), depth + 1)
    diffuse_weight = 1.0 - reflection_weight

    color.mul_scalar(diffuse_weight).add(reflected.mul_vec(material_color).mul_scalar(reflection_weight))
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
    side = 1 if side < 1
    sx = sample_index % side
    sy = sample_index / side
    fx = ((sx.to_f + 0.5) / side.to_f - 0.5) * 2.0
    fy = ((sy.to_f + 0.5) / side.to_f - 0.5) * 2.0
    light.position.add(Vec3.new(fx * light.radius, 0.0, fy * light.radius))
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
    objects = @scene.spheres
    i = 0
    while i < objects.length
      @stats.record_intersection
      t = objects[i].intersect(ray)
      if t > EPSILON
        return true if t < max_t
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
      t = objects[i].intersect(ray)
      if t > EPSILON
        return true if t < max_t
      end
      i += 1
    end
    false
  end

  def shadowed_by_triangles?(ray, max_t)
    objects = @scene.triangles
    i = 0
    while i < objects.length
      @stats.record_intersection
      t = objects[i].intersect(ray)
      if t > EPSILON
        return true if t < max_t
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

  def reflect(dir, normal)
    dir.sub(normal.mul_scalar(2.0 * dir.dot(normal)))
  end

  def background_for(ray)
    return @scene.background if !@scene.sky_enabled
    t = (ray.dir.y + 1.0) * 0.5
    t = 0.0 if t < 0.0
    t = 1.0 if t > 1.0
    @scene.sky_bottom.mul_scalar(1.0 - t).add(@scene.sky_top.mul_scalar(t))
  end

  def gamma_correct(color)
    Vec3.new(Math.sqrt(color.x), Math.sqrt(color.y), Math.sqrt(color.z))
  end

  def next_random
    @rng_state = (@rng_state * 1664525 + 1013904223) & 0xffffffff
    ((@rng_state >> 8) & 0xffffff).to_f / 16_777_216.0
  end
end
