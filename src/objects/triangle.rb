class Triangle
  EPSILON = 1e-9

  attr_reader :v0, :v1, :v2, :material_index, :last_hit_pos, :last_hit_normal

  def initialize(x0, y0, z0, x1, y1, z1, x2, y2, z2, material_index)
    @v0 = Vec3.new(x0, y0, z0)
    @v1 = Vec3.new(x1, y1, z1)
    @v2 = Vec3.new(x2, y2, z2)
    @material_index = material_index.to_i
    e1 = @v1.sub(@v0)
    e2 = @v2.sub(@v0)
    @normal = e1.cross(e2).normalize
    @last_hit_pos = Vec3.new(0.0, 0.0, 0.0)
    @last_hit_normal = Vec3.new(0.0, 1.0, 0.0)
  end

  def intersect(ray)
    no_hit_t = 1.0e100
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
    @last_hit_pos = point
    @last_hit_normal = @normal
    t
  end

  def normal
    @normal
  end
end
