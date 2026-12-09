module Spree
  class Questionnaire < Spree::Base
    SURFACES = %w[app site both].freeze
    STATUSES = %w[draft active archived].freeze
    KEY_FORMAT = /\A[a-z][a-z0-9_]*\z/.freeze
    REWARD_KINDS = %w[confetti none].freeze
    MAX_DURATION_MS = 5000
    MAX_TEXT = 200

    belongs_to :audience, class_name: 'Spree::Audience', optional: true
    has_many :questions, -> { order(:position, :id) }, class_name: 'Spree::Question',
                                                      foreign_key: :questionnaire_id,
                                                      inverse_of: :questionnaire, dependent: :destroy
    has_many :answers, class_name: 'Spree::QuestionAnswer', foreign_key: :questionnaire_id,
                       dependent: :delete_all

    accepts_nested_attributes_for :questions, allow_destroy: true

    validates :key, presence: true, uniqueness: true, format: { with: KEY_FORMAT }
    validates :name, presence: true
    validates :surface, inclusion: { in: SURFACES }
    validates :status, inclusion: { in: STATUSES }
    validate :reward_is_valid

    def active?
      status == 'active'
    end

    def draft_in_database?
      new_record? || status_in_database == 'draft'
    end

    private

    def reward_is_valid
      value = reward
      return if value == {} || value.nil?
      return errors.add(:reward, value.is_a?(String) ? 'must be valid JSON' : 'must be an object') unless value.is_a?(Hash)

      value = value.stringify_keys
      errors.add(:reward, 'kind must be confetti or none') unless REWARD_KINDS.include?(value['kind'])
      %w[title message].each do |field|
        next unless value.key?(field)

        unless value[field].is_a?(String) && value[field].length <= MAX_TEXT
          errors.add(:reward, "#{field} must be text of at most #{MAX_TEXT} characters")
        end
      end
      if value.key?('haptic') && ![true, false].include?(value['haptic'])
        errors.add(:reward, 'haptic must be true or false')
      end
      if value.key?('duration_ms')
        d = value['duration_ms']
        unless d.is_a?(Integer) && d.positive? && d <= MAX_DURATION_MS
          errors.add(:reward, "duration_ms must be a whole number from 1 to #{MAX_DURATION_MS}")
        end
      end
    end
  end
end
