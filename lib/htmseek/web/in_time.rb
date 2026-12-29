# frozen_string_literal: true

require "timeout"

module Htmseek
  module Web
    # The time that one page or sitemap may take once it is here.
    #
    # This is the second line. It cannot interrupt a call into a library written in C that keeps
    # Ruby's lock: Nokogiri::HTML5 and Nokogiri::XML while they parse, and JSON.parse. All other
    # threads wait for those, and this one is only told afterwards. They are held by the size
    # of what they are given, and by the limits of the HTML parser itself. Never ask Nokogiri for a
    # selector or an XPath that the page has a say in
    module InTime
      SECONDS = 10

      module_function

      # @param address [String]
      # @yieldreturn [Object]
      # @raise [Http::Refused] when it takes too long: this page is not read, others are
      def call(address, seconds: SECONDS, &)
        Timeout.timeout(seconds, &)
      rescue Timeout::Error
        raise Http::Refused, "#{Http::Address.shown(address)} takes more than #{seconds} seconds to read"
      end
    end
  end
end
