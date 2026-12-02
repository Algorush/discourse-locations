# frozen_string_literal: true
require "rails_helper"

RSpec.describe UserSerializer do
  fab!(:user)
  fab!(:viewer, :user)

  before do
    SiteSetting.location_enabled = true
    user.custom_fields["geo_location"] = {
      lat: "51.5074",
      lon: "-0.1278",
      address: "10 Downing Street, London",
      street: "10 Downing Street",
      postalcode: "SW1A 2AA",
      city: "London",
      countrycode: "gb"
    }.to_json
    user.save_custom_fields
  end

  it "returns a fuzzy location without precise address details" do
    serialized_user =
      described_class.new(user, scope: Guardian.new(viewer), root: false).as_json

    expect(serialized_user[:geo_location]).to eq(
      Locations::UserLocationStore.public_fetch(user)
    )
    expect(serialized_user[:geo_location]).to include(
      "city" => "London",
      "countrycode" => "gb"
    )
    expect(serialized_user[:geo_location]).not_to include(
      "address",
      "street",
      "postalcode"
    )
  end
end
