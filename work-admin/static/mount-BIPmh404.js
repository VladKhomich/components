import { loadByTagName as t } from "@wippy-fe/proxy";
import { ref as o } from "vue";
const r = /* @__PURE__ */ new Map();
function u(n) {
  let e = r.get(n);
  return e || (e = Promise.resolve(t(n)).then(() => !0, () => (r.delete(n), !1)), r.set(n, e)), e;
}
function d(n) {
  const e = o("idle");
  async function a() {
    e.value === "pending" || e.value === "ready" || (e.value = "pending", e.value = await u(n) ? "ready" : "failed");
  }
  return { state: e, load: a };
}
export {
  u as e,
  d as u
};
