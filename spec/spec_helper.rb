# frozen_string_literal: true

if ENV['COVERAGE']
  require 'simplecov'
  SimpleCov.start do
    skip '/spec/'
    enable_coverage :branch
  end
end

require 'minitest/autorun'
require 'config/environment'

# Pry testing stuff (taken from Pry itself)

Pry.color = false

# Pry's REPL unconditionally writes a "clear the current line" ANSI escape
# (`\e[0G`) to its output stream on startup (see Pry::REPL#prologue, "fixes
# issue #566"). That's harmless in a real terminal but pollutes the
# StringIO output we assert against in these specs, so disable it here the
# same way Pry::Testable does for its own test helpers.
Pry.config.correct_indent = false

def redirect_pry_io(new_in, new_out = StringIO.new)
  old_in  = Pry.input
  old_out = Pry.output

  Pry.input  = new_in
  Pry.output = new_out

  begin
    yield
  ensure
    Pry.input  = old_in
    Pry.output = old_out
  end
end

def mock_pry(*args)
  binding = args.first.is_a?(Binding) ? args.shift : binding()
  input   = StringIO.new(args.join("\n"))
  output  = StringIO.new

  redirect_pry_io(input, output) do
    Pry.start(binding, hooks: Pry::Hooks.new)
  end

  output.string
end

# Runs `code` in a fresh Ruby process with this repo's lib/spec directories
# on the load path, and the given extra environment variables set. Used to
# test behavior (like DISABLE_PRY_RAILS) that can only take effect the
# *first* time pry-rails loads, which has already happened once by the
# time any spec runs in-process.
def run_in_subprocess(env, code)
  require 'open3'

  lib_dir = File.expand_path('../lib', __dir__)
  spec_dir = File.expand_path(__dir__)

  stdout, status = Open3.capture2(
    env,
    RbConfig.ruby, '-I', lib_dir, '-I', spec_dir, '-e', code
  )

  raise "subprocess failed:\n#{stdout}" unless status.success?

  stdout
end
