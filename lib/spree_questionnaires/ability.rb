require 'cancan'

module SpreeQuestionnaires
  # Lets Spree admins manage questionnaires. Further roles can be granted the
  # same by adding `can :manage, Spree::Questionnaire` to their ability.
  class Ability
    include CanCan::Ability

    def initialize(user)
      return unless user.respond_to?(:has_spree_role?) && user.has_spree_role?('admin')

      can :manage, Spree::Questionnaire
    end
  end
end
