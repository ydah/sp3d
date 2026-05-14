class RayRenderer
  AMBIENT = 0.12
  EPSILON = 1e-6

  def initialize(scene, width, height, samples, max_depth, mode, _stats_enabled = false)
    @scene = scene
    @width = width.to_i
    @height = height.to_i
    @samples = samples.to_i
    @max_depth = max_depth.to_i
    if @max_depth < 1
      @max_depth = 1
    end
    @mode = mode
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
          @stats.record_ray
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
    @trace_hit_t = 1.0e100
    @trace_hit_pos = nil
    @trace_hit_normal = nil
    @trace_hit_material_index = -1

    trace_spheres(ray)
    trace_planes(ray)
    trace_triangles(ray)

    return @scene.background if @trace_hit_material_index < 0

    @stats.record_hit
    return shade(@trace_hit_pos, @trace_hit_normal, @trace_hit_material_index, depth)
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

  def shade(pos, normal, material_index, _depth)
    material_color = @scene.material_color(material_index)
    color = material_color.mul_scalar(AMBIENT)
    shade_point_lights(pos, normal, material_color, color)
    shade_directional_lights(pos, normal, material_color, color)
  end

  def shade_point_lights(pos, normal, material_color, color)
    lights = @scene.point_lights
    i = 0
    while i < lights.length
      light = lights[i]
      l = light.position.sub(pos).normalize
      ndotl = normal.dot(l)
      if ndotl > 0.0
        light_color = material_color.mul_vec(light.color).mul_scalar(light.power * ndotl)
        color = color.add(light_color)
      end
      i += 1
    end
    color
  end

  def shade_directional_lights(pos, normal, material_color, color)
    lights = @scene.directional_lights
    i = 0
    while i < lights.length
      light = lights[i]
      l = light.direction
      ndotl = normal.dot(l)
      if ndotl > 0.0
        light_color = material_color.mul_vec(light.color).mul_scalar(light.power * ndotl)
        color = color.add(light_color)
      end
      i += 1
    end
    color
  end

  def gamma_correct(color)
    Vec3.new(Math.sqrt(color.x), Math.sqrt(color.y), Math.sqrt(color.z))
  end

  def next_random
    @rng_state = (@rng_state * 1664525 + 1013904223) & 0xffffffff
    ((@rng_state >> 8) & 0xffffff).to_f / 16_777_216.0
  end
end
