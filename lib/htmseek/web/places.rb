# frozen_string_literal: true

module Htmseek
  module Web
    # Where pages say who wrote them, and when
    module Places
      # Where a date is, the best place first: what an element must have, and what it must be in
      DATES = [ [ { name: "meta", "property" => "article:published_time" } ], [ { name: "meta", "itemprop" => "datePublished" } ], [ { "itemprop" => "datePublished" } ],
                *%w[date dc.date DC.date pubdate].map { [ { name: "meta", "name" => it } ] },
                [ { name: "time", "datetime" => nil }, { name: "article" } ], [ { name: "time", "datetime" => nil }, { name: "main" } ] ].freeze

      NAMES = [ *%w[author dc.creator DC.creator].map { [ { name: "meta", "name" => it } ] }, [ { name: "meta", "property" => "article:author" } ],
                [ { "itemprop" => "name" }, { "itemprop" => "author" } ], [ { "itemprop" => "author" } ],
                [ { "rel" => "author" }, { name: "article" } ], [ { "rel" => "author" }, { name: "main" } ],
                [ { class: "author" }, { class: "byline" } ], [ { class: "post-author" } ], [ { class: "byline" } ] ].freeze

      module_function

      # @param wanted [Hash] see DATES; a class is one of several, and nil is any value. All want an attribute
      # @param place [Hash, nil] what it must be in; nil: anything
      # @return [Array<Tree::Element>]
      def found(page, wanted, place = nil)
        fitting = page.marked.select { fits?(it, wanted) }
        return fitting if place.nil? || fitting.empty?

        inside = page.outermost { fits?(it, place) }.flat_map { page.within(it) }.to_set
        fitting.select { inside.include?(it) }
      end

      def fits?(element, wanted)
        wanted.all? do |key, value|
          told = element[key]
          case key
          when :name then element.name == value
          when :class then element.classes.include?(value)
          else value ? told == value : told
          end
        end
      end
    end
  end
end
