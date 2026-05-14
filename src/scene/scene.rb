class Scene
  attr_accessor :camera, :background
  attr_reader :spheres, :planes, :triangles, :point_lights, :directional_lights

  def initialize
    @camera = nil
    @material_names = []
    @material_r = []
    @material_g = []
    @material_b = []
    @material_kinds = []
    @material_roughnesses = []
    @material_index_by_name = {}
    @spheres = []
    @planes = []
    @triangles = []
    @point_lights = []
    @directional_lights = []
    @background = Vec3.new(0.0, 0.0, 0.0)
  end

  def add_material(name, r, g, b, kind, roughness)
    if @material_index_by_name.key?(name)
      raise "duplicate material: #{name}"
    end
    @material_index_by_name[name] = material_count
    @material_names << name
    @material_r << r.to_f
    @material_g << g.to_f
    @material_b << b.to_f
    @material_kinds << kind.to_i
    @material_roughnesses << roughness.to_f
  end

  def material_index(name)
    idx = @material_index_by_name[name]
    return idx if !idx.nil?
    -1
  end

  def material_name(index)
    @material_names[index]
  end

  def material_r(index)
    @material_r[index]
  end

  def material_g(index)
    @material_g[index]
  end

  def material_b(index)
    @material_b[index]
  end

  def material_kind(index)
    @material_kinds[index]
  end

  def material_roughness(index)
    @material_roughnesses[index]
  end

  def material_color(index)
    Vec3.new(material_r(index), material_g(index), material_b(index))
  end

  def material_count
    @material_names.length
  end

  def materials
    @material_names
  end

  def add_sphere(sphere)
    @spheres << sphere
  end

  def add_plane(plane)
    @planes << plane
  end

  def add_triangle(triangle)
    @triangles << triangle
  end

  def add_point_light(light)
    @point_lights << light
  end

  def add_directional_light(light)
    @directional_lights << light
  end

  def max_objects
    @spheres.length + @planes.length + @triangles.length
  end
end
