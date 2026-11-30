# The bell alone, loaded again into its frame when something waiting for the user changes (NotificationsBell)
module Notifications
  class BellsController < ApplicationController
    def show
      render partial: "shared/notifications_bell"
    end
  end
end
