# The error pages of the app (config.exceptions_app = routes, config/routes.rb): a d20 rolls and always lands on a 1,
# a fumble, like the name of the site (Anthony's request, 28 November), then the page says what went wrong in the
# language of the reader. Open to visitors. The request that failed may be a form (a POST whose token expired, 422):
# no check of the token here, or the error page would fail in turn. Always an HTML page, whatever the request asked
class ErrorsController < ApplicationController
  skip_before_action :authenticate_user!
  skip_forgery_protection
  layout "auth"

  PAGES = { 400 => "bad_request", 404 => "not_found", 422 => "unprocessable", 500 => "server_error" }.freeze
  # A d20 always on 1: the server says the result, like for any roll (DiceRolls::Animation.params)
  FUMBLE = { "sides" => 20, "dice" => [1], "kept" => [1], "bonus" => 0, "total" => 1 }.freeze

  def show
    @status = PAGES.key?(params[:status].to_i) ? params[:status].to_i : 500
    @page = PAGES.fetch(@status)
    render formats: :html, content_type: "text/html", status: @status
  end
end
