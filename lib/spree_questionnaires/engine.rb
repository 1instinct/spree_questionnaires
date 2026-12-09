module SpreeQuestionnaires
  class Engine < ::Rails::Engine
    require 'spree/core'

    isolate_namespace Spree
    engine_name 'spree_questionnaires'

    config.autoload_paths += Dir["#{config.root}/lib"]
    config.generators { |gen| gen.test_framework :rspec }

    initializer 'spree_questionnaires.register_ability' do
      require 'spree_questionnaires/ability'
      Spree::Ability.register_ability(SpreeQuestionnaires::Ability)
    end
  end
end
