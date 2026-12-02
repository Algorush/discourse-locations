import { apiInitializer } from "discourse/lib/api";
import MapLocationSidebar from "../components/map-location-sidebar";

export default apiInitializer((api) => {
  api.addDiscoveryQueryParam("location_radius", {
    default: null,
    refreshModel: true,
    replace: true,
  });
  api.renderInOutlet("before-sidebar-sections", MapLocationSidebar);
});
