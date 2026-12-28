# frozen_string_literal: true

module Htmseek
  module Web
    # What is noted of a page until the next reading: what its server gave to know it again by, and how it was read
    module Noted
      module_function

      # @param reply [Http::Reply]
      # @return [Hash, nil]
      def of(reply)
        marks = reply.note
        note  = { **marks, "reader" => READER } if marks
        note if Note.problems(note).empty?
      end

      # @param known [Htmseek::KnownEntry, nil]
      # @return [Hash, nil] nil when the page was gone since, or pages are read in another way now
      def before(known)
        note = known.note if known && !known.gone
        note if note.is_a?(Hash) && note["reader"] == READER
      end
    end
  end
end
