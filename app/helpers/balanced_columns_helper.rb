# Two columns of blocks (the sections of « Capacités » in the window of a character sheet; decision of
# Anthony, 6 December: a grid of two columns inside each section left a hole beside a section of one line). The blocks
# keep their order, the first column read before the second (and above it on a phone), cut where the two are the
# closest in height. The columns are made by the server rather than by CSS columns: a line that folds out grows its
# own column only, nothing jumps to the other one
module BalancedColumnsHelper
  # blocks: in their order; height: gives the height of a block, in lines
  def balanced_columns(blocks, &)
    heights = blocks.map(&)
    heights_before = heights.each_with_object([0]) { |block_height, sums| sums << (sums.last + block_height) }
    first_column_size = (0..blocks.size).min_by do |count|
      [heights_before[count], heights_before.last - heights_before[count]].max
    end
    [blocks.first(first_column_size), blocks.drop(first_column_size)]
  end
end
