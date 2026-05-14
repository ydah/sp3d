class PPMWriter
  class OutputError < StandardError
  end

  def self.write(image, path)
    output_path = path.to_s
    return false if output_path.empty?
    lines = []
    lines << "P3"
    lines << "#{image.width} #{image.height}"
    lines << "255"

    y = 0
    while y < image.height
      x = 0
      row = []
      while x < image.width
        idx = (y * image.width + x) * 3
        r = clamp_channel(image.pixels[idx] * 255.0 + 0.5)
        g = clamp_channel(image.pixels[idx + 1] * 255.0 + 0.5)
        b = clamp_channel(image.pixels[idx + 2] * 255.0 + 0.5)
        row << "#{r} #{g} #{b}"
        x += 1
      end
      lines << row.join(" ")
      y += 1
    end

    begin
      File.write(output_path, lines.join("\n") + "\n")
      true
    rescue StandardError
      false
    end
  end

  def self.clamp_channel(value)
    value_i = value.to_i
    if value_i < 0
      0
    elsif value_i > 255
      255
    else
      value_i
    end
  end
end
