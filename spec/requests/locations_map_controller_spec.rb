# frozen_string_literal: true

require "rails_helper"

RSpec.describe Locations::MapController do
  fab!(:user)

  before do
    sign_in(user)
    SiteSetting.location_enabled = true
  end

  describe "#topics" do
    it "returns visible mapped topics within the requested radius" do
      nearby_topic = Fabricate(:topic, user:)
      distant_topic = Fabricate(:topic, user:)
      timestamp = Time.current

      Locations::TopicLocation.insert_all!(
        [
          {
            topic_id: nearby_topic.id,
            latitude: 51.5074,
            longitude: -0.1278,
            created_at: timestamp,
            updated_at: timestamp
          },
          {
            topic_id: distant_topic.id,
            latitude: 40.7128,
            longitude: -74.006,
            created_at: timestamp,
            updated_at: timestamp
          }
        ]
      )

      get "/locations/map/topics.json",
          params: {
            lat: 51.5,
            lon: -0.12,
            distance: 50,
            units: "km"
          }

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig("topics").map { |topic| topic["id"] }).to eq(
        [nearby_topic.id]
      )
    end
  end

  describe "#remote_projects" do
    it "returns visible topics with a location but no coordinates" do
      remote_topic = Fabricate(:topic, user:)
      mapped_topic = Fabricate(:topic, user:)
      empty_location_topic = Fabricate(:topic, user:)
      remote_topic.custom_fields["location"] = { "raw" => "Online" }
      remote_topic.save_custom_fields(true)
      empty_location_topic.custom_fields["location"] = {}
      empty_location_topic.save_custom_fields(true)
      mapped_topic.custom_fields["location"] = {
        "geo_location" => {
          "lat" => "51.5074",
          "lon" => "-0.1278"
        }
      }
      mapped_topic.save_custom_fields(true)

      get "/locations/map/remote_projects.json"

      expect(response).to have_http_status(:ok)
      expect(response.parsed_body.dig("topics").map { |topic| topic["id"] }).to eq(
        [remote_topic.id]
      )
    end
  end
end
