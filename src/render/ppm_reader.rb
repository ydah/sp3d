class PPMReader
  def self.read(path)
    text = File.read(path)
    raise "FILE: ppm file not found or unreadable: #{path}" if text.nil?
    tokens = []
    text.to_s.each_line do |raw_line|
      line = strip_inline_comment(raw_line.to_s).strip
      next if line.empty?
      parts = line.split(" ")
      i = 0
      while i < parts.length
        tokens << parts[i]
        i += 1
      end
    end

    raise "SCENE: unsupported ppm format: #{path}" if tokens.length < 4 || tokens[0] != "P3"
    width = tokens[1].to_i
    height = tokens[2].to_i
    max_value = tokens[3].to_f
    raise "SCENE: invalid ppm header: #{path}" if width <= 0 || height <= 0 || max_value <= 0.0
    expected = width * height * 3
    raise "SCENE: missing ppm pixel data: #{path}" if tokens.length - 4 < expected

    image = ImageBuffer.new(width, height)
    x = 0
    y = 0
    i = 0
    while i < expected
      r = tokens[i + 4].to_f / max_value
      g = tokens[i + 5].to_f / max_value
      b = tokens[i + 6].to_f / max_value
      image.set_pixel(x, y, Vec3.new(r, g, b))
      x += 1
      if x >= width
        x = 0
        y += 1
      end
      i += 3
    end
    image
  end

  def self.strip_inline_comment(line)
    idx = line.index("#")
    return line if idx.nil? || idx < 0
    line[0, idx]
  end
end
