# What a page missed on a live stream of a game table, asked again by table_stream_source.js: the messages that follow
# the last one it has shown (LiveStreamJournal::CatchUp), to the people who may hear the stream only
class LiveStreamMessagesController < ApplicationController
  def index
    stream_name = TableStreamAccess.new(current_user).stream_name_heard(params[:signed_stream_name])
    return head :forbidden unless stream_name

    render json: LiveStreamJournal::CatchUp.new(stream_name, params[:after].to_i).call
  end
end
