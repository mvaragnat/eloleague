# frozen_string_literal: true

require 'test_helper'

class TournamentDestroyLastRoundTest < ActionDispatch::IntegrationTest
  setup do
    @creator = users(:player_one)
    @player = users(:player_two)
    @third = User.create!(username: 'third_player', email: 'third_player@example.com', password: 'password')
    @tournament = Tournament::Tournament.create!(
      name: 'Swiss delete round',
      creator: @creator,
      game_system: game_systems(:chess),
      format: 'swiss',
      rounds_count: 3,
      state: 'running'
    )
    [@creator, @player, @third].each do |user|
      @tournament.registrations.create!(user: user, status: 'checked_in')
    end
    sign_in @creator
  end

  test 'creator deletes an unplayed round, bye included, and can pair it again' do
    post next_round_tournament_path(@tournament, locale: I18n.locale)
    round = @tournament.rounds.sole
    assert(round.matches.any? { |m| m.b_user_id.nil? && m.result == 'a_win' }, 'expected a bye')

    get tournament_path(@tournament, locale: I18n.locale, tab: 4)
    assert_includes response.body, I18n.t('tournaments.show.destroy_last_round', n: 1)

    assert_difference -> { Tournament::Match.count }, -round.matches.count do
      delete destroy_last_round_tournament_path(@tournament, locale: I18n.locale)
    end
    assert_redirected_to tournament_path(@tournament, locale: I18n.locale, tab: 1, round_tab: 0)
    assert_empty @tournament.rounds.reload

    post next_round_tournament_path(@tournament, locale: I18n.locale)
    assert_equal [1], @tournament.rounds.reload.map(&:number)
  end

  test 'deleting the latest round reopens the previous one' do
    round1 = @tournament.rounds.create!(number: 1, state: 'closed')
    round2 = @tournament.rounds.create!(number: 2, state: 'pending')
    @tournament.matches.create!(round: round2, a_user: @creator, b_user: @player)

    delete destroy_last_round_tournament_path(@tournament, locale: I18n.locale)

    assert_not Tournament::Round.exists?(round2.id)
    assert_equal 'pending', round1.reload.state
  end

  test 'a round with a played match cannot be deleted' do
    round = @tournament.rounds.create!(number: 1, state: 'pending')
    @tournament.matches.create!(round: round, a_user: @creator, b_user: @player, result: 'a_win')

    get tournament_path(@tournament, locale: I18n.locale, tab: 4)
    assert_not_includes response.body, I18n.t('tournaments.show.destroy_last_round', n: 1)

    delete destroy_last_round_tournament_path(@tournament, locale: I18n.locale)
    assert_redirected_to tournament_path(@tournament, locale: I18n.locale)
    assert Tournament::Round.exists?(round.id)
  end

  test 'only the creator can delete a round' do
    round = @tournament.rounds.create!(number: 1, state: 'pending')
    sign_out @creator
    sign_in @player

    delete destroy_last_round_tournament_path(@tournament, locale: I18n.locale)
    assert Tournament::Round.exists?(round.id)
  end

  test 'rounds of a completed tournament cannot be deleted' do
    round = @tournament.rounds.create!(number: 1, state: 'pending')
    @tournament.update!(state: 'completed')

    delete destroy_last_round_tournament_path(@tournament, locale: I18n.locale)
    assert Tournament::Round.exists?(round.id)
  end
end
