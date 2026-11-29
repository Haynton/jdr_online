# How the game master invites players (game_tables/summaries/_invitation): the menu « Partager » of the link, the field
# of the username and its list of players (game_tables/player_suggestions/_list)
module TableInvitationsHelper
  # Without JavaScript, the two ways under the field; with it, a menu under the button « Partager », opened by it
  # (share_menu_controller.js, data-open), 4 px around its lines so that their hover keeps away from its edges
  SHARE_MENU_CLASSES = %w[
    flex basis-full flex-wrap gap-1
    scripted:absolute scripted:top-12 scripted:right-0 scripted:z-20 scripted:hidden scripted:w-60 scripted:flex-col
    scripted:rounded-xl scripted:bg-surface scripted:p-1 scripted:shadow-lg scripted:ring-1 scripted:ring-line
    scripted:data-open:flex
  ].join(" ").freeze
  SHARE_MENU_ITEM_CLASSES = %w[
    flex w-full items-center gap-3 rounded-lg px-3 py-2 text-left text-sm text-ink hover:bg-surface-raised
    focus-visible:outline-2 focus-visible:-outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze

  def share_menu_classes
    SHARE_MENU_CLASSES
  end

  def share_menu_item_classes
    SHARE_MENU_ITEM_CLASSES
  end

  # The list closes when the focus or a click leaves the field and its list, or with Escape
  def player_picker_data(game_table, back_to)
    { controller: "player-picker",
      player_picker_url_value: game_table_player_suggestions_path(game_table),
      player_picker_back_to_value: back_to,
      action: "keydown.esc@window->player-picker#closeWithEscape click@window->player-picker#closeFromOutside " \
              "focusin@window->player-picker#closeFromOutside" }
  end

  # Safari offered the logins saved on the device (its passwords window covered the list): it reads a field named
  # username as the one of a login, even as a search field. A name and an id without « user » (recipient, read by
  # GameTables::PlayerInvitationsController), and the marks the password managers read to leave a field alone.
  # autocomplete off: the browser's own memory of typed values would cover the list of the app
  def player_picker_input_options
    { type: "search", autocomplete: "off", name: "player_invitation[recipient]", id: "invitation-recipient",
      data: { player_picker_target: "input", action: "focus->player-picker#suggest input->player-picker#suggest",
              **ignored_by_password_managers },
      placeholder: t("game_tables.summaries.invitation.by_username_placeholder"),
      aria: { describedby: "invite-by-username-hint", expanded: "false", controls: "player-suggestions" } }
  end
end
