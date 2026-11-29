require "test_helper"

# The Spells step of the creation of a character: the spells of the class and of the level, chosen, copied into the
# character, checked by the server, shown on the summary
class CharacterSpellsTest < ActionDispatch::IntegrationTest
  setup do
    game_master = User.create!(email: "julien@example.com", username: "Julien", password: TEST_PASSWORD)
    @player = User.create!(email: "player@example.com", username: "player", password: TEST_PASSWORD, locale: "fr")
    sheet_template = EquipmentSpellsTemplateBuilder.create_template
    @game_table = GameTable.create!(name: "La Crypte", status: GameTable::READY_STATUS, sheet_template: sheet_template,
                                    template_snapshot: sheet_template.snapshot)
    @game_table.participations.create!(user: game_master, role: :game_master)
    @game_table.participations.create!(user: @player, role: :player)
    sign_in @player
  end

  test "the step offers the cantrips and the spells of the class up to the highest level it can cast" do
    choose_class("Mage")
    get spells_step_path

    assert_response :success
    assert_select "button[data-spell-hand-target=partButton][data-row=cantrips]", text: /Sorts mineurs\s+0\/2/
    assert_select "button[data-spell-hand-target=partButton][data-row=prepared]", text: /Sorts préparés/
    assert_select "input[type=checkbox][name=?][value=?]", "character[spell_keys][]", "fire-bolt"
    assert_select "input[type=checkbox][name=?][value=?]", "character[spell_keys][]", "magic-missile"
    assert_select "input[value=blur]", count: 0
    assert_select "input[value=bless]", count: 0
    assert_select "span[role=status]", text: "2 à choisir", count: 2
    assert_select "label[for$=magic_missile]", text: /Projectile magique/
    assert_select "button[hidden][aria-haspopup=dialog][data-action='spell-card-dialog#open']", text: /Lire la carte/
    assert_select "dialog[aria-labelledby=spell-card-title]", count: 1
    # The search filters in the page: never sent with the step
    assert_select "input#spell_search[type=search]:not([name])"
    assert_select "li[data-spell-hand-target=card][data-search=?]", "projectile magique"
    assert_select "section[data-row=cantrips] p", text: /Vous pourrez en remplacer un à chaque niveau gagné\./
    assert_select "section[data-row=prepared] p", text: /Vous pourrez changer toute la liste après chaque repos long\./
  end

  test "the intents of the template sort the cards, each with its number, and each card says its own" do
    choose_class("Mage")
    get spells_step_path

    assert_select "button[data-spell-hand-target=intent][aria-pressed=true]", text: /Tout\s+5/
    assert_select "button[data-spell-hand-target=intent][data-value=Attaquer]", text: /Attaquer\s+2/
    assert_select "button[data-spell-hand-target=intent][data-value=Soigner]", text: /Soigner\s+0/
    assert_select "li[data-spell-hand-target=card][data-intents=Explorer]", count: 2
  end

  test "the spells chosen are copied into the character and shown on the summary" do
    choose_class("Mage")
    patch spells_step_path, params: { character: { spell_keys: ["", "fire-bolt", "light", "magic-missile", "shield"] } }

    spells = character.spells
    assert_equal %w[fire-bolt light magic-missile shield], spells.pluck("key")
    missile = spells.find { |spell| spell["key"] == "magic-missile" }
    assert_equal "Projectile magique", missile["name"]
    assert_equal "Évocation", missile.dig("properties", "school")

    patch game_table_character_step_path(@game_table, "description"), params: { character: { name: "Elara" } }
    follow_redirect!
    # The spells are not listed on the summary (decision of 29 November): only the numbers of the spellcasting
    assert_no_match(/Projectile magique/, css_select("main").text)
    assert_select "h4#spell-slots-title", text: "Emplacements de sorts"
    assert_select "section[aria-labelledby=spell-slots-title] dd", text: "2"
    # Their help in a tooltip, and for screen readers
    assert_select "section[aria-labelledby=spell-slots-title][title=?]", "Rendus après un repos long."
  end

  test "a spell not offered, or more spells than allowed, are refused" do
    choose_class("Mage")
    patch spells_step_path, params: { character: { spell_keys: %w[fire-bolt light mage-hand bless] } }

    assert_response :unprocessable_content
    assert_select "[role=alert]", text: /Un sort choisi n'est pas proposé à votre classe et à votre niveau\./
    assert_select "[role=alert]",
                  text: /Trop de sorts choisis dans «[[:space:]]Sorts mineurs[[:space:]]»[[:space:]]: 2 au plus\./
    assert_select "span[role=status][data-invalid]", text: "Trop de sorts : 3 sur 2"
    assert_empty character.spells
  end

  test "going on with spells still to pick is refused; leaving the step saves them" do
    choose_class("Mage")
    patch spells_step_path, params: { character: { spell_keys: %w[fire-bolt light magic-missile] } }

    assert_response :unprocessable_content
    assert_select "[role=alert]", text: /Il manque 1 sort dans «[[:space:]]Sorts préparés[[:space:]]»\./
    assert_empty character.spells

    patch spells_step_path, params: { go_to: "equipment", character: { spell_keys: %w[fire-bolt light magic-missile] } }
    assert_equal %w[fire-bolt light magic-missile], character.spells.pluck("key")
  end

  test "unticking every spell empties the list" do
    choose_class("Mage")
    patch spells_step_path, params: { go_to: "equipment", character: { spell_keys: %w[fire-bolt] } }
    assert_equal %w[fire-bolt], character.spells.pluck("key")
    patch spells_step_path, params: { go_to: "equipment", character: { spell_keys: [""] } }

    assert_empty character.spells
  end

  test "changing the class keeps only the spells the new one offers" do
    choose_class("Mage")
    patch spells_step_path, params: { go_to: "class", character: { spell_keys: %w[light magic-missile] } }
    choose_class("Prêtre")

    assert_equal %w[light], character.spells.pluck("key")
  end

  private

  # The class, then the equipment step, which comes before the spells: the gold, the option with nothing to pick
  def choose_class(option)
    patch game_table_character_step_path(@game_table, "class"), params: { character: { sheet: { class: option } } }
    patch game_table_character_step_path(@game_table, "equipment"),
          params: { character: { sheet: { class_equipment: { option: "b" } } } }
  end

  def spells_step_path
    game_table_character_step_path(@game_table, "spells")
  end

  def character
    @player.participations.find_by!(game_table: @game_table).reload.character
  end
end
