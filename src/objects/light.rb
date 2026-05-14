class PointLight
  attr_reader :position, :color, :power, :radius

  def initialize(position, color, power, radius = 0.0)
    @position = position
    @color = color
    @power = power.to_f
    @radius = radius.to_f
  end
end

class DirectionalLight
  attr_reader :direction, :color, :power

  def initialize(direction, color, power)
    @direction = direction
    @color = color
    @power = power.to_f
  end
end

class AreaLight
  attr_reader :position, :u_vec, :v_vec, :color, :power

  def initialize(position, u_vec, v_vec, color, power)
    @position = position
    @u_vec = u_vec
    @v_vec = v_vec
    @color = color
    @power = power.to_f
  end
end
