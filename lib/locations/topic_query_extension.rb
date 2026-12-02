# frozen_string_literal: true

module ::Locations
  module TopicQueryExtension
    def self.filter_by_location_radius(topics, radius_filter)
      return topics if radius_filter.blank?

      coordinates = radius_filter.split(",")
      raise Discourse::InvalidParameters if coordinates.length != 3

      latitude, longitude, distance = coordinates.map { |value| Float(value) }
      if !latitude.finite? || latitude.abs > 90 || !longitude.finite? ||
           longitude.abs > 180 || !distance.finite? || !distance.between?(1, 500)
        raise Discourse::InvalidParameters
      end

      nearby_topic_ids =
        TopicLocation
          .near(
            [latitude, longitude],
            distance,
            units: :km,
            select_distance: false,
            select_bearing: false
          )
          .reselect(:topic_id)

      topics.where(id: nearby_topic_ids)
    rescue ArgumentError, TypeError
      raise Discourse::InvalidParameters
    end

    def list_map
      @options[:per_page] = SiteSetting.location_map_max_topics
      create_list(:map) do |topics|
        topics =
          topics.joins(
            "INNER JOIN locations_topic ON locations_topic.topic_id = topics.id"
          )

        Locations::Map.sorted_list_filters.each do |filter|
          topics = filter[:block].call(topics, @options)
        end

        topics
      end
    end
  end
end
