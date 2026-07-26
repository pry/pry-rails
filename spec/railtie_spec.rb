# frozen_string_literal: true

require 'spec_helper'
require 'rails/command'
require 'rails/commands/console/console_command'

describe PryRails::Railtie do
  it 'should start Pry instead of IRB and make the helpers available' do
    # Yes, I know this is horrible.
    begin
      $called_start = false
      real_pry = Pry

      silence_warnings do
        Pry = Class.new do
          def self.start(*)
            $called_start = true
          end
        end
      end

      Rails::Console.start(Rails.application)

      assert $called_start
    ensure
      silence_warnings do
        Pry = real_pry
      end
    end

    %w[app helper reload!].each do |helper|
      _(TOPLEVEL_BINDING.eval("respond_to?(:#{helper}, true)")).must_equal true # respond_to?(:app, true)
    end

    # Actually invoke one of the generically-defined helpers (rather than
    # just checking respond_to?) to exercise the delegation to Rails' own
    # IRB::HelperMethod-registered implementation.
    _(TOPLEVEL_BINDING.eval('app')).must_be_instance_of ActionDispatch::Integration::Session
  end
end
