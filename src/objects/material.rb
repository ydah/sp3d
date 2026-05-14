module Material
  KIND_LAMBERT = 0

  def self.kind_from_name(name)
    case name
    when "lambert"
      KIND_LAMBERT
    else
      -1
    end
  end

end
