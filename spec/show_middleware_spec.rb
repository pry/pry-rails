# frozen_string_literal: true

require 'spec_helper'

describe 'show-middleware' do
  it 'should print a list of middleware' do
    output = mock_pry('show-middleware', 'exit-all')

    _(output).must_match(/^use ActionDispatch::Static$/)
    _(output).must_match(/^use ActionDispatch::ShowExceptions$/)
    _(output).must_match(/^run TestApp.routes\Z/)
  end

  it 'walks the wrapped app stack when attached to a Rack::Server' do
    # Rack::Server was removed in Rack 3, so PryRails::ShowMiddleware only
    # uses it when `defined?(Rack::Server)` -- fake just enough of it (a
    # class that ObjectSpace can find a live instance of, wrapping a
    # small middleware stack via @wrapped_app/@app ivars, the way the
    # real Rack::Server used to) to exercise that code path here.
    rack_server_predefined = defined?(Rack::Server)
    Rack.const_set(:Server, Class.new) unless rack_server_predefined

    inner = Object.new
    inner.instance_variable_set(:@app, Rails.application.class)
    outer = Object.new
    outer.instance_variable_set(:@app, inner)

    server = Rack::Server.allocate
    server.instance_variable_set(:@wrapped_app, outer)

    begin
      output = mock_pry('show-middleware', 'exit-all')

      _(output).must_match(/^use Object$/)
      _(output).must_match(/^run TestApp.routes\Z/)
    ensure
      Rack.send(:remove_const, :Server) unless rack_server_predefined
    end
  end
end
