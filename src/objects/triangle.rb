class Triangle
  EPSILON = 1e-9

  attr_reader :v0, :v1, :v2, :material_index, :last_hit_pos, :last_hit_normal, :last_hit_u, :last_hit_v
  attr_reader :min_x, :min_y, :min_z, :max_x, :max_y, :max_z

  def initialize(
    x0, y0, z0, x1, y1, z1, x2, y2, z2, material_index,
    n0x = 0.0, n0y = 0.0, n0z = 0.0,
    n1x = 0.0, n1y = 0.0, n1z = 0.0,
    n2x = 0.0, n2y = 0.0, n2z = 0.0,
    u0 = 0.0, v0 = 0.0, u1 = 0.0, v1 = 0.0, u2 = 0.0, v2 = 0.0,
    has_vertex_normals = false, has_uv = false
  )
    @v0 = Vec3.new(x0, y0, z0)
    @v1 = Vec3.new(x1, y1, z1)
    @v2 = Vec3.new(x2, y2, z2)
    @material_index = material_index.to_i
    e1 = @v1.sub(@v0)
    e2 = @v2.sub(@v0)
    @normal = e1.cross(e2).normalize
    @n0 = Vec3.new(n0x, n0y, n0z).normalize
    @n1 = Vec3.new(n1x, n1y, n1z).normalize
    @n2 = Vec3.new(n2x, n2y, n2z).normalize
    @uv0_u = u0.to_f
    @uv0_v = v0.to_f
    @uv1_u = u1.to_f
    @uv1_v = v1.to_f
    @uv2_u = u2.to_f
    @uv2_v = v2.to_f
    @has_vertex_normals = has_vertex_normals
    @has_uv = has_uv
    @centroid_x = (@v0.x + @v1.x + @v2.x) / 3.0
    @centroid_y = (@v0.y + @v1.y + @v2.y) / 3.0
    @centroid_z = (@v0.z + @v1.z + @v2.z) / 3.0
    @min_x = min3(@v0.x, @v1.x, @v2.x) - EPSILON
    @min_y = min3(@v0.y, @v1.y, @v2.y) - EPSILON
    @min_z = min3(@v0.z, @v1.z, @v2.z) - EPSILON
    @max_x = max3(@v0.x, @v1.x, @v2.x) + EPSILON
    @max_y = max3(@v0.y, @v1.y, @v2.y) + EPSILON
    @max_z = max3(@v0.z, @v1.z, @v2.z) + EPSILON
    @last_hit_pos = Vec3.new(0.0, 0.0, 0.0)
    @last_hit_normal = Vec3.new(0.0, 1.0, 0.0)
    @last_hit_u = 0.0
    @last_hit_v = 0.0
  end

  def intersect(ray)
    no_hit_t = 1.0e100
    return no_hit_t if !bounds_hit?(ray)
    edge1 = @v1.sub(@v0)
    edge2 = @v2.sub(@v0)
    h = ray.dir.cross(edge2)
    a = edge1.dot(h)
    return no_hit_t if a > -EPSILON && a < EPSILON
    f = 1.0 / a
    s = ray.origin.sub(@v0)
    u = f * s.dot(h)
    return no_hit_t if u < 0.0 || u > 1.0
    q = s.cross(edge1)
    v = f * ray.dir.dot(q)
    return no_hit_t if v < 0.0 || u + v > 1.0
    t = f * edge2.dot(q)
    return no_hit_t if t <= EPSILON
    point = ray.point_at(t)
    w = 1.0 - u - v
    @last_hit_pos = point
    if @has_vertex_normals
      interpolated = @n0.mul_scalar(w).add(@n1.mul_scalar(u)).add(@n2.mul_scalar(v)).normalize
      if interpolated.length2 > 0.0
        @last_hit_normal = interpolated
      else
        @last_hit_normal = @normal
      end
    else
      @last_hit_normal = @normal
    end
    if @has_uv
      @last_hit_u = @uv0_u * w + @uv1_u * u + @uv2_u * v
      @last_hit_v = @uv0_v * w + @uv1_v * u + @uv2_v * v
    else
      @last_hit_u = u
      @last_hit_v = v
    end
    t
  end

  def normal
    @normal
  end

  def centroid_axis(axis)
    return @centroid_x if axis == 0
    return @centroid_y if axis == 1
    @centroid_z
  end

  private

  def bounds_hit?(ray)
    @bounds_t_min = -1.0e100
    @bounds_t_max = 1.0e100
    return false if !axis_hit?(ray.origin.x, ray.dir.x, @min_x, @max_x)
    return false if !axis_hit?(ray.origin.y, ray.dir.y, @min_y, @max_y)
    return false if !axis_hit?(ray.origin.z, ray.dir.z, @min_z, @max_z)
    @bounds_t_max >= EPSILON
  end

  def axis_hit?(origin, dir, min_v, max_v)
    if dir > -EPSILON && dir < EPSILON
      return false if origin < min_v || origin > max_v
      return true
    end

    inv = 1.0 / dir
    t0 = (min_v - origin) * inv
    t1 = (max_v - origin) * inv
    if t0 > t1
      tmp = t0
      t0 = t1
      t1 = tmp
    end
    @bounds_t_min = t0 if t0 > @bounds_t_min
    @bounds_t_max = t1 if t1 < @bounds_t_max
    return false if @bounds_t_max < @bounds_t_min
    true
  end

  def min3(a, b, c)
    v = a
    v = b if b < v
    v = c if c < v
    v
  end

  def max3(a, b, c)
    v = a
    v = b if b > v
    v = c if c > v
    v
  end
end
