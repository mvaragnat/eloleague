# frozen_string_literal: true

module Tournament
  class Tournament < ApplicationRecord
    self.table_name = 'tournaments'

    enum :format, { open: 0, swiss: 1, elimination: 2 }
    enum :state,
         { draft: 'draft', registration: 'registration', running: 'running', completed: 'completed',
           cancelled: 'cancelled' }

    belongs_to :creator, class_name: 'User'
    belongs_to :game_system, class_name: 'Game::System'
    belongs_to :scoring_system, class_name: 'Game::ScoringSystem', optional: true

    has_many :registrations,
             class_name: 'Tournament::Registration',
             inverse_of: :tournament,
             dependent: :destroy
    has_many :participants, through: :registrations, source: :user

    has_many :rounds,
             class_name: 'Tournament::Round',
             inverse_of: :tournament,
             dependent: :destroy

    has_many :matches,
             class_name: 'Tournament::Match',
             inverse_of: :tournament,
             dependent: :destroy

    validates :name, presence: true
    validates :format, presence: true
    validates :rounds_count, numericality: { greater_than: 0 }, allow_nil: true
    validates :max_players, numericality: { only_integer: true, greater_than: 0 }, allow_nil: true
    validates :score_for_bye, numericality: { only_integer: true, greater_than_or_equal_to: 0 }, allow_nil: false
    validates :slug, presence: true, uniqueness: true
    validates :scoring_system, presence: true
    validate :scoring_system_matches_game_system

    validate :strategy_keys_are_known

    before_validation :generate_slug, on: :create
    before_validation :assign_default_scoring_system, on: :create
    after_update :propagate_non_competitive_to_children, if: :saved_change_to_non_competitive?

    scope :competitive, -> { where(non_competitive: false) }
    scope :non_competitive, -> { where(non_competitive: true) }

    # Registrations indexed by user id, with their faction preloaded. Memoized
    # on the instance so a page rendering many matches runs a single query.
    def registrations_by_user_id
      @registrations_by_user_id ||= registrations.includes(:faction).index_by(&:user_id)
    end

    def reload(*)
      @registrations_by_user_id = nil
      super
    end

    def registrations_open?
      registration?
    end

    def lockable?
      state.in?(%w[draft registration])
    end

    # Structural settings (format, cap, validation flag) stay editable as long as
    # registrations have not been locked.
    def registration_settings_editable?
      state.in?(%w[draft registration])
    end

    def requires_registration_validation?
      require_registration_validation
    end

    # Number of players counting towards the cap: everyone when the organizer
    # validates registrations by hand, only the validated ones otherwise.
    def confirmed_registrations_count
      scope = registrations.active
      scope = scope.validated if requires_registration_validation?
      scope.count
    end

    # When the organizer validates registrations by hand, sign-ups are a waiting
    # list: the cap only applies to validated registrations.
    def registration_full?
      return false if max_players.blank?
      return false if requires_registration_validation?

      registrations.active.count >= max_players
    end

    def confirmed_registrations_full?
      return false if max_players.blank?

      confirmed_registrations_count >= max_players
    end

    def affiliation_editable?
      registrations_open?
    end

    def army_list_locked?
      running? || completed?
    end

    # Running, or its dates cover today (a multi-day event not yet switched to running).
    def in_progress?
      return true if running?
      return false unless starts_at && ends_at

      starts_at <= Time.current && ends_at >= Time.current.beginning_of_day
    end

    def state_label
      I18n.t("tournaments.state.#{state}", default: state.to_s.humanize)
    end

    def participants_count
      registrations.active.size
    end

    def show_max_players?
      max_players.present? && state.in?(%w[draft registration])
    end

    def pairing_key
      pairing_strategy_key.presence || ::Tournament::StrategyRegistry.default_pairing_key
    end

    def first_round_pairing_key
      first_round_pairing_strategy_key.presence || ::Tournament::StrategyRegistry.default_first_round_pairing_key
    end

    def tiebreak1_key
      tiebreak1_strategy_key.presence || ::Tournament::StrategyRegistry.default_tiebreak1_key
    end

    def tiebreak2_key
      tiebreak2_strategy_key.presence || ::Tournament::StrategyRegistry.default_tiebreak2_key
    end

    def primary_key
      primary_strategy_key.presence || ::Tournament::StrategyRegistry.default_primary_key
    end

    def to_param
      slug
    end

    private

    def generate_slug
      return if slug.present?

      base_slug = name.to_s
                      .unicode_normalize(:nfd)
                      .gsub(/[\u0300-\u036f]/, '') # Remove accents
                      .downcase
                      .gsub(/[^a-z0-9\s-]/, '') # Remove special characters (keep spaces & hyphens as separators)
                      .gsub(/[-\s]+/, '_') # Replace spaces and hyphens with underscores
                      .gsub(/_+/, '_') # Remove multiple underscores
                      .gsub(/^_|_$/, '') # Remove leading/trailing underscores

      self.slug = base_slug.presence || SecureRandom.hex(8)
    end

    def assign_default_scoring_system
      return if scoring_system_id.present?
      return unless game_system

      self.scoring_system = Game::ScoringSystem.default_for(game_system)
    end

    def scoring_system_matches_game_system
      return unless scoring_system
      return if scoring_system.game_system_id == game_system_id

      errors.add(:scoring_system, I18n.t('tournaments.errors.scoring_system_wrong_system',
                                         default: 'Selected scoring system belongs to a different game system'))
    end

    def propagate_non_competitive_to_children
      # Matches recorded as not played stay non-competitive whatever the tournament flag
      matches.each { |m| m.update!(non_competitive: non_competitive || m.not_played) }
      Game::Event.where(tournament_id: id).includes(:match).find_each do |e|
        e.update!(non_competitive: non_competitive || e.match&.not_played || false)
      end
    end

    def strategy_keys_are_known
      registry = ::Tournament::StrategyRegistry
      validate_strategy_key(:pairing_strategy_key, pairing_key, registry.pairing_strategies, 'pairing strategy')
      validate_strategy_key(:first_round_pairing_strategy_key, first_round_pairing_key,
                            registry.first_round_pairing_strategies, 'first round pairing strategy')
      validate_strategy_key(:primary_strategy_key, primary_key, registry.primary_strategies, 'primary strategy')
      validate_strategy_key(:tiebreak1_strategy_key, tiebreak1_key, registry.tiebreak_strategies, 'tie-break strategy')
      validate_strategy_key(:tiebreak2_strategy_key, tiebreak2_key, registry.tiebreak_strategies, 'tie-break strategy')
    end

    def validate_strategy_key(attribute, key, strategies, label)
      return if key.in?(strategies.keys)

      errors.add(attribute, "is not a recognized #{label}")
    end
  end
end
