# frozen_string_literal: true

require 'spec_helper'

describe 'requiring pry-rails' do
  it 'loads its Rails integration by default' do
    output = run_in_subprocess({}, <<~RUBY)
      require 'config/environment'
      puts defined?(PryRails::Commands).inspect
      puts defined?(PryRails::Railtie).inspect
    RUBY

    _(output).must_equal "\"constant\"\n\"constant\"\n"
  end

  it 'skips loading its Rails integration when DISABLE_PRY_RAILS is set' do
    output = run_in_subprocess({ 'DISABLE_PRY_RAILS' => '1' }, <<~RUBY)
      require 'config/environment'
      puts defined?(PryRails::Commands).inspect
      puts defined?(PryRails::Railtie).inspect
    RUBY

    _(output).must_equal "nil\nnil\n"
  end
end
