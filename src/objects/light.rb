class PointLight
  attr_reader :position, :color, :power

  def initialize(position, color, power)
    @position = position
    @color = color
    @power = power.to_f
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
