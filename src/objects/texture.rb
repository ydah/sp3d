class Texture
  KIND_CHECKER = 0
  KIND_PPM = 1

  attr_reader :name, :kind, :width, :height, :pixels, :filter, :wrap

  def initialize(name, kind)
    @name = name
    @kind = kind.to_i
    @color_a = Vec3.new(1.0, 1.0, 1.0)
    @color_b = Vec3.new(0.0, 0.0, 0.0)
    @scale = 1.0
    @width = 0
    @height = 0
    @pixels = [0.0]
    @pixel_base = 1
    @filter = "bilinear"
    @wrap = "repeat"
  end

  def configure_checker(color_a, color_b, scale, filter = "nearest", wrap = "repeat")
    @color_a = color_a
    @color_b = color_b
    @scale = scale.to_f
    @scale = 1.0 if @scale <= 0.0
    configure_sampling(filter, wrap)
  end

  def configure_ppm(width, height, scale, filter = "bilinear", wrap = "repeat")
    @width = width.to_i
    @height = height.to_i
    @pixels = [0.0]
    @pixel_base = 1
    @scale = scale.to_f
    @scale = 1.0 if @scale <= 0.0
    configure_sampling(filter, wrap)
  end

  def configure_sampling(filter, wrap)
    @filter = filter.to_s
    @filter = "bilinear" if @filter.empty?
    @filter = "bilinear" if @filter != "nearest" && @filter != "bilinear"
    @wrap = wrap.to_s
    @wrap = "repeat" if @wrap.empty?
    @wrap = "repeat" if @wrap != "repeat" && @wrap != "clamp" && @wrap != "mirror"
  end

  def add_pixel_value(value)
    @pixels << value.to_f
  end

  def sample(u, v)
    if @kind == KIND_PPM
      return sample_ppm(u, v)
    end
    sample_checker(u, v)
  end

  private

  def sample_checker(u, v)
    iu = floor_int(u.to_f * @scale)
    iv = floor_int(v.to_f * @scale)
    if (iu + iv) % 2 == 0
      @color_a
    else
      @color_b
    end
  end

  def sample_ppm(u, v)
    return @color_a if @width <= 0 || @height <= 0 || @pixels.empty?

    fu = wrap_coord(u.to_f * @scale)
    fv = wrap_coord(v.to_f * @scale)
    return sample_nearest(fu, fv) if @filter == "nearest"
    sample_bilinear(fu, 1.0 - fv)
  end

  def sample_nearest(fu, fv)
    x = (fu * @width.to_f).to_i
    y = ((1.0 - fv) * @height.to_f).to_i
    x = 0 if x < 0
    y = 0 if y < 0
    x = @width - 1 if x >= @width
    y = @height - 1 if y >= @height
    pixel_color(x, y)
  end

  def sample_bilinear(fu, fv)
    fx = fu * (@width - 1).to_f
    fy = fv * (@height - 1).to_f
    x0 = floor_int(fx)
    y0 = floor_int(fy)
    x1 = x0 + 1
    y1 = y0 + 1
    x1 = @width - 1 if x1 >= @width
    y1 = @height - 1 if y1 >= @height
    tx = fx - x0.to_f
    ty = fy - y0.to_f
    c00 = pixel_color(x0, y0)
    c10 = pixel_color(x1, y0)
    c01 = pixel_color(x0, y1)
    c11 = pixel_color(x1, y1)
    top = c00.mul_scalar(1.0 - tx).add(c10.mul_scalar(tx))
    bottom = c01.mul_scalar(1.0 - tx).add(c11.mul_scalar(tx))
    top.mul_scalar(1.0 - ty).add(bottom.mul_scalar(ty))
  end

  def pixel_color(x, y)
    x = 0 if x < 0
    y = 0 if y < 0
    x = @width - 1 if x >= @width
    y = @height - 1 if y >= @height
    index = (y * @width + x) * 3 + @pixel_base
    Vec3.new(@pixels[index], @pixels[index + 1], @pixels[index + 2])
  end

  def fract(value)
    value - floor_int(value).to_f
  end

  def wrap_coord(value)
    if @wrap == "clamp"
      return 0.0 if value < 0.0
      return 1.0 if value > 1.0
      return value
    end
    if @wrap == "mirror"
      base = floor_int(value)
      f = value - base.to_f
      return 1.0 - f if base % 2 != 0
      return f
    end
    fract(value)
  end

  def floor_int(value)
    i = value.to_i
    if i.to_f > value
      i - 1
    else
      i
    end
  end
end
