import Component from "@glimmer/component";
import { tracked } from "@glimmer/tracking";
import { array } from "@ember/helper";
import { Input } from "@ember/component";
import { on } from "@ember/modifier";
import { action } from "@ember/object";
import { service } from "@ember/service";
import { not } from "discourse/truth-helpers";
import DButton from "discourse/ui-kit/d-button";
import DModal from "discourse/ui-kit/d-modal";
import dIcon from "discourse/ui-kit/helpers/d-icon";
import { i18n } from "discourse-i18n";
import { geoLocationSearch } from "../../lib/location-utilities.js";
import LocationSelector from "../location-selector.gjs";
import LocationsMap from "../locations-map.gjs";

export default class MapLocationModal extends Component {
  @service siteSettings;

  @tracked selectedLocation = this.args.model.location || null;
  @tracked radius = this.args.model.radius || 50;
  @tracked mapCenter = this.initialMapCenter;
  @tracked mapLocations = this.initialMapLocations;
  @tracked error = null;
  @tracked loadingLocation = false;

  get title() {
    return i18n("map.edit_location");
  }

  get initialMapCenter() {
    const { lat, lon } = this.args.model.location || {};
    return this.validCoordinates(lat, lon) ? [Number(lat), Number(lon)] : null;
  }

  get initialMapLocations() {
    const { lat, lon, address } = this.args.model.location || {};
    if (!this.validCoordinates(lat, lon)) {
      return [];
    }

    return [this.markerLocation(Number(lat), Number(lon), address)];
  }

  get canSave() {
    const { lat, lon } = this.selectedLocation || {};
    return (
      this.validCoordinates(lat, lon) &&
      Number(this.radius) >= 1 &&
      Number(this.radius) <= 500
    );
  }

  get previewTopic() {
    const { lat, lon, address } = this.selectedLocation || {};
    if (!this.validCoordinates(lat, lon)) {
      return null;
    }

    return {
      id: "map-location-picker",
      slug: "map-location-picker",
      fancy_title: address || `${lat}, ${lon}`,
      location: {
        geo_location: { lat: Number(lat), lon: Number(lon) },
      },
    };
  }

  validCoordinates(lat, lon) {
    return (
      lat !== null &&
      lat !== undefined &&
      lon !== null &&
      lon !== undefined &&
      `${lat}`.trim() !== "" &&
      `${lon}`.trim() !== "" &&
      Number.isFinite(Number(lat)) &&
      Number.isFinite(Number(lon))
    );
  }

  markerLocation(lat, lon, address) {
    return {
      geo_location: { lat, lon },
      marker: { title: address || "" },
    };
  }

  @action
  updateLocation(location) {
    this.selectedLocation = location;
    this.error = null;

    if (!this.validCoordinates(location?.lat, location?.lon)) {
      this.mapCenter = null;
      this.mapLocations = [];
      return;
    }

    const lat = Number(location.lat);
    const lon = Number(location.lon);
    this.mapCenter = [lat, lon];
    this.mapLocations = [
      this.markerLocation(lat, lon, location.address),
    ];
  }

  @action
  updateRadius(event) {
    this.radius = event.target.value;
  }

  @action
  async useCurrentLocation() {
    if (!navigator.geolocation || this.loadingLocation) {
      this.error = i18n("map.geolocation_unavailable");
      return;
    }

    this.loadingLocation = true;
    this.error = null;
    try {
      const position = await new Promise((resolve, reject) => {
        navigator.geolocation.getCurrentPosition(resolve, reject);
      });
      const { latitude, longitude } = position.coords;
      const result = await geoLocationSearch(
        { query: `${latitude}, ${longitude}` },
        this.siteSettings.location_geocoding_debounce
      );
      const nearestLocation = result.locations?.[0];
      this.updateLocation(
        nearestLocation || {
          address: `${latitude.toFixed(5)}, ${longitude.toFixed(5)}`,
          lat: latitude,
          lon: longitude,
        }
      );
    } catch (error) {
      this.error =
        error.code === 1
          ? i18n("map.geolocation_denied")
          : error.message || i18n("map.geolocation_unavailable");
    } finally {
      this.loadingLocation = false;
    }
  }

  @action
  save() {
    if (!this.canSave) {
      return;
    }

    this.args.model.onSave(this.selectedLocation, Number(this.radius));
    this.args.closeModal();
  }

  <template>
    <DModal
      class="map-location-modal"
      @closeModal={{@closeModal}}
      @title={{this.title}}
    >
      <div class="map-location-modal__fields">
        <p class="map-location-modal__hint">
          {{i18n "map.location_search_hint"}}
        </p>
        <div class="map-location-modal__field map-location-modal__location">
          {{dIcon "location-dot"}}
          <div class="map-location-modal__field-content">
            <label>{{i18n "map.location_label"}}</label>
            <LocationSelector
              @location={{this.selectedLocation}}
              @onChangeCallback={{this.updateLocation}}
              @placeholder={{i18n "map.location_placeholder"}}
              @hideCurrentLocationButton={{true}}
              @geoAttrs={{array "city"}}
            />
          </div>
        </div>
        <div class="map-location-modal__field map-location-modal__radius">
          <div class="map-location-modal__field-content">
            <label for="map-search-radius">{{i18n "map.radius_label"}}</label>
            <div class="map-location-modal__radius-value">
              <Input
                class="map-search-radius"
                id="map-search-radius"
                max="500"
                min="1"
                step="1"
                @type="number"
                @value={{this.radius}}
                {{on "input" this.updateRadius}}
              />
            </div>
          </div>
        </div>
      </div>
      {{#if this.error}}
        <div class="map-location-modal__error" role="alert">
          {{this.error}}
        </div>
      {{/if}}
      <div class="map-location-modal__map">
        <DButton
          class="map-location-modal__use-location"
          @action={{this.useCurrentLocation}}
          @disabled={{this.loadingLocation}}
          @ariaLabel="map.use_my_location"
          @icon="location-dot"
          @title="map.use_my_location"
        />
        <LocationsMap
          @center={{this.mapCenter}}
          @disableExpand={{true}}
          @locations={{this.mapLocations}}
          @mapElementId="map-location-picker"
          @previewRadius={{if this.canSave this.radius}}
          @topic={{this.previewTopic}}
          @mapType="topic"
          @zoom={{if this.mapCenter 14 2}}
        />
      </div>
      <div class="modal-footer">
        <DButton
          class="btn-primary"
          @action={{this.save}}
          @disabled={{not this.canSave}}
          @label="map.save_location"
        />
        <DButton
          @action={{@closeModal}}
          @label="cancel"
        />
      </div>
    </DModal>
  </template>
}
