# The panel « Détails » of a character sheet (game_rooms/panels/_details; its sections:
# PlayerSheetPanelsHelper#own_detail_sections). Decision of Anthony, 6 December (« un gros trou »): one grid of four
# cells (two on a phone), each section as wide as its fields, so that two small sections sit side by side instead of
# leaving a hole beside a big one (grid-flow-dense fills the gaps); a field one cell, a list two (Langues), a long text
# the whole line. The classes are written in full: Tailwind never sees a class built from a number
module SheetDetailsHelper
  # Each width in cells: the place of the section in the grid of the panel, and the grid of its own fields
  SECTION_CLASSES = {
    1 => "col-span-1", 2 => "col-span-2", 3 => "col-span-2 @2xl:col-span-3", 4 => "col-span-full"
  }.freeze
  SECTION_GRID_CLASSES = {
    1 => "grid-cols-1", 2 => "grid-cols-2", 3 => "grid-cols-2 @2xl:grid-cols-3", 4 => "grid-cols-2 @2xl:grid-cols-4"
  }.freeze
  FIELD_CLASSES = { 1 => "", 2 => "col-span-2", 4 => "col-span-full" }.freeze

  def detail_section_classes(groups)
    SECTION_CLASSES.fetch(detail_section_cells(groups))
  end

  def detail_section_grid_classes(groups)
    SECTION_GRID_CLASSES.fetch(detail_section_cells(groups))
  end

  def detail_field_classes(group, field)
    FIELD_CLASSES.fetch(detail_field_cells(group, field))
  end

  private

  def detail_section_cells(groups)
    groups.sum { |group, fields| fields.sum { |field| detail_field_cells(group, field) } }.clamp(1, 4)
  end

  # A long text (the notes of « Plateau libre ») the whole line, a list two cells, any other field one
  def detail_field_cells(group, field)
    return 4 if group == :texts

    FieldTypes.of(field).wide_in_summary? ? 2 : 1
  end
end
