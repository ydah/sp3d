class ImageBuffer
  attr_reader :width, :height
  attr_reader :pixels

  def initialize(width, height)
    @width = width
    @height = height
    @pixels = Array.new(width * height * 3, 0.0)
  end

  def set_pixel(x, y, color)
    index = (y * @width + x) * 3
    @pixels[index] = color.x
    @pixels[index + 1] = color.y
    @pixels[index + 2] = color.z
  end

  def pixel_count
    @width * @height
  end
end
