class Plane
  EPSILON = 1e-6

  attr_reader :normal, :point, :material_index, :last_hit_pos, :last_hit_normal

  def initialize(nx, ny, nz, px, py, pz, material_index)
    @normal = Vec3.new(nx, ny, nz).normalize
    @point = Vec3.new(px, py, pz)
    @material_index = material_index.to_i
    @last_hit_pos = nil
    @last_hit_normal = nil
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
    t
  end
end
