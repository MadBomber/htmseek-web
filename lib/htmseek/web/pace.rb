# frozen_string_literal: true

module Htmseek
  module Web
    # The wait between two requests to one site
    class Pace
      LONGEST = 60 # seconds for one answer

      # @return [Numeric] seconds
      attr_reader :pause

      # @param pause [Numeric]
      def initialize(pause)
        @pause = pause
        @last  = nil
      end

      # @param seconds [Numeric] the least that the site asks for
      def at_least(seconds) = @pause = [ pause, seconds ].max

      # Waits until the last answer is long enough ago
      def wait
        rest = @last ? @last + pause - Pace.now : 0
        sleep(rest) if rest.positive?
      end

      # An answer came, or none
      def answered = @last = Pace.now

      # @return [Proc] says how many seconds ago it was made
      def self.stopwatch
        start = now
        -> { now - start }
      end

      # @return [Float] seconds on a clock that is never put back
      def self.now = Process.clock_gettime(Process::CLOCK_MONOTONIC)
    end
  end
end
