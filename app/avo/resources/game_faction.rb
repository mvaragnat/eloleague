# frozen_string_literal: true

module Avo
  module Resources
    class GameFaction < Avo::BaseResource
      self.model_class = ::Game::Faction
      self.title = :name
      self.search = {
        query: -> { query.where('game_factions.name ILIKE ?', "%#{q}%") }
      }

      def fields
        field :id, as: :id
        field :name, as: :text, required: true, sortable: true
        field :game_system, as: :belongs_to, resource: Avo::Resources::GameSystem

        field :game_participations_count, as: :number, name: I18n.t('avo.fields.games_played'), sortable: true,
                                          readonly: true
        field :game_participations, as: :has_many, resource: Avo::Resources::GameParticipation
        field :faction_rating, as: :has_one, resource: Avo::Resources::FactionRating
        field :tournament_registrations, as: :has_many, resource: Avo::Resources::TournamentRegistration
        field :faction_rating_resets, as: :has_many, resource: Avo::Resources::FactionRatingReset
      end

      def filters
        filter Avo::Filters::GameSystemFilter
      end

      def actions
        action Avo::Actions::BulkDestroyFactions
        action Avo::Actions::ResetFactionRatingDeviation
      end
    end
  end
end
