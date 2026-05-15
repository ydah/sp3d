class ImageFilters
  def self.average(a, b)
    weighted_average(a, b, 1.0, 1.0)
  end

  def self.weighted_average(a, b, a_weight, b_weight)
    return a if a.width != b.width || a.height != b.height
    out = ImageBuffer.new(a.width, a.height)
    total = a_weight + b_weight
    total = 1.0 if total <= 0.0
    y = 0
    while y < a.height
      x = 0
      while x < a.width
        ai = (y * a.width + x) * 3
        color = Vec3.new(
          (a.pixels[ai] * a_weight + b.pixels[ai] * b_weight) / total,
          (a.pixels[ai + 1] * a_weight + b.pixels[ai + 1] * b_weight) / total,
          (a.pixels[ai + 2] * a_weight + b.pixels[ai + 2] * b_weight) / total
        )
        out.set_pixel(x, y, color)
        x += 1
      end
      y += 1
    end
    out
  end

  def self.box_blur(image)
    out = ImageBuffer.new(image.width, image.height)
    y = 0
    while y < image.height
      x = 0
      while x < image.width
        out.set_pixel(x, y, blur_pixel(image, x, y))
        x += 1
      end
      y += 1
    end
    out
  end

  def self.blur_pixel(image, px, py)
    color = Vec3.new(0.0, 0.0, 0.0)
    count = 0
    y = py - 1
    while y <= py + 1
      x = px - 1
      while x <= px + 1
        if x >= 0 && y >= 0 && x < image.width && y < image.height
          idx = (y * image.width + x) * 3
          color = color.add(Vec3.new(image.pixels[idx], image.pixels[idx + 1], image.pixels[idx + 2]))
          count += 1
        end
        x += 1
      end
      y += 1
    end
    color.mul_scalar(1.0 / count.to_f)
  end
end
