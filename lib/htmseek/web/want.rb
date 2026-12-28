# frozen_string_literal: true

module Htmseek
  module Web
    # An answer. `address` is where it came from in the end,
    # after redirects. `way` has the codes of those
    Reply = Data.define(:address, :headers, :body, :way) do
      def initialize(way: [], **) = super

      # @return [Boolean] whether it will be found there tomorrow, too
      def lasting? = (way - %w[301 308]).empty?

      # @return [String] such as "text/html; charset=utf-8"
      def content_type = headers.fetch("content-type", "")

      # @return [String] the body as letters
      def text = Letters.read(body, charset)

      # @return [String, nil]
      def charset = content_type[/charset\s*=\s*"?([^\s";]+)/i, 1]

      # @return [String, nil] where a redirect leads
      def onward = headers["location"]
    end

    # What is asked for: how large it may be, and of which types; nil is any. `cut` takes the
    # first part of what is larger, instead of nothing.
    # Reads an answer, or says in the core's words, or in the plugin's, what is wrong with it
    Want = Data.define(:largest, :types, :cut) do
      # @param address [String]
      # @param response [Net::HTTPResponse] its body not read yet
      # @return [Reply] without a body when it is a redirect
      # @raise [Htmseek::Gone, Htmseek::Unavailable, NoDocument, Refused, Trouble]
      def take(address, response)
        code    = response.code
        headers = Letters.headers(response)
        return Reply.new(address:, headers:, body: "", way: [ code ]) if %w[301 302 303 307 308].include?(code) && headers.key?("location")

        check_code(address, code)
        check_type(address, headers["content-type"].to_s)
        Reply.new(address:, headers: headers.except("location"), body: body(address, response))
      end

      # @param code [String] such as "404"
      def check_code(address, code)
        case code
        when "200" then nil
        when "404", "410" then raise Gone, "#{address} is not there"
        when "429" then raise Unavailable, "#{address} answered that it is asked too often"
        when /\A5/ then raise Trouble, "the server answered #{code}"
        else raise Refused.new("#{address} answered #{code}", status: code)
        end
      end

      # @param given [String] such as "text/html; charset=utf-8"
      def check_type(address, given)
        type = given[/\A[^;\s]+/].to_s.downcase
        return if types.nil? || types.include?(type)

        raise NoDocument, "#{address} is of the type #{type.empty? ? "unknown" : type}, not a page"
      end

      # @return [String] bytes
      def body(address, response)
        whole = "".b
        response.read_body do |part|
          whole << part
          next if whole.bytesize <= largest
          raise Refused, "#{address} is too large" unless cut

          return whole.byteslice(0, largest)
        end
        whole
      end
    end
  end
end
