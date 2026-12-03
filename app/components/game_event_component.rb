# frozen_string_literal: true

class GameEventComponent < ViewComponent::Base
  def initialize(event:, current_user:, show_army_list_link: true)
    super()
    @event = event
    @current_user = current_user
    @show_army_list_link = show_army_list_link
    match = current_user && event.game_participations.find { |p| p.user_id == current_user.id }
    @spectator = match.nil?
    @participation = match || event.game_participations.first
  end

  private

  def left_username
    @participation.user.username
  end

  def opponent_participation
    @event.game_participations.find { |p| p.id != @participation.id }
  end

  def spectator?
    @spectator
  end

  def show_army_list_link?
    @show_army_list_link && !spectator? && @participation&.army_list.present?
  end
end
