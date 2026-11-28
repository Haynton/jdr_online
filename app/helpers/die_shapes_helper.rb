# The drawing of a die in SVG, for the card of a roll in the game room (game_rooms/_dice_roll_animation): its outline
# with rounded corners (decision of 28 November) and its facets, light lines that stop on that rounded edge
module DieShapesHelper
  # The outline and the facets of each die, in a box of 100 × 100, and the middle of the face that carries its
  # number; a d100 is drawn as a d10, like the dice on a table. A d4, a d6 and a d8 show a single face, without
  # facets (decision of 28 November: the line inside the square was in the way)
  DIE_SHAPES = {
    4 => { outline: [[50, 8], [95, 88], [5, 88]], facets: [], number_y: 62 },
    6 => { outline: [[12, 12], [88, 12], [88, 88], [12, 88]], facets: [], number_y: 50 },
    8 => { outline: [[50, 4], [94, 50], [50, 96], [6, 50]], facets: [], number_y: 50 },
    10 => { outline: [[50, 4], [93, 42], [50, 96], [7, 42]], facets: ["7,42 50,62 93,42", "50,62 50,96"],
            number_y: 39 },
    12 => { outline: [[50, 5], [94, 37], [77, 92], [23, 92], [6, 37]],
            facets: ["50,31 71,46 63,71 37,71 29,46 50,31", "50,31 50,5", "71,46 94,37", "63,71 77,92", "37,71 23,92",
                     "29,46 6,37"],
            number_y: 53 },
    20 => { outline: [[50, 4], [91, 27], [91, 73], [50, 96], [9, 73], [9, 27]],
            facets: ["50,22 79,70 21,70 50,22", "50,4 50,22", "91,73 79,70", "9,73 21,70"], number_y: 55 }
  }.freeze
  # How far from each corner the outline starts to round it, in the box of 100
  CORNER_ROUNDING = 9

  # The outline of a die as an SVG path with rounded corners: each corner cut CORNER_ROUNDING away on both of its
  # sides, then joined by a curve that bends towards the corner
  def die_outline_path(outline)
    corners = outline.each_index.map { |index| rounded_corner(outline, index) }
    start = corners.first.first
    curves = corners.map { |before, corner, after| "L #{before.join(',')} Q #{corner.join(',')} #{after.join(',')}" }
    "M #{start.join(',')} #{curves.join(' ')} Z"
  end

  # The points of a facet, a line that ends on a corner of the die stopping on its rounded edge instead
  def die_facet_points(facet, outline)
    points = facet.split.map { |point| point.split(",").map(&:to_i) }
    points.map { |point| on_rounded_edge(point, outline).join(",") }.join(" ")
  end

  def on_rounded_edge(point, outline)
    index = outline.index(point)
    index ? middle_of_rounded_corner(outline, index) : point
  end

  def middle_of_rounded_corner(outline, index)
    before, corner, after = rounded_corner(outline, index)
    [0, 1].map { |axis| ((before[axis] + (2 * corner[axis]) + after[axis]) / 4.0).round(2) }
  end

  def rounded_corner(outline, index)
    corner = outline[index]
    [point_towards(corner, outline[index - 1]), corner, point_towards(corner, outline[(index + 1) % outline.size])]
  end

  def point_towards(corner, neighbour)
    distance = Math.hypot(neighbour[0] - corner[0], neighbour[1] - corner[1])
    share = CORNER_ROUNDING / distance
    [corner[0] + ((neighbour[0] - corner[0]) * share), corner[1] + ((neighbour[1] - corner[1]) * share)].map do |value|
      value.round(2)
    end
  end

  def die_shape(sides)
    DIE_SHAPES.fetch(sides == 100 ? 10 : sides)
  end
end
