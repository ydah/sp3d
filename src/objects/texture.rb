class Texture
  KIND_CHECKER = 0
  KIND_PPM = 1

  attr_reader :name, :kind, :width, :height, :pixels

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
  end

  def configure_checker(color_a, color_b, scale)
    @color_a = color_a
    @color_b = color_b
    @scale = scale.to_f
    @scale = 1.0 if @scale <= 0.0
  end

  def configure_ppm(width, height, scale)
    @width = width.to_i
    @height = height.to_i
    @pixels = [0.0]
    @pixel_base = 1
    @scale = scale.to_f
    @scale = 1.0 if @scale <= 0.0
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

    fu = fract(u.to_f * @scale)
    fv = fract(v.to_f * @scale)
    x = (fu * @width.to_f).to_i
    y = ((1.0 - fv) * @height.to_f).to_i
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

  def floor_int(value)
    i = value.to_i
    if i.to_f > value
      i - 1
    else
      i
    end
  end
end
