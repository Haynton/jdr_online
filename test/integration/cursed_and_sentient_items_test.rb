require "test_helper"

# A cursed magic item (Cursable): its curse hidden from the player until the game master reveals it, an item attuned
# or worn that can't be given up while it lasts, lifted by the game master. A sentient magic item (Sentient): its
# persona rolled by the server, changed and saved by the game master, read by the player once shown
class CursedAndSentientItemsTest < ActionDispatch::IntegrationTest
  setup do
    template_file = Rails.root.join("db/seeds/sheet_templates/heroic_fantasy.fr.json")
    template = SheetTemplate.find_or_create_by!(JSON.parse(template_file.read(encoding: "UTF-8")))
    %w[items magic].each do |kind|
      Catalogs::Loader.new(Rails.root.join("db/seeds/catalogs/heroic_fantasy_#{kind}.fr.json")).call
    end
    @game_table = GameTable.new(name: "La Crypte", starting_level: 1, status: GameTable::READY_STATUS)
    @game_table.use_sheet_template(template)
    @game_table.save!
    @game_master = User.create!(email: "gm@example.com", username: "meneuse", password: TEST_PASSWORD, locale: "fr")
    @player = User.create!(email: "player@example.com", username: "joueur", password: TEST_PASSWORD, locale: "fr")
    @game_table.participations.create!(user: @game_master, role: :game_master)
    participation = @game_table.participations.create!(user: @player, role: :player)
    @character = participation.create_character!(game_table: @game_table, kind: :pc, status: :complete, name: "Brune",
                                                 sheet: { "class" => "Guerrier", "level" => 1, "strength" => 16 })
  end

  test "the curse stays hidden from the player until revealed, then lifted" do
    shield = give("shield-of-missile-attraction")
    assert shield.cursed?

    sign_in @player
    get game_table_character_sheet_path(@game_table, @character)
    assert_no_match "elle vous vise à sa place", response.body

    sign_in @game_master
    get game_table_character_sheet_path(@game_table, @character)
    assert_match "elle vous vise à sa place", response.body
    assert_match "Cachée au joueur", response.body
    patch game_table_inventory_item_curse_path(@game_table, shield)
    assert_redirected_to game_table_character_sheet_path(@game_table, @character, tab: "inventory")
    assert shield.reload.curse_revealed

    sign_in @player
    get game_table_character_sheet_path(@game_table, @character)
    assert_match "elle vous vise à sa place", response.body

    sign_in @game_master
    delete game_table_inventory_item_curse_path(@game_table, shield)
    assert_not shield.reload.cursed?
  end

  test "a cursed item attuned holds its bearer until the curse is lifted" do
    axe = give("berserker-axe")
    sign_in @player
    patch game_table_inventory_item_path(@game_table, axe), params: { attuned: "1" }, as: :turbo_stream
    assert axe.reload.attuned

    patch game_table_inventory_item_path(@game_table, axe), params: { attuned: "0" }, as: :turbo_stream
    assert axe.reload.attuned
    assert_match "Une force vous empêche de vous séparer", response.body
    delete game_table_inventory_item_path(@game_table, axe), as: :turbo_stream
    assert InventoryItem.exists?(axe.id)
    delete game_table_inventory_item_path(@game_table, axe), params: { whole: 1 }, as: :turbo_stream
    assert InventoryItem.exists?(axe.id)

    axe.lift_curse
    patch game_table_inventory_item_path(@game_table, axe), params: { attuned: "0" }, as: :turbo_stream
    assert_not axe.reload.attuned
  end

  test "only the game master of the table acts on a curse or a persona" do
    shield = give("shield-of-missile-attraction")
    sign_in @player
    patch game_table_inventory_item_curse_path(@game_table, shield)
    assert_response :not_found
    sign_in @player
    get edit_game_table_inventory_item_sentience_path(@game_table, shield)
    assert_response :not_found
    assert_not shield.reload.curse_revealed
  end

  test "the game master makes an item sentient, shown to the player when said" do
    ring = give("ring-of-protection")
    sign_in @game_master
    get edit_game_table_inventory_item_sentience_path(@game_table, ring)
    assert_response :success
    assert_select "select[name='item_sentience[traits][purpose]'] option", 10

    patch game_table_inventory_item_sentience_path(@game_table, ring), params: { item_sentience: persona(shown: "0") }
    assert_redirected_to game_table_character_sheet_path(@game_table, @character, tab: "inventory")
    assert_equal "Templier", ring.reload.sentience.dig("traits", "purpose")

    sign_in @player
    get game_table_character_sheet_path(@game_table, @character)
    assert_no_match "Templier", response.body

    sign_in @game_master
    patch game_table_inventory_item_sentience_path(@game_table, ring), params: { item_sentience: persona(shown: "1") }
    sign_in @player
    get game_table_character_sheet_path(@game_table, @character)
    assert_match "Templier", response.body
    assert_match "16 (+3)", response.body
  end

  test "a persona off its tables is refused, a roll saves nothing, and it can be taken away" do
    ring = give("ring-of-protection")
    sign_in @game_master
    patch game_table_inventory_item_sentience_path(@game_table, ring),
          params: { item_sentience: persona.merge(traits: { purpose: "Banquier" }) }
    assert_response :unprocessable_content
    assert_nil ring.reload.sentience

    patch game_table_inventory_item_sentience_path(@game_table, ring), params: { item_sentience: persona, roll: "1" }
    assert_response :success
    assert_nil ring.reload.sentience

    patch game_table_inventory_item_sentience_path(@game_table, ring), params: { item_sentience: persona }
    delete game_table_inventory_item_sentience_path(@game_table, ring)
    assert_nil ring.reload.sentience
  end

  test "a potion and a plain item never become sentient" do
    sign_in @game_master
    %w[potion-of-healing dagger].each do |key|
      get edit_game_table_inventory_item_sentience_path(@game_table, give(key))
      assert_response :not_found
      sign_in @game_master
    end
  end

  private

  def give(key)
    entry = Catalogs::TableCatalog.new(@game_table).entries("item").find_by!(key: key)
    @character.inventory_items.create!(InventoryItem.from_entry(entry, quantity: 1).attributes.compact)
  end

  def persona(shown: "1")
    { abilities: { intelligence: "12", wisdom: "10", charisma: "16" },
      traits: { alignment: "Loyal bon", communication: "Parole", senses: "Ouïe et vue à 18 mètres", purpose: "Templier" },
      notes: "Elle s'appelle Aube.", shown: shown }
  end
end
