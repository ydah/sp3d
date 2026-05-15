class Camera
  def initialize(origin, target, fov_deg, aperture = 0.0, focus_distance = 0.0)
    @origin = origin
    @target = target
    @fov_deg = fov_deg.to_f
    @aperture = aperture.to_f

    @forward = @target.sub(@origin).normalize
    world_up = Vec3.new(0.0, 1.0, 0.0)
    @right = @forward.cross(world_up).normalize
    if @right.length2 <= 0.0
      @right = Vec3.new(1.0, 0.0, 0.0)
    end
    @up = @right.cross(@forward).normalize
    @fov_scale = Math.tan((@fov_deg * Math::PI / 180.0) * 0.5)
    target_distance = @target.sub(@origin).length
    @focus_distance = focus_distance.to_f
    @focus_distance = target_distance if @focus_distance <= 0.0
  end

  attr_reader :origin, :target, :fov_deg, :aperture, :focus_distance

  def generate_ray(pixel_x, pixel_y, width, height)
    generate_ray_sample(pixel_x, pixel_y, width, height, 0.5, 0.5)
  end

  def generate_ray_sample(pixel_x, pixel_y, width, height, lens_u, lens_v)
    safe_width = width.to_i
    safe_height = height.to_i
    safe_width = 1 if safe_width <= 0
    safe_height = 1 if safe_height <= 0
    aspect = safe_width.to_f / safe_height.to_f
    sx = (pixel_x.to_f / safe_width.to_f - 0.5) * 2.0
    sy = (0.5 - pixel_y.to_f / safe_height.to_f) * 2.0

    px = sx * aspect * @fov_scale
    py = sy * @fov_scale

    dir = @right.mul_scalar(px).add(@up.mul_scalar(py)).add(@forward).normalize
    return Ray.new(@origin, dir) if @aperture <= 0.0

    focus_point = @origin.add(dir.mul_scalar(@focus_distance))
    lens_x = (lens_u.to_f - 0.5) * @aperture
    lens_y = (lens_v.to_f - 0.5) * @aperture
    lens_origin = @origin.add(@right.mul_scalar(lens_x)).add(@up.mul_scalar(lens_y))
    Ray.new(lens_origin, focus_point.sub(lens_origin).normalize)
  end
end
