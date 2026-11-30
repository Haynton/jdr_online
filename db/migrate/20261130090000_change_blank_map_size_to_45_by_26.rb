# A new empty map starts at 45 × 26 cells instead of 28 × 21 (Anthony's request of 30 November): about the shape of
# a screen, with more room to draw. The editors still fit its rows to the screen when it opens
class ChangeBlankMapSizeTo45By26 < ActiveRecord::Migration[8.1]
  def change
    change_column_default :map_templates, :columns, from: 28, to: 45
    change_column_default :map_templates, :rows, from: 21, to: 26
  end
end
