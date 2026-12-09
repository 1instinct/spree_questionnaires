require 'spec_helper'

# Host apps on the classic autoloader resolve a bare `BaseController` to
# Spree::Api::V2::BaseController, which has no subject_key. The dummy app runs
# Zeitwerk and cannot reproduce that, so guard the source text too.
RSpec.describe 'Questionnaires API controllers base class' do
  %w[pending answers].each do |name|
    klass_name = "Spree::Api::V2::Questionnaires::#{name.capitalize}Controller"

    it "#{klass_name} inherits from Spree::Api::V2::Experiments::BaseController" do
      expect(klass_name.constantize.superclass).to eq Spree::Api::V2::Experiments::BaseController
    end

    it "#{name}_controller.rb names Spree::Api::V2::Experiments::BaseController in full" do
      path = File.expand_path("../../app/controllers/spree/api/v2/questionnaires/#{name}_controller.rb", __dir__)
      declaration = File.read(path)[/^\s*class \w+Controller\s*<\s*(\S+)/, 1]
      expect(declaration).to eq 'Spree::Api::V2::Experiments::BaseController'
    end
  end
end
