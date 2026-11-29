# The facts of the summary « Dans cette table » of « Mes tables » (game_tables/_preparation_summary), in a lazy frame:
# the page does not count what a table holds where the summary is hidden (a phone, a short screen). Its game master
# only (TableOfGameMaster: 404 for anyone else)
module GameTables
  class PreparationSummariesController < ApplicationController
    include TableOfGameMaster

    def show
      render partial: "game_tables/preparation_summaries/facts", locals: { game_table: @game_table }
    end
  end
end
