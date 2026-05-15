class MaterialProperties
  attr_reader :name, :color, :kind, :roughness, :reflectivity, :ior, :emission, :alpha
  attr_reader :texture_index, :alpha_texture_index, :alpha_cutoff, :normal_texture_index, :bump_strength

  def initialize(name, color, kind, roughness, reflectivity, ior, emission, alpha, texture_index, alpha_texture_index, alpha_cutoff, normal_texture_index, bump_strength)
    @name = name
    @color = color
    @kind = kind
    @roughness = roughness
    @reflectivity = reflectivity
    @ior = ior
    @emission = emission
    @alpha = alpha
    @texture_index = texture_index
    @alpha_texture_index = alpha_texture_index
    @alpha_cutoff = alpha_cutoff
    @normal_texture_index = normal_texture_index
    @bump_strength = bump_strength
  end
end
