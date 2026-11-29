# The window of the settings of a table (game_tables/table_settings/): its frame, its menu of sections and the partial
# of each section. The server chooses how it is drawn: a request for the frame of the window (Turbo-Frame header) gets
# the window, any other the whole page
module TableSettingsHelper
  FRAME = "table_settings".freeze
  # The partial of each section, written in full: a search for a partial finds who draws it
  SECTION_PARTIALS = {
    "general" => "game_tables/table_settings/general",
    "players" => "game_tables/table_settings/players",
    "characters" => "game_tables/table_settings/characters",
    "progression" => "game_tables/table_settings/progression",
    "game" => "game_tables/table_settings/game",
    "ai" => "game_tables/table_settings/ai"
  }.freeze
  # The icon of each section in the menu (Lucide)
  SECTION_ICONS = {
    "general" => "shared/icons/info",
    "players" => "shared/icons/users_round",
    "characters" => "shared/icons/venetian_mask",
    "progression" => "shared/icons/trending_up",
    "game" => "shared/icons/dices",
    "ai" => "shared/icons/sparkles"
  }.freeze
  # A link of the menu: the current section on surface-raised, in ink (muted falls under 4.5 there). In a row that
  # scrolls sideways on a phone, a column from 640 px
  MENU_LINK_CLASSES = %w[
    flex shrink-0 items-center gap-3 rounded-lg px-3 py-1.5 text-[15px] whitespace-nowrap text-muted transition-colors
    hover:bg-surface-raised hover:text-ink aria-[current=page]:bg-surface-raised aria-[current=page]:font-semibold
    aria-[current=page]:text-ink
    focus-visible:outline-2 focus-visible:outline-offset-2 focus-visible:outline-focus-ring
  ].join(" ").freeze

  def table_settings_frame
    FRAME
  end

  def table_settings_in_dialog?
    turbo_frame_request_id == FRAME
  end

  # In the window, links and forms stay in its frame; on the page, they change the whole page (and its address)
  def table_settings_frame_target
    table_settings_in_dialog? ? nil : "_top"
  end

  def table_settings_section_partial(section)
    SECTION_PARTIALS.fetch(section)
  end

  def table_settings_section_icon(section)
    render SECTION_ICONS.fetch(section), css_class: "size-4 shrink-0"
  end

  def table_settings_menu_link(game_table, section, current_section)
    current = ("page" if section == current_section)
    link_to game_table_table_setting_path(game_table, section), class: MENU_LINK_CLASSES, aria: { current: current } do
      table_settings_section_icon(section) + t("game_tables.table_settings.sections.#{section}")
    end
  end

  # A form of the window saves at each change: a choice at once, a text when it is left, the starting level a moment
  # after its « − » or « + » (they send input, not change)
  def table_settings_form_data
    { controller: "auto-submit", action: "change->auto-submit#submit input->auto-submit#submitAfterPause" }
  end

  # The invitation and the participants of the last step of the creation, rendered in the section Players too: their
  # actions bring back to where they were sent from (back_to: "table_settings"), nothing more on the summary
  def invitation_back_to_params(back_to)
    back_to ? { back_to: back_to } : {}
  end

  # What the gear of « Mes tables » opens: the section General, loaded into the window (no prefetch: an answer laid out
  # for the window must not be reused for the page)
  def table_settings_link_data
    { turbo_frame: FRAME, turbo_prefetch: false }
  end
end
