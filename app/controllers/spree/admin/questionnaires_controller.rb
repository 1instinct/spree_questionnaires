module Spree
  module Admin
    class QuestionnairesController < ResourceController
      # action => [statuses it may start from, resulting status, flash message]
      TRANSITIONS = {
        activate: [%w[draft archived], 'active', 'Questionnaire activated'],
        archive: [%w[draft active], 'archived', 'Questionnaire archived']
      }.freeze

      TRANSITIONS.each do |name, (from, to, message)|
        define_method(name) do
          # Row lock + reload so two concurrent transitions cannot both pass the status check.
          @questionnaire.with_lock do
            problem = to == 'active' ? @questionnaire.activation_problem : nil
            if !from.include?(@questionnaire.status)
              flash[:error] = "Cannot #{name} a questionnaire that is #{@questionnaire.status}"
            elsif problem
              flash[:error] = "Cannot activate: it #{problem}"
            elsif @questionnaire.update(status: to)
              flash[:success] = message
            else
              flash[:error] = @questionnaire.errors.full_messages.to_sentence
            end
          end
          redirect_to spree.admin_questionnaire_path(@questionnaire)
        end
      end

      def show
        @counts = SpreeQuestionnaires::Counts.for(@questionnaire)
        @answered = SpreeQuestionnaires::Counts.answered(@questionnaire)
      end

      protected

      def collection
        super.includes(:audience, questions: :options).order(:position, :id)
      end

      def location_after_save
        spree.admin_questionnaire_path(@questionnaire)
      end

      def permitted_resource_params
        raw = params.fetch(:questionnaire, ActionController::Parameters.new)
        attrs = %i[name surface audience_id position]
        attrs << :key if @questionnaire.new_record?
        permitted = raw.permit(*attrs, reward: %i[kind title message haptic duration_ms],
                                       questions_attributes: [:id, :prompt, :kind, :position, :_destroy,
                                                              { options_attributes: %i[id key label position tags_text _destroy] }])
        permitted[:reward] = build_reward(permitted[:reward]) if permitted.key?(:reward)
        permitted
      end

      def build_reward(raw)
        raw = raw.to_h
        reward = { 'kind' => raw['kind'].presence || 'none' }
        %w[title message].each { |field| reward[field] = raw[field] if raw[field].present? }
        reward['haptic'] = raw['haptic'].to_s == '1' || raw['haptic'].to_s == 'true'
        if raw['duration_ms'].present?
          reward['duration_ms'] = /\A\d+\z/.match?(raw['duration_ms'].to_s) ? raw['duration_ms'].to_i : raw['duration_ms']
        end
        reward
      end
    end
  end
end
