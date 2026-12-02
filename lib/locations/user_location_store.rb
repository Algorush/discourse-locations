# frozen_string_literal: true

module ::Locations
  class UserLocationStore
    FIELD_NAME = "geo_location"
    PUBLIC_PRECISE_FIELDS = %w[
      address
      addresstype
      boundingbox
      building
      city_district
      county
      display_name
      district
      house_number
      importance
      licence
      name
      neighborhood
      neighbourhood
      osm_id
      osm_type
      place_id
      postalcode
      postcode
      raw
      road
      residential
      state_district
      street
      suburb
      type
      unit
      village
      ward
      zip
    ].freeze
    EARTH_RADIUS_KM = 6371.0088

    def self.fetch(user)
      Payload.parse(user&.custom_fields&.[](FIELD_NAME))
    end

    def self.public_fetch(user)
      payload = fetch(user)
      return if payload.blank?

      coordinates = public_coordinates(user.id, payload["lat"], payload["lon"])
      payload.except!(*PUBLIC_PRECISE_FIELDS)

      if coordinates
        payload["lat"] = coordinates[:lat]
        payload["lon"] = coordinates[:lon]
      else
        payload.delete("lat")
        payload.delete("lon")
      end

      payload
    end

    def self.public_coordinates(user_id, latitude, longitude)
      latitude = Float(latitude)
      longitude = Float(longitude)
      return if !latitude.finite? || !longitude.finite?
      return if latitude.abs > 90 || longitude.abs > 180

      digest =
        OpenSSL::HMAC.digest(
          "SHA256",
          Rails.application.secret_key_base,
          "#{user_id}:#{format("%.7f,%.7f", latitude, longitude)}"
        )
      bearing_seed, distance_seed = digest.unpack("Q>Q>")
      bearing = bearing_seed.to_f / ((1 << 64) - 1) * 2 * Math::PI
      distance_fraction = distance_seed.to_f / ((1 << 64) - 1)
      distance_km = Math.sqrt(1 + 8 * distance_fraction)
      angular_distance = distance_km / EARTH_RADIUS_KM
      latitude_radians = latitude * Math::PI / 180
      longitude_radians = longitude * Math::PI / 180

      offset_latitude =
        Math.asin(
          [
            [
              Math.sin(latitude_radians) * Math.cos(angular_distance) +
                Math.cos(latitude_radians) * Math.sin(angular_distance) *
                  Math.cos(bearing),
              1
            ].min,
            -1
          ].max
        )
      offset_longitude =
        longitude_radians +
          Math.atan2(
            Math.sin(bearing) * Math.sin(angular_distance) *
              Math.cos(latitude_radians),
            Math.cos(angular_distance) -
              Math.sin(latitude_radians) * Math.sin(offset_latitude)
          )

      {
        lat: (offset_latitude * 180 / Math::PI).round(6),
        lon: ((offset_longitude * 180 / Math::PI + 540) % 360 - 180).round(6)
      }
    rescue ArgumentError, TypeError
      nil
    end

    def self.geocoded?(user)
      Payload.geocoded?(fetch(user))
    end

    def self.set(user:, location:)
      payload = Payload.parse(location)
      if payload.present? && !Payload.geocoded?(payload)
        raise Discourse::InvalidParameters.new,
              I18n.t("location.errors.invalid")
      end

      User.transaction do
        user.custom_fields[FIELD_NAME] = payload&.to_json || ""
        user.save_custom_fields(true)
        sync(user, payload:)
      end

      payload
    end

    def self.sync(user_or_id, payload: nil)
      user = user_or_id.is_a?(User) ? user_or_id : User.find_by(id: user_or_id)
      return delete(user_or_id) if user.blank?
      return :unchanged if payload.nil? && !user.custom_fields.key?(FIELD_NAME)

      payload ||= fetch(user)
      return delete(user.id) if !Payload.geocoded?(payload)

      UserLocation.upsert(
        projection_attributes(user.id, payload),
        on_duplicate: :update,
        unique_by: :user_id
      )
      :upserted
    end

    def self.delete(user_or_id)
      user_id = user_or_id.respond_to?(:id) ? user_or_id.id : user_or_id
      UserLocation.where(user_id:).delete_all
      :deleted
    end

    def self.projection_attributes(user_id, payload)
      {
        user_id:,
        latitude: payload["lat"],
        longitude: payload["lon"],
        street: payload["street"],
        district: payload["district"],
        city: payload["city"],
        state: payload["state"],
        postalcode: payload["postalcode"],
        country: payload["country"],
        countrycode: payload["countrycode"],
        international_code: payload["international_code"],
        locationtype: payload["type"],
        boundingbox: payload["boundingbox"]
      }
    end
    private_class_method :projection_attributes
  end
end
