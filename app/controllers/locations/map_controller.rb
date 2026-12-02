# frozen_string_literal: true

require_dependency "locations/radius_search"

module ::Locations
  class MapController < ::ApplicationController
    include RadiusSearch

    requires_plugin PLUGIN_NAME

    def topics
      latitude, longitude, distance, units = location_radius_params
      candidate_limit =
        [[SiteSetting.location_map_max_topics.to_i, 100].min * 5, 500].min
      topic_ids =
        TopicLocation
          .near([latitude, longitude], distance, units:)
          .limit(candidate_limit)
          .map(&:topic_id)

      render json: { topics: serialize_topics(topic_ids) }
    end

    def remote_projects
      limit = [SiteSetting.location_map_max_topics.to_i, 100].min
      latest_topics =
        TopicQuery
          .new(
            current_user,
            category: params[:category],
            no_subcategories: params[:no_subcategories],
            per_page: limit
          )
          .list_latest
          .topics
      latest_topic_ids = latest_topics.map(&:id)
      remote_topic_ids =
        TopicCustomField
          .where(topic_id: latest_topic_ids, name: "location")
          .where(
            "value::jsonb -> 'geo_location' ->> 'lat' IS NULL AND " \
              "value::jsonb -> 'geo_location' ->> 'lon' IS NULL AND " \
              "COALESCE(NULLIF(value::jsonb ->> 'raw', ''), " \
              "NULLIF(value::jsonb ->> 'name', ''), " \
              "NULLIF(value::jsonb ->> 'address', ''), " \
              "NULLIF(value::jsonb ->> 'city', ''), " \
              "NULLIF(value::jsonb ->> 'street', ''), '') <> ''"
          )
          .pluck(:topic_id)

      render json: {
               topics:
                 latest_topics
                   .select { |topic| remote_topic_ids.include?(topic.id) }
                   .map { |topic| serialize_topic(topic, remote: true) }
             }
    end

    private

    def serialize_topics(topic_ids)
      TopicQuery
        .new(
          current_user,
          topic_ids:,
          category: params[:category],
          no_subcategories: params[:no_subcategories]
        )
        .list_map
        .topics
        .map { |topic| serialize_topic(topic) }
    end

    def serialize_topic(topic, remote: false)
      {
        id: topic.id,
        slug: topic.slug,
        fancy_title: topic.fancy_title,
        location: TopicLocationStore.fetch(topic),
        category: {
          color: topic.category&.color,
          slug: topic.category&.slug
        },
        remote:
      }
    end
  end
end
