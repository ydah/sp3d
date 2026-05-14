class Plane
  EPSILON = 1e-6

  attr_reader :normal, :point, :material_index, :last_hit_pos, :last_hit_normal, :last_hit_u, :last_hit_v

  def initialize(nx, ny, nz, px, py, pz, material_index)
    @normal = Vec3.new(nx, ny, nz).normalize
    @point = Vec3.new(px, py, pz)
    @material_index = material_index.to_i
    @last_hit_pos = Vec3.new(0.0, 0.0, 0.0)
    @last_hit_normal = Vec3.new(0.0, 1.0, 0.0)
    @last_hit_u = 0.0
    @last_hit_v = 0.0
  end

  def intersect(ray)
    no_hit_t = 1.0e100
    denom = @normal.dot(ray.dir)
    return no_hit_t if denom.abs <= EPSILON

    t = (@point.sub(ray.origin)).dot(@normal) / denom
    return no_hit_t if t <= EPSILON

    point = ray.point_at(t)
    @last_hit_pos = point
    @last_hit_normal = @normal
    @last_hit_u = point.x
    @last_hit_v = point.z
    t
  end
end
