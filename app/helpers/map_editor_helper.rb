# What the map editor reads from the page (map_editor_controller.js) and how its panel opens: the drawing and the
# picture of the map, its texts, the way it is made, the maps ready to use (MapPresets). The look of the editor (the
# classes of its tools, its bar): MapTemplatesHelper
module MapEditorHelper
  # The size of a cell of a drawn map, in units of its SVG (map_editor/square_grid.js, cellSize)
  MAP_CELL_SIZE = 24

  # What the preview of a map ready to use draws in « Mes cartes » (map_preview_controller.js)
  def map_preset_preview_data(preset)
    { controller: "map-preview", map_preview_layout_value: preset.layout.to_json,
      map_preview_columns_value: preset.columns, map_preview_rows_value: preset.rows }
  end

  # Its whole grid in its preview
  def map_preset_view_box(preset)
    "0 0 #{preset.columns * MAP_CELL_SIZE} #{preset.rows * MAP_CELL_SIZE}"
  end

  # How the map is made: drawn, or played on a picture of one's own (its layout says so)
  def map_making_mode(map_template)
    map_template.layout_in_database["mode"] || "draw"
  end

  def map_picture_mode?(map_template)
    map_making_mode(map_template) == "picture"
  end

  # The editor works on a map of « Mes cartes » or on its copy in a table (GameMap): the same drawing, the same
  # picture, at their own addresses (a map of a table under its table)
  def map_editor_record(map)
    map.is_a?(GameMap) ? [map.game_table, map] : [map]
  end

  # The tabs of the panel (decision of 29 November, named like the menus of a city builder): « Construire » (the
  # floors, the walls, the objects, or the picture of the map), and for a map of a table « Mise en scène » (its
  # characters, its non-player characters and enemies, its events to come)
  def map_editor_tabs(map)
    tabs = [["build", t("map_templates.editor.build_tab")]]
    map_of_table?(map) ? tabs + [["scene", t("map_templates.editor.scene_tab")]] : tabs
  end

  # A map of a table (GameMap), not of « Mes cartes »: it knows its table, so its game. Only there the tab « Mise en
  # scène » (its characters, its events), the brush « Zones bloquantes » (where tokens will move, MapPassage)
  def map_of_table?(map)
    map.is_a?(GameMap)
  end

  # What the map editor needs (map_editor_controller.js): the drawing, the grid, where to save it, its texts
  def map_editor_data(map_template)
    { controller: "map-editor", action: "turbo:morph@document->map-editor#drawEverything",
      map_editor_layout_value: map_template.layout_in_database.to_json,
      map_editor_columns_value: map_template.columns, map_editor_rows_value: map_template.rows,
      map_editor_url_value: polymorphic_path([*map_editor_record(map_template), :layout]),
      map_editor_figure_labels_value: map_editor_figure_labels.to_json,
      map_editor_picture_url_value: map_picture_url(map_template),
      map_editor_token_characters_value: map_token_characters(map_template).to_json,
      map_editor_event_labels_value: map_event_labels(map_template).to_json,
      **map_editor_creature_data(map_template), **map_editor_texts }
  end

  # The names of the events of the game of the table ({ key => label }), for the menu of an event put; none on a map of
  # « Mes cartes »
  def map_event_labels(map)
    return {} unless map_of_table?(map)

    map.game_table.map_events.to_h { |event| [event["key"], event["label"]] }
  end

  # Where a creature of the bestiary is copied when its first token is put, and what is said when it fails: a map of a
  # table only
  def map_editor_creature_data(map)
    return {} unless map_of_table?(map)

    { map_editor_creature_url_value: game_table_game_map_creatures_path(map.game_table, map),
      map_editor_copy_failed_message_value: t("map_templates.editor.copy_failed") }
  end

  # What the editor draws of each non-player character and enemy of the table on its tokens: { id => { name, kind } },
  # and whether it stands once a map (one_of_a_kind, Character#one_of_a_kind?). None on a map of « Mes cartes »
  def map_token_characters(map)
    return {} unless map_of_table?(map)

    characters = map.game_table.characters.placeable_on_the_board.includes(avatar_attachment: :blob)
    characters.to_h do |character|
      [character.id, { name: character.name, kind: character.kind, picture: board_token_picture(character),
                       one_of_a_kind: (true if character.one_of_a_kind?) }.compact]
    end
  end

  # A preview on its card of « Mes cartes »: something drawn, or its picture; a map still empty keeps its icon
  def map_preview?(map_template)
    return map_template.picture.attached? if map_picture_mode?(map_template)

    map_template.layout_in_database.values_at("floors", "edges", "objects").any?(&:present?)
  end

  # What the preview draws (map_preview_controller.js): the drawing, the grid, the picture
  def map_preview_data(map_template)
    { controller: "map-preview", map_preview_layout_value: map_template.layout_in_database.to_json,
      map_preview_columns_value: map_template.columns, map_preview_rows_value: map_template.rows,
      map_preview_picture_url_value: map_picture_url(map_template) }
  end

  # Its whole grid in its preview
  def map_template_view_box(map_template)
    "0 0 #{map_template.columns * MAP_CELL_SIZE} #{map_template.rows * MAP_CELL_SIZE}"
  end

  # The picture of a map played on a picture of one's own, nothing when it has none yet
  def map_picture_url(map_template)
    url_for(map_template.picture) if map_template.picture.attached?
  end

  # The texts the editor writes or asks: the number of degrees and the time are written by the page, in the place of
  # their marks
  def map_editor_texts
    { map_editor_save_failed_message_value: t("map_templates.editor.save_failed"),
      map_editor_rotation_label_value: t("map_templates.editor.rotate", degrees: "__degrees__"),
      map_editor_brush_label_value: t("map_templates.editor.brush", size: "__size__"),
      map_editor_brush_hint_value: t("map_templates.editor.brush_hint", size: "__size__"),
      map_editor_saving_label_value: t("map_templates.editor.saving"),
      map_editor_saved_label_value: t("map_templates.editor.saved", time: "__time__"),
      map_editor_shrink_question_value: t("map_templates.editor.shrink_question"),
      map_editor_clear_question_value: t("map_templates.editor.clear_question") }
  end
end
