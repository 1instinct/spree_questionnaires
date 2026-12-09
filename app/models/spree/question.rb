module Spree
  class Question < Spree::Base
    KINDS = %w[single multi].freeze

    belongs_to :questionnaire, class_name: 'Spree::Questionnaire', inverse_of: :questions
    has_many :options, -> { order(:position, :id) }, class_name: 'Spree::QuestionOption',
                                                    foreign_key: :question_id,
                                                    inverse_of: :question, dependent: :destroy
    has_many :answers, class_name: 'Spree::QuestionAnswer', foreign_key: :question_id,
                       dependent: :delete_all

    accepts_nested_attributes_for :options, allow_destroy: true,
                                            reject_if: ->(attrs) { attrs['id'].blank? && attrs['key'].blank? && attrs['label'].blank? }

    validates :prompt, presence: true, length: { maximum: 500 }
    validates :kind, inclusion: { in: KINDS }
    validate :option_keys_are_unique

    private

    def option_keys_are_unique
      keys = options.reject(&:marked_for_destruction?).map(&:key).reject(&:blank?)
      errors.add(:options, 'keys must be unique') if keys.uniq.size != keys.size
    end
  end
end
