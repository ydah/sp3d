class Vec3
  attr_accessor :x, :y, :z

  def initialize(x, y, z)
    @x = x.to_f
    @y = y.to_f
    @z = z.to_f
  end

  def add(other)
    Vec3.new(@x + other.x, @y + other.y, @z + other.z)
  end

  def sub(other)
    Vec3.new(@x - other.x, @y - other.y, @z - other.z)
  end

  def mul_scalar(value)
    Vec3.new(@x * value, @y * value, @z * value)
  end

  def mul_vec(other)
    Vec3.new(@x * other.x, @y * other.y, @z * other.z)
  end

  def div_scalar(value)
    Vec3.new(@x / value, @y / value, @z / value)
  end

  def neg
    Vec3.new(-@x, -@y, -@z)
  end

  def dot(other)
    @x * other.x + @y * other.y + @z * other.z
  end

  def cross(other)
    Vec3.new(
      @y * other.z - @z * other.y,
      @z * other.x - @x * other.z,
      @x * other.y - @y * other.x
    )
  end

  def length2
    dot(self)
  end

  def length
    Math.sqrt(length2)
  end

  def normalize
    len2 = (@x * @x) + (@y * @y) + (@z * @z)
    return Vec3.new(0.0, 0.0, 0.0) if len2 <= 0.0
    inv = 1.0 / Math.sqrt(len2)
    Vec3.new(@x * inv, @y * inv, @z * inv)
  end

  def clamp01
    Vec3.new(clamp01_scalar(@x), clamp01_scalar(@y), clamp01_scalar(@z))
  end

  def luminance
    @x * 0.2126 + @y * 0.7152 + @z * 0.0722
  end

  def max_component
    v = @x
    v = @y if @y > v
    v = @z if @z > v
    v
  end

  def to_a
    [@x, @y, @z]
  end

  private

  def clamp01_scalar(value)
    if value < 0.0
      0.0
    elsif value > 1.0
      1.0
    else
      value
    end
  end
end
