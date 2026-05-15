class PPMReader
  def self.read(path)
    text = File.read(path)
    raise "FILE: ppm file not found or unreadable: #{path}" if text.nil?
    return read_p6(text, path) if text[0, 2] == "P6"
    read_p3(text, path)
  end

  def self.read_p3(text, path)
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

  def self.read_p6(text, path)
    index = 0
    start = next_header_start(text, index)
    finish = next_header_end(text, start)
    magic = text[start, finish - start]
    index = finish
    start = next_header_start(text, index)
    finish = next_header_end(text, start)
    width_text = text[start, finish - start]
    index = finish
    start = next_header_start(text, index)
    finish = next_header_end(text, start)
    height_text = text[start, finish - start]
    index = finish
    start = next_header_start(text, index)
    finish = next_header_end(text, start)
    max_text = text[start, finish - start]
    index = finish
    raise "SCENE: unsupported ppm format: #{path}" if magic != "P6"
    width = width_text.to_i
    height = height_text.to_i
    max_value = max_text.to_f
    raise "SCENE: invalid ppm header: #{path}" if width <= 0 || height <= 0 || max_value <= 0.0
    raise "SCENE: unsupported ppm max value: #{path}" if max_value > 255.0
    pixel_start = p6_pixel_start(text, index)
    expected = width * height * 3
    raise "SCENE: missing ppm pixel data: #{path}" if text.length - pixel_start < expected

    image = ImageBuffer.new(width, height)
    x = 0
    y = 0
    i = 0
    while i < expected
      r = text.getbyte(pixel_start + i).to_f / max_value
      g = text.getbyte(pixel_start + i + 1).to_f / max_value
      b = text.getbyte(pixel_start + i + 2).to_f / max_value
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

  def self.next_header_start(text, index)
    length = text.length
    while index < length
      char = text[index, 1]
      if char == "#"
        index += 1
        index += 1 while index < length && text[index, 1] != "\n"
      elsif whitespace?(char)
        index += 1
      else
        break
      end
    end
    index
  end

  def self.next_header_end(text, index)
    length = text.length
    while index < length && !whitespace?(text[index, 1])
      index += 1
    end
    index
  end

  def self.p6_pixel_start(text, index)
    return index if index >= text.length
    if text[index, 2] == "\r\n"
      return index + 2
    end
    index + 1
  end

  def self.whitespace?(char)
    char == " " || char == "\n" || char == "\r" || char == "\t"
  end

  def self.strip_inline_comment(line)
    idx = line.index("#")
    return line if idx.nil? || idx < 0
    line[0, idx]
  end
end
