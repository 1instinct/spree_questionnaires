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

    accepts_nested_attributes_for :questions, allow_destroy: true,
                                              reject_if: ->(attrs) { attrs['id'].blank? && attrs['prompt'].blank? }

    validates :key, presence: true, uniqueness: true, format: { with: KEY_FORMAT }
    validates :name, presence: true
    validates :surface, inclusion: { in: SURFACES }
    validates :status, inclusion: { in: STATUSES }
    validate :reward_is_valid
    validate :answered_structure_kept
    before_destroy :keep_answered_questionnaire, prepend: true

    def active?
      status == 'active'
    end

    def draft_in_database?
      new_record? || status_in_database == 'draft'
    end

    # Why this questionnaire cannot go live, or nil: it needs at least one question and
    # every question needs at least one option (Pending would never return it otherwise).
    def activation_problem
      live = questions.reject(&:marked_for_destruction?)
      return 'needs at least one question' if live.empty?
      return 'has a question without options' if live.any? { |q| q.options.reject(&:marked_for_destruction?).empty? }

      nil
    end

    private

    def keep_answered_questionnaire
      return if status == 'draft' || !answers.exists?

      errors.add(:base, 'has answers; archive it instead of deleting it')
      throw :abort
    end

    # Answers store option keys and tags were already written from them, so once any
    # answer exists a question or option cannot be removed and an option cannot be re-keyed.
    def answered_structure_kept
      return if new_record? || !answers.exists?

      questions.each do |question|
        if question.persisted? && question.marked_for_destruction?
          errors.add(:questions, 'cannot be removed once they have answers')
        end
        question.options.each do |option|
          next unless option.persisted?

          if option.marked_for_destruction?
            errors.add(:questions, 'options cannot be removed once the questionnaire has answers')
          elsif option.key_changed?
            errors.add(:questions, 'option keys cannot be changed once the questionnaire has answers')
          end
        end
      end
    end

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
