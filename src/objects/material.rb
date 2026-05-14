module Material
  KIND_LAMBERT = 0
  KIND_MIRROR = 1
  KIND_METAL = 2
  KIND_GLASS = 3
  KIND_EMISSIVE = 4

  def self.kind_from_name(name)
    case name
    when "lambert"
      KIND_LAMBERT
    when "mirror"
      KIND_MIRROR
    when "metal"
      KIND_METAL
    when "glass"
      KIND_GLASS
    when "emissive"
      KIND_EMISSIVE
    else
      -1
    end
  end

end
