# frozen_string_literal: true

module Htmseek
  module Web
    # What a site's robots.txt says to this plugin (RFC 9309)
    class Robots
      Rule = Data.define(:allow, :path) do
        # @return [Regexp] "*" is anything, "$" at the end is the end
        def pattern
          open = path.delete_suffix("$")
          Regexp.new("\\A#{open.split("*", -1).map { Regexp.escape(it) }.join(".*")}#{"\\z" if path.end_with?("$")}")
        end
      end

      Group = Struct.new(:agents, :rules, :delay)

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
        hits.max_by { [ it.path.length, it.allow ? 1 : 0 ] }&.allow != false
      end

      # @return [Float] seconds to wait between requests; 0.0 when it says nothing
      def delay = own.filter_map(&:delay).max || 0.0

      private

      def rules = @rules ||= own.flat_map(&:rules)

      # The groups for this plugin, or else those for everybody
      def own
        named = @groups.select { it.agents.include?(@agent) }
        named.empty? ? @groups.select { it.agents.include?("*") } : named
      end

      # @param line [String]
      def read(line)
        name, value = line.sub(/#.*/, "").split(":", 2).map(&:strip)
        return unless value

        case name.downcase
        when "sitemap" then @sitemaps << value
        when "user-agent" then address_to(value.downcase)
        else say(name.downcase, value)
        end
      end

      # Several names in a row share what follows
      def address_to(agent)
        @groups << Group.new([], [], nil) if @groups.empty? || @spoken
        @spoken = false
        @groups.last.agents << agent
      end

      def say(name, value)
        return unless (group = @groups.last) && %w[allow disallow crawl-delay].include?(name)

        @spoken = true
        if name == "crawl-delay"
          group.delay = Float(value, exception: false)
        elsif !value.empty?
          group.rules << Rule.new(allow: name == "allow", path: value)
        end
      end
    end
  end
end
