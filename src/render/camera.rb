class Camera
  def initialize(origin, target, fov_deg)
    @origin = origin
    @target = target
    @fov_deg = fov_deg.to_f

    @forward = @target.sub(@origin).normalize
    world_up = Vec3.new(0.0, 1.0, 0.0)
    @right = @forward.cross(world_up).normalize
    if @right.length2 <= 0.0
      @right = Vec3.new(1.0, 0.0, 0.0)
    end
    @up = @right.cross(@forward).normalize
    @fov_scale = Math.tan((@fov_deg * Math::PI / 180.0) * 0.5)
  end

  attr_reader :origin, :target, :fov_deg

  def generate_ray(pixel_x, pixel_y, width, height)
    aspect = width.to_f / height.to_f
    sx = (pixel_x.to_f / width.to_f - 0.5) * 2.0
    sy = (0.5 - pixel_y.to_f / height.to_f) * 2.0

    px = sx * aspect * @fov_scale
    py = sy * @fov_scale

    dir = @right.mul_scalar(px).add(@up.mul_scalar(py)).add(@forward).normalize
    Ray.new(@origin, dir)
  end
end
