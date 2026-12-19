# frozen_string_literal: true

module Tournament
  class Round < ApplicationRecord
    self.table_name = 'tournament_rounds'

    belongs_to :tournament, class_name: 'Tournament::Tournament'
    has_many :matches, class_name: 'Tournament::Match', dependent: :destroy, foreign_key: 'tournament_round_id',
                       inverse_of: :round

    validates :number, presence: true

    # True once a real match of the round (not a bye) has a result or a recorded game.
    def any_match_played?
      matches.any? do |match|
        match.a_user_id.present? && match.b_user_id.present? &&
          (match.result != 'pending' || match.game_event_id.present?)
      end
    end
  end
end
