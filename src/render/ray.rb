class Ray
  attr_reader :origin, :dir

  def initialize(origin, dir)
    @origin = origin
    @dir = dir
  end

  def point_at(t)
    @origin.add(@dir.mul_scalar(t))
  end
end
