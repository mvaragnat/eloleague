# frozen_string_literal: true

require 'test_helper'

class TournamentSwapPairingTest < ActiveSupport::TestCase
  setup do
    @creator = users(:player_one)
    @players = [@creator, users(:player_two)] +
               (3..4).map do |i|
                 User.create!(username: "swap#{i}", email: "swap#{i}@example.com", password: 'password')
               end
  end

  def build_tournament(format:, players:)
    tournament = Tournament::Tournament.create!(name: "Swap #{format}", creator: @creator,
                                                game_system: game_systems(:chess), format: format, state: 'running')
    players.each { |u| tournament.registrations.create!(user: u, status: 'checked_in') }
    tournament.reload
  end

  test 'elimination: swapping the bye player moves the bye to the next match' do
    tournament = build_tournament(format: 'elimination', players: @players.first(3))
    Tournament::BracketBuilder.new(tournament).call
    leaves = tournament.matches.reload.select { |m| m.child_matches.empty? }
    bye_leaf = leaves.find { |m| m.b_user_id.nil? }
    real_leaf = leaves.find { |m| m.a_user_id && m.b_user_id }
    bye_player_id = bye_leaf.a_user_id
    replaced_player_id = real_leaf.a_user_id
    parent = bye_leaf.parent_match
    slot = bye_leaf.child_slot == 'a' ? :a_user_id : :b_user_id
    assert_equal bye_player_id, parent.public_send(slot)

    result = Tournament::SwapPairing.new(tournament, real_leaf, 'a', bye_player_id).call

    assert result.ok
    assert_equal bye_player_id, real_leaf.reload.a_user_id
    assert_equal replaced_player_id, bye_leaf.reload.a_user_id
    assert_equal replaced_player_id, parent.reload.public_send(slot)
  end

  test 'swiss: swapping with the bye player gives the bye to the other player' do
    tournament = build_tournament(format: 'swiss', players: @players.first(3))
    round = tournament.rounds.create!(number: 1, state: 'pending')
    match = tournament.matches.create!(round: round, a_user: @players[0], b_user: @players[1])
    bye = tournament.matches.create!(round: round, a_user: @players[2], b_user: nil, result: 'a_win')

    result = Tournament::SwapPairing.new(tournament, match, 'b', @players[2].id).call

    assert result.ok
    assert_equal [@players[0].id, @players[2].id], [match.reload.a_user_id, match.b_user_id]
    assert_equal @players[1].id, bye.reload.a_user_id
  end

  test 'a player whose match has been reported cannot be swapped in' do
    tournament = build_tournament(format: 'swiss', players: @players)
    round = tournament.rounds.create!(number: 1, state: 'pending')
    match = tournament.matches.create!(round: round, a_user: @players[0], b_user: @players[1])
    played = tournament.matches.create!(round: round, a_user: @players[2], b_user: @players[3],
                                        game_event: game_events(:chess_game), result: 'a_win')

    assert_empty Tournament::SwapPairing.eligible_users_for(tournament, match)
    result = Tournament::SwapPairing.new(tournament, match, 'a', @players[2].id).call

    assert_not result.ok
    assert_equal @players[2].id, played.reload.a_user_id
  end
end
