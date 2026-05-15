class BvhNode
  attr_accessor :min_x, :min_y, :min_z, :max_x, :max_y, :max_z
  attr_accessor :left, :right, :first, :count

  def initialize
    @min_x = 0.0
    @min_y = 0.0
    @min_z = 0.0
    @max_x = 0.0
    @max_y = 0.0
    @max_z = 0.0
    @left = -1
    @right = -1
    @first = 0
    @count = 0
  end

  def leaf?
    @left < 0 && @right < 0
  end
end

class TriangleBvh
  LEAF_SIZE = 4
  EPSILON = 1e-9

  attr_reader :nodes, :triangles, :leaf_count, :max_depth

  def initialize
    @triangles = []
    @nodes = []
    @leaf_count = 0
    @max_depth = 0
    @bounds_t_min = 0.0
    @bounds_t_max = 0.0
  end

  def ready?
    @nodes.length > 0
  end

  def node_count
    @nodes.length
  end

  def objects
    @triangles
  end

  def build(objects)
    @triangles = []
    i = 0
    while i < objects.length
      @triangles << objects[i]
      i += 1
    end
    @nodes = []
    @leaf_count = 0
    @max_depth = 0
    return false if @triangles.empty?

    build_range(0, @triangles.length, 1)
    true
  end

  def bounds_hit?(node, ray, max_t)
    @bounds_t_min = 0.0
    @bounds_t_max = max_t
    return false if !axis_hit?(ray.origin.x, ray.dir.x, node.min_x, node.max_x)
    return false if !axis_hit?(ray.origin.y, ray.dir.y, node.min_y, node.max_y)
    return false if !axis_hit?(ray.origin.z, ray.dir.z, node.min_z, node.max_z)
    @bounds_t_max >= @bounds_t_min
  end

  def bounds_entry_t(node, ray, max_t)
    return 1.0e100 if !bounds_hit?(node, ray, max_t)
    @bounds_t_min
  end

  private

  def build_range(first, count, depth)
    @max_depth = depth if depth > @max_depth
    node_index = @nodes.length
    node = BvhNode.new
    @nodes << node
    compute_bounds(node, first, count)

    if count <= LEAF_SIZE
      node.first = first
      node.count = count
      node.left = -1
      node.right = -1
      @leaf_count += 1
      return node_index
    end

    axis = best_axis(first, count, node)
    sort_range_by_axis(first, count, axis)
    left_count = count / 2
    right_count = count - left_count
    node.left = build_range(first, left_count, depth + 1)
    node.right = build_range(first + left_count, right_count, depth + 1)
    node.first = -1
    node.count = 0
    node_index
  end

  def compute_bounds(node, first, count)
    tri = @triangles[first]
    min_x = tri.min_x
    min_y = tri.min_y
    min_z = tri.min_z
    max_x = tri.max_x
    max_y = tri.max_y
    max_z = tri.max_z

    i = first + 1
    last = first + count
    while i < last
      tri = @triangles[i]
      min_x = tri.min_x if tri.min_x < min_x
      min_y = tri.min_y if tri.min_y < min_y
      min_z = tri.min_z if tri.min_z < min_z
      max_x = tri.max_x if tri.max_x > max_x
      max_y = tri.max_y if tri.max_y > max_y
      max_z = tri.max_z if tri.max_z > max_z
      i += 1
    end

    node.min_x = min_x
    node.min_y = min_y
    node.min_z = min_z
    node.max_x = max_x
    node.max_y = max_y
    node.max_z = max_z
  end

  def longest_axis(node)
    dx = node.max_x - node.min_x
    dy = node.max_y - node.min_y
    dz = node.max_z - node.min_z
    return 0 if dx >= dy && dx >= dz
    return 1 if dy >= dz
    2
  end

  def best_axis(first, count, node)
    best_axis_value = longest_axis(node)
    best_cost = 1.0e100
    axis = 0
    while axis < 3
      sort_range_by_axis(first, count, axis)
      mid = count / 2
      cost = split_cost(first, mid, count - mid)
      if cost < best_cost
        best_cost = cost
        best_axis_value = axis
      end
      axis += 1
    end
    best_axis_value
  end

  def split_cost(first, left_count, right_count)
    left_area = range_surface_area(first, left_count)
    right_area = range_surface_area(first + left_count, right_count)
    left_area * left_count.to_f + right_area * right_count.to_f
  end

  def range_surface_area(first, count)
    tri = @triangles[first]
    min_x = tri.min_x
    min_y = tri.min_y
    min_z = tri.min_z
    max_x = tri.max_x
    max_y = tri.max_y
    max_z = tri.max_z
    i = first + 1
    last = first + count
    while i < last
      tri = @triangles[i]
      min_x = tri.min_x if tri.min_x < min_x
      min_y = tri.min_y if tri.min_y < min_y
      min_z = tri.min_z if tri.min_z < min_z
      max_x = tri.max_x if tri.max_x > max_x
      max_y = tri.max_y if tri.max_y > max_y
      max_z = tri.max_z if tri.max_z > max_z
      i += 1
    end
    dx = max_x - min_x
    dy = max_y - min_y
    dz = max_z - min_z
    2.0 * (dx * dy + dx * dz + dy * dz)
  end

  def sort_range_by_axis(first, count, axis)
    quicksort(first, first + count - 1, axis)
  end

  def quicksort(lo, hi, axis)
    return if lo >= hi

    i = lo
    j = hi
    pivot = @triangles[(lo + hi) / 2].centroid_axis(axis)
    while i <= j
      i += 1 while @triangles[i].centroid_axis(axis) < pivot
      j -= 1 while @triangles[j].centroid_axis(axis) > pivot
      if i <= j
        tmp = @triangles[i]
        @triangles[i] = @triangles[j]
        @triangles[j] = tmp
        i += 1
        j -= 1
      end
    end
    quicksort(lo, j, axis) if lo < j
    quicksort(i, hi, axis) if i < hi
  end

  def axis_hit?(origin, dir, min_v, max_v)
    if dir > -EPSILON && dir < EPSILON
      return false if origin < min_v || origin > max_v
      return true
    end

    inv = 1.0 / dir
    t0 = (min_v - origin) * inv
    t1 = (max_v - origin) * inv
    if t0 > t1
      tmp = t0
      t0 = t1
      t1 = tmp
    end
    @bounds_t_min = t0 if t0 > @bounds_t_min
    @bounds_t_max = t1 if t1 < @bounds_t_max
    return false if @bounds_t_max < @bounds_t_min
    true
  end
end

class SphereBvh < TriangleBvh
end
