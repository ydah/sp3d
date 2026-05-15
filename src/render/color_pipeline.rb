class RenderColorPipeline
  def initialize(exposure, gamma, tone_map)
    @exposure = exposure.to_f
    @gamma = gamma.to_f
    @gamma = 2.2 if @gamma <= 0.0
    @tone_map = tone_map.to_s
  end

  def finish(color)
    mapped = color.mul_scalar(@exposure)
    mapped = reinhard(mapped) if @tone_map == "reinhard"
    mapped = aces(mapped) if @tone_map == "aces"
    gamma_correct(mapped)
  end

  private

  def reinhard(color)
    Vec3.new(
      color.x / (1.0 + color.x),
      color.y / (1.0 + color.y),
      color.z / (1.0 + color.z)
    )
  end

  def aces(color)
    Vec3.new(aces_value(color.x), aces_value(color.y), aces_value(color.z))
  end

  def aces_value(value)
    a = 2.51
    b = 0.03
    c = 2.43
    d = 0.59
    e = 0.14
    out = (value * (a * value + b)) / (value * (c * value + d) + e)
    return 0.0 if out < 0.0
    return 1.0 if out > 1.0
    out
  end

  def gamma_correct(color)
    Vec3.new(
      gamma_correct_value(color.x),
      gamma_correct_value(color.y),
      gamma_correct_value(color.z)
    )
  end

  def gamma_correct_value(value)
    return 0.0 if value <= 0.0
    return value if @gamma == 1.0
    if @gamma > 1.9 && @gamma < 2.1
      return Math.sqrt(value)
    end
    Math.exp(Math.log(value) / @gamma)
  end
end
