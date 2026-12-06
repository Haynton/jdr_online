ENV["RAILS_ENV"] ||= "test"
require_relative "../config/environment"
# dotenv-rails reads .env in the tests too: a developer's real LiveKit keys would make every test reach LiveKit Cloud
# (a participation destroyed asks it to put someone out of the call) and show the call where the CI shows none. The
# tests that need a LiveKit server set a test one (LivekitEnvironment)
%w[LIVEKIT_URL LIVEKIT_API_KEY LIVEKIT_API_SECRET].each { |name| ENV.delete(name) }
require "rails/test_help"
# Helpers shared by several tests (a template with equipment and spells: EquipmentSpellsTemplateBuilder)
Rails.root.glob("test/support/**/*.rb").each { |support_file| require support_file }

module ActiveSupport
  class TestCase
    # Run tests in parallel with specified workers
    parallelize(workers: :number_of_processors)

    # Setup all fixtures in test/fixtures/*.yml for all tests in alphabetical order.
    fixtures :all

    # Long enough for the 12 characters rule (config.password_length in config/initializers/devise.rb)
    TEST_PASSWORD = "correct-horse-battery".freeze

    # One creature, one sheet (docs/fiches-creatures.md): a band of goblins is a goblin each. Another creature of the
    # same table, with the same name and the same sheet, as the bestiary makes them
    def creature_like(creature)
      creature.dup.tap(&:save!)
    end
  end
end

module ActionDispatch
  class IntegrationTest
    include Devise::Test::IntegrationHelpers

    # A heavy panel of the game room, as its frame asks for it once opened (GameTables::RoomPanelsController)
    def open_room_panel(game_table, panel)
      get game_table_room_panel_path(game_table, panel), headers: { "Turbo-Frame" => "game-room-panel-#{panel}-content" }
    end
  end
end
