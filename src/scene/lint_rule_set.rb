class LintRuleSet
  def initialize
    @disabled = []
  end

  def self.load(path)
    rules = new
    return rules if path.nil? || path.empty?
    raise "FILE: lint rules not found: #{path}" if !File.exist?(path)

    File.read(path).to_s.each_line do |line|
      text = line.strip
      next if text.empty? || text.start_with?("#")

      if text.start_with?("disable=")
        rules.disable(text[8, text.length - 8].to_s.strip)
      elsif text.start_with?("disable ")
        rules.disable(text[8, text.length - 8].to_s.strip)
      else
        raise "ARG: unsupported lint rule line: #{text}"
      end
    end
    rules
  end

  def disable(rule)
    name = normalize(rule)
    @disabled << name if !name.empty?
  end

  def enabled?(rule)
    !disabled?(rule)
  end

  def disabled?(rule)
    name = normalize(rule)
    return false if name.empty?

    i = 0
    while i < @disabled.length
      return true if @disabled[i] == name
      i += 1
    end
    false
  end

  private

  def normalize(rule)
    rule.to_s.strip.tr(" ", "_").tr("-", "_").downcase
  end
end
