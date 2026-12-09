require_relative 'lib/spree_questionnaires/version'

Gem::Specification.new do |s|
  s.name        = 'spree_questionnaires'
  s.version     = SpreeQuestionnaires::VERSION
  s.summary     = 'Questionnaires for Spree: ask users questions, tag them by answer'
  s.description = 'Spree 4.x extension providing questionnaires, questions and answers that write subject tags.'
  s.authors     = ['1instinct']
  s.homepage    = 'https://github.com/1instinct/spree_questionnaires'
  s.license     = 'BSD-3-Clause'
  s.required_ruby_version = '>= 2.5'

  s.files         = Dir['{app,config,db,lib}/**/*', 'README.md']
  s.require_paths = ['lib']

  s.add_dependency 'spree_core', '~> 4.2'
  s.add_dependency 'spree_api', '~> 4.2'
  s.add_dependency 'spree_backend', '~> 4.2'
  s.add_dependency 'spree_experiments'
  s.add_dependency 'deface', '~> 1.5'

  s.add_development_dependency 'rspec-rails'
  s.add_development_dependency 'pg', '~> 1.1'
  s.add_development_dependency 'factory_bot_rails', '< 6.3'
end
