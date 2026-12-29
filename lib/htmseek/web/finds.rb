# frozen_string_literal: true

require "digest"

module Htmseek
  module Web
    # What following the links of a site brought: pages, those that give nothing to keep, and
    # those in doubt. A page that gives nothing is listed, and fetch says why: so it is "not
    # taken", and what was read of it before stays. Nothing counts as gone for being in doubt
    class Finds
      # @return [Hash{String => StandardError}] pages that brought no document, and why
      attr_reader :failures

      # @param least [Integer] letters that a page must have
      def initialize(least)
        @least    = least
        @entries  = {}
        @named    = {} # address => the other one that its page gives as its own
        @failures = {}
      end

      # @param page [Page] whose links are followed, whatever becomes of its text
      def keep(page)
        address  = page.address
        document = page.document(least: @least)
        @named[address] = page.other
        @entries[address] = Entry.new(key: address, stamp: Digest::SHA256.hexdigest(document.to_h.except(:note).inspect), document:)
      rescue Skip => e
        skip(address, e)
      rescue StandardError => e
        doubt(address, e)
      end

      # A page that did not come. One that is gone may be one that was read before. What is no
      # page at all, such as a picture, is not listed
      # @param error [StandardError]
      def miss(address, error)
        case error
        when Skip then nil
        when Gone then list(address, gone: true)
        else doubt(address, error)
        end
      end

      # @param complete [Boolean] whether all links were followed
      # @return [Htmseek::Listing]
      def listing(complete)
        Listing.new(entries: @entries.values.reject { copy?(it.key) }, complete:)
      end

      private

      # The stamp is another when the reason is, or the way pages are read
      def skip(address, error)
        @failures[address] = error
        list(address, stamp: Digest::SHA256.hexdigest("#{READER} #{error.class} #{error.message}"))
      end

      def doubt(address, error)
        @failures[address] = error
        reason = error.message.strip
        list(address, doubt: reason.empty? ? error.class.name : reason)
      end

      def list(address, **) = @entries[address] ||= Entry.new(key: address, **)

      # A page may name another as the real one, and be wrong. It is believed when that one was read, says the same, and names no other
      def copy?(address)
        named = @named[address]
        named && @entries.key?(named) && !@named[named] && text(named) == text(address)
      end

      def text(address) = @entries[address].document&.text
    end
  end
end
