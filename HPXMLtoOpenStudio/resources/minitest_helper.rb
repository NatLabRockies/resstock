# frozen_string_literal: true

OpenStudio.getOpenStudioCLI
OpenStudio::Logger.instance.standardOutLogger.setLogLevel(OpenStudio::Fatal)

# Load the minitest-reporters plugin up front: otherwise minitest searches every gem for plugins,
# which takes several seconds inside the OpenStudio CLI.
require 'minitest'
require 'minitest/minitest_reporter_plugin'
Minitest.extensions << 'minitest_reporter'

require 'minitest/autorun'
require 'minitest/reporters'
require 'minitest/reporters/spec_reporter' # Needed when run via OS CLI
Minitest::Reporters.use! Minitest::Reporters::SpecReporter.new # spec-like progress
