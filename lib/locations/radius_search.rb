# frozen_string_literal: true

module ::Locations
  module RadiusSearch
    private

    def location_radius_params
      latitude = Float(params.require(:lat))
      longitude = Float(params.require(:lon))
      distance = Float(params.require(:distance))
      units = params.fetch(:units, "km")

      if !latitude.finite? || latitude.abs > 90 || !longitude.finite? ||
           longitude.abs > 180 || !distance.finite? ||
           !distance.between?(1, 500) || !%w[km mi].include?(units)
        raise Discourse::InvalidParameters
      end

      [latitude, longitude, distance, units.to_sym]
    rescue ArgumentError, TypeError
      raise Discourse::InvalidParameters
    end
  end
end
