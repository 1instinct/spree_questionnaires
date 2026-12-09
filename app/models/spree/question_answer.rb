module Spree
  class QuestionAnswer < Spree::Base
    belongs_to :questionnaire, class_name: 'Spree::Questionnaire'
    belongs_to :question, class_name: 'Spree::Question'

    validates :subject_key, :answered_at, presence: true
    validates :subject_key, uniqueness: { scope: :question_id }
  end
end
