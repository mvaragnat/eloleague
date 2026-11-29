# frozen_string_literal: true

require 'test_helper'

class AvoGameFactionsResourceTest < ActionDispatch::IntegrationTest
  setup do
    admin = Admin.create!(email: 'factions-admin@example.com', password: 'password123',
                          password_confirmation: 'password123')
    sign_in admin, scope: :admin

    @system = Game::System.create!(name: 'Faction Search System', description: 'D')
    @faction = Game::Faction.create!(name: 'Zorglub Legion', game_system: @system)
    Game::Faction.create!(name: 'Other Army', game_system: @system)
  end

  test 'index can be searched by name' do
    get '/avo/avo_api/game_factions/search', params: { q: 'zorglub' }, as: :json
    assert_response :success
    ids = response.parsed_body.values.flat_map { |group| group['results'] }.pluck('_id')
    assert_equal [@faction.id.to_s], ids
  end

  test 'show lists the faction registrations' do
    user = User.create!(email: 'faction-reg@example.com', password: 'password123', username: 'factionreg')
    Game::ScoringSystem.create!(game_system: @system, name: 'Default', is_default: true)
    tournament = Tournament::Tournament.create!(name: 'Faction Cup', description: 'D', game_system: @system,
                                                format: 'open', creator: user)
    Tournament::Registration.create!(tournament:, user:, faction: @faction, status: 'pending')

    get "/avo/resources/game_factions/#{@faction.id}/tournament_registrations",
        params: { turbo_frame: 'has_many_field_show_tournament_registrations' }
    assert_response :success
    assert_includes @response.body, 'factionreg'
  end
end
