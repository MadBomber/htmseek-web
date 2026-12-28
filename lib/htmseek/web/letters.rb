# frozen_string_literal: true

module Htmseek
  module Web
    # Turns the bytes of a page into letters
    module Letters
      module_function

      # @param bytes [String]
      # @param charset [String, nil] as the server says
      # @return [String] UTF-8; or the bytes, when only the page can say what they are
      def read(bytes, charset)
        encoding = find(charset)
        encoding ? convert(bytes, encoding) : guess(bytes)
      end

      # @return [Encoding, nil] nil for a name that nobody knows
      def find(charset)
        Encoding.find(charset.to_s)
      rescue ArgumentError
        nil
      end

      def convert(bytes, encoding)
        String.new(bytes, encoding:).encode("UTF-8", invalid: :replace, undef: :replace).scrub
      rescue EncodingError
        bytes
      end

      def guess(bytes)
        plain = String.new(bytes, encoding: "UTF-8")
        plain.valid_encoding? ? plain : bytes
      end
    end
  end
end
