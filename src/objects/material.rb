module Material
  KIND_LAMBERT = 0
  KIND_MIRROR = 1

  def self.kind_from_name(name)
    case name
    when "lambert"
      KIND_LAMBERT
    when "mirror"
      KIND_MIRROR
    else
      -1
    end
  end

end
