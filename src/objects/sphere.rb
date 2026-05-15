class Sphere
  EPSILON = 1e-6

  attr_reader :center, :radius, :material_index, :last_hit_pos, :last_hit_normal, :last_hit_u, :last_hit_v
  attr_reader :min_x, :min_y, :min_z, :max_x, :max_y, :max_z

  def initialize(cx, cy, cz, radius, material_index)
    @center = Vec3.new(cx, cy, cz)
    @radius = radius.to_f
    @material_index = material_index.to_i
    @last_hit_pos = Vec3.new(0.0, 0.0, 0.0)
    @last_hit_normal = Vec3.new(0.0, 1.0, 0.0)
    @last_hit_u = 0.0
    @last_hit_v = 0.0
    @min_x = @center.x - @radius
    @min_y = @center.y - @radius
    @min_z = @center.z - @radius
    @max_x = @center.x + @radius
    @max_y = @center.y + @radius
    @max_z = @center.z + @radius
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
    @last_hit_u = @last_hit_normal.x * 0.5 + 0.5
    @last_hit_v = @last_hit_normal.z * 0.5 + 0.5
    t
  end

  def centroid_axis(axis)
    return @center.x if axis == 0
    return @center.y if axis == 1
    @center.z
  end
end
