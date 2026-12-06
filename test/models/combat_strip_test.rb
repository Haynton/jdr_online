require "test_helper"

# The order of initiative of the strip of the fighters (CombatStrip): each fighter its own roll, enemies of the same
# kind too, the latest roll of the panel « Dés » first, else the simulated one
class CombatStripTest < ActiveSupport::TestCase
  setup do
    owner = User.create!(email: "maitre@example.com", username: "maitre", password: TEST_PASSWORD)
    @game_table = GameTableCreator.new(user: owner, attributes: { name: "La Crypte" },
                                       sheet_template: SheetTemplate.create!(name: "Fantasy", locale: "fr")).call
    @first_goblin = @game_table.characters.create!(kind: :monster, name: "Guerrier gobelin")
    @second_goblin = @game_table.characters.create!(kind: :monster, name: "Guerrier gobelin 2")
    tokens = [@first_goblin, @second_goblin].each_with_index.map do |goblin, column|
      { "character_id" => goblin.id, "column" => column, "row" => 0 }
    end
    floors = (0..9).to_a.product((0..9).to_a).to_h { |column, row| ["#{column},#{row}", "room"] }
    tavern = @game_table.game_maps.create!(name: "Taverne", columns: 10, rows: 10,
                                           layout: MapTemplate::BLANK_LAYOUT.merge("floors" => floors,
                                                                                   "tokens" => tokens))
    BoardMapChanger.new(@game_table, tavern).call
    @strip = CombatStrip.new(GameRoom.new(@game_table.participations.find_by(role: :game_master)))
  end

  test "a player character on the board is a fighter once, as a player" do
    aria = player_character("Aria")
    @game_table.board_game_map.board_tokens.create!(character: aria, column: 5, row: 5, hidden: false)

    fighters = CombatStrip.new(GameRoom.new(@game_table.participations.find_by(role: :game_master))).groups
    assert_equal({ player: 1, enemy: 2 }, fighters.map(&:side).tally)
  end

  test "two enemies of the same kind keep their own roll" do
    roll_initiative(@second_goblin, 18)
    roll_initiative(@first_goblin, 3)

    assert_equal [["Guerrier gobelin 2", 18], ["Guerrier gobelin", 3]], initiatives
  end

  test "a roll written in the feed is not an initiative of the strip: only the token's counts" do
    ChatMessage.record_event(@game_table, :initiative_rolled, label: "Initiative", character: @first_goblin.name,
                                                              character_id: @first_goblin.id, notation: "1d20",
                                                              dice: [15], total: 15)

    assert_nil initiatives.to_h.fetch("Guerrier gobelin")
  end

  test "a fighter who has not rolled has no initiative and comes after those who have" do
    roll_initiative(@second_goblin, 2)

    assert_equal [["Guerrier gobelin 2", 2], ["Guerrier gobelin", nil]], initiatives
  end

  test "a band of the same name gives one place per creature, each with its own key, in the order they were put" do
    wolves = put_a_band_of_wolves([5, 6, 7])

    wolf_groups = game_master_strip.groups.select { |group| group.name == "Loup" }

    assert_equal wolves.map { |token| "token-#{token.id}" }, wolf_groups.map(&:key).sort_by { |key| key[/\d+/].to_i }
    assert_equal %w[Loup Loup Loup], wolf_groups.map(&:name)
  end

  test "a token hidden from the players is a place for the game master only" do
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    board_map = @game_table.board_game_map
    board_map.board_tokens.create!(character: wolf, column: 5, row: 5, hidden: false)
    board_map.board_tokens.create!(character: creature_like(wolf), column: 6, row: 5, hidden: true)
    player_character("Aria")
    player_strip = CombatStrip.new(GameRoom.new(@game_table.participations.find_by(role: :player)))

    assert_equal 2, game_master_strip.groups.count { |group| group.name == "Loup" }
    assert_equal 1, player_strip.groups.count { |group| group.name == "Loup" }
  end

  test "out of the turns, the tokens of a band follow the order they were put" do
    tokens = put_a_band_of_wolves([7, 5, 6])

    wolf_keys = game_master_strip.resting_groups.select { |group| group.name == "Loup" }.map(&:key)

    assert_equal tokens.map { |token| "token-#{token.id}" }, wolf_keys
  end

  test "a creature renamed by the game master shows its new name" do
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    @game_table.board_game_map.board_tokens.create!(character: wolf, column: 5, row: 5)
    wolf.update!(name: "Croc-Blanc")

    assert_includes game_master_strip.groups.map(&:name), "Croc-Blanc"
  end

  test "on the same initiative, the tokens of a band follow the order they were put" do
    tokens = put_a_band_of_wolves([7, 5, 6])
    @game_table.board_game_map.board_tokens.where(id: tokens).update_all(initiative: 12)

    wolf_keys = game_master_strip.groups.select { |group| group.name == "Loup" }.map(&:key)

    assert_equal tokens.map { |token| "token-#{token.id}" }, wolf_keys
  end

  private

  def game_master_strip
    CombatStrip.new(GameRoom.new(@game_table.participations.find_by(role: :game_master)))
  end

  def player_character(name, status: :complete)
    player = User.create!(email: "#{name.downcase}@example.com", username: name.downcase, password: TEST_PASSWORD)
    participation = @game_table.participations.create!(user: player, role: :player)
    participation.create_character!(game_table: @game_table, kind: :pc, status:, name:)
  end

  def put_a_band_of_wolves(columns)
    wolf = @game_table.characters.create!(kind: :monster, name: "Loup")
    columns.map do |column|
      @game_table.board_game_map.board_tokens.create!(character: creature_like(wolf), column:, row: 5)
    end
  end

  def roll_initiative(character, total)
    @game_table.board_game_map.board_tokens.where(character:).update_all(initiative: total)
  end

  def initiatives
    @strip.groups.map { |group| [group.name, group.initiative] }
  end
end
