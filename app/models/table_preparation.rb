# What a table holds beyond its template, for the page « Préparer ma campagne » (its tiles) and the summary of
# « Mes tables » (decision of 29 November: no list to tick, a summary of what exists; keeping the catalog of the
# template as it is is a normal choice, not a thing left to do). A plain Ruby object, read once per page
class TablePreparation
  CatalogChanges = Data.define(:modified, :added, :removed) do
    def none?
      [modified, added, removed].all?(&:zero?)
    end
  end

  # The tabs of the page and the facts of the summary, in the order of the work. "catalog": the spells and items
  ALL_TABS = %w[npcs catalog maps].freeze
  # The kinds of the tab "catalog", each with the part of the template that declares its fields
  CATALOG_FIELDS = { "spell" => "spell_fields", "item" => "item_fields" }.freeze

  def initialize(game_table)
    @game_table = game_table
  end

  # Without a bestiary nor spells and items in its template (« Plateau libre »), the page shows no empty tab for them
  def tabs
    ALL_TABS.select { |tab| tab != "catalog" || offers_catalog? }
  end

  # Creatures to add from the catalog of the template, or of the table
  def offers_bestiary?
    return @offers_bestiary if defined?(@offers_bestiary)

    @offers_bestiary = Catalogs::TableCatalog.new(@game_table).entries("monster").exists?
  end

  # Spells or items to remove or change, or a template that tells what a new one is made of (its fields): the game
  # master of « Horreur cosmique » creates items without a catalog of them
  def offers_catalog?
    return @offers_catalog if defined?(@offers_catalog)

    @offers_catalog = CATALOG_FIELDS.any? do |kind, fields|
      @game_table.current_template_fields(fields).any? || Catalogs::TableCatalog.new(@game_table).entries(kind).exists?
    end
  end

  # Its NPCs, its enemies and its companions: the creatures of the bestiary stay offered without being added
  def creature_count
    @creature_count ||= @game_table.npcs.count
  end

  def map_count
    @map_count ||= @game_table.game_maps.count
  end

  # The spells and the items together: entries of the template turned off for the table (removed, copied before or
  # not), copies of entries of the template still offered (modified), entries of its own (added)
  def catalog_changes
    @catalog_changes ||= CatalogChanges.new(**count_catalog_changes)
  end

  def accepted_player_count
    @game_table.participations.player.accepted.count
  end

  def pending_player_count
    @game_table.participations.player.pending.count
  end

  private

  def count_catalog_changes
    removed = removed_kinds_and_keys
    own_entries = @game_table.catalog_entries.pluck(:kind, :key).reject { |entry| removed.include?(entry) }
    template_keys = template_keys_of(own_entries)
    modified = own_entries.count { |kind_and_key| template_keys.include?(kind_and_key) }
    { modified: modified, added: own_entries.size - modified, removed: removed.size }
  end

  def removed_kinds_and_keys
    @game_table.disabled_catalog_keys.to_h.flat_map { |kind, keys| keys.to_a.map { |key| [kind, key] } }.to_set
  end

  def template_keys_of(own_entries)
    CatalogEntry.where(sheet_template_id: @game_table.sheet_template_id, key: own_entries.map(&:last))
                .pluck(:kind, :key).to_set
  end
end
