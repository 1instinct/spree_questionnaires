module SpreeQuestionnaires
  # Per-option answer counts for the admin show page: { question_id => { option_key => n } }.
  module Counts
    module_function

    def for(questionnaire)
      rows = Spree::QuestionAnswer.where(questionnaire_id: questionnaire.id)
                                  .joins('CROSS JOIN LATERAL jsonb_array_elements_text(spree_question_answers.option_keys) AS chosen(key)')
                                  .group(:question_id, 'chosen.key').count
      rows.each_with_object(Hash.new { |h, k| h[k] = Hash.new(0) }) do |((question_id, key), n), out|
        out[question_id][key] = n
      end
    end

    def answered(questionnaire)
      Spree::QuestionAnswer.where(questionnaire_id: questionnaire.id).group(:question_id).count
    end
  end
end
