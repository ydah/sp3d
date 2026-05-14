#!/usr/bin/env ruby

class CompareError < StandardError
end

def parse_args(argv)
  if argv.length < 2
    raise CompareError, "usage: ruby test/compare_ppm.rb [--tolerance N] [--max-mismatch N] [--max-total-diff N] file_a file_b"
  end

  options = {
    tolerance: 0,
    max_mismatch: nil,
    max_total_diff: nil,
    file_a: nil,
    file_b: nil
  }

  i = 0
  while i < argv.length
    arg = argv[i]
    if arg == "--tolerance"
      i += 1
      raise CompareError, "--tolerance requires value" if i >= argv.length
      options[:tolerance] = parse_int(argv[i], "tolerance")
    elsif arg == "--max-mismatch"
      i += 1
      raise CompareError, "--max-mismatch requires value" if i >= argv.length
      options[:max_mismatch] = parse_int(argv[i], "max-mismatch")
    elsif arg == "--max-total-diff"
      i += 1
      raise CompareError, "--max-total-diff requires value" if i >= argv.length
      options[:max_total_diff] = parse_int(argv[i], "max-total-diff")
    elsif options[:file_a].nil?
      options[:file_a] = arg
    elsif options[:file_b].nil?
      options[:file_b] = arg
    else
      raise CompareError, "unknown argument: #{arg}"
    end
    i += 1
  end

  if options[:file_a].nil? || options[:file_b].nil?
    raise CompareError, "both ppm files are required"
  end

  options
end

def parse_int(value, name)
  unless value =~ /\A\d+\z/
    raise CompareError, "#{name} must be integer: #{value}"
  end
  value.to_i
end

def read_ppm(path)
  bytes = File.binread(path).bytes
  raise CompareError, "#{path}: invalid format" if bytes.empty?

  idx = 0
  magic, idx = read_token(bytes, idx)
  raise CompareError, "#{path}: unsupported format: #{magic}" unless magic == "P3" || magic == "P6"

  width_token, idx = read_token(bytes, idx)
  height_token, idx = read_token(bytes, idx)
  maxval_token, idx = read_token(bytes, idx)
  width = width_token.to_i
  height = height_token.to_i
  maxval = maxval_token.to_i
  raise CompareError, "#{path}: invalid header" if width <= 0 || height <= 0 || maxval <= 0

  expected = width * height * 3
  if magic == "P6"
    idx += 1 while idx < bytes.length && whitespace_byte?(bytes[idx])
    data = bytes[idx, expected]
    raise CompareError, "#{path}: missing pixel data" if data.nil? || data.length < expected
    return [width, height, maxval, data[0, expected]]
  end

  data = []
  i = 0
  while i < expected
    token, idx = read_token(bytes, idx)
    break if token.nil?
    data << token.to_i
    i += 1
  end
  if data.length < expected
    raise CompareError, "#{path}: missing pixel data"
  end

  [width, height, maxval, data[0, expected]]
end

def read_token(bytes, idx)
  idx += 1 while idx < bytes.length && whitespace_byte?(bytes[idx])
  return [nil, idx] if idx >= bytes.length

  if bytes[idx] == 35
    idx += 1
    idx += 1 while idx < bytes.length && bytes[idx] != 10
    return read_token(bytes, idx)
  end

  start = idx
  idx += 1 while idx < bytes.length && !whitespace_byte?(bytes[idx])
  [bytes[start...idx].pack("C*"), idx]
end

def whitespace_byte?(byte)
  byte == 9 || byte == 10 || byte == 13 || byte == 32
end

def compare_pixels(p1, p2, w, h, opts)
  pixels = w * h
  expected = pixels * 3
  total_diff = 0
  mismatch = 0
  max_pixel_error = 0
  i = 0
  while i < expected
    r_diff = (p1[i] - p2[i]).abs
    g_diff = (p1[i + 1] - p2[i + 1]).abs
    b_diff = (p1[i + 2] - p2[i + 2]).abs
    pixel_error = r_diff + g_diff + b_diff
    if pixel_error > max_pixel_error
      max_pixel_error = pixel_error
    end
    total_diff += pixel_error
    mismatch += 1 if pixel_error > opts[:tolerance]
    i += 3
  end

  [total_diff, mismatch, max_pixel_error]
end

def check(opts)
  w1, h1, m1, p1 = read_ppm(opts[:file_a])
  w2, h2, m2, p2 = read_ppm(opts[:file_b])

  if w1 != w2 || h1 != h2
    raise CompareError, "dimension mismatch: #{w1}x#{h1} vs #{w2}x#{h2}"
  end
  if m1 != m2
    raise CompareError, "max value mismatch: #{m1} vs #{m2}"
  end

  total, mismatch, max_pixel = compare_pixels(p1, p2, w1, h1, opts)
  puts "size=#{w1}x#{h1}"
  puts "max_value=#{m1}"
  puts "tolerance=#{opts[:tolerance]}"
  puts "pixels=#{w1 * h1}"
  puts "mismatch=#{mismatch}"
  puts "total_diff=#{total}"
  puts "max_pixel_error=#{max_pixel}"

  if opts[:max_mismatch] && mismatch > opts[:max_mismatch]
    raise CompareError, "too many mismatches: #{mismatch} > #{opts[:max_mismatch]}"
  end
  if opts[:max_total_diff] && total > opts[:max_total_diff]
    raise CompareError, "total diff too high: #{total} > #{opts[:max_total_diff]}"
  end
  if mismatch > 0 && opts[:max_mismatch].nil? && opts[:max_total_diff].nil? && opts[:tolerance] == 0
    raise CompareError, "strict compare failed (mismatch > 0)"
  end

  puts "result=match"
  0
end

if __FILE__ == $PROGRAM_NAME
  begin
    options = parse_args(ARGV)
    exit_code = check(options)
    exit(exit_code)
  rescue CompareError => e
    warn e.message
    exit(1)
  rescue StandardError => e
    warn e.message
    exit(1)
  end
end
