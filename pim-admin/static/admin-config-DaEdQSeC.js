import { u as ge, a as ye, b as be, P as ke } from "./wc-runtime-BpDdIfjm.js";
import { defineComponent as P, openBlock as u, createElementBlock as h, createElementVNode as f, createVNode as c, unref as i, toDisplayString as E, renderSlot as Ce, createTextVNode as A, createCommentVNode as $, createBlock as I, createSlots as he, withCtx as y, normalizeClass as le, Fragment as ne, ref as r, watch as O, withModifiers as oe, useId as _e, computed as $e, onUnmounted as xe, renderList as Se, nextTick as te } from "vue";
import { on as we, host as ae } from "@wippy-fe/proxy";
import { _ as Ie, a as Te, b as ie, p as se, c as re, d as Ae, e as Ve, r as Le } from "./NativeDialog.vue_vue_type_script_setup_true_lang-B5diTAHb.js";
import x from "primevue/button";
import De from "primevue/iconfield";
import Re from "primevue/inputicon";
import ue from "primevue/inputtext";
import { Icon as V } from "@iconify/vue";
function q(n) {
  return !!n && typeof n == "object" && !Array.isArray(n);
}
function je(n, v) {
  return n;
}
function Ue(n, v, d) {
  const s = q(n) ? n : {}, m = [
    s,
    q(s.data) ? s.data : null,
    q(s.payload) ? s.payload : null,
    q(s.detail) ? s.detail : null
  ].filter(Boolean);
  for (const l of m) {
    if (l.event !== "component.meta.changed" && l.event !== "component.deleting" && l.event !== "component.deleted") continue;
    const p = String(l.component_id || ""), _ = String(s.topic || l.topic || "");
    if (!p && (!_.startsWith("component.") || _ === "component.")) continue;
    const k = p || v || _.slice(10);
    return l.event === "component.deleting" && typeof l.deletion_job_id == "string" && l.deletion_job_id ? { event: l.event, component_id: k, deletion_job_id: l.deletion_job_id } : l.event !== "component.meta.changed" ? { event: l.event, component_id: k } : {
      event: "component.meta.changed",
      component_id: k,
      meta: je(q(l.meta) ? l.meta : {}),
      deleted: Array.isArray(l.deleted) ? l.deleted.map(String) : []
    };
  }
  return null;
}
function Be(n, v, d) {
  const s = Ue(n, v);
  return s?.event === "component.meta.changed" ? s : null;
}
const Ne = { class: "kx-empty" }, qe = { class: "kx-empty-ico" }, Ee = { class: "kx-empty-title" }, Pe = {
  key: 0,
  class: "kx-empty-sub"
}, Fe = /* @__PURE__ */ P({
  __name: "EmptyState",
  props: {
    icon: {},
    title: {},
    hint: {},
    cta: {},
    ctaIcon: {}
  },
  emits: ["cta"],
  setup(n) {
    return (v, d) => (u(), h("div", Ne, [
      f("div", qe, [
        c(i(V), {
          icon: n.icon,
          "aria-hidden": "true"
        }, null, 8, ["icon"])
      ]),
      f("div", Ee, E(n.title), 1),
      n.hint || v.$slots.hint ? (u(), h("p", Pe, [
        Ce(v.$slots, "hint", {}, () => [
          A(E(n.hint), 1)
        ])
      ])) : $("", !0),
      n.cta ? (u(), I(i(x), {
        key: 1,
        label: n.cta,
        onClick: d[0] || (d[0] = (s) => v.$emit("cta"))
      }, he({ _: 2 }, [
        n.ctaIcon ? {
          name: "icon",
          fn: y(({ class: s }) => [
            c(i(V), {
              icon: n.ctaIcon,
              class: le(s),
              "aria-hidden": "true"
            }, null, 8, ["icon", "class"])
          ]),
          key: "0"
        } : void 0
      ]), 1032, ["label"])) : $("", !0)
    ]));
  }
}), Me = /* @__PURE__ */ P({
  __name: "SettingsDirectoryActions",
  props: {
    createLabel: {}
  },
  emits: ["create", "defaults"],
  setup(n) {
    return (v, d) => (u(), h(ne, null, [
      c(i(x), {
        type: "button",
        text: "",
        "aria-label": n.createLabel,
        title: n.createLabel,
        onClick: d[0] || (d[0] = (s) => v.$emit("create"))
      }, {
        icon: y(() => [
          c(i(V), {
            icon: "tabler:plus",
            "aria-hidden": "true"
          })
        ]),
        _: 1
      }, 8, ["aria-label", "title"]),
      c(i(x), {
        type: "button",
        text: "",
        "aria-label": "Application defaults",
        title: "Application defaults",
        onClick: d[1] || (d[1] = (s) => v.$emit("defaults"))
      }, {
        icon: y(() => [
          c(i(V), {
            icon: "tabler:settings",
            "aria-hidden": "true"
          })
        ]),
        _: 1
      })
    ], 64));
  }
}), ze = { class: "pim-stack" }, Oe = { class: "dialog-actions" }, Ke = /* @__PURE__ */ P({
  __name: "CreateCatalog",
  props: {
    visible: { type: Boolean }
  },
  emits: ["close", "created"],
  setup(n, { emit: v }) {
    const d = n, s = v, m = r(""), l = r(), p = r(!1);
    let _;
    O(() => d.visible, (S) => {
      if (S) {
        const e = crypto.getRandomValues(new Uint32Array(4));
        _ = Array.from(e, (C) => C.toString(16).padStart(8, "0")).join("");
      }
    }, { immediate: !0 });
    async function k() {
      const S = m.value.trim();
      if (!(!S || p.value)) {
        p.value = !0, l.value = void 0;
        try {
          const e = await se.createCatalog(S, _);
          m.value = "", s("close"), s("created", e.catalog_id);
        } catch (e) {
          l.value = re(e, "Could not create the catalog.");
        } finally {
          p.value = !1;
        }
      }
    }
    return (S, e) => (u(), I(Ie, {
      visible: n.visible,
      label: "Create catalog",
      busy: p.value,
      onClose: e[2] || (e[2] = (C) => s("close"))
    }, {
      default: y(() => [
        f("form", {
          class: "dialog-box",
          onSubmit: oe(k, ["prevent"])
        }, [
          e[7] || (e[7] = f("h2", null, "Create catalog", -1)),
          e[8] || (e[8] = f("p", { class: "muted" }, "After creating it, set up the product families and fields it needs.", -1)),
          f("label", ze, [
            e[3] || (e[3] = f("span", { class: "small muted" }, "Catalog name", -1)),
            c(i(ue), {
              modelValue: m.value,
              "onUpdate:modelValue": e[0] || (e[0] = (C) => m.value = C),
              autofocus: "",
              placeholder: "For example, Outdoor equipment"
            }, null, 8, ["modelValue"])
          ]),
          c(Te, {
            class: "small pim-ia-disclosure",
            label: "Catalog pack technical details"
          }, {
            default: y(() => [...e[4] || (e[4] = [
              f("p", null, [
                A("To create a catalog with a UI app preset, pass the catalog pack registry ID as "),
                f("code", null, "pack"),
                A(" to "),
                f("code", null, "PIMCatalogCreate"),
                A(".")
              ], -1)
            ])]),
            _: 1
          }),
          l.value ? (u(), I(ie, {
            key: 0,
            error: l.value
          }, null, 8, ["error"])) : $("", !0),
          f("div", Oe, [
            c(i(x), {
              severity: "secondary",
              outlined: "",
              disabled: p.value,
              onClick: e[1] || (e[1] = (C) => s("close"))
            }, {
              default: y(() => [
                c(i(V), {
                  icon: "tabler:x",
                  "aria-hidden": "true"
                }),
                e[5] || (e[5] = A(" Cancel", -1))
              ]),
              _: 1
            }, 8, ["disabled"]),
            c(i(x), {
              type: "submit",
              disabled: p.value || !m.value.trim(),
              loading: p.value
            }, {
              default: y(() => [...e[6] || (e[6] = [
                A("Create catalog", -1)
              ])]),
              _: 1
            }, 8, ["disabled", "loading"])
          ])
        ], 32)
      ]),
      _: 1
    }, 8, ["visible", "busy"]));
  }
}), Ge = {
  key: 1,
  class: "kx-loading",
  role: "status"
}, He = ["aria-describedby", "aria-current", "onClick"], We = { class: "picker-name" }, Je = ["id"], Qe = {
  key: 3,
  class: "picker-message",
  role: "status"
}, Xe = ["route", "catalog-id", "focus-back"], Ye = {
  key: 1,
  class: "kx-loading",
  role: "status"
}, Ze = {
  key: 2,
  class: "kx-err",
  role: "alert"
}, et = /* @__PURE__ */ P({
  __name: "AdminApp",
  props: {
    route: {}
  },
  emits: ["navigate", "dirty-change"],
  setup(n, { emit: v }) {
    const d = n, s = v, m = r(!1), l = r(!1), p = r(!1), _ = r(!1), k = r(!1), S = r(!1), e = r(""), C = r(""), H = r(), W = r(), K = r();
    let L = !0;
    async function J() {
      l.value = !0;
      try {
        m.value = await Ve("kickside-pim-catalog-settings");
      } finally {
        l.value = !1;
      }
    }
    J();
    async function ce(a) {
      p.value = !1, G(a), B.value && (D.value = "", await te()), await N();
    }
    const F = r("");
    O(k, (a) => s("dirty-change", a), { flush: "sync" });
    function Q(a) {
      d.route !== void 0 && a !== d.route && s("navigate", a);
    }
    function X(a) {
      const t = e.value;
      !t || d.route === void 0 || (F.value = a, Q(a ? encodeURIComponent(t) + "/" + a : encodeURIComponent(t)));
    }
    function G(a, t = !0) {
      L = !1, S.value = t, t && H.value?.focus({ preventScroll: !0 }), C.value = e.value = a, X("overview");
    }
    O(() => d.route, (a) => {
      if (a === void 0) return;
      const [t, ...o] = a.split("/");
      let g;
      try {
        g = decodeURIComponent(t ?? "");
      } catch {
        return;
      }
      g && (L = !1), g !== e.value && (e.value = g, g && (C.value = g), S.value = !1, k.value = !1), F.value = o.join("/");
    }, { immediate: !0 });
    async function de() {
      if (_.value) return !1;
      if (!k.value) return !0;
      _.value = !0;
      try {
        return await ae.confirm({ header: "Discard unsaved changes?", message: "Leaving these settings will discard unsaved catalog and plugin changes.", acceptLabel: "Discard changes", rejectLabel: "Keep editing" });
      } finally {
        _.value = !1;
      }
    }
    async function Y() {
      return await de() ? (k.value = !1, e.value = "", F.value = "", Q(""), await te(), (W.value?.querySelector('[aria-current="true"]') ?? K.value?.querySelector("input"))?.focus(), !0) : !1;
    }
    function ve() {
      L = !1, p.value = !0;
    }
    const Z = _e(), b = r(), M = r();
    function me(a) {
      k.value = a.detail.dirty;
    }
    const D = r(""), B = $e(() => D.value.trim()), T = r(!0), w = r(), R = r(), j = Le();
    let z;
    async function N(a, t = B.value || void 0) {
      if (a != null && T.value) return;
      clearTimeout(z);
      const o = j.begin();
      T.value = !0, w.value = void 0;
      try {
        const g = await se.listCatalogs(a, t);
        if (!j.current(o)) return;
        const ee = g.catalogs.filter((U) => U.access.admin);
        if (b.value = a == null ? ee : [...b.value ?? [], ...ee], R.value = g.after, !t && R.value == null && (M.value = b.value.length, C.value && !b.value.some((U) => U.catalog_id === C.value) && (C.value = e.value = "", k.value = !1), L)) {
          L = !1;
          const U = b.value[0];
          b.value.length === 1 && U && G(U.catalog_id, !1);
        }
      } catch (g) {
        j.current(o) && (w.value = { error: re(g, "Could not load catalogs."), after: a, text: t });
      } finally {
        j.current(o) && (T.value = !1);
      }
    }
    function fe() {
      const a = w.value;
      a && N(a.after, a.text);
    }
    O(B, () => {
      L = !1, j.begin(), clearTimeout(z), b.value = void 0, R.value = void 0, T.value = !0, w.value = void 0, z = setTimeout(() => {
        N();
      }, 250);
    });
    const pe = we("component.meta.changed", (a) => {
      const t = Be(a);
      if (!t) return;
      const o = b.value?.find((g) => g.catalog_id === t.component_id);
      o && (typeof t.meta.title == "string" && (o.title = t.meta.title.trim() || "Catalog"), t.deleted.includes("title") && (o.title = "Catalog"));
    });
    return ge(N), xe(() => {
      pe(), clearTimeout(z), j.begin();
    }), (a, t) => (u(), h("main", {
      class: le(["kx-shell kx-settings-shell pim-system", { "pim-catalog-selected": e.value && m.value }])
    }, [
      !e.value || !m.value ? (u(), I(Ae, {
        key: 0,
        settings: "",
        class: "pim-catalog-picker",
        title: "Catalogs",
        count: M.value ?? b.value?.length
      }, {
        actions: y(() => [
          c(Me, {
            "create-label": "Create catalog",
            onCreate: ve,
            onDefaults: t[0] || (t[0] = (o) => i(ae).navigate("/system/settings"))
          })
        ]),
        toolbar: y(() => [
          f("div", {
            ref_key: "searchField",
            ref: K,
            class: "picker-search"
          }, [
            c(i(De), null, {
              default: y(() => [
                c(i(Re), null, {
                  default: y(() => [
                    c(i(V), {
                      icon: "tabler:search",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                }),
                c(i(ue), {
                  type: "search",
                  modelValue: D.value,
                  "onUpdate:modelValue": t[1] || (t[1] = (o) => D.value = o),
                  class: "picker-search-input",
                  "aria-label": "Search catalogs",
                  placeholder: "Search catalogs…"
                }, null, 8, ["modelValue"]),
                D.value ? (u(), I(i(x), {
                  key: 0,
                  type: "button",
                  text: "",
                  severity: "secondary",
                  class: "picker-search-clear",
                  "aria-label": "Clear search",
                  onClick: t[2] || (t[2] = (o) => {
                    D.value = "", K.value?.querySelector("input")?.focus();
                  })
                }, {
                  icon: y(() => [
                    c(i(V), {
                      icon: "tabler:x",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                })) : $("", !0)
              ]),
              _: 1
            })
          ], 512)
        ]),
        default: y(() => [
          w.value ? (u(), I(ie, {
            key: 0,
            error: w.value.error
          }, {
            default: y(() => [
              c(i(x), {
                label: "Retry",
                type: "button",
                severity: "secondary",
                outlined: "",
                size: "small",
                onClick: fe
              })
            ]),
            _: 1
          }, 8, ["error"])) : T.value ? (u(), h("p", Ge, E(B.value ? "Searching catalogs…" : "Loading catalogs…"), 1)) : $("", !0),
          b.value?.length ? (u(), h("ul", {
            key: 2,
            ref_key: "list",
            ref: W,
            class: "picker-list"
          }, [
            (u(!0), h(ne, null, Se(b.value, (o) => (u(), h("li", {
              key: o.catalog_id
            }, [
              f("button", {
                type: "button",
                class: "picker-row pim-catalog-row",
                "aria-describedby": i(Z) + "-" + o.catalog_id,
                "aria-current": C.value === o.catalog_id ? "true" : void 0,
                onClick: (g) => G(o.catalog_id)
              }, [
                f("span", We, E(o.title || "Untitled catalog"), 1),
                f("span", {
                  id: i(Z) + "-" + o.catalog_id,
                  class: "picker-row-description"
                }, E(typeof o.product_count == "number" ? o.product_count + (o.product_count === 1 ? " product" : " products") : "Product count unavailable"), 9, Je)
              ], 8, He)
            ]))), 128))
          ], 512)) : $("", !0),
          !w.value && !T.value && B.value && !b.value?.length && R.value == null ? (u(), h("p", Qe, "No catalogs match. Try another name.")) : $("", !0),
          R.value != null ? (u(), I(i(x), {
            key: 4,
            label: "Load more catalogs",
            type: "button",
            disabled: T.value || !!w.value,
            onClick: t[3] || (t[3] = (o) => N(R.value)),
            severity: "secondary",
            outlined: "",
            size: "small"
          }, null, 8, ["disabled"])) : $("", !0)
        ]),
        _: 1
      }, 8, ["count"])) : $("", !0),
      f("section", {
        ref_key: "detail",
        ref: H,
        class: "pim-system-main",
        "aria-label": "Catalog settings detail",
        tabindex: "-1"
      }, [
        e.value && m.value ? (u(), h("kickside-pim-catalog-settings", {
          route: d.route === void 0 ? void 0 : F.value,
          onNavigate: t[4] || (t[4] = oe((o) => X(o.detail.route), ["stop"])),
          key: e.value,
          "catalog-id": e.value,
          embedded: "true",
          "focus-back": String(S.value),
          onOpenCatalogPicker: Y,
          onDirtyChange: me
        }, null, 40, Xe)) : e.value && l.value ? (u(), h("p", Ye, "Loading catalog settings…")) : e.value ? (u(), h("p", Ze, [
          t[6] || (t[6] = A("Catalog settings are unavailable.", -1)),
          c(i(x), {
            label: "Back to catalogs",
            severity: "secondary",
            text: "",
            onClick: Y
          }),
          c(i(x), {
            label: "Retry",
            severity: "secondary",
            outlined: "",
            onClick: J
          })
        ])) : b.value && !w.value ? (u(), I(Fe, {
          key: 3,
          icon: "tabler:adjustments",
          title: M.value === 0 ? "No catalogs yet" : "Choose a catalog",
          hint: M.value === 0 ? "Create a catalog to set up families, fields, channels and access." : "Select a catalog to manage its families, fields, channels and access."
        }, null, 8, ["title", "hint"])) : $("", !0)
      ], 512),
      c(Ke, {
        visible: p.value,
        onClose: t[5] || (t[5] = (o) => p.value = !1),
        onCreated: ce
      }, null, 8, ["visible"])
    ], 2));
  }
}), tt = /* @__PURE__ */ P({
  __name: "AdminRoot",
  setup(n) {
    const v = ye(), d = be();
    return (s, m) => (u(), I(et, {
      route: i(v).route,
      onNavigate: m[0] || (m[0] = (l) => i(d)("navigate", { route: l })),
      onDirtyChange: m[1] || (m[1] = (l) => i(d)("dirty-change", { dirty: l }))
    }, null, 8, ["route"]));
  }
}), dt = { rootComponent: tt, plugins: [ke] };
export {
  dt as config
};
