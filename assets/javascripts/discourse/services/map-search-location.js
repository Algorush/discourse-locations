import { tracked } from "@glimmer/tracking";
import { parseGeoLocation } from "../lib/location-utilities";

class MapSearchLocation {
  @tracked criteria = { location: null, radius: 50, useLocationRadius: false };

  #initialized = false;

  initializeFromProfile(currentUser) {
    if (this.#initialized) {
      return;
    }

    this.#initialized = true;
    this.criteria = {
      location:
        parseGeoLocation(currentUser?.geo_location) ||
        parseGeoLocation(currentUser?.custom_fields?.geo_location),
      radius: 50,
      useLocationRadius: false,
    };
  }

  setLocation(location, radius) {
    const lat = Number(location?.lat);
    const lon = Number(location?.lon);
    const hasCoordinates =
      Number.isFinite(lat) &&
      Number.isFinite(lon) &&
      Math.abs(lat) <= 90 &&
      Math.abs(lon) <= 180 &&
      location?.lat !== null &&
      location?.lat !== undefined &&
      location?.lon !== null &&
      location?.lon !== undefined &&
      `${location.lat}`.trim() !== "" &&
      `${location.lon}`.trim() !== "";

    this.criteria = {
      location,
      radius,
      useLocationRadius: this.criteria.useLocationRadius && hasCoordinates,
    };
  }

  setLocationRadiusEnabled(enabled) {
    this.criteria = {
      ...this.criteria,
      useLocationRadius: Boolean(enabled) && Boolean(this.coordinates),
    };
  }

  get location() {
    return this.criteria.location;
  }

  get radius() {
    return this.criteria.radius;
  }

  get useLocationRadius() {
    return this.criteria.useLocationRadius;
  }

  get coordinates() {
    const { lat, lon } = this.location || {};
    if (
      lat === null ||
      lat === undefined ||
      `${lat}`.trim() === "" ||
      lon === null ||
      lon === undefined ||
      `${lon}`.trim() === "" ||
      !Number.isFinite(Number(lat)) ||
      !Number.isFinite(Number(lon)) ||
      Math.abs(Number(lat)) > 90 ||
      Math.abs(Number(lon)) > 180
    ) {
      return null;
    }

    return { lat: Number(lat), lon: Number(lon) };
  }
}

export default new MapSearchLocation();
