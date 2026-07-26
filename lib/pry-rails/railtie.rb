# frozen_string_literal: true

module PryRails
  # Hooks pry-rails into `rails console` by swapping Pry in for IRB, and
  # by extending the top-level console binding with Rails' own console
  # helpers (`app`, `helper`, `reload!`) across every supported Rails
  # version's mechanism for exposing them.
  class Railtie < Rails::Railtie
    console do
      require 'pry'
      require 'pry-rails/commands'

      Rails.application.config.console = Pry

      major = Rails::VERSION::MAJOR
      minor = Rails::VERSION::MINOR

      if major < 7 || (major == 7 && minor < 2)
        # Rails < 7.2 exposes its console helpers (app/helper/...) via
        # Rails::ConsoleMethods, which this repo's single-Rails-version
        # test suite can't exercise -- it always runs against the latest
        # Rails, which takes the `irb_console` branch below instead.
        # simplecov:disable
        require 'rails/console/app'
        require 'rails/console/helpers'
        TOPLEVEL_BINDING.eval('self').extend ::Rails::ConsoleMethods
        # simplecov:enable
      end

      if major > 7 || (major == 7 && minor >= 2)
        require 'rails/commands/console/irb_console'

        # Requiring 'rails/commands/console/irb_console' registers Rails'
        # own IRB helpers -- including :reload! -- via
        # IRB::HelperMethod.register, so every one of them (app, helper,
        # reload!, ...) is defined here generically; no need to hand-roll
        # reload! separately.
        Module.new do
          ::IRB::HelperMethod.helper_methods.each do |name, helper_method_class|
            define_method name do |*args, **opts, &block|
              helper_method_class.instance.execute(*args, **opts, &block)
            end
          end

          TOPLEVEL_BINDING.eval('self').extend self
        end
      end
    end
  end
end
