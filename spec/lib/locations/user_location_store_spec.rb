# frozen_string_literal: true

RSpec.describe Locations::UserLocationStore do
  fab!(:user)

  it "keeps editable user metadata string-typed to avoid double encoding" do
    expect(
      User.get_custom_field_descriptor(described_class::FIELD_NAME).type
    ).to eq(:string)
  end

  describe ".set" do
    it "persists a canonical payload and its spatial projection" do
      location = {
        lat: "51.5074",
        lon: "-0.1278",
        address: "London, United Kingdom",
        city: "London",
        countrycode: "gb"
      }

      described_class.set(user:, location:)

      user.reload
      raw_location =
        UserCustomField.find_by!(user:, name: described_class::FIELD_NAME).value
      expect(JSON.parse(raw_location)).to eq(location.stringify_keys)
      expect(user.custom_fields["geo_location"]).to eq(
        location.stringify_keys.to_json
      )
      expect(described_class.fetch(user)).to eq(location.stringify_keys)
      expect(Locations::UserLocation.find_by(user:)).to have_attributes(
        latitude: 51.5074,
        longitude: -0.1278,
        city: "London",
        countrycode: "gb"
      )
    end
  end

  describe ".public_fetch" do
    it "returns stable fuzzy coordinates without precise address fields" do
      user.custom_fields[described_class::FIELD_NAME] = {
        lat: "51.5074",
        lon: "-0.1278",
        address: "10 Downing Street, London",
        street: "10 Downing Street",
        postalcode: "SW1A 2AA",
        city: "London",
        countrycode: "gb",
        boundingbox: %w[51.507 51.508 -0.128 -0.127]
      }.to_json
      user.save_custom_fields

      public_location = described_class.public_fetch(user)
      original_latitude = 51.5074 * Math::PI / 180
      latitude_delta =
        public_location["lat"].to_f * Math::PI / 180 - original_latitude
      longitude_delta =
        public_location["lon"].to_f * Math::PI / 180 - (-0.1278 * Math::PI / 180)
      distance_km =
        2 *
          Locations::UserLocationStore::EARTH_RADIUS_KM *
          Math.asin(
            Math.sqrt(
              Math.sin(latitude_delta / 2)**2 +
                Math.cos(original_latitude) *
                  Math.cos(public_location["lat"].to_f * Math::PI / 180) *
                  Math.sin(longitude_delta / 2)**2
            )
          )

      expect(described_class.public_fetch(user)).to eq(public_location)
      expect(distance_km).to be_between(1, 3).inclusive
      expect(public_location).to include(
        "city" => "London",
        "countrycode" => "gb"
      )
      expect(public_location).not_to include(
        "address",
        "street",
        "postalcode",
        "boundingbox"
      )
    end
  end

  describe ".sync" do
    it "does not write a projection when the canonical field is absent" do
      queries = track_sql_queries { described_class.sync(user) }

      expect(queries.grep(/DELETE FROM .*locations_user/)).to be_empty
    end

    it "removes a stale projection when the canonical location is cleared" do
      Locations::UserLocation.upsert(
        { user_id: user.id, latitude: 51.5074, longitude: -0.1278 },
        unique_by: :user_id
      )
      user.custom_fields["geo_location"] = ""
      user.save_custom_fields

      described_class.sync(user)

      expect(Locations::UserLocation.exists?(user:)).to eq(false)
    end
  end
end
