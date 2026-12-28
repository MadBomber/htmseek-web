# frozen_string_literal: true

module Htmseek
  module Web
    # The addresses still to visit, the nearest first, and those that were seen
    class Trail
      # @param start [String]
      # @param depth [Integer] how many links away from it a page may be
      def initialize(start, depth)
        @depth   = depth
        @waiting = [ [ start, 0 ] ]
        @seen    = Set[start]
        @cut     = false
      end

      # @return [Array(String, Integer), nil] the next address and how far away it is
      def next = @waiting.shift

      def seen?(address) = @seen.include?(address)

      # @param address [String] one that needs no visit any more
      def see(address) = @seen << address

      # There may be links that nobody could read
      def break_off = @cut = true

      # @return [Boolean] whether all was visited, and nothing left out for being too far away or unread
      def walked? = @waiting.empty? && !@cut

      # @param addresses [Array<String>] links of one page
      # @param distance [Integer] how far away they are
      def add(addresses, distance)
        fresh = addresses.reject { seen?(it) }
        return @cut ||= fresh.any? if distance > @depth

        @seen.merge(fresh)
        @waiting.concat(fresh.map { [ it, distance ] })
      end
    end
  end
end
