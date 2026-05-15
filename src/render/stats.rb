class RenderStats
  attr_reader :rays, :primary_rays, :secondary_rays, :shadow_rays, :intersections, :hit_count, :start_time, :end_time, :pixels, :samples, :bvh_node_tests, :bvh_leaf_tests, :sphere_bvh_node_tests, :sphere_bvh_leaf_tests

  def initialize
    @rays = 0
    @primary_rays = 0
    @secondary_rays = 0
    @shadow_rays = 0
    @intersections = 0
    @hit_count = 0
    @pixels = 0
    @samples = 0
    @bvh_node_tests = 0
    @bvh_leaf_tests = 0
    @sphere_bvh_node_tests = 0
    @sphere_bvh_leaf_tests = 0
    @start_time = -1.0
    @end_time = -1.0
  end

  def start
    @start_time = Time.now.to_f
  end

  def finish
    @end_time = Time.now.to_f
  end

  def elapsed
    return 0.0 if @start_time < 0.0 || @end_time < 0.0
    @end_time - @start_time
  end

  def record_ray(depth)
    @rays += 1
    if depth <= 0
      @primary_rays += 1
    else
      @secondary_rays += 1
    end
  end

  def record_shadow_ray
    @shadow_rays += 1
  end

  def record_intersection
    @intersections += 1
  end

  def record_hit
    @hit_count += 1
  end

  def record_pixel
    @pixels += 1
  end

  def record_sample
    @samples += 1
  end

  def record_bvh_node_test
    @bvh_node_tests += 1
  end

  def record_bvh_leaf_test
    @bvh_leaf_tests += 1
  end

  def record_sphere_bvh_node_test
    @sphere_bvh_node_tests += 1
  end

  def record_sphere_bvh_leaf_test
    @sphere_bvh_leaf_tests += 1
  end
end
