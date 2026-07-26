# frozen_string_literal: true

module PryRails
  # `show-middleware` pry command: prints the Rack middleware stack. If a
  # `Rack::Server` instance exists (i.e. this console is attached to a
  # running server), the actual wrapped stack is walked; otherwise this
  # falls back to the middleware Rails' own config knows about.
  class ShowMiddleware < Pry::ClassCommand
    match 'show-middleware'
    group 'Rails'
    description 'Show all middleware (that Rails knows about).'
    banner <<-BANNER
    Usage: show-middleware [-G]

    show-middleware shows the Rails app's middleware.

    If this pry REPL is attached to a Rails server, the entire middleware
    stack is displayed.  Otherwise, only the middleware Rails knows about is
    printed.
    BANNER

    def options(opt)
      opt.on :G, 'grep', 'Filter output by regular expression', argument: true
    end

    def process
      middlewares = server ? middlewares_from_server(server) : middlewares_from_rails_config
      middlewares << Rails.application.class.to_s
      print_middleware middlewares.grep(Regexp.new(opts[:G] || '.'))
    end

    def print_middleware(middlewares)
      middlewares.each do |middleware|
        string = if middleware == Rails.application.class.to_s
                   "run #{middleware}.routes"
                 else
                   "use #{middleware}"
                 end
        output.puts string
      end
    end

    private

    # Rack 3+ no longer has a `Rack::Server` class, so `defined?` guards
    # this for older Rack/Rails combinations where it's still present.
    # Assumes there is only one Rack::Server instance.
    def server
      return unless defined?(Rack::Server)

      found = nil
      ObjectSpace.each_object(Rack::Server) { |object| found = object }
      found
    end

    def middlewares_from_server(server)
      middlewares = []
      stack = server.instance_variable_get('@wrapped_app')
      middlewares << stack.class.to_s

      while stack.instance_variable_defined?('@app')
        stack = stack.instance_variable_get('@app')
        # Rails 3.0 uses the Application class rather than the application
        # instance itself, so we grab the instance.
        stack = Rails.application if stack == Rails.application.class
        middlewares << stack.class.to_s if stack != Rails.application
      end

      middlewares
    end

    def middlewares_from_rails_config
      Rails.application.middleware.map(&:name)
    end

    PryRails::Commands.add_command(self)
  end
end
