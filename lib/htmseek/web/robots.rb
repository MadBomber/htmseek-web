# frozen_string_literal: true

module Htmseek
  module Web
    # What a site's robots.txt says to this plugin (RFC 9309)
    class Robots
      # Allows or forbids the addresses whose path and query fit the pattern. The longer rule counts
      Rule = Data.define(:allow, :length, :pattern) do
        # @param text [String] a path. "*" is anything, "$" at the end is the end
        def self.of(allow, text)
          path = Address.even(Address.escape(text))
          path = Address.straight(path) if path.match?(%r{\A/(?:.*/)?\.\.?/})
          open = path.delete_suffix("$").split("*", -1).map { Regexp.escape(it) }.join(".*")
          new(allow:, length: path.length, pattern: Regexp.new("\\A#{open}#{"\\z" if path.end_with?("$")}"))
        end
      end

      # The names that some lines are for, and what those say. `open` while only names were read
      Group = Struct.new(:agents, :rules, :delay, :open) do
        def for?(agent) = agents.include?(agent)

        # @param name [String] "allow", "disallow" or "crawl-delay"
        def say(name, value)
          self.open = false
          if name == "crawl-delay"
            self.delay = Float(value, exception: false)
          elsif !value.empty?
            rules << Rule.of(name == "allow", value)
          end
        end
      end

      # @return [Array<String>] the sitemaps it names
      attr_reader :sitemaps

      # @param text [String]
      # @param agent [String] the name that its groups are looked up by
      def initialize(text, agent:)
        @agent    = agent.downcase
        @sitemaps = []
        @groups   = []
        text.dup.force_encoding("UTF-8").scrub("").delete_prefix("\uFEFF").each_line { read(it) }
      end

      # @param address [String]
      def allowed?(address)
        path = address[%r{\Ahttps://[^/]+(.*)}, 1].to_s
        hits = rules.select { it.pattern.match?(path) }
        hits.max_by { [ it.length, it.allow ? 1 : 0 ] }&.allow != false
      end

      # @return [Float] seconds to wait between requests; 0.0 when it says nothing
      def delay = own.filter_map(&:delay).max || 0.0

      private

      def rules = @rules ||= own.flat_map(&:rules)

      # The groups for this plugin, or else those for everybody
      def own = [ @agent, "*" ].lazy.map { |name| @groups.select { it.for?(name) } }.find(&:any?) || []

      # @param line [String]
      def read(line)
        name, value = line.sub(/#.*/, "").split(":", 2).map(&:strip)
        return unless value

        name = name.downcase
        case name
        when "sitemap" then @sitemaps << value
        when "user-agent" then name_agent(value.downcase[%r{\A[^\s/]*}])
        when "allow", "disallow", "crawl-delay" then @groups.last&.say(name, value)
        end
      end

      # Several names in a row share what follows
      def name_agent(agent)
        group = @groups.last
        @groups << group = Group.new([], [], nil, true) unless group&.open
        group.agents << agent
      end
    end
  end
end
