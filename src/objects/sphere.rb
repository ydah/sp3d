class Sphere
  EPSILON = 1e-6

  attr_reader :center, :radius, :material_index, :last_hit_pos, :last_hit_normal

  def initialize(cx, cy, cz, radius, material_index)
    @center = Vec3.new(cx, cy, cz)
    @radius = radius.to_f
    @material_index = material_index.to_i
    @last_hit_pos = Vec3.new(0.0, 0.0, 0.0)
    @last_hit_normal = Vec3.new(0.0, 1.0, 0.0)
  end

  def intersect(ray)
    no_hit_t = 1.0e100
    oc = ray.origin.sub(@center)
    b = oc.dot(ray.dir)
    c = oc.dot(oc) - @radius * @radius
    disc = b * b - c
    return no_hit_t if disc < 0.0

    sqrt_d = Math.sqrt(disc)
    t = -b - sqrt_d
    if t <= EPSILON
      t = -b + sqrt_d
      return no_hit_t if t <= EPSILON
    end

    point = ray.point_at(t)
    @last_hit_pos = point
    @last_hit_normal = point.sub(@center).normalize
    t
  end
end
