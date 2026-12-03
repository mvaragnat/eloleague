# frozen_string_literal: true

require 'test_helper'

module Game
  class EventsControllerTest < ActionDispatch::IntegrationTest
    setup do
      @user = users(:player_one)
      @system = game_systems(:chess)
      @opponent = users(:player_two)
      sign_in @user

      # Ensure factions exist for system
      @f1 = Game::Faction.find_or_create_by!(game_system: @system, name: 'White')
      @f2 = Game::Faction.find_or_create_by!(game_system: @system, name: 'Black')
    end

    test 'guests can view game event show and see both army lists' do
      # Create a completed game with two army lists
      event = Game::Event.new(game_system: @system, played_at: Time.current)
      event.game_participations.build(user: @user, score: 10, secondary_score: 1, faction: @f1,
                                      army_list: 'Alpha list')
      event.game_participations.build(user: @opponent, score: 8, secondary_score: 0, faction: @f2,
                                      army_list: 'Bravo list')
      assert event.save!, event.errors.full_messages.to_sentence

      # View as guest
      sign_out @user
      get game_event_path(event, locale: I18n.locale)
      assert_response :success
      assert_includes @response.body, 'Alpha list'
      assert_includes @response.body, 'Bravo list'
    end

    test 'direct visit renders a full page with the game and army lists, not a modal' do
      event = create_event_with_lists

      get game_event_path(event, locale: I18n.locale)
      assert_response :success
      assert_select '.modal-overlay', count: 0
      assert_select '.army-list-page .card-header h3', text: /#{I18n.t('games.game_of')}/
      assert_select 'a[href=?]', dashboard_path(locale: I18n.locale)
      assert_includes @response.body, 'Alpha list'
      assert_includes @response.body, 'Bravo list'
    end

    test 'turbo frame request renders the army lists modal' do
      event = create_event_with_lists

      get game_event_path(event, locale: I18n.locale), headers: { 'Turbo-Frame' => 'modal' }
      assert_response :success
      assert_select 'turbo-frame#modal .modal-overlay'
      assert_includes @response.body, 'Alpha list'
    end

    test 'should get new game form' do
      get new_game_event_path
      assert_response :success
      assert_select 'h2', text: I18n.t('games.new.title')
    end

    test 'should create game with scores for both players' do
      assert_difference 'Game::Event.count' do
        post game_events_path, params: {
          event: {
            game_system_id: @system.id,
            game_participations_attributes: [
              { user_id: @user.id, score: 21, faction_id: @f1.id, army_list: 'A list' },
              { user_id: @opponent.id, score: 18, faction_id: @f2.id, army_list: 'B list' }
            ]
          }
        }
      end

      assert_redirected_to dashboard_path(locale: I18n.locale)
    end

    test 'should not create game with invalid params' do
      post game_events_path, params: {
        event: {
          game_system_id: nil,
          game_participations_attributes: []
        }
      }

      assert_response :unprocessable_content
    end

    test 'should not create game if a score is missing' do
      post game_events_path, params: {
        event: {
          game_system_id: @system.id,
          game_participations_attributes: [
            { user_id: @user.id, score: 21, faction_id: @f1.id },
            { user_id: @opponent.id, faction_id: @f2.id }
          ]
        }
      }

      assert_response :unprocessable_content
    end

    test 'should not create game if a faction is missing' do
      post game_events_path, params: {
        event: {
          game_system_id: @system.id,
          game_participations_attributes: [
            { user_id: @user.id, score: 21, faction_id: @f1.id },
            { user_id: @opponent.id, score: 18 }
          ]
        }
      }

      assert_response :unprocessable_content
    end

    test 'should not create game without players' do
      post game_events_path, params: {
        event: {
          game_system_id: @system.id,
          game_participations_attributes: []
        }
      }

      assert_response :unprocessable_content
    end

    private

    def create_event_with_lists
      event = Game::Event.new(game_system: @system, played_at: Time.current)
      event.game_participations.build(user: @user, score: 10, faction: @f1, army_list: 'Alpha list')
      event.game_participations.build(user: @opponent, score: 8, faction: @f2, army_list: 'Bravo list')
      event.save!
      event
    end
  end
end
