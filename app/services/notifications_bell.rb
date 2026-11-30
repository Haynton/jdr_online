# The bell of the navigation follows what waits for the user without reloading their page (Anthony's report: a new
# invitation showed only after a refresh). The bell reloads itself from the server (Notifications::BellsController),
# by the personal stream of the user (PersonalStream), in the language of their page: the count is never written here
class NotificationsBell
  ID = "notifications-bell".freeze

  def self.ring(user)
    PersonalStream.load_frame(user, ID, Rails.application.routes.url_helpers.notifications_bell_path)
  end
end
