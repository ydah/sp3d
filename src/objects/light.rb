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
