Rails.application.routes.draw do
  # One address for the site (SiteHost), so a session is never split. 308 keeps the method and the data of a form sent
  constraints(->(request) { SiteHost.current.sends_away?(request) }) do
    to_the_site_host = ->(status) { redirect(status:) { |_params, request| SiteHost.current.url_for(request) } }
    match "(*path)", to: to_the_site_host.call(301), via: :get, format: false
    match "(*path)", to: to_the_site_host.call(308), via: %i[post put patch delete], format: false
  end

  devise_for :users, controllers: {
    passwords: "users/passwords",
    registrations: "users/registrations",
    sessions: "users/sessions"
  }
  root to: "pages#home"

  # The error pages (ErrorsController), shown by Rails for any error once config.exceptions_app points here
  ErrorsController::PAGES.each_key do |status|
    match status.to_s, to: "errors#show", via: :all, defaults: { status: status }
  end
  get "legal", to: "legal_notices#show", as: :legal_notice
  # What a page missed on a live stream of a game table (LiveStreamJournal)
  resources :live_stream_messages, only: :index
  resources :game_tables, only: %i[index new create show edit destroy] do
    # The steps of the creation of a draft (app/controllers/game_tables/). The first one of a new table is
    # GameTablesController#new; the maps come with their milestone
    scope module: :game_tables do
      resource :details, only: %i[edit update]
      # The rules of the table saved from the settings of the game room
      resource :settings, only: :update
      # The window of the settings of the table, one section at a time (TableSettingsSections): opened from the gear of
      # « Mes tables », a page when opened directly
      resources :table_settings, only: %i[show update], param: :section
      # « Préparer ma campagne »: its NPCs and enemies, its spells and items, its maps, one tab each (?tab=), and its
      # rules in the window of its settings
      resource :preparation, only: %i[show update]
      # What the table holds, under its description in « Mes tables »: a lazy frame, never loaded where it is
      # hidden
      resource :preparation_summary, only: :show
      # The whole catalog of its template, in a window: an entry picked is listed (copied for the table)
      resource :catalog_picker, only: :show
      # Its changes applied to the characters already made (their copies of the spells and items)
      resource :catalog_application, only: :create
      # One spell or item of that catalog, in a window: seen and changed for the table (its copy, same key), or added;
      # its switch offers it to the players or turns it off (offer)
      resources :catalog_entries, only: %i[new create edit update destroy], param: :key do
        resource :offer, only: :update, controller: "catalog_offers"
      end
      # The NPCs and enemies of the table, listed on « Préparer ma campagne »: each one opens in a window (npcs), added
      # from the bestiary of the catalog (copied) or from nothing
      resources :npcs, only: %i[new create edit update destroy] do
        resource :avatar, only: %i[update destroy], controller: "npc_avatars"
        # What it carries, from the card of its turn in the game room: the items given to it, one more or one fewer,
        # or taken away
        resources :inventory_items, only: %i[index update destroy], controller: "npc_inventory_items" do
          # Handed to another creature or to a player's character by the game master
          resource :transfer, only: :create, controller: "npc_item_transfers"
        end
        # What play changes on it, from the tab « En jeu » of its window, placed on the board or not: its hit points
        # and its temporary hit points, its conditions
        resource :hit_points, only: :update, controller: "npc_hit_points"
        resources :conditions, only: %i[create update destroy], param: :key, controller: "npc_conditions"
      end
      # The creatures at 0 hit points, deleted at once (« Supprimer les vaincus »)
      resource :defeated_npcs, only: :destroy
      resource :bestiary, only: :show
      # The maps of the table, listed on « Préparer ma campagne »: each one copied from « Mes cartes » (maps), changed in
      # the map editor (its drawing and its picture saved like those of a map of « Mes cartes »), or, sent as an image
      # before the editor, in a window
      resource :board_map, only: %i[create update destroy] do
        resource :layout, only: :update, module: :board_maps
        resource :editor, only: :show, module: :board_maps
        resource :event, only: :update, module: :board_maps
        resource :event_move, only: :update, module: :board_maps
      end
      resources :board_tokens, only: %i[create update destroy] do
        # A token dragged on the board: the game master moves any, a player their character and its companions
        resource :move, only: :update, module: :board_tokens
        # The hit points of a creature in play, changed by the game master from its quick sheet
        resource :hit_points, only: :update, module: :board_tokens
        # An attack of a creature rolled by the game master from its quick sheet: to hit, or its damage
        resource :attack_roll, only: %i[new create], module: :board_tokens
        # The window of the game master's actions for a fighter of the turns: the one who plays, or a creature that
        # reacts
        resource :action_window, only: :show, module: :board_tokens
        # A creature of the game master casts a spell: the players who may counter it are offered their reaction
        resource :spell_announcement, only: :create, module: :board_tokens
        # The conditions of a creature in play, added and removed by the game master from its quick sheet
        resources :conditions, only: %i[create update destroy], param: :key, module: :board_tokens
        # What is left of a turn besides the moves: marked used by the player, given back by the game master
        resources :turn_actions, only: %i[create destroy], param: :key, module: :board_tokens
        # A weapon attack of a player on their turn, from the window « Attaquer » (TurnAttacks::WeaponAttack)
        resource :weapon_attack, only: %i[new create], module: :board_tokens
        # Its dice of damage, rolled by the player after a hit (TurnAttacks::WeaponDamage)
        resource :weapon_damage, only: :create, module: :board_tokens
        # A general action of a player on their turn (« Foncer », an improvised one), from the window « Actions »
        resource :general_action, only: %i[new create], module: :board_tokens
        resource :item_use, only: %i[new create], module: :board_tokens
        resource :weapon_swap, only: :create, module: :board_tokens
        resource :spell_cast, only: :create, module: :board_tokens
        # The reaction of a player out of their turn, from the window « Réaction » of their card: an attack of
        # opportunity, a spell cast out of the turn or a reaction described in the player's own words
        resource :reaction, only: :new, module: :board_tokens
        resource :opportunity_attack, only: :create, module: :board_tokens
        resource :reaction_cast, only: :create, module: :board_tokens
        resource :described_reaction, only: :create, module: :board_tokens
      end
      resource :board_clearing, only: :create
      resources :game_maps, only: %i[new create edit update destroy], path: "maps" do
        resource :layout, only: :update, module: :game_maps
        resource :picture, only: %i[create destroy], module: :game_maps
        resources :creatures, only: :create, module: :game_maps
      end
      # The summary holds the invitation link, and a new link replaces it from there
      resource :summary, only: %i[show update]
      resource :invite_token, only: :update
      # Invited by their username, from the summary (the id of destroy is the one of the participation)
      resources :player_invitations, only: %i[create destroy]
      # Usernames suggested while typing the one to invite (JSON)
      resources :player_suggestions, only: :index
      # The invited player answers from "My tables": accept (update) or decline (destroy)
      resource :invitation_answer, only: %i[update destroy]
      # A player who joined the table while its game master prepares it waits here (sent on to their character once
      # the table is ready)
      resource :waiting_room, only: :show
      # The character of the player, made before joining the game: new leads to the step to fill in, then each step
      # of the creation shows and saves the draft (/game_tables/:id/character/steps/:step, CharacterCreationSteps)
      resource :character, only: :new
      # draft: the step saved in the background while it is filled (autosave_controller.js)
      resources :character_steps, only: %i[show update], path: "character/steps", param: :step do
        patch :draft, on: :member
      end
      # The picture of that character while it is made: the draft is saved first if it was not yet
      resource :character_avatar, only: %i[update destroy], path: "character/avatar", controller: "/characters/avatars"
      # "Roll the dice" of the abilities on that sheet: the server rolls, nothing is stored (JSON)
      resource :ability_roll, only: :create
      # The sheet of a character from the game room, in its window: any player's for the game master, their own for a
      # player
      resources :character_sheets, only: :show
      # The notes of the game master on that character, at the end of « Détails » of its window
      resources :character_notes, only: :update
      # Every spell of the table, read by the game master from the bar of the room: the cards of « Changer mes sorts »
      resource :grimoire, only: :show
      # A heavy panel of the game room, loaded when it is opened (RoomPanelsHelper::LOADED_ON_OPENING)
      resources :room_panels, only: :show
      # The game master gives an item of the catalog of the table to a player, from the game room
      resource :item_gift, only: :create
      resource :money_gift, only: :create
      # A player takes one of an item out of their inventory, from the game room (the last one removes its line)
      resources :inventory_items, only: %i[update destroy] do
        # The game master reveals the curse of an item a player carries, or lifts it; makes it sentient (its persona)
        resource :curse, only: %i[update destroy], controller: "item_curses"
        resource :sentience, only: %i[edit update destroy], controller: "item_sentiences"
        # The game master changes how many a player carries, or takes the whole item away (starting equipment too)
        resource :quantity, only: :update, controller: "item_quantities"
        resource :removal, only: :create, controller: "item_removals"
        # The game master equips it or takes it off
        resource :equipment, only: :update, controller: "item_equipments"
        # Handed to the character of another player: by its player, or moved by the game master
        resource :gift, only: :create, controller: "own_item_gifts"
        resource :transfer, only: :create, controller: "item_transfers"
      end
      # A player takes an amount out of a value kept with their inventory (gold pieces spent), from the game room
      resources :inventory_values, only: :update, param: :key
      # Its coins given to other players: the same form as the purse spent, another button (PATCH like it)
      resource :purse, only: :update do
        patch :gift, to: "purse_gifts#create"
      end
      # Who is within reach of a player's character, asked again each time « Donner » opens (items or coins)
      resource :hand_over_receivers, only: :show
      # A player changes the spells of their character, from the game room (whenever they like, said in the chat)
      resource :spell_choice, only: %i[edit update]
      # The deck of spells of a character, loaded once « Sorts » opens it (game_rooms/_spell_deck_on_opening)
      resource :spell_deck, only: :show
      # The spells a player keeps at hand above their turn card, put there or taken out from « Grimoire »
      resource :spell_hand, only: :update
      # A player uses a spell of their deck out of a fight (slot, concentration, a line in the feed)
      resource :spell_use, only: :create
      resource :spellbook_copy, only: :create
      resource :weapon_mastery_choice, only: %i[edit update]
      resource :class_choice, only: %i[edit update]
      # The game master gives the next level to a player's character; the player then makes the choices of that level
      resource :level_grant, only: :create
      resource :experience_gift, only: :create
      resource :level_up, only: %i[new create]
      # What changes on a player's character during the game, saved: hit points, temporary hit points, inspiration
      # (the game master for any player, a player for their own), and a long rest (the game master)
      resources :character_vitals, only: :update do
        post :long_rest, on: :member
        post :short_rest, on: :member
        post :death_save, on: :member
        post :hit_die, on: :member
        resources :resources, only: :update, param: :key, controller: "character_resources"
        resources :spell_slots, only: :update, param: :level, controller: "character_spell_slots"
        resource :unarmored_defense, only: :update
        resources :conditions, only: %i[create update destroy], param: :key, controller: "character_conditions"
        resource :concentration, only: :destroy, controller: "character_concentrations"
        # The rage of a barbarian taken or ended from its card (CharacterStances)
        resource :stance, only: %i[create destroy], controller: "character_stances"
        # The damage defenses ticked by hand by the game master (CharacterDamageDefenses)
        resource :damage_defenses, only: :update, controller: "character_damage_defenses"
      end
      # The feed of the game room: a message typed at the table (GameRoom, ChatMessage)
      resources :chat_messages, only: :create do
        # « Annuler » of the game master on a line of the feed (FeedUndos)
        resource :undoing, only: :create, module: :chat_messages
        # The answer of a player to a creature that hit their character, out of its turn (ReactionOffers)
        resource :reaction, only: %i[create destroy], module: :chat_messages
      end
      # A roll of dice from the panel « Dés », rolled by the server and written in the feed (DiceRollRecorder)
      resource :dice_roll, only: :create
      # A roll the game master asks from the game room, and the answer of each player (RollRequests)
      resources :roll_requests, only: %i[create update destroy]
      resources :roll_difficulties, only: :index
      resources :roll_creatures, only: :index
      resources :roll_request_answers, only: :update
      resource :turn_by_turn, only: %i[create update destroy]
      resource :player_initiative, only: :create
      # « Lancer pour eux » of the panel of the initiatives, during the preparation (TurnByTurns::PlayersInitiatives)
      resource :players_initiatives, only: :create
      resource :turn_order, only: :update
      resource :next_turn, only: :create
      # « Ignorer » of the game master's card when a character leaves the reach of creatures (game_rooms/_make_react)
      resource :creature_reactions, only: :destroy
      # « Fin de tour » of a player, on the turn of their character or of one of its companions
      resource :turn_end, only: :create
      # What the game room shows someone, asked again by their page after a lost connection (RoomResync)
      resource :room_state, only: :show
      # The music the game master plays to the table (JukeboxPlayer)
      resource :jukebox, only: :update
      # The token that lets someone of the table into its video call (LiveKit, VideoCalls::AccessToken)
      resource :video_token, only: :create
      # The game master cuts the microphone of someone for the whole table (VideoCalls::RoomAdmin)
      resource :video_mute, only: :create
      # Someone starts or ends an aside in the call, announced to the others by our server
      resource :video_aside, only: :update
    end
  end
  # The invitation link given to the players: the page shows the table, join makes the user a player
  resources :invitations, only: :show, param: :token do
    post :join, on: :member
  end
  # The characters of a player on all their tables (« Mes personnages »): the list, the sheet of one of them, and its
  # identity and description changed once it is complete
  resources :characters, only: %i[index show edit update] do
    # Its picture, changed on its page "Change" (complete)
    resource :avatar, only: %i[update destroy], module: :characters
  end

  # The maps of a game master (« Mes cartes »), drawn in the map editor
  resources :map_templates, only: %i[index create edit update destroy] do
    resource :layout, only: :update, module: :map_templates
    resource :picture, only: %i[create destroy], module: :map_templates
  end

  # The templates of a game master (the template editor): the list (theirs, then the predefined ones), the page of
  # one of them (rename, delete), and "Duplicate", which makes one of theirs from another
  resources :sheet_templates, only: %i[index show update destroy] do
    resource :duplicate, only: :create, module: :sheet_templates
    # The fields of the character sheet, by section, then the form of one of them (named by its key)
    resources :fields, only: %i[index edit update], module: :sheet_templates, param: :key
    # The name of a creation step, the only change of a step in a template duplicated from a working one (its steps
    # and their order stay: its computing rules rely on them)
  end

  # What waits for an answer (the bell of the navigation): friend requests, invitations to a table
  resource :notifications, only: :show do
    resource :bell, only: :show, module: :notifications
  end

  # Settings: one address per section, so the section menu is made of plain links
  get "settings", to: "settings/sections#index", as: :settings
  namespace :settings do
    resource :display, only: :show
    resource :locale, only: :update
    resource :account, only: :show
    resource :avatar, only: %i[update destroy]
    resource :username, only: :update
    resource :email, only: :update
    # The friends, the requests received and sent. A friendship is asked (create), accepted by the user asked
    # (update), then refused, cancelled or removed (destroy)
    resource :friends, only: :show
    resources :friendships, only: %i[create update destroy]
    resources :friend_suggestions, only: :index
    resource :security, only: :show
    resource :password, only: :update
    resource :legal_notice, only: :show
  end

  # Component gallery to review the design system in both themes. Never routed in production
  get "dev/components", to: "dev/components#show", as: :dev_components if Rails.env.local?
  # Define your application routes per the DSL in https://guides.rubyonrails.org/routing.html

  # Reveal health status on /up that returns 200 if the app boots with no exceptions, otherwise 500.
  # Can be used by load balancers and uptime monitors to verify that the app is live.
  get "up" => "rails/health#show", as: :rails_health_check

  # Render dynamic PWA files from app/views/pwa/* (remember to link manifest in application.html.erb)
  # get "manifest" => "rails/pwa#manifest", as: :pwa_manifest
  # get "service-worker" => "rails/pwa#service_worker", as: :pwa_service_worker

  # Defines the root path route ("/")
  # root "posts#index"
end
