import "vue";
import "./wc-runtime-UUwuoPn6.js";
import "pinia";
import { e as o } from "./element-5YeCskF_.js";
import { define as r } from "@wippy-fe/proxy";
const t = o(
  () => import("./admin-config-Q8La1HfA.js").then((e) => e.config),
  { type: "object", properties: { route: { type: "string", default: "" } } }
);
async function c() {
  return t;
}
r(import.meta.url, t);
export {
  c as webComponent
};
