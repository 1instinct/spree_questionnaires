require 'spec_helper'

RSpec.describe SpreeQuestionnaires::Engine do
  it 'is named spree_questionnaires' do
    expect(SpreeQuestionnaires::Engine.engine_name).to eq 'spree_questionnaires'
  end

  it 'loads on top of spree_experiments' do
    expect(defined?(Spree::Experiment)).to be_truthy
  end
end
