import Component from "@glimmer/component";
import { action } from "@ember/object";
import { on } from "@ember/modifier";
import { scheduleOnce } from "@ember/runloop";
import { service } from "@ember/service";
import { not } from "discourse/truth-helpers";
import { i18n } from "discourse-i18n";
import MapLocationModal from "./modal/map-location.gjs";
import mapSearchLocation from "../services/map-search-location";

export default class MapLocationSidebar extends Component {
  @service currentUser;
  @service modal;
  @service router;

  constructor() {
    super(...arguments);
    mapSearchLocation.initializeFromProfile(this.currentUser);
    scheduleOnce("afterRender", this, this.restoreLocationRadiusFromQueryParam);
  }

  get mapSearchLocation() {
    return mapSearchLocation;
  }

  get locationDisplay() {
    return (
      this.mapSearchLocation.location?.city ||
      this.mapSearchLocation.location?.address ||
      i18n("map.location_not_set")
    );
  }

  @action
  toggleLocationRadius(event) {
    this.mapSearchLocation.setLocationRadiusEnabled(event.target.checked);
    this.updateLocationRadiusQueryParam();
  }

  updateLocationRadiusQueryParam() {
    if (!this.router.currentRouteName?.startsWith("discovery.")) {
      return;
    }

    const coordinates = this.mapSearchLocation.coordinates;
    const radiusFilter =
      this.mapSearchLocation.useLocationRadius && coordinates
        ? `${coordinates.lat},${coordinates.lon},${this.mapSearchLocation.radius}`
        : null;

    this.router.transitionTo({
      queryParams: { location_radius: radiusFilter },
    });
  }

  restoreLocationRadiusFromQueryParam() {
    const radiusFilter =
      this.router.currentRoute?.queryParams?.location_radius;
    if (typeof radiusFilter !== "string") {
      return;
    }

    const values = radiusFilter.split(",").map(Number);
    if (values.length !== 3) {
      return;
    }

    const [lat, lon, radius] = values;
    if (
      !Number.isFinite(lat) ||
      Math.abs(lat) > 90 ||
      !Number.isFinite(lon) ||
      Math.abs(lon) > 180 ||
      !Number.isFinite(radius) ||
      radius < 1 ||
      radius > 500
    ) {
      return;
    }

    const currentCoordinates = this.mapSearchLocation.coordinates;
    const location =
      currentCoordinates?.lat === lat && currentCoordinates?.lon === lon
        ? this.mapSearchLocation.location
        : { lat, lon, address: `${lat}, ${lon}` };

    this.mapSearchLocation.setLocation(location, radius);
    this.mapSearchLocation.setLocationRadiusEnabled(true);
  }

  @action
  editLocation() {
    this.modal.show(MapLocationModal, {
      model: {
        location: this.mapSearchLocation.location,
        radius: this.mapSearchLocation.radius,
        onSave: (location, radius) => {
          this.mapSearchLocation.setLocation(location, radius);
          this.updateLocationRadiusQueryParam();
        },
      },
    });
  }

  <template>
    {{#if this.currentUser}}
      <div class="map-location-sidebar">
        <span class="map-location-sidebar__label">
          {{i18n "map.location_label"}}
        </span>
        <label class="map-location-sidebar__radius-toggle">
          <input
            checked={{this.mapSearchLocation.useLocationRadius}}
            disabled={{not this.mapSearchLocation.coordinates}}
            type="checkbox"
            {{on "change" this.toggleLocationRadius}}
          />
          {{i18n "map.use_location_radius"}}
        </label>
        <button
          class="map-location-sidebar__button"
          type="button"
          {{on "click" this.editLocation}}
        >
          <span
            class="map-location-sidebar__city"
          >{{this.locationDisplay}}</span>
          <span class="map-location-sidebar__radius">
            {{i18n "map.location_radius" radius=this.mapSearchLocation.radius}}
          </span>
        </button>
      </div>
    {{/if}}
  </template>
}
