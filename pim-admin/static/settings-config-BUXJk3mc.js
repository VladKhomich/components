import { u as ut, a as Pl, b as Tl, P as Il } from "./wc-runtime-DRGsYlWr.js";
import { defineComponent as pe, computed as z, openBlock as e, createBlock as R, resolveDynamicComponent as al, normalizeProps as ql, guardReactiveProps as Nl, createSlots as $e, withCtx as x, createElementVNode as t, normalizeClass as je, createElementBlock as s, Fragment as Z, renderList as se, toDisplayString as y, createCommentVNode as u, unref as a, renderSlot as he, ref as H, onUnmounted as Ke, createVNode as w, createStaticVNode as Dl, createTextVNode as X, withModifiers as Be, normalizeStyle as Vt, useId as Oe, watch as be, withKeys as ot, nextTick as qe, provide as sl, inject as jt, useModel as At, Transition as il, withDirectives as Rt, vShow as Pt, mergeModels as gt, onBeforeUnmount as Fl, toRaw as zl, onMounted as Bl, useSlots as Ml, mergeProps as Ll } from "vue";
import { d as El, e as nl, r as Je, f as Wl, b as ct, p as ye, c as Fe, a as ze, _ as yt, g as Hl, S as Jl } from "./NativeDialog.vue_vue_type_script_setup_true_lang-B5diTAHb.js";
import { Icon as oe } from "@iconify/vue";
import _e from "primevue/tag";
import Y from "primevue/button";
import Kl from "primevue/checkbox";
import Ve from "primevue/message";
import { api as Gl, on as ol, host as tt, loadByTagName as Yl } from "@wippy-fe/proxy";
import Tt from "primevue/selectbutton";
import lt from "primevue/inputtext";
import dl from "primevue/multiselect";
import dt from "primevue/toggleswitch";
import xe from "primevue/select";
import Zl from "primevue/inputnumber";
import Ql from "primevue/textarea";
const Xl = ["aria-label"], ea = {
  key: 0,
  class: "kx-settings-rail-group"
}, ta = ["aria-current", "onClick"], la = { class: "kx-settings-rail-label" }, aa = /* @__PURE__ */ pe({
  __name: "SettingsRail",
  props: {
    label: {},
    title: {},
    count: {},
    value: {},
    groups: {},
    leadingItem: {}
  },
  emits: ["update:value"],
  setup(l) {
    const v = l, i = z(() => v.leadingItem ? [{ items: [v.leadingItem] }, ...v.groups] : v.groups);
    function n(o) {
      const p = [...o.currentTarget.querySelectorAll(".kx-settings-rail-item")], m = p.indexOf(o.target);
      if (m < 0) return;
      let d;
      switch (o.key) {
        case "ArrowDown":
        case "ArrowRight":
          d = (m + 1) % p.length;
          break;
        case "ArrowUp":
        case "ArrowLeft":
          d = (m + p.length - 1) % p.length;
          break;
        case "Home":
          d = 0;
          break;
        case "End":
          d = p.length - 1;
          break;
        default:
          return;
      }
      o.preventDefault(), p[d]?.focus();
    }
    return (o, p) => (e(), R(al(l.title ? El : "div"), ql(Nl(l.title ? { title: l.title, count: l.count, settings: !0 } : { class: "kx-settings-rail-standalone" })), $e({
      default: x(() => [
        t("nav", {
          class: je(["kx-settings-rail", { "kx-settings-rail-framed": l.title }]),
          "aria-label": l.label,
          onKeydown: n
        }, [
          (e(!0), s(Z, null, se(i.value, (m, d) => (e(), s("div", {
            key: m.items[0]?.value ?? d,
            class: je(["kx-settings-rail-section", { "kx-settings-rail-leading": l.leadingItem && d === 0 }])
          }, [
            m.heading ? (e(), s("div", ea, y(m.heading), 1)) : u("", !0),
            (e(!0), s(Z, null, se(m.items, (h) => (e(), s("button", {
              key: h.value,
              type: "button",
              class: "kx-settings-rail-item",
              "aria-current": h.value === l.value ? "true" : void 0,
              onClick: (B) => o.$emit("update:value", h.value)
            }, [
              h.icon ? (e(), R(a(oe), {
                key: 0,
                class: "kx-settings-rail-icon",
                icon: h.icon,
                "aria-hidden": "true"
              }, null, 8, ["icon"])) : u("", !0),
              t("span", la, y(h.label), 1)
            ], 8, ta))), 128))
          ], 2))), 128))
        ], 42, Xl)
      ]),
      _: 2
    }, [
      l.title && o.$slots.actions ? {
        name: "actions",
        fn: x(() => [
          he(o.$slots, "actions")
        ]),
        key: "0"
      } : void 0
    ]), 1040));
  }
}), sa = { class: "pim-stack" }, ia = { class: "form pim-access-card pim-ia-action" }, na = { class: "pim-access-summary" }, oa = ["config"], da = /* @__PURE__ */ pe({
  __name: "CatalogShare",
  props: {
    catalogId: {},
    title: {},
    access: {}
  },
  setup(l) {
    const v = l, i = H(!1), n = H(!1), o = H(""), p = H(), m = H(!1), d = Je(), h = z(() => "/api/v1/component-access/grants/" + encodeURIComponent(v.catalogId)), B = z(() => JSON.stringify({
      resource_id: v.catalogId,
      title: v.title,
      access_url: h.value,
      share_url: "/api/v1/component-access/share/" + encodeURIComponent(v.catalogId)
    })), E = z(() => {
      if (!v.access.admin) return "Only catalog administrators can manage sharing.";
      if (!p.value) return m.value ? "Member counts are unavailable." : "Loading members…";
      const { people: M, groups: $ } = p.value;
      return M + (M === 1 ? " person" : " people") + " and " + $ + ($ === 1 ? " group" : " groups") + " with direct access";
    });
    async function G() {
      if (!v.access.admin) return;
      const M = d.begin();
      m.value = !1;
      try {
        const { data: $ } = await Gl.get(h.value);
        if (!d.current(M)) return;
        if (!$?.success || !Array.isArray($.access)) throw new Error("Grants unavailable");
        const V = $.access.filter((c) => c.subject_type === "group").length;
        p.value = { people: $.access.length - V, groups: V };
      } catch {
        d.current(M) && (p.value = void 0, m.value = !0);
      }
    }
    ut(G), Ke(() => {
      d.begin();
    });
    async function J() {
      n.value = !0, o.value = "", await nl("kickside-share") ? i.value = !0 : o.value = "Could not open sharing. Try again.", n.value = !1;
    }
    return (M, $) => (e(), s("div", sa, [
      t("section", ia, [
        t("div", null, [
          $[1] || ($[1] = t("h3", null, "Members and sharing", -1)),
          t("p", na, y(E.value), 1)
        ]),
        l.access.admin ? (e(), R(a(Y), {
          key: 0,
          type: "button",
          label: "Share catalog",
          loading: n.value,
          onClick: J
        }, {
          icon: x(() => [
            w(a(oe), {
              icon: "tabler:share",
              "aria-hidden": "true"
            })
          ]),
          _: 1
        }, 8, ["loading"])) : u("", !0),
        m.value ? (e(), R(a(Y), {
          key: 1,
          type: "button",
          label: "Reload member counts",
          severity: "secondary",
          text: "",
          onClick: G
        })) : u("", !0)
      ]),
      $[2] || ($[2] = Dl('<section class="form pim-access-card pim-stack" aria-labelledby="pim-access-roles-heading"><h3 id="pim-access-roles-heading">What members can do</h3><dl class="pim-access-roles"><div><dt>Read</dt><dd>View products and their details.</dd></div><div><dt>Write</dt><dd>Create products and update their values.</dd></div><div><dt>Delete</dt><dd>Move products to trash.</dd></div><div><dt>Admin</dt><dd>Manage catalog settings and who has access.</dd></div></dl></section>', 1)),
      i.value ? (e(), s("kickside-share", {
        key: 0,
        config: B.value,
        onClose: $[0] || ($[0] = (V) => i.value = !1),
        onChanged: G
      }, null, 40, oa)) : u("", !0),
      o.value ? (e(), R(a(Ve), {
        key: 1,
        severity: "error",
        role: "alert"
      }, {
        default: x(() => [
          X(y(o.value), 1)
        ]),
        _: 1
      })) : u("", !0)
    ]));
  }
});
function ra(l, v, i = {}) {
  const n = JSON.stringify(l), o = JSON.stringify(i);
  return {
    declaration: JSON.parse(n),
    generation: v,
    pluginConfigs: JSON.parse(o),
    matches: (p, m, d = {}) => v === m && n === JSON.stringify(p) && o === JSON.stringify(d)
  };
}
function Zt(l, v) {
  const i = {};
  for (const [n, o] of Object.entries(v)) {
    const p = o.filter((m) => n === "plugins" ? !l.plugins?.some((d) => d.use === m) : n === "scopes" ? !l.scopes?.includes(m) : n === "attributes" ? !l.aspects?.some((d) => d.attributes?.some((h) => d.namespace + "." + h.code === m)) : n === "aspects" ? !l.aspects?.some((d) => d.namespace === m) : n === "dimensions" ? !l.dimensions?.some((d) => d.name === m) : n === "vocabularies" || n === "families" ? !l[n]?.some((d) => d.code === m) : !l[n]?.some((d) => d.id === m));
    p.length && (i[n] = p);
  }
  return i;
}
const Qt = (l) => !!l && typeof l == "object" && !Array.isArray(l), me = ["string"], rl = { "*": "string" }, ua = { id: "number", code: "string!", type: "string!", scope: me, cardinality: "string", index: "string", index_contexts: [rl], unique: "boolean", vocabulary: "string", default: "json", config: "object", width: "string" }, ca = {
  dimensions: [{ name: "string!", members: me, fallback: { "*": me } }],
  vocabularies: [{ code: "string!", hierarchical: "boolean" }],
  aspects: [{ namespace: "string!", write: { sources: me }, attributes: [ua] }],
  families: [{ code: "string!", aspects: me, variation: [{ axes: me, own: me }], requirements: [{ id: "string!", context: rl, require: me, authored: me }], checks: [{ check: "string!", reads: me, cost: "string", config: "object", enforce: "string" }] }],
  sources: [{ id: "string!", ordering: "string", writes: me, principals: me, audit: "boolean" }],
  channels: [{ id: "string!", requirements: me, families: me }],
  plugins: [{ use: "string!", schema: "json" }],
  scopes: me,
  policy: { "*": "policy" },
  remove: { dimensions: me, vocabularies: me, aspects: me, families: me, sources: me, channels: me, attributes: me, scopes: me, plugins: me }
};
function Ot(l, v, i) {
  if (typeof v == "string") {
    const n = v.replace("!", "");
    if (!(n === "json" || (n === "object" ? Qt(l) : n === "policy" ? l === !1 || typeof l == "string" || typeof l == "number" : typeof l === n)) || v.endsWith("!") && (typeof l != "string" || !l.trim())) throw new Error(`${i} has an invalid ${n} value.`);
  } else if (Array.isArray(v)) {
    if (!Array.isArray(l)) throw new Error(`${i} must be an array.`);
    l.forEach((n, o) => Ot(n, v[0], `${i}[${o}]`));
  } else {
    if (!Qt(l)) throw new Error(`${i} must be an object.`);
    for (const [n, o] of Object.entries(v)) if (typeof o == "string" && o.endsWith("!") && l[n] === void 0) throw new Error(`${i}.${n} is required.`);
    for (const [n, o] of Object.entries(l)) {
      const p = v[n] ?? v["*"];
      if (!p) throw new Error(`${i}.${n} is not an editor field.`);
      Ot(o, p, `${i}.${n}`);
    }
  }
}
function pa(l) {
  const v = JSON.parse(l);
  Ot(v, ca, "Declaration");
  const i = v;
  for (const n of i.dimensions ?? []) n.members ??= [];
  return i;
}
function et(l) {
  return JSON.parse(JSON.stringify(l));
}
const Xt = /^[a-z][a-z0-9_]*$/;
function ma(l) {
  return l.trim().normalize("NFKD").replace(/\p{M}/gu, "").toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, "");
}
function He(l, v, i) {
  i.length ? l[v] = i : delete l[v];
}
function ft(l, v, i) {
  if (i < 0 || i >= l.length || v === i) return;
  const [n] = l.splice(v, 1);
  l.splice(i, 0, n);
}
function ce(l, v) {
  return !l || /[\da-f]{8}-[\da-f]{4}-[\da-f]{4}-[\da-f]{4}-[\da-f]{12}|\b[\w.]+:[\w.-]+/i.test(l) ? v : l;
}
function nt(l) {
  return l ? ce(l.title, "Field type") : "Unknown type";
}
async function ul(l, v) {
  const i = [...new Set(v)].map((o) => ({ type: "user", id: o }));
  if (!i.length) return {};
  const n = await Wl(`/api/v1/pim-admin/catalogs/${encodeURIComponent(l)}/principal_labels`, { refs: i }, "People");
  return Object.fromEntries((n.principals ?? []).map((o) => [o.id, ce(o.label, "Person")]));
}
const bt = [
  { value: "quarter", label: "¼", span: 3 },
  { value: "third", label: "⅓", span: 4 },
  { value: "half", label: "½", span: 6 },
  { value: "full", label: "1", span: 12 }
];
function Ut(l, v, i) {
  return i.width ?? l.attributes[v + "." + i.code]?.width ?? "half";
}
const va = (l) => new Date(l).toLocaleString();
function St(l) {
  const v = Math.abs(l.m).toString(), i = l.m < 0 ? "-" : "";
  if (l.e >= 0) return i + v + "0".repeat(l.e);
  const n = -l.e, o = v.padStart(n + 1, "0");
  return i + o.slice(0, o.length - n) + "." + o.slice(o.length - n);
}
function W(l) {
  const i = (l.includes(".") ? l.slice(l.indexOf(".") + 1) : l).replace(/[_-]+/g, " ").replace(/([a-z])([A-Z])/g, "$1 $2").trim();
  return i ? i[0].toUpperCase() + i.slice(1) : l;
}
function ht(l, v) {
  const i = l.properties;
  return ce(i?.[v]?.title, ce(W(v), "This setting"));
}
function We(l) {
  return l.labels.en ?? Object.values(l.labels)[0] ?? l.code;
}
function cl(l) {
  const v = /* @__PURE__ */ new Map();
  for (const i of l ?? [])
    if (i.code !== "generic")
      for (const n of i.aspects ?? []) {
        const o = v.get(n) ?? [];
        o.push(W(i.code)), v.set(n, o);
      }
  return new Map([...v].map(([i, n]) => [i, "Used by " + n.join(", ")]));
}
function rt(l, v) {
  if (l == null) return "";
  const i = (n) => {
    if (n == null) return "";
    if (typeof n == "object" && "ref" in n) {
      const o = n;
      if (o.ref[0] === "term") {
        const p = o.ref[1].slice(o.ref[1].indexOf(":") + 1), m = o.ref[1].slice(0, o.ref[1].indexOf(":")), d = v?.[m]?.find((h) => h.code === p);
        return d ? We(d) : p;
      }
      return "Linked " + W(o.ref[0]).toLocaleLowerCase();
    }
    if (typeof n == "object" && "v" in n) {
      const o = n;
      return St(o.v) + " " + o.u;
    }
    return typeof n == "object" && "m" in n ? St(n) : typeof n == "boolean" ? n ? "Yes" : "No" : typeof n == "object" ? JSON.stringify(n) : ce(String(n), "Linked record");
  };
  return Array.isArray(l) ? l.map(i).join(", ") : i(l);
}
function fa(l, v, i) {
  const n = rt(v), o = rt(i);
  return !o && n ? `${l} cleared (was ${n})` : n ? `${l}: ${n} → ${o}` : `${l} set to ${o}`;
}
const ba = { class: "pim-table form pim-layout" }, ga = {
  key: 0,
  class: "pim-layout-help muted"
}, ya = {
  key: 1,
  class: "kx-empty"
}, ha = { class: "pim-aspect-head pim-list-header" }, ka = { class: "muted small" }, _a = ["draggable", "onDragstart", "onDragover", "onDrop"], wa = { class: "pim-lcard-top" }, $a = {
  key: 0,
  class: "pim-grip",
  "aria-hidden": "true"
}, Ca = { class: "pim-lcard-name" }, xa = { class: "pim-lcard-type" }, Va = {
  key: 1,
  class: "pim-lcard-move"
}, ja = { class: "pim-aspect-head" }, Oa = { class: "muted small" }, Ua = { class: "pim-canvas" }, Sa = { class: "pim-lcard-top" }, Aa = { class: "pim-lcard-name" }, Ra = { class: "pim-lcard-type" }, Pa = /* @__PURE__ */ pe({
  __name: "LayoutEditor",
  props: {
    draft: {},
    schema: {},
    types: {}
  },
  emits: ["families"],
  setup(l, { emit: v }) {
    const i = l, n = v, o = z(() => i.schema.access.admin), p = z(() => i.draft?.aspects ?? []), m = z(() => new Map(i.types.map((c) => [c.id, nt(c)]))), d = z(() => cl(i.draft.families)), h = z(() => {
      if (!i.schema) return [];
      const c = new Set((i.draft?.aspects ?? []).map((S) => S.namespace)), j = /* @__PURE__ */ new Map();
      for (const [S, O] of Object.entries(i.schema.attributes)) {
        const F = S.split(".")[0];
        c.has(F) || !O.plugin || (j.has(F) || j.set(F, { aspect: F, plugin: O.plugin, codes: [] }), j.get(F).codes.push(S));
      }
      return [...j.values()];
    });
    function B(c, j) {
      return bt.find((S) => S.value === Ut(i.schema, c, j))?.span ?? 6;
    }
    const E = H(null), G = H(null);
    function J(c, j, S) {
      o.value && (E.value = { ns: c, index: j }, S.dataTransfer?.setData("text/plain", c + ":" + j), S.dataTransfer && (S.dataTransfer.effectAllowed = "move"));
    }
    function M(c, j, S) {
      !E.value || E.value.ns !== c || (S.preventDefault(), G.value = { ns: c, index: j });
    }
    function $(c, j) {
      o.value && E.value?.ns === c.namespace && ft(c.attributes ?? [], E.value.index, j), E.value = null, G.value = null;
    }
    function V() {
      E.value = null, G.value = null;
    }
    return (c, j) => (e(), s("div", ba, [
      o.value ? (e(), s("p", ga, "Arrange fields within each group and choose their widths. Review changes before applying the layout.")) : u("", !0),
      p.value.length === 0 ? (e(), s("div", ya, [
        j[2] || (j[2] = X("This catalog has no field groups yet.", -1)),
        o.value ? (e(), s(Z, { key: 0 }, [
          X(" Add a field group in Fields.")
        ], 64)) : u("", !0)
      ])) : u("", !0),
      (e(!0), s(Z, null, se(p.value, (S) => (e(), s("section", {
        key: S.namespace,
        class: "pim-aspect"
      }, [
        t("header", ha, [
          t("div", null, [
            t("h3", null, y(a(W)(S.namespace)), 1),
            t("p", ka, y(d.value.get(S.namespace) ?? "No named family uses this group yet."), 1)
          ]),
          o.value && !d.value.has(S.namespace) ? (e(), R(a(Y), {
            key: 0,
            label: "Open families",
            type: "button",
            text: "",
            size: "small",
            onClick: j[0] || (j[0] = (O) => n("families"))
          })) : u("", !0)
        ]),
        t("div", {
          class: "pim-canvas",
          onDragover: j[1] || (j[1] = Be(() => {
          }, ["prevent"]))
        }, [
          (e(!0), s(Z, null, se(S.attributes ?? [], (O, F) => (e(), s("div", {
            key: O.code,
            class: je(["pim-lcard", { dragging: E.value?.ns === S.namespace && E.value?.index === F, over: G.value?.ns === S.namespace && G.value?.index === F }]),
            style: Vt({ gridColumn: "span " + B(S.namespace, O) }),
            draggable: o.value,
            onDragstart: (Q) => J(S.namespace, F, Q),
            onDragover: (Q) => M(S.namespace, F, Q),
            onDrop: Be((Q) => $(S, F), ["prevent"]),
            onDragend: V
          }, [
            t("div", wa, [
              o.value ? (e(), s("span", $a, [
                w(a(oe), { icon: "tabler:grip-vertical" })
              ])) : u("", !0),
              t("span", Ca, y(a(W)(O.code)), 1),
              t("span", xa, y(m.value.get(O.type) ?? a(nt)(void 0)), 1),
              o.value ? (e(), s("span", Va, [
                w(a(Y), {
                  type: "button",
                  disabled: F === 0,
                  "aria-label": "Move " + a(W)(O.code) + " earlier",
                  onClick: (Q) => a(ft)(S.attributes ?? [], F, F - 1),
                  class: "kx-iconbtn sm",
                  text: "",
                  severity: "secondary",
                  size: "small"
                }, {
                  default: x(() => [
                    w(a(oe), { icon: "tabler:arrow-left" })
                  ]),
                  _: 1
                }, 8, ["disabled", "aria-label", "onClick"]),
                w(a(Y), {
                  type: "button",
                  disabled: F === (S.attributes ?? []).length - 1,
                  "aria-label": "Move " + a(W)(O.code) + " later",
                  onClick: (Q) => a(ft)(S.attributes ?? [], F, F + 1),
                  class: "kx-iconbtn sm",
                  text: "",
                  severity: "secondary",
                  size: "small"
                }, {
                  default: x(() => [
                    w(a(oe), { icon: "tabler:arrow-right" })
                  ]),
                  _: 1
                }, 8, ["disabled", "aria-label", "onClick"])
              ])) : u("", !0)
            ]),
            w(a(Tt), {
              disabled: !o.value,
              "model-value": a(Ut)(l.schema, S.namespace, O),
              options: a(bt),
              "option-label": "label",
              "option-value": "value",
              "allow-empty": !1,
              "aria-label": "Width of " + a(W)(O.code),
              "onUpdate:modelValue": (Q) => O.width = Q
            }, null, 8, ["disabled", "model-value", "options", "aria-label", "onUpdate:modelValue"])
          ], 46, _a))), 128))
        ], 32)
      ]))), 128)),
      (e(!0), s(Z, null, se(h.value, (S) => (e(), s("section", {
        key: S.aspect,
        class: "pim-aspect"
      }, [
        t("header", ja, [
          t("div", null, [
            t("h3", null, y(a(W)(S.aspect)), 1),
            t("p", Oa, y(d.value.get(S.aspect) ?? "No named family uses this group yet."), 1)
          ]),
          j[3] || (j[3] = t("span", { class: "muted small" }, "Provided by a plugin", -1))
        ]),
        t("div", Ua, [
          (e(!0), s(Z, null, se(S.codes, (O) => (e(), s("div", {
            key: O,
            class: "pim-lcard fixed",
            style: Vt({ gridColumn: "span " + (a(bt).find((F) => F.value === l.schema.attributes[O].width)?.span ?? 6) })
          }, [
            t("div", Sa, [
              t("span", Aa, y(a(W)(O)), 1),
              t("span", Ra, y(m.value.get(l.schema.attributes[O].type) ?? a(nt)(void 0)), 1)
            ])
          ], 4))), 128))
        ])
      ]))), 128))
    ]));
  }
}), Ta = {
  class: "pim-history",
  "aria-label": "Catalog history"
}, Ia = {
  key: 1,
  class: "kx-loading",
  role: "status"
}, qa = { class: "pim-table pim-responsive-table" }, Na = ["id"], Da = ["aria-labelledby"], Fa = {
  key: 0,
  scope: "col"
}, za = { class: "muted small" }, Ba = ["datetime"], Ma = {
  key: 0,
  class: "small"
}, La = {
  key: 0,
  class: "muted"
}, Ea = { class: "mono small" }, Wa = {
  key: 0,
  class: "muted"
}, Ha = {
  key: 0,
  class: "muted small"
}, Ja = ["aria-labelledby"], Ka = { class: "pim-stacked-meta muted small" }, Ga = { key: 0 }, Ya = { key: 1 }, Za = ["datetime"], Qa = {
  key: 1,
  class: "kx-empty"
}, Xa = { class: "pim-table-foot" }, es = /* @__PURE__ */ pe({
  __name: "HistoryPanel",
  props: {
    catalogId: {},
    canResolveActors: { type: Boolean }
  },
  setup(l) {
    const v = l, i = H([]), n = H({}), o = H(), p = H(!1), m = H(), d = Je(), h = Oe(), B = z(() => i.value.map(($) => ({
      key: `${$.seq}:${$.n}`,
      at: $.at,
      date: va($.at),
      actor: n.value[$.actor] ?? ce($.actor, "Person"),
      source: $.source ? ce(W($.source), "Data source") : "",
      product: G($),
      context: $.ctx ? ce($.ctx, "Product context") : "",
      change: J($)
    })));
    async function E($ = !1) {
      const V = d.begin();
      p.value = !0, m.value = void 0;
      try {
        const c = await ye.history(v.catalogId, { limit: 50, before: $ ? o.value : void 0 });
        if (!d.current(V)) return;
        if (i.value = $ ? [...i.value, ...c.entries] : c.entries, o.value = c.next, v.canResolveActors)
          try {
            const j = await ul(v.catalogId, c.entries.map((S) => S.actor));
            d.current(V) && (n.value = { ...n.value, ...j });
          } catch {
          }
      } catch (c) {
        if (!d.current(V)) return;
        m.value = Fe(c, "Could not load the history.");
      } finally {
        d.current(V) && (p.value = !1);
      }
    }
    function G($) {
      return $.sku ? $.sku : $.subject.startsWith("p:") ? "purged product" : $.subject.startsWith("t:") ? $.subject.slice(2) : $.subject.startsWith("r:") ? "Release" : ce($.subject, "Catalog");
    }
    function J($) {
      if ($.attribute)
        return fa(W($.attribute), $.before, $.after);
      switch ($.kind) {
        case "schema":
          return "Catalog settings applied";
        case "term": {
          const V = $.after ?? {}, c = V.labels?.en ?? Object.values(V.labels ?? {})[0];
          return V.retired ? "Term retired" : c ? `Term labelled "${c}"` + (V.parent ? ` under ${V.parent}` : "") : "Term changed";
        }
        case "created": {
          const V = $.after ?? {};
          return `Created as ${W(V.family ?? "product")}` + (V.level ? ` at level ${V.level}` : "");
        }
        case "released": {
          const V = $.after ?? {};
          return `Released v${V.version ?? ""} to ${(V.channels ?? []).join(", ")}`;
        }
        case "withdrawn":
          return `Withdrawn from ${(($.after ?? {}).channels ?? []).join(", ")}`;
        case "status":
          return `Status ${String($.before ?? "")} → ${String($.after ?? "")}`;
        case "moved":
          return "Moved under another parent";
        default:
          return W($.kind);
      }
    }
    let M = () => {
    };
    return be(() => v.catalogId, () => {
      M(), d.begin(), i.value = [], n.value = {}, o.value = void 0, m.value = void 0, M = ol(`component.${v.catalogId}`, () => {
        E();
      });
    }, { immediate: !0 }), be(() => v.catalogId, () => {
      E();
    }), ut(() => E()), Ke(() => {
      M(), d.begin();
    }), ($, V) => (e(), s("section", Ta, [
      m.value ? (e(), R(ct, {
        key: 0,
        error: m.value
      }, {
        default: x(() => [
          w(a(Y), {
            severity: "secondary",
            outlined: "",
            size: "small",
            onClick: V[0] || (V[0] = (c) => E())
          }, {
            default: x(() => [...V[2] || (V[2] = [
              X("Retry", -1)
            ])]),
            _: 1
          })
        ]),
        _: 1
      }, 8, ["error"])) : u("", !0),
      p.value ? (e(), s("div", Ia, "Loading history…")) : u("", !0),
      t("div", qa, [
        t("p", {
          id: a(h),
          class: "pim-history-caption muted small"
        }, "Catalog changes, newest first", 8, Na),
        B.value.length ? (e(), s(Z, { key: 0 }, [
          t("table", {
            class: "pim-grid",
            "aria-labelledby": a(h)
          }, [
            t("thead", null, [
              t("tr", null, [
                V[3] || (V[3] = t("th", { scope: "col" }, "When", -1)),
                l.canResolveActors ? (e(), s("th", Fa, "Who")) : u("", !0),
                V[4] || (V[4] = t("th", { scope: "col" }, "What", -1)),
                V[5] || (V[5] = t("th", { scope: "col" }, "Change", -1))
              ])
            ]),
            t("tbody", null, [
              (e(!0), s(Z, null, se(B.value, (c) => (e(), s("tr", {
                key: c.key
              }, [
                t("td", za, [
                  t("time", {
                    datetime: c.at
                  }, y(c.date), 9, Ba)
                ]),
                l.canResolveActors ? (e(), s("td", Ma, [
                  X(y(c.actor), 1),
                  c.source ? (e(), s("span", La, " via " + y(c.source), 1)) : u("", !0)
                ])) : u("", !0),
                t("td", Ea, [
                  X(y(c.product), 1),
                  c.context ? (e(), s("span", Wa, " · " + y(c.context), 1)) : u("", !0)
                ]),
                t("td", null, [
                  X(y(c.change), 1),
                  !l.canResolveActors && c.source ? (e(), s("span", Ha, " via " + y(c.source), 1)) : u("", !0)
                ])
              ]))), 128))
            ])
          ], 8, Da),
          t("ol", {
            role: "list",
            class: "pim-stacked-list",
            "aria-labelledby": a(h)
          }, [
            (e(!0), s(Z, null, se(B.value, (c) => (e(), s("li", {
              key: c.key,
              class: "pim-stacked-row"
            }, [
              t("div", null, y(c.change), 1),
              t("div", Ka, [
                l.canResolveActors ? (e(), s("span", Ga, [
                  t("span", null, y(c.actor), 1),
                  c.source ? (e(), s(Z, { key: 0 }, [
                    X(" via " + y(c.source), 1)
                  ], 64)) : u("", !0)
                ])) : c.source ? (e(), s("span", Ya, "Via " + y(c.source), 1)) : u("", !0),
                t("time", {
                  datetime: c.at
                }, y(c.date), 9, Za),
                t("span", null, [
                  X(y(c.product), 1),
                  c.context ? (e(), s(Z, { key: 0 }, [
                    X(" · " + y(c.context), 1)
                  ], 64)) : u("", !0)
                ])
              ])
            ]))), 128))
          ], 8, Ja)
        ], 64)) : !p.value && !m.value ? (e(), s("div", Qa, "Nothing recorded yet.")) : u("", !0),
        t("div", Xa, [
          t("span", null, y(B.value.length) + " change" + y(B.value.length === 1 ? "" : "s") + " shown", 1),
          o.value ? (e(), R(a(Y), {
            key: 0,
            type: "button",
            disabled: p.value,
            onClick: V[1] || (V[1] = (c) => E(!0)),
            severity: "secondary",
            outlined: "",
            size: "small"
          }, {
            default: x(() => [
              w(a(oe), {
                icon: "tabler:adjustments",
                "aria-hidden": "true"
              }),
              V[6] || (V[6] = X(" Load older", -1))
            ]),
            _: 1
          }, 8, ["disabled"])) : u("", !0)
        ])
      ])
    ]));
  }
}), ts = { class: "system-section-head" }, ls = { class: "system-section-head-text" }, as = {
  key: 0,
  class: "kx-head-actions"
}, ss = /* @__PURE__ */ pe({
  __name: "SettingsSectionHead",
  props: {
    title: {},
    description: {}
  },
  setup(l) {
    return (v, i) => (e(), s("header", ts, [
      t("div", ls, [
        t("h1", null, y(l.title), 1),
        t("p", null, y(l.description), 1)
      ]),
      v.$slots.actions ? (e(), s("div", as, [
        he(v.$slots, "actions")
      ])) : u("", !0)
    ]));
  }
}), is = /* @__PURE__ */ pe({
  __name: "SettingsDraftActions",
  props: {
    busy: { type: Boolean },
    discardDisabled: { type: Boolean },
    reviewDisabled: { type: Boolean }
  },
  emits: ["discard", "review"],
  setup(l) {
    return (v, i) => (e(), s(Z, null, [
      w(a(_e), {
        severity: "warn",
        value: "Unsaved changes"
      }),
      w(a(Y), {
        label: "Discard",
        type: "button",
        severity: "secondary",
        outlined: "",
        disabled: l.busy || l.discardDisabled,
        onClick: i[0] || (i[0] = (n) => v.$emit("discard"))
      }, {
        icon: x(() => [
          w(a(oe), {
            icon: "tabler:restore",
            "aria-hidden": "true"
          })
        ]),
        _: 1
      }, 8, ["disabled"]),
      w(a(Y), {
        label: "Review changes",
        type: "button",
        disabled: l.busy || l.reviewDisabled,
        loading: l.busy,
        onClick: i[1] || (i[1] = (n) => v.$emit("review", n.currentTarget))
      }, null, 8, ["disabled", "loading"])
    ], 64));
  }
}), ns = ["onKeydown"], os = { class: "row pim-add-actions" }, ds = ["id"], Me = /* @__PURE__ */ pe({
  __name: "AddSchemaCode",
  props: {
    label: {},
    action: {},
    existing: {},
    fromName: { type: Boolean },
    regular: { type: Boolean }
  },
  emits: ["add"],
  setup(l, { emit: v }) {
    const i = l, n = v, o = H(""), p = H(!1), m = H(), d = Oe(), h = z(() => {
      const $ = o.value.trim();
      return i.fromName ? ma($) : $;
    }), B = z(() => o.value.trim() ? i.existing?.includes(h.value) ? i.fromName ? "This name is already in use." : "This code is already in use." : i.fromName && !Xt.test(h.value) ? "Use a name that starts with a letter from A to Z." : Xt.test(h.value) ? "" : "Start with a lowercase letter and use only lowercase letters, numbers or underscores." : ""), E = z(() => !!h.value && !B.value);
    async function G() {
      p.value = !0, await qe(), m.value?.querySelector("input")?.focus();
    }
    async function J() {
      p.value = !1, o.value = "", await qe(), m.value?.querySelector("button")?.focus();
    }
    function M() {
      E.value && (n("add", h.value), J());
    }
    return ($, V) => (e(), s("div", {
      ref_key: "row",
      ref: m,
      class: "row pim-add-row"
    }, [
      p.value ? (e(), s("div", {
        key: 1,
        class: "row pim-add-editor",
        onKeydown: ot(Be(J, ["stop", "prevent"]), ["esc"])
      }, [
        w(a(lt), {
          modelValue: o.value,
          "onUpdate:modelValue": V[0] || (V[0] = (c) => o.value = c),
          type: "text",
          placeholder: l.label,
          "aria-label": l.label,
          invalid: !!B.value,
          "aria-describedby": B.value ? a(d) : void 0,
          class: je({ mono: !l.fromName }),
          onKeydown: ot(Be(M, ["prevent"]), ["enter"])
        }, null, 8, ["modelValue", "placeholder", "aria-label", "invalid", "aria-describedby", "class", "onKeydown"]),
        t("div", os, [
          w(a(Y), {
            type: "button",
            disabled: !E.value,
            onClick: M
          }, {
            default: x(() => [
              X(y(l.action), 1)
            ]),
            _: 1
          }, 8, ["disabled"]),
          w(a(Y), {
            type: "button",
            label: "Cancel",
            outlined: "",
            severity: "secondary",
            onClick: J
          })
        ]),
        B.value ? (e(), s("p", {
          key: 0,
          id: a(d),
          role: "status",
          class: "pim-add-code-error small"
        }, y(B.value), 9, ds)) : u("", !0)
      ], 40, ns)) : (e(), R(a(Y), {
        key: 0,
        type: "button",
        "aria-expanded": "false",
        severity: "secondary",
        outlined: "",
        size: l.regular ? void 0 : "small",
        onClick: G
      }, {
        default: x(() => [
          w(a(oe), {
            icon: "tabler:plus",
            "aria-hidden": "true"
          }),
          X(" " + y(l.action), 1)
        ]),
        _: 1
      }, 8, ["size"])),
      he($.$slots, "default")
    ], 512));
  }
}), pl = Symbol("definitionColumns"), rs = { code: "Code", kind: "Kind", details: "Details", usage: "Used by" }, us = {
  code: "minmax(120px, 1fr)",
  kind: "140px",
  details: "minmax(120px, 1.2fr)",
  usage: "120px"
}, cs = {
  class: "pim-definition-scroll",
  tabindex: "0",
  "aria-label": "Definitions"
}, ps = { class: "pim-definition-grid" }, ms = {
  key: 0,
  class: "pim-definition-columns",
  "aria-hidden": "true"
}, vs = { class: "pim-definition-actions-heading" }, at = /* @__PURE__ */ pe({
  __name: "DefinitionList",
  props: {
    count: {},
    columns: { default: () => ["code"] },
    showActions: { type: Boolean }
  },
  setup(l) {
    const v = l;
    sl(pl, z(() => v.columns));
    const i = z(() => ["48px", "minmax(160px, 1.4fr)", ...v.columns.map((n) => us[n]), v.showActions ? "100px" : "80px"].join(" "));
    return (n, o) => (e(), s("section", {
      class: "form pim-definition-list",
      style: Vt({ "--pim-definition-columns": i.value })
    }, [
      he(n.$slots, "head"),
      t("div", cs, [
        t("div", ps, [
          l.count > 3 ? (e(), s("div", ms, [
            o[0] || (o[0] = t("span", null, null, -1)),
            o[1] || (o[1] = t("span", null, "Name", -1)),
            (e(!0), s(Z, null, se(l.columns, (p) => (e(), s("span", {
              key: p,
              class: je("pim-definition-" + p)
            }, y(a(rs)[p]), 3))), 128)),
            t("span", vs, y(l.showActions ? "Actions" : ""), 1)
          ])) : u("", !0),
          he(n.$slots, "default")
        ])
      ]),
      he(n.$slots, "add")
    ], 4));
  }
}), fs = ["aria-label"], bs = /* @__PURE__ */ pe({
  __name: "InteractiveSurface",
  props: {
    label: {}
  },
  setup(l) {
    return (v, i) => (e(), s("button", {
      type: "button",
      class: "pim-interactive",
      "aria-label": l.label
    }, [
      he(v.$slots, "default")
    ], 8, fs));
  }
}), It = Symbol("section row"), gs = { class: "pim-definition" }, ys = {
  class: "pim-definition-lead",
  "data-column": "lead"
}, hs = {
  class: "pim-row-title",
  "data-column": "name"
}, ks = { class: "pim-definition-meta" }, _s = ["data-column"], ws = {
  key: 0,
  class: "mono"
}, $s = {
  class: "pim-definition-actions",
  "data-column": "actions"
}, Cs = ["id"], st = /* @__PURE__ */ pe({
  __name: "DefinitionRow",
  props: /* @__PURE__ */ gt({
    title: {},
    code: {},
    kind: {},
    usage: {},
    headClass: {},
    toggleClass: {},
    keepMounted: { type: Boolean },
    routeSection: {},
    routeId: {}
  }, {
    open: { type: Boolean, default: !1 },
    openModifiers: {}
  }),
  emits: ["update:open"],
  setup(l) {
    const v = l, i = jt(pl, z(() => [
      ...v.code ? ["code"] : [],
      ...v.kind ? ["kind"] : []
    ])), n = At(l, "open"), o = Oe(), p = jt(It, void 0);
    function m(h) {
      return !!v.routeSection && !!v.routeId && h === v.routeSection + "/" + v.routeId;
    }
    be(() => p?.selected.value, (h, B) => {
      m(h) ? n.value = !0 : m(B) && (n.value = !1);
    }, { immediate: !0 });
    function d() {
      const h = !n.value;
      n.value = h, v.routeSection && v.routeId && p?.choose(v.routeSection, v.routeId, h);
    }
    return (h, B) => (e(), s("section", gs, [
      t("header", {
        class: je(["pim-definition-head", l.headClass])
      }, [
        w(bs, {
          class: je(["pim-definition-toggle", l.toggleClass]),
          "aria-expanded": n.value,
          "aria-controls": n.value ? a(o) : void 0,
          onClick: d
        }, {
          default: x(() => [
            t("span", ys, [
              w(a(oe), {
                icon: "tabler:chevron-right",
                class: "pim-definition-chevron",
                "aria-hidden": "true"
              })
            ]),
            t("span", hs, y(l.title), 1),
            t("span", ks, [
              (e(!0), s(Z, null, se(a(i), (E) => (e(), s("span", {
                key: E,
                class: je("pim-definition-" + E),
                "data-column": E
              }, [
                E === "code" && l.code ? (e(), s("code", ws, y(l.code), 1)) : E === "kind" && l.kind ? (e(), R(a(_e), {
                  key: 1,
                  severity: "secondary",
                  value: l.kind
                }, null, 8, ["value"])) : E === "details" ? he(h.$slots, "details", {}, void 0, void 0, 2) : E === "usage" ? he(h.$slots, "usage", {}, () => [
                  X(y(l.usage), 1)
                ], void 0, 3) : u("", !0)
              ], 10, _s))), 128))
            ])
          ]),
          _: 3
        }, 8, ["class", "aria-expanded", "aria-controls"]),
        t("div", $s, [
          he(h.$slots, "actions")
        ])
      ], 2),
      w(il, { name: "pim-expand" }, {
        default: x(() => [
          n.value || l.keepMounted ? Rt((e(), s("div", {
            key: 0,
            id: a(o),
            class: "pim-definition-body"
          }, [
            he(h.$slots, "default")
          ], 8, Cs)), [
            [Pt, n.value]
          ]) : u("", !0)
        ]),
        _: 3
      })
    ]));
  }
}), xs = { class: "pim-chips pim-picker-chips" }, Vs = {
  key: 0,
  class: "muted"
}, js = {
  key: 0,
  class: "muted small"
}, Os = {
  key: 0,
  class: "muted"
}, Us = {
  key: 0,
  class: "muted"
}, Pe = /* @__PURE__ */ pe({
  __name: "ChipPicker",
  props: {
    modelValue: {},
    options: {},
    free: { type: Boolean },
    placeholder: {},
    disabled: { type: Boolean },
    dropdown: { type: Boolean },
    labelledby: {}
  },
  emits: ["update:modelValue"],
  setup(l, { emit: v }) {
    const i = l, n = v, o = H("");
    function p(G) {
      return i.modelValue.includes(G);
    }
    function m(G) {
      i.disabled || !G || n("update:modelValue", p(G) ? i.modelValue.filter((J) => J !== G) : [...i.modelValue, G]);
    }
    function d() {
      const G = o.value.trim();
      if (!G || p(G)) {
        o.value = "";
        return;
      }
      n("update:modelValue", [...i.modelValue, G]), o.value = "";
    }
    function h(G) {
      n("update:modelValue", i.modelValue.filter((J) => J !== G));
    }
    const B = z(() => i.modelValue.map((G) => i.options?.find((J) => J.value === G) ?? { value: G }));
    function E(G) {
      const J = G.label ?? G.value;
      return G.detail ? J + " " + G.detail : J;
    }
    return (G, J) => (e(), s("div", xs, [
      l.disabled ? (e(), s(Z, { key: 0 }, [
        (e(!0), s(Z, null, se(B.value, (M) => (e(), s("span", {
          key: M.value
        }, [
          X(y(M.label ?? M.value) + " ", 1),
          M.detail ? (e(), s("small", Vs, y(M.detail), 1)) : u("", !0)
        ]))), 128)),
        l.modelValue.length ? u("", !0) : (e(), s("span", js, "None"))
      ], 64)) : l.options && (l.dropdown || l.options.length > 10) ? (e(), s(Z, { key: 1 }, [
        (e(!0), s(Z, null, se(B.value, (M) => (e(), s("span", {
          key: M.value,
          class: "row"
        }, [
          t("span", null, [
            X(y(M.label ?? M.value) + " ", 1),
            M.detail ? (e(), s("small", Os, y(M.detail), 1)) : u("", !0)
          ]),
          w(a(Y), {
            type: "button",
            "aria-label": "Remove " + E(M),
            onClick: ($) => h(M.value),
            size: "small",
            text: "",
            severity: "secondary"
          }, {
            default: x(() => [
              w(a(oe), {
                icon: "tabler:x",
                "aria-hidden": "true"
              })
            ]),
            _: 1
          }, 8, ["aria-label", "onClick"])
        ]))), 128)),
        l.disabled ? u("", !0) : (e(), R(a(xe), {
          key: 0,
          "model-value": null,
          placeholder: l.placeholder ?? "Add…",
          "aria-labelledby": l.labelledby,
          "aria-label": l.placeholder ?? "Add",
          "onUpdate:modelValue": J[0] || (J[0] = (M) => m(M)),
          class: "pim-chip-entry",
          options: l.options.filter((M) => !p(M.value)),
          "option-label": E,
          "option-value": "value",
          appendTo: "self"
        }, {
          option: x(({ option: M }) => [
            t("span", null, [
              X(y(M.label ?? M.value) + " ", 1),
              M.detail ? (e(), s("small", Us, y(M.detail), 1)) : u("", !0)
            ])
          ]),
          _: 1
        }, 8, ["placeholder", "aria-labelledby", "aria-label", "options"]))
      ], 64)) : l.options ? (e(), s(Z, { key: 2 }, [
        w(a(Tt), {
          "model-value": l.modelValue.filter((M) => l.options.some(($) => $.value === M)),
          options: l.options.map((M) => ({ value: M.value, label: M.label ?? M.value })),
          "option-label": "label",
          "option-value": "value",
          multiple: "",
          disabled: l.disabled,
          "aria-labelledby": l.labelledby,
          "aria-label": l.placeholder ?? "Selected values",
          "onUpdate:modelValue": J[1] || (J[1] = (M) => n("update:modelValue", [...M, ...l.modelValue.filter(($) => !l.options.some((V) => V.value === $))]))
        }, null, 8, ["model-value", "options", "disabled", "aria-labelledby", "aria-label"]),
        (e(!0), s(Z, null, se(l.modelValue.filter((M) => !l.options.some(($) => $.value === M)), (M) => (e(), s("span", {
          key: M,
          class: "row"
        }, [
          X(y(M), 1),
          w(a(Y), {
            type: "button",
            "aria-label": "Remove " + M,
            onClick: ($) => h(M),
            size: "small",
            text: "",
            severity: "secondary"
          }, {
            default: x(() => [
              w(a(oe), { icon: "tabler:x" })
            ]),
            _: 1
          }, 8, ["aria-label", "onClick"])
        ]))), 128))
      ], 64)) : (e(!0), s(Z, { key: 3 }, se(l.modelValue, (M) => (e(), s("span", {
        key: M,
        class: "row"
      }, [
        X(y(M), 1),
        w(a(Y), {
          type: "button",
          "aria-label": "Remove " + M,
          onClick: ($) => h(M),
          size: "small",
          text: "",
          severity: "secondary"
        }, {
          default: x(() => [
            w(a(oe), { icon: "tabler:x" })
          ]),
          _: 1
        }, 8, ["aria-label", "onClick"])
      ]))), 128)),
      l.free && !l.disabled ? (e(), R(a(lt), {
        key: 4,
        modelValue: o.value,
        "onUpdate:modelValue": J[2] || (J[2] = (M) => o.value = M),
        type: "text",
        "aria-labelledby": l.labelledby,
        placeholder: l.placeholder ?? "Add…",
        onKeydown: ot(Be(d, ["prevent"]), ["enter"]),
        onBlur: d,
        class: "pim-chip-entry"
      }, null, 8, ["modelValue", "aria-labelledby", "placeholder", "onKeydown"])) : u("", !0)
    ]));
  }
}), Ss = { key: 0 }, As = {
  key: 0,
  class: "pim-config-overrides"
}, Rs = {
  key: 1,
  class: "muted small"
}, Ps = { key: 3 }, Ts = ["schema", "config", "field-errors"], Is = {
  key: 1,
  class: "muted small",
  role: "status"
}, qt = /* @__PURE__ */ pe({
  __name: "ConfigForm",
  props: {
    schema: {},
    modelValue: {},
    disabled: { type: Boolean },
    problem: {},
    pluginId: {},
    refusal: {}
  },
  emits: ["update:modelValue", "validity"],
  setup(l, { expose: v, emit: i }) {
    const n = l, o = i, p = H(), m = H(0), d = H("pending"), h = z(() => {
      const S = n.schema.properties;
      return !S || typeof S != "object" ? n.schema : {
        ...n.schema,
        properties: Object.fromEntries(Object.entries(S).map(([O, F]) => [
          O,
          F && typeof F == "object" ? {
            ...F,
            title: ht(n.schema, O)
          } : F
        ]))
      };
    }), B = z(() => n.refusal ?? (n.problem?.field ? { field: n.problem.field, message: /missing required property/i.test(n.problem.message) ? "A value is required." : n.problem.message } : void 0)), E = z(() => {
      const S = B.value;
      return S && Object.hasOwn(h.value.properties ?? {}, S.field) ? { [S.field]: S.message } : {};
    }), G = z(() => Object.keys(E.value).length || n.disabled ? "" : n.refusal?.message ?? (n.problem ? "The saved settings don’t meet the plugin’s requirements. Update the configuration below." : "")), J = z(() => Object.entries(n.modelValue).map(([S, O]) => ({
      key: S,
      label: ht(n.schema, S),
      value: O !== null && typeof O == "object" ? JSON.stringify(O) : rt(O)
    })));
    async function M() {
      d.value = "pending", d.value = await nl("wc-schema-form") ? "ready" : "failed";
    }
    be(() => n.disabled, (S) => {
      S || M();
    }, { immediate: !0 });
    function $() {
      return p.value?.reportValidity();
    }
    function V(S) {
      const O = S.detail, F = Object.entries(O.errors).some(([Q, I]) => E.value[Q] !== I);
      o("validity", O.valid, F);
    }
    function c() {
      m.value++, o("update:modelValue", {});
    }
    Fl(() => o("validity", !0, !1)), v({ reportValidity: $ });
    function j(S) {
      const O = S.detail;
      O && typeof O == "object" && !Array.isArray(O) && o("update:modelValue", O);
    }
    return (S, O) => (e(), s(Z, null, [
      G.value ? (e(), R(a(Ve), {
        key: 0,
        severity: "warn",
        role: "alert"
      }, {
        default: x(() => [
          X(y(G.value), 1)
        ]),
        _: 1
      })) : u("", !0),
      l.problem ? (e(), R(ze, {
        key: 1,
        class: "small pim-error-code pim-ia-disclosure",
        label: "Technical details"
      }, {
        default: x(() => [
          l.pluginId ? (e(), s("p", Ss, [
            O[0] || (O[0] = X("Plugin ", -1)),
            t("code", null, y(l.pluginId), 1)
          ])) : u("", !0),
          t("p", null, y(l.problem.message), 1)
        ]),
        _: 1
      })) : u("", !0),
      l.disabled ? (e(), s(Z, { key: 2 }, [
        J.value.length ? (e(), s("dl", As, [
          (e(!0), s(Z, null, se(J.value, (F) => (e(), s(Z, {
            key: F.key
          }, [
            t("dt", null, y(F.label), 1),
            t("dd", null, y(F.value), 1)
          ], 64))), 128))
        ])) : (e(), s("span", Rs, "No overrides"))
      ], 64)) : (e(), s("div", Ps, [
        d.value === "ready" ? (e(), s("wc-schema-form", {
          key: m.value,
          ref_key: "widget",
          ref: p,
          "allow-unset": "",
          schema: JSON.stringify(h.value),
          config: JSON.stringify(l.modelValue),
          "field-errors": JSON.stringify(E.value),
          onConfigChanged: j,
          onValidityChanged: V
        }, null, 40, Ts)) : d.value === "pending" ? (e(), s("span", Is, "Configuration form is loading.")) : (e(), R(a(Ve), {
          key: 2,
          role: "alert",
          severity: "error"
        }, {
          default: x(() => [
            O[2] || (O[2] = X("Configuration form could not be loaded. ", -1)),
            w(a(Y), {
              type: "button",
              onClick: M,
              severity: "secondary",
              outlined: "",
              size: "small"
            }, {
              default: x(() => [...O[1] || (O[1] = [
                X("Retry", -1)
              ])]),
              _: 1
            })
          ]),
          _: 1
        })),
        l.problem ? u("", !0) : (e(), R(a(Y), {
          key: 3,
          type: "button",
          onClick: c,
          severity: "secondary",
          outlined: "",
          size: "small"
        }, {
          default: x(() => [
            w(a(oe), {
              icon: "tabler:restore",
              "aria-hidden": "true"
            }),
            O[3] || (O[3] = X(" Reset overrides", -1))
          ]),
          _: 1
        }))
      ]))
    ], 64));
  }
}), qs = { key: 0 }, Ns = /* @__PURE__ */ pe({
  __name: "DefaultValue",
  props: {
    attribute: {},
    type: {},
    disabled: { type: Boolean }
  },
  emits: ["change"],
  setup(l, { emit: v }) {
    const i = l, n = v, o = z(() => {
      const h = i.type?.form;
      let B = { type: "string" };
      return h === "bool" ? B = { type: "boolean" } : h === "int" ? B = { type: "integer" } : h === "dec" ? B = { type: "string", pattern: "^-?\\d+(\\.\\d+)?$", description: "Exact number, for example 12.50." } : h === "quantity" ? B = { type: "object", required: ["value", "unit"], properties: { value: { type: "string", title: "Amount" }, unit: { type: "string", title: "Unit", enum: Object.keys(i.attribute.config?.units ?? {}) } }, additionalProperties: !1 } : h === "record" ? B = { type: "object", additionalProperties: !0 } : h === "ref" && (B = { type: "object", required: ["ref"], properties: { ref: { type: "array", items: { type: "string" }, minItems: 2, maxItems: 2, description: `Reference kind (${i.type?.target ?? "link kind"}) and identity.` } }, additionalProperties: !1 }), (i.attribute.cardinality ?? "one") !== "one" && (B = { type: "array", items: B, uniqueItems: i.attribute.cardinality === "set" }), { type: "object", properties: { value: { ...B, title: "Default value" } } };
    });
    function p(h) {
      return h && typeof h == "object" && "m" in h && "e" in h ? St(h) : h;
    }
    function m(h) {
      return i.type?.form === "dec" ? p(h) : i.type?.form === "quantity" && h && typeof h == "object" && "v" in h && "u" in h ? { value: p(h.v), unit: h.u } : h;
    }
    const d = z(() => i.attribute.default === void 0 ? {} : { value: Array.isArray(i.attribute.default) ? i.attribute.default.map(m) : m(i.attribute.default) });
    return (h, B) => l.disabled ? (e(), s("span", qs, y(l.attribute.default == null ? "No default" : a(rt)(l.attribute.default)), 1)) : (e(), R(qt, {
      key: 1,
      schema: o.value,
      "model-value": d.value,
      "onUpdate:modelValue": B[0] || (B[0] = (E) => n("change", E.value))
    }, null, 8, ["schema", "model-value"]));
  }
}), Ds = { class: "pim-stack" }, Fs = {
  key: 0,
  class: "pim-ia-action"
}, zs = {
  key: 1,
  class: "form pim-card-body pad muted"
}, Bs = { class: "pim-bsection-head pim-list-header" }, Ms = { class: "small muted" }, Ls = { class: "row pim-list-actions" }, Es = { class: "pim-fields" }, Ws = { class: "pim-f pim-w-third" }, Hs = { class: "pim-f-label" }, Js = ["id"], Ks = { class: "pim-f pim-w-third" }, Gs = { class: "pim-f-label" }, Ys = ["id"], Zs = {
  key: 0,
  class: "pim-f pim-w-third"
}, Qs = { class: "pim-f-label" }, Xs = ["id"], ei = {
  key: 1,
  class: "pim-f pim-w-full muted small"
}, ti = {
  key: 2,
  class: "pim-f pim-w-full muted small"
}, li = {
  key: 3,
  class: "pim-f pim-w-third"
}, ai = { class: "pim-f-label" }, si = ["id"], ii = { class: "pim-f pim-w-third" }, ni = { class: "pim-f-label" }, oi = ["id"], di = { class: "pim-f pim-w-half" }, ri = { class: "pim-f-label" }, ui = ["id"], ci = ["aria-labelledby"], pi = { class: "pim-f-label" }, mi = ["id"], vi = ["aria-labelledby"], fi = { class: "pim-f-label" }, bi = ["id"], gi = { class: "pim-fields" }, yi = { class: "pim-f pim-w-third" }, hi = { class: "pim-f-label" }, ki = ["for"], _i = {
  key: 0,
  class: "pim-f-note"
}, wi = { class: "pim-f pim-w-third" }, $i = { class: "pim-f-label" }, Ci = ["id"], xi = { class: "pim-f pim-w-half" }, Vi = { class: "pim-f-label" }, ji = ["for"], Oi = { class: "row" }, Ui = {
  key: 0,
  class: "pim-f pim-w-full"
}, Si = { class: "pim-f-label" }, Ai = ["id"], Ri = ["aria-labelledby"], Pi = ["id"], Ti = {
  key: 0,
  class: "row end"
}, Ii = { class: "pim-ia-dialog-head" }, qi = {
  tabindex: "-1",
  autofocus: ""
}, Ni = { class: "pim-source-permissions" }, Di = ["id"], Fi = { class: "dialog-actions pim-group-dialog-actions" }, zi = /* @__PURE__ */ pe({
  __name: "BuilderFields",
  props: /* @__PURE__ */ gt({
    draft: {},
    schema: {},
    options: {}
  }, {
    family: { default: "" },
    familyModifiers: {}
  }),
  emits: /* @__PURE__ */ gt(["remove", "layout"], ["update:family"]),
  setup(l, { emit: v }) {
    const i = l, n = At(l, "family"), o = v, p = bt.map((D) => D.value), m = [{ value: "one", label: "Single value" }, { value: "list", label: "Ordered list" }, { value: "set", label: "Unique set" }], d = z(() => i.schema.access.admin), h = z(() => i.draft.aspects ?? []), B = z(() => (i.draft.families ?? []).filter((D) => D.code !== "generic"));
    be(B, (D) => {
      n.value && !D.some((T) => T.code === n.value) && (n.value = "");
    }, { immediate: !0 });
    const E = z(() => [{ value: "", label: "All families" }, ...B.value.map((D) => ({ value: D.code, label: W(D.code) }))]), G = z(() => {
      const D = B.value.find((T) => T.code === n.value);
      return D ? h.value.filter((T) => D.aspects?.includes(T.namespace)) : h.value;
    }), J = z(() => (i.draft.dimensions ?? []).map((D) => ({ value: D.name, label: W(D.name) }))), M = z(() => (i.draft.vocabularies ?? []).map((D) => D.code)), $ = z(() => (i.draft.sources ?? []).map((D) => ({ value: D.id, label: W(D.id) }))), V = z(() => [...i.options.types].sort((D, T) => D.form.localeCompare(T.form)).map((D) => ({ value: D.id, label: nt(D) })));
    function c(D) {
      return i.options.types.find((T) => T.id === D.type);
    }
    function j(D) {
      return c(D)?.target === "term";
    }
    function S(D) {
      return c(D)?.target === "asset";
    }
    function O(D) {
      const T = c(D);
      return !!T && T.form === "ref" && !T.target;
    }
    const F = z(() => cl(i.draft.families)), Q = { none: "None", key: "Exact match", number: "Number range", text: "Text search" }, I = H({}), ne = Oe(), Ce = /* @__PURE__ */ new WeakMap();
    let ve = 0;
    function ke(D, T) {
      if (T.id !== void 0) return D + "." + T.id;
      const N = zl(T);
      let U = Ce.get(N);
      return U === void 0 && (U = ++ve, Ce.set(N, U)), D + ".draft-" + U;
    }
    function ie(D, T, N) {
      return ne + "-" + ke(D, T) + "-" + N;
    }
    function K(D, T) {
      D.type = T;
      const N = c(D);
      if (N && D.index && !N.indexes.includes(D.index) && delete D.index, j(D) || delete D.vocabulary, S(D) && delete D.default, !O(D) && D.config && "target" in D.config) {
        const { target: U, ...ee } = D.config;
        D.config = Object.keys(ee).length ? ee : void 0, D.config || delete D.config;
      }
    }
    function P(D, T) {
      Object.keys(T).length ? D.config = T : delete D.config;
    }
    function f(D, T) {
      const N = { ...D.config ?? {} };
      T ? N.target = T : delete N.target, P(D, N);
    }
    function k(D, T) {
      T.length ? D.scope = T : delete D.scope, T.length || delete D.index_contexts;
    }
    function r(D, T, N) {
      N === void 0 || N === "" || N === !1 && T !== "default" ? delete D[T] : D[T] = N;
    }
    function g(D) {
      return D.index_contexts ?? [];
    }
    function _(D) {
      return (i.draft.dimensions ?? []).find((T) => T.name === D)?.members ?? [];
    }
    function q(D) {
      const T = {};
      for (const U of D.scope ?? []) T[U] = _(U)[0] ?? "";
      (D.index_contexts ?? (D.index_contexts = [])).push(T);
    }
    const L = H(), le = z(() => L.value ? W(L.value.namespace) + " settings" : "");
    async function fe(D, T, N, U) {
      const ee = D.currentTarget, te = ee.parentElement;
      ft(T, N, U), await qe(), (ee.isConnected ? ee : te?.querySelector("button"))?.focus({ preventScroll: !0 });
    }
    function Ue(D) {
      (i.draft.aspects ??= []).push({ namespace: D, attributes: [] });
    }
    function Le(D) {
      L.value = void 0;
      const T = h.value.indexOf(D);
      T >= 0 && h.value.splice(T, 1), i.schema.declaration.aspects?.some((N) => N.namespace === D.namespace) && o("remove", "aspects", D.namespace);
    }
    function Te(D, T) {
      const N = i.options.types.find((ee) => ee.id === "kickside.pim.types:text") ?? i.options.types[0], U = { code: T, type: N?.id ?? "" };
      (D.attributes ??= []).push(U), I.value[ke(D.namespace, U)] = !0;
    }
    function Ge(D, T) {
      const N = D.attributes ?? [], U = N.indexOf(T);
      U >= 0 && N.splice(U, 1);
      const ee = T.id === void 0 ? void 0 : i.schema.declaration.aspects?.find((te) => te.namespace === D.namespace)?.attributes?.find((te) => te.id === T.id);
      ee && o("remove", "attributes", D.namespace + "." + ee.code);
    }
    return (D, T) => (e(), s("div", Ds, [
      B.value.length || d.value && !n.value || h.value.length ? (e(), s("div", Fs, [
        B.value.length ? (e(), R(a(xe), {
          key: 0,
          modelValue: n.value,
          "onUpdate:modelValue": T[0] || (T[0] = (N) => n.value = N),
          class: "pim-family-filter",
          "aria-label": "Show fields for a family",
          placeholder: "All families",
          options: E.value,
          "option-label": "label",
          "option-value": "value",
          "append-to": "self"
        }, null, 8, ["modelValue", "options"])) : u("", !0),
        d.value && !n.value ? (e(), R(Me, {
          key: 1,
          label: "Field group name",
          action: "Add field group",
          "from-name": "",
          regular: "",
          existing: h.value.map((N) => N.namespace),
          onAdd: Ue
        }, null, 8, ["existing"])) : u("", !0),
        h.value.length ? (e(), R(a(Y), {
          key: 2,
          label: "Open form layout",
          type: "button",
          text: "",
          size: "small",
          onClick: T[1] || (T[1] = (N) => o("layout"))
        })) : u("", !0)
      ])) : u("", !0),
      n.value && !G.value.length ? (e(), s("p", zs, "This family has no field groups yet. Open the family to choose which groups it uses.")) : u("", !0),
      (e(!0), s(Z, null, se(G.value, (N) => (e(), R(at, {
        key: N.namespace,
        count: N.attributes?.length ?? 0,
        columns: ["kind", "details"],
        "show-actions": d.value
      }, {
        head: x(() => [
          t("header", Bs, [
            t("div", null, [
              t("h3", null, y(a(W)(N.namespace)), 1),
              t("p", Ms, y(F.value.get(N.namespace) ?? "Unused by families"), 1)
            ]),
            t("div", Ls, [
              d.value ? (e(), R(Me, {
                key: 0,
                label: "Field name",
                action: "Add field",
                "from-name": "",
                existing: N.attributes?.map((U) => U.code),
                onAdd: (U) => Te(N, U)
              }, null, 8, ["existing", "onAdd"])) : u("", !0),
              w(a(Y), {
                type: "button",
                "aria-label": a(W)(N.namespace) + " settings",
                title: a(W)(N.namespace) + " settings",
                "aria-haspopup": "dialog",
                severity: "secondary",
                text: "",
                size: "small",
                onClick: (U) => L.value = N
              }, {
                default: x(() => [
                  w(a(oe), {
                    icon: "tabler:settings",
                    "aria-hidden": "true"
                  })
                ]),
                _: 1
              }, 8, ["aria-label", "title", "onClick"])
            ])
          ])
        ]),
        default: x(() => [
          (e(!0), s(Z, null, se(N.attributes ?? [], (U, ee) => (e(), R(st, {
            "route-section": "fields",
            "route-id": U.id === void 0 ? void 0 : ke(N.namespace, U),
            key: ke(N.namespace, U),
            open: I.value[ke(N.namespace, U)],
            "onUpdate:open": (te) => I.value[ke(N.namespace, U)] = te,
            title: a(W)(U.code),
            kind: a(nt)(c(U)),
            class: "pim-attr",
            "head-class": "pim-attr-row",
            "toggle-class": "field-toggle"
          }, $e({
            details: x(() => [
              U.cardinality && U.cardinality !== "one" ? (e(), R(a(_e), {
                key: 0,
                class: "kx-tag-sm",
                severity: "secondary"
              }, {
                default: x(() => [
                  X(y(m.find((te) => te.value === U.cardinality)?.label), 1)
                ]),
                _: 2
              }, 1024)) : u("", !0),
              U.scope?.length ? (e(), R(a(_e), {
                key: 1,
                class: "kx-tag-sm",
                severity: "secondary"
              }, {
                default: x(() => [
                  X("per " + y(U.scope.map(a(W)).join(", ")), 1)
                ]),
                _: 2
              }, 1024)) : u("", !0),
              U.index && U.index !== "none" ? (e(), R(a(_e), {
                key: 2,
                class: "kx-tag-sm",
                severity: "secondary"
              }, {
                default: x(() => [
                  X(y(Q[U.index] || "Filterable"), 1)
                ]),
                _: 2
              }, 1024)) : u("", !0),
              U.unique ? (e(), R(a(_e), {
                key: 3,
                class: "kx-tag-sm",
                severity: "secondary"
              }, {
                default: x(() => [...T[7] || (T[7] = [
                  X("unique", -1)
                ])]),
                _: 1
              })) : u("", !0)
            ]),
            default: x(() => [
              t("div", Es, [
                t("div", Ws, [
                  t("div", Hs, [
                    t("label", {
                      id: ie(N.namespace, U, "type")
                    }, "Type", 8, Js)
                  ]),
                  w(a(xe), {
                    disabled: !d.value,
                    "aria-labelledby": ie(N.namespace, U, "type"),
                    "model-value": U.type,
                    options: V.value,
                    "option-label": "label",
                    "option-value": "value",
                    appendTo: "self",
                    "onUpdate:modelValue": (te) => K(U, te)
                  }, null, 8, ["disabled", "aria-labelledby", "model-value", "options", "onUpdate:modelValue"])
                ]),
                t("div", Ks, [
                  t("div", Gs, [
                    t("label", {
                      id: ie(N.namespace, U, "values")
                    }, "Values", 8, Ys)
                  ]),
                  w(a(xe), {
                    disabled: !d.value,
                    "aria-labelledby": ie(N.namespace, U, "values"),
                    "model-value": U.cardinality ?? "one",
                    options: m,
                    "option-label": "label",
                    "option-value": "value",
                    appendTo: "self",
                    "onUpdate:modelValue": (te) => r(U, "cardinality", te === "one" ? void 0 : te)
                  }, null, 8, ["disabled", "aria-labelledby", "model-value", "onUpdate:modelValue"])
                ]),
                j(U) ? (e(), s("div", Zs, [
                  t("div", Qs, [
                    t("label", {
                      id: ie(N.namespace, U, "vocabulary")
                    }, "Vocabulary", 8, Xs)
                  ]),
                  w(a(xe), {
                    disabled: !d.value,
                    "aria-labelledby": ie(N.namespace, U, "vocabulary"),
                    "model-value": U.vocabulary ?? "",
                    "onUpdate:modelValue": (te) => r(U, "vocabulary", te),
                    options: [{ value: "", label: "Choose…" }, ...M.value.map((te) => ({ value: te, label: a(W)(te) }))],
                    "option-label": "label",
                    "option-value": "value",
                    appendTo: "self"
                  }, null, 8, ["disabled", "aria-labelledby", "model-value", "onUpdate:modelValue", "options"])
                ])) : u("", !0),
                S(U) ? (e(), s("p", ei, "Choose the media types and file size this field accepts. Catalog readers can access attached files.")) : c(U)?.form === "ref" && !j(U) ? (e(), s("p", ti, y(O(U) ? "A link points to something managed by an installed plugin." : "A product reference points to another product in this catalog."), 1)) : u("", !0),
                O(U) ? (e(), s("div", li, [
                  t("div", ai, [
                    t("label", {
                      id: ie(N.namespace, U, "link")
                    }, "Link destination", 8, si),
                    T[8] || (T[8] = t("span", { class: "pim-f-note" }, "choose what the field can point to", -1))
                  ]),
                  w(a(xe), {
                    disabled: !d.value,
                    "aria-labelledby": ie(N.namespace, U, "link"),
                    "model-value": U.config?.target ?? "",
                    "onUpdate:modelValue": (te) => f(U, te),
                    options: [{ value: "", label: "Choose…" }, ...l.options.link_kinds.map((te) => ({ value: te.kind, label: a(ce)(te.title, "Link kind") }))],
                    "option-label": "label",
                    "option-value": "value",
                    appendTo: "self"
                  }, null, 8, ["disabled", "aria-labelledby", "model-value", "onUpdate:modelValue", "options"])
                ])) : u("", !0),
                t("div", ii, [
                  t("div", ni, [
                    t("label", {
                      id: ie(N.namespace, U, "width")
                    }, "Width", 8, oi),
                    T[9] || (T[9] = t("span", { class: "pim-f-note" }, "of a form row", -1))
                  ]),
                  w(a(Tt), {
                    disabled: !d.value,
                    "aria-labelledby": ie(N.namespace, U, "width"),
                    "model-value": a(Ut)(l.schema, N.namespace, U),
                    options: a(p),
                    "allow-empty": !1,
                    "onUpdate:modelValue": (te) => U.width = te
                  }, null, 8, ["disabled", "aria-labelledby", "model-value", "options", "onUpdate:modelValue"])
                ]),
                t("div", di, [
                  t("div", ri, [
                    t("label", {
                      id: ie(N.namespace, U, "scope")
                    }, "Varies per", 8, ui),
                    T[10] || (T[10] = t("span", { class: "pim-f-note" }, "dimensions the value depends on", -1))
                  ]),
                  w(Pe, {
                    disabled: !d.value,
                    labelledby: ie(N.namespace, U, "scope"),
                    "model-value": U.scope ?? [],
                    options: J.value,
                    "onUpdate:modelValue": (te) => k(U, te)
                  }, null, 8, ["disabled", "labelledby", "model-value", "options", "onUpdate:modelValue"])
                ]),
                S(U) ? u("", !0) : (e(), s("div", {
                  key: 4,
                  class: "pim-f pim-w-half",
                  role: "group",
                  "aria-labelledby": ie(N.namespace, U, "default")
                }, [
                  t("div", pi, [
                    t("label", {
                      id: ie(N.namespace, U, "default")
                    }, "Default", 8, mi),
                    T[11] || (T[11] = t("span", { class: "pim-f-note" }, "when no value is set", -1))
                  ]),
                  w(Ns, {
                    disabled: !d.value,
                    attribute: U,
                    type: c(U),
                    onChange: (te) => r(U, "default", te)
                  }, null, 8, ["disabled", "attribute", "type", "onChange"])
                ], 8, ci)),
                c(U)?.config_schema ? (e(), s("div", {
                  key: 5,
                  class: "pim-f pim-w-full",
                  role: "group",
                  "aria-labelledby": ie(N.namespace, U, "config")
                }, [
                  t("div", fi, [
                    t("label", {
                      id: ie(N.namespace, U, "config")
                    }, "Type configuration", 8, bi)
                  ]),
                  w(qt, {
                    disabled: !d.value,
                    schema: c(U).config_schema,
                    "model-value": U.config ?? {},
                    "onUpdate:modelValue": (te) => P(U, te)
                  }, null, 8, ["disabled", "schema", "model-value", "onUpdate:modelValue"])
                ], 8, vi)) : u("", !0)
              ]),
              w(ze, {
                class: "pim-field-advanced pim-ia-disclosure",
                label: "Advanced"
              }, {
                default: x(() => [
                  t("div", gi, [
                    t("div", yi, [
                      t("div", hi, [
                        t("label", {
                          for: ie(N.namespace, U, "code")
                        }, "Integration key", 8, ki),
                        U.id !== void 0 ? (e(), s("span", _i, "renaming keeps stored values")) : u("", !0)
                      ]),
                      w(a(lt), {
                        disabled: !d.value,
                        id: ie(N.namespace, U, "code"),
                        type: "text",
                        value: U.code,
                        onInput: (te) => U.code = te.target.value,
                        class: "mono"
                      }, null, 8, ["disabled", "id", "value", "onInput"])
                    ]),
                    t("div", wi, [
                      t("div", $i, [
                        t("label", {
                          id: ie(N.namespace, U, "index")
                        }, "Search and filters", 8, Ci),
                        T[12] || (T[12] = t("span", { class: "pim-f-note" }, "choose how this field can be matched", -1))
                      ]),
                      w(a(xe), {
                        disabled: !d.value,
                        "aria-labelledby": ie(N.namespace, U, "index"),
                        "model-value": U.index ?? "none",
                        options: (c(U)?.indexes ?? ["none"]).map((te) => ({ value: te, label: Q[te] || a(W)(te) })),
                        "option-label": "label",
                        "option-value": "value",
                        appendTo: "self",
                        "onUpdate:modelValue": (te) => r(U, "index", te === "none" ? void 0 : te)
                      }, null, 8, ["disabled", "aria-labelledby", "model-value", "options", "onUpdate:modelValue"])
                    ]),
                    t("div", xi, [
                      t("div", Vi, [
                        t("label", {
                          for: ie(N.namespace, U, "unique")
                        }, "Unique", 8, ji),
                        T[13] || (T[13] = t("span", { class: "pim-f-note" }, "one holder per value, catalog wide", -1))
                      ]),
                      t("div", Oi, [
                        w(a(dt), {
                          "input-id": ie(N.namespace, U, "unique"),
                          "model-value": U.unique === !0,
                          disabled: !d.value || !!U.scope?.length || (U.cardinality ?? "one") !== "one",
                          "onUpdate:modelValue": (te) => r(U, "unique", te)
                        }, null, 8, ["input-id", "model-value", "disabled", "onUpdate:modelValue"]),
                        t("span", null, y(U.unique ? "Yes" : "No"), 1)
                      ])
                    ]),
                    (U.scope?.length ?? 0) > 0 && U.index && U.index !== "none" ? (e(), s("div", Ui, [
                      t("div", Si, [
                        t("label", {
                          id: ie(N.namespace, U, "contexts")
                        }, "Filterable combinations", 8, Ai),
                        T[14] || (T[14] = t("span", { class: "pim-f-note" }, "which combinations get an index", -1))
                      ]),
                      t("div", {
                        class: "pim-contexts",
                        role: "group",
                        "aria-labelledby": ie(N.namespace, U, "contexts")
                      }, [
                        (e(!0), s(Z, null, se(g(U), (te, ue) => (e(), s("div", {
                          key: ue,
                          class: "pim-context-row"
                        }, [
                          (e(!0), s(Z, null, se(U.scope, (we) => (e(), s("div", {
                            key: we,
                            class: "pim-context-field"
                          }, [
                            t("span", {
                              id: ie(N.namespace, U, "context-" + ue + "-" + we),
                              class: "small muted"
                            }, y(a(W)(we)), 9, Pi),
                            w(a(xe), {
                              disabled: !d.value,
                              "aria-labelledby": ie(N.namespace, U, "context-" + ue + "-" + we),
                              "model-value": te[we] ?? "",
                              options: _(we),
                              class: "narrow",
                              appendTo: "self",
                              "onUpdate:modelValue": (Ye) => te[we] = Ye
                            }, null, 8, ["disabled", "aria-labelledby", "model-value", "options", "onUpdate:modelValue"])
                          ]))), 128)),
                          d.value ? (e(), R(a(Y), {
                            key: 0,
                            type: "button",
                            "aria-label": "Remove context",
                            onClick: (we) => g(U).splice(ue, 1),
                            text: "",
                            severity: "secondary",
                            size: "small"
                          }, {
                            default: x(() => [
                              w(a(oe), { icon: "tabler:x" })
                            ]),
                            _: 1
                          }, 8, ["onClick"])) : u("", !0)
                        ]))), 128)),
                        d.value ? (e(), R(a(Y), {
                          key: 0,
                          type: "button",
                          onClick: (te) => q(U),
                          severity: "secondary",
                          outlined: "",
                          size: "small"
                        }, {
                          default: x(() => [
                            w(a(oe), {
                              icon: "tabler:plus",
                              "aria-hidden": "true"
                            }),
                            T[15] || (T[15] = X(" Add context", -1))
                          ]),
                          _: 1
                        }, 8, ["onClick"])) : u("", !0)
                      ], 8, Ri)
                    ])) : u("", !0)
                  ])
                ]),
                _: 2
              }, 1024),
              d.value ? (e(), s("div", Ti, [
                w(a(Y), {
                  type: "button",
                  onClick: (te) => Ge(N, U),
                  text: "",
                  severity: "secondary",
                  size: "small"
                }, {
                  default: x(() => [
                    w(a(oe), { icon: "tabler:trash" }),
                    T[16] || (T[16] = X(" Remove field", -1))
                  ]),
                  _: 1
                }, 8, ["onClick"])
              ])) : u("", !0)
            ]),
            _: 2
          }, [
            d.value ? {
              name: "actions",
              fn: x(() => [
                ee > 0 ? (e(), R(a(Y), {
                  key: 0,
                  type: "button",
                  "aria-label": "Move " + a(W)(U.code) + " earlier",
                  onClick: (te) => fe(te, N.attributes, ee, ee - 1),
                  text: "",
                  size: "small",
                  severity: "secondary"
                }, {
                  default: x(() => [
                    w(a(oe), {
                      icon: "tabler:arrow-up",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                }, 8, ["aria-label", "onClick"])) : u("", !0),
                ee < (N.attributes?.length ?? 0) - 1 ? (e(), R(a(Y), {
                  key: 1,
                  type: "button",
                  class: "pim-move-later",
                  "aria-label": "Move " + a(W)(U.code) + " later",
                  onClick: (te) => fe(te, N.attributes, ee, ee + 1),
                  text: "",
                  size: "small",
                  severity: "secondary"
                }, {
                  default: x(() => [
                    w(a(oe), {
                      icon: "tabler:arrow-down",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                }, 8, ["aria-label", "onClick"])) : u("", !0)
              ]),
              key: "0"
            } : void 0
          ]), 1032, ["route-id", "open", "onUpdate:open", "title", "kind"]))), 128))
        ]),
        _: 2
      }, 1032, ["count", "show-actions"]))), 128)),
      w(yt, {
        visible: !!L.value,
        label: le.value,
        onClose: T[6] || (T[6] = (N) => L.value = void 0)
      }, {
        default: x(() => [
          L.value ? (e(), s("section", {
            key: 0,
            class: "pim-ia-dialog",
            onKeydown: T[5] || (T[5] = ot(Be((N) => L.value = void 0, ["prevent"]), ["esc"]))
          }, [
            t("header", Ii, [
              t("h2", qi, y(le.value), 1)
            ]),
            t("div", Ni, [
              t("label", {
                id: a(ne) + "-writers"
              }, "Sources allowed to write", 8, Di),
              w(a(dl), {
                disabled: !d.value,
                "aria-labelledby": a(ne) + "-writers",
                "model-value": L.value.write?.sources ?? [],
                options: $.value,
                "option-label": "label",
                "option-value": "value",
                placeholder: "Any source",
                "append-to": "self",
                "onUpdate:modelValue": T[2] || (T[2] = (N) => L.value.write = { sources: N })
              }, null, 8, ["disabled", "aria-labelledby", "model-value", "options"])
            ]),
            t("footer", Fi, [
              d.value ? (e(), R(a(Y), {
                key: 0,
                type: "button",
                label: "Remove field group",
                severity: "danger",
                text: "",
                onClick: T[3] || (T[3] = (N) => Le(L.value))
              })) : u("", !0),
              w(a(Y), {
                type: "button",
                label: "Done",
                severity: "secondary",
                outlined: "",
                onClick: T[4] || (T[4] = (N) => L.value = void 0)
              })
            ])
          ], 32)) : u("", !0)
        ]),
        _: 1
      }, 8, ["visible", "label"])
    ]));
  }
}), Bi = { class: "muted small" }, Mi = { class: "pim-aspect" }, Li = {
  key: 0,
  class: "small muted"
}, Ei = { class: "pim-fields" }, Wi = { class: "pim-f pim-w-full" }, Hi = { class: "pim-f-label" }, Ji = ["id"], Ki = { class: "pim-f-label" }, Gi = ["id"], Yi = /* @__PURE__ */ pe({
  __name: "BuilderDimensions",
  props: {
    draft: {},
    schema: {}
  },
  emits: ["remove"],
  setup(l, { emit: v }) {
    const i = l, n = v, o = z(() => i.schema.access.admin), p = z(() => i.draft.dimensions ?? []), m = Oe();
    function d($, V) {
      return m + "-" + $.name + "-" + V;
    }
    function h($) {
      (i.draft.dimensions ??= []).push({ name: $, members: [] });
    }
    function B($) {
      const V = [];
      for (const c of i.draft.aspects ?? []) for (const j of c.attributes ?? []) j.scope?.includes($.name) && V.push(`${W(j.code)} (${W(c.namespace)})`);
      for (const c of i.draft.families ?? []) for (const j of c.requirements ?? []) j.context && $.name in j.context && V.push(`${W(j.id)} (${W(c.code)})`);
      return V;
    }
    function E($) {
      B($).length || (p.value.splice(p.value.indexOf($), 1), i.schema.declaration.dimensions?.some((V) => V.name === $.name) && n("remove", "dimensions", $.name));
    }
    function G($, V) {
      if ($.members = V, $.fallback)
        for (const c of Object.keys($.fallback)) V.includes(c) || delete $.fallback[c];
    }
    function J($, V) {
      return $.fallback?.[V] ?? [];
    }
    function M($, V, c) {
      const j = { ...$.fallback ?? {} };
      c.length ? j[V] = c : delete j[V], Object.keys(j).length ? $.fallback = j : delete $.fallback;
    }
    return ($, V) => (e(), R(at, {
      count: p.value.length,
      columns: ["details", "usage"]
    }, $e({
      default: x(() => [
        (e(!0), s(Z, null, se(p.value, (c) => (e(), R(st, {
          "route-section": "dimensions",
          "route-id": c.name,
          title: a(W)(c.name),
          key: c.name,
          usage: B(c).length ? "Used in " + B(c).length + " places" : "Unused"
        }, $e({
          details: x(() => [
            t("span", Bi, y(c.members.map(a(W)).join(", ") || "No allowed values"), 1)
          ]),
          default: x(() => [
            t("div", Mi, [
              B(c).length ? (e(), s("p", Li, "Used by " + y(B(c).join(", ")), 1)) : u("", !0),
              t("div", Ei, [
                t("div", Wi, [
                  t("div", Hi, [
                    t("label", {
                      id: d(c, "members")
                    }, "Allowed values", 8, Ji),
                    V[0] || (V[0] = t("span", { class: "pim-f-note" }, "for example, English and French for Language", -1))
                  ]),
                  w(Pe, {
                    disabled: !o.value,
                    labelledby: d(c, "members"),
                    "model-value": c.members,
                    free: "",
                    placeholder: "add member",
                    "onUpdate:modelValue": (j) => G(c, j)
                  }, null, 8, ["disabled", "labelledby", "model-value", "onUpdate:modelValue"])
                ]),
                (e(!0), s(Z, null, se(c.members, (j) => (e(), s("div", {
                  key: j,
                  class: "pim-f pim-w-half"
                }, [
                  t("div", Ki, [
                    t("label", {
                      id: d(c, "fallback-" + encodeURIComponent(j))
                    }, y(j) + " falls back to", 9, Gi),
                    V[1] || (V[1] = t("span", { class: "pim-f-note" }, "in order, when it has no value", -1))
                  ]),
                  w(Pe, {
                    disabled: !o.value,
                    labelledby: d(c, "fallback-" + encodeURIComponent(j)),
                    "model-value": J(c, j),
                    options: c.members.filter((S) => S !== j).map((S) => ({ value: S })),
                    "onUpdate:modelValue": (S) => M(c, j, S)
                  }, null, 8, ["disabled", "labelledby", "model-value", "options", "onUpdate:modelValue"])
                ]))), 128))
              ])
            ])
          ]),
          _: 2
        }, [
          o.value ? {
            name: "actions",
            fn: x(() => [
              w(a(Y), {
                type: "button",
                disabled: B(c).length > 0,
                "aria-label": "Remove " + a(W)(c.name),
                title: B(c).length ? "Take the dimension off these first" : "",
                onClick: (j) => E(c),
                text: "",
                severity: "secondary",
                size: "small"
              }, {
                default: x(() => [
                  w(a(oe), { icon: "tabler:trash" })
                ]),
                _: 1
              }, 8, ["disabled", "aria-label", "title", "onClick"])
            ]),
            key: "0"
          } : void 0
        ]), 1032, ["route-id", "title", "usage"]))), 128))
      ]),
      _: 2
    }, [
      o.value ? {
        name: "add",
        fn: x(() => [
          w(Me, {
            label: "Dimension name",
            "from-name": "",
            action: "Add dimension",
            existing: p.value.map((c) => c.name),
            onAdd: h
          }, {
            default: x(() => [...V[2] || (V[2] = [
              t("span", { class: "muted small" }, "A dimension lets a value differ per member, with fallbacks between members.", -1)
            ])]),
            _: 1
          }, 8, ["existing"])
        ]),
        key: "0"
      } : void 0
    ]), 1032, ["count"]));
  }
}), Zi = { class: "muted small" }, Qi = { class: "pim-aspect" }, Xi = { class: "row small" }, en = {
  key: 1,
  class: "muted small"
}, tn = {
  key: 2,
  class: "pim-stack tight pim-terms"
}, ln = {
  key: 0,
  class: "muted small"
}, an = {
  key: 1,
  class: "kx-loading",
  role: "status"
}, sn = {
  key: 3,
  class: "pim-responsive-table"
}, nn = {
  class: "pim-grid compact",
  "aria-label": "Vocabulary terms"
}, on = { key: 0 }, dn = { key: 1 }, rn = {
  key: 0,
  class: "muted"
}, un = {
  key: 1,
  class: "num"
}, cn = {
  role: "list",
  class: "pim-stacked-list",
  "aria-label": "Vocabulary terms"
}, pn = {
  key: 0,
  class: "pim-stacked-meta muted small"
}, mn = {
  key: 4,
  class: "muted small"
}, vn = { class: "row wrap" }, fn = {
  key: 5,
  class: "row wrap pim-add-row"
}, bn = {
  key: 0,
  class: "pim-config-overrides"
}, gn = /* @__PURE__ */ pe({
  __name: "BuilderVocabularies",
  props: {
    catalogId: {},
    draft: {},
    schema: {}
  },
  emits: ["remove"],
  setup(l, { emit: v }) {
    const i = l, n = v, o = /^[A-Za-z0-9][A-Za-z0-9_.-]{0,127}(?![\s\S])/, p = z(() => i.schema.access.admin), m = z(() => p.value && i.schema.access.write), d = z(() => i.draft.vocabularies ?? []);
    function h(K) {
      (i.draft.vocabularies ??= []).push({ code: K });
    }
    function B(K) {
      d.value.splice(d.value.indexOf(K), 1), i.schema.declaration.vocabularies?.some((P) => P.code === K.code) && n("remove", "vocabularies", K.code);
    }
    function E(K) {
      return !!i.schema.vocabularies[K];
    }
    const G = H({}), J = H({}), M = H({}), $ = H({}), V = H({}), c = H({}), j = H({}), S = H({});
    function O(K) {
      return !!(V.value[K] || c.value[K]);
    }
    async function F(K, P) {
      V.value[K] = !0, delete j.value[K];
      try {
        const f = await ye.termsPage(i.catalogId, K, P);
        J.value[K] = f.terms, $.value[K] = P, M.value[K] = f.next;
        const k = I(K);
        f.terms.some((r) => r.retired && r.code === k.parent) && (k.parent = "");
      } catch (f) {
        j.value[K] = { errors: [Fe(f, "Could not load terms.")], read: { after: P } };
      } finally {
        V.value[K] = !1;
      }
    }
    function Q(K) {
      G.value[K] = !G.value[K], G.value[K] && !O(K) && !J.value[K] && !j.value[K] && F(K);
    }
    function I(K) {
      return S.value[K] ?? (S.value[K] = { code: "", label: "", parent: "" });
    }
    function ne(K, P) {
      const f = J.value[K]?.find((k) => k.code === P);
      return f ? We(f) : W(P);
    }
    function Ce(K) {
      return [{ value: "", label: "No parent" }, ...(J.value[K] ?? []).filter((P) => !P.retired).map((P) => ({ value: P.code, label: We(P) }))];
    }
    function ve(K, P, f) {
      j.value[K] = { errors: P?.findings?.length ? P.findings.map((k) => ({ message: k.message ?? f, code: k.code })) : [{ message: f }] };
    }
    async function ke(K) {
      const P = I(K.code);
      if (!(!m.value || !o.test(P.code))) {
        c.value[K.code] = !0, delete j.value[K.code];
        try {
          const f = { term: { vocabulary: K.code, code: P.code }, labels: { en: P.label || W(P.code) } };
          K.hierarchical && P.parent && (f.parent = P.parent);
          const r = (await ye.apply(i.catalogId, [f])).outcomes[0];
          if (r?.outcome !== "created" && r?.outcome !== "updated") {
            ve(K.code, r, "The term was not accepted.");
            return;
          }
          S.value[K.code] = { code: "", label: "", parent: "" }, ye.invalidateTerms(i.catalogId), await F(K.code, $.value[K.code]);
        } catch (f) {
          j.value[K.code] = { errors: [Fe(f, "Could not add the term.")] };
        } finally {
          c.value[K.code] = !1;
        }
      }
    }
    async function ie(K, P, f) {
      if (m.value && !(f && !await tt.confirm({ header: "Retire term?", message: `Retire ${We(P)}? Term changes save immediately. You can restore this term later.`, acceptLabel: "Retire", rejectLabel: "Cancel" }))) {
        c.value[K.code] = !0, delete j.value[K.code];
        try {
          const r = (await ye.apply(i.catalogId, [{ term: { vocabulary: K.code, code: P.code }, retired: f }])).outcomes[0];
          if (!r || !["updated", "unchanged"].includes(r.outcome)) {
            ve(K.code, r, "The term change was not accepted.");
            return;
          }
          f && I(K.code).parent === P.code && (I(K.code).parent = ""), ye.invalidateTerms(i.catalogId), await F(K.code, $.value[K.code]);
        } catch (k) {
          j.value[K.code] = { errors: [Fe(k, "Could not change the term.")] };
        } finally {
          c.value[K.code] = !1;
        }
      }
    }
    return (K, P) => (e(), R(at, {
      count: d.value.length,
      columns: ["details"]
    }, $e({
      default: x(() => [
        (e(!0), s(Z, null, se(d.value, (f) => (e(), R(st, {
          "route-section": "vocabularies",
          "route-id": f.code,
          title: a(W)(f.code),
          key: f.code
        }, {
          details: x(() => [
            t("span", Zi, y(f.hierarchical ? "Hierarchical" : "Flat"), 1)
          ]),
          actions: x(() => [
            p.value ? (e(), R(a(Y), {
              key: 0,
              type: "button",
              "aria-label": "Remove " + a(W)(f.code),
              onClick: (k) => B(f),
              text: "",
              severity: "secondary",
              size: "small"
            }, {
              default: x(() => [
                w(a(oe), { icon: "tabler:trash" })
              ]),
              _: 1
            }, 8, ["aria-label", "onClick"])) : u("", !0)
          ]),
          default: x(() => [
            t("div", Qi, [
              t("label", Xi, [
                w(a(dt), {
                  disabled: !p.value,
                  "aria-label": "Hierarchical " + a(W)(f.code),
                  "model-value": f.hierarchical === !0,
                  "onUpdate:modelValue": (k) => k ? f.hierarchical = !0 : delete f.hierarchical
                }, null, 8, ["disabled", "aria-label", "model-value", "onUpdate:modelValue"]),
                P[0] || (P[0] = t("span", null, "Hierarchical", -1))
              ]),
              E(f.code) ? (e(), R(a(Y), {
                key: 0,
                type: "button",
                onClick: (k) => Q(f.code),
                severity: "secondary",
                outlined: "",
                size: "small"
              }, {
                default: x(() => [
                  w(a(oe), {
                    icon: "tabler:adjustments",
                    "aria-hidden": "true"
                  }),
                  X(" " + y(G.value[f.code] ? "Hide terms" : "Terms"), 1)
                ]),
                _: 2
              }, 1032, ["onClick"])) : p.value ? (e(), s("span", en, "Apply the schema before adding terms.")) : u("", !0),
              G.value[f.code] ? (e(), s("div", tn, [
                m.value ? (e(), s("p", ln, "Term changes save immediately.")) : u("", !0),
                V.value[f.code] ? (e(), s("div", an, "Loading terms…")) : j.value[f.code] ? (e(!0), s(Z, { key: 2 }, se(j.value[f.code].errors, (k, r) => (e(), R(ct, {
                  key: r,
                  error: k
                }, {
                  default: x(() => [
                    j.value[f.code].read ? (e(), R(a(Y), {
                      key: 0,
                      type: "button",
                      onClick: (g) => F(f.code, j.value[f.code].read?.after),
                      severity: "secondary",
                      outlined: "",
                      size: "small"
                    }, {
                      default: x(() => [...P[1] || (P[1] = [
                        X("Retry", -1)
                      ])]),
                      _: 1
                    }, 8, ["onClick"])) : u("", !0)
                  ]),
                  _: 2
                }, 1032, ["error"]))), 128)) : u("", !0),
                (J.value[f.code] ?? []).length ? (e(), s("div", sn, [
                  t("table", nn, [
                    t("thead", null, [
                      t("tr", null, [
                        P[2] || (P[2] = t("th", null, "Term", -1)),
                        f.hierarchical ? (e(), s("th", on, "Parent")) : u("", !0),
                        p.value ? (e(), s("th", dn)) : u("", !0)
                      ])
                    ]),
                    t("tbody", null, [
                      (e(!0), s(Z, null, se(J.value[f.code], (k) => (e(), s("tr", {
                        key: k.code,
                        class: je({ muted: k.retired })
                      }, [
                        t("td", null, [
                          X(y(a(We)(k)) + " ", 1),
                          k.retired ? (e(), R(a(_e), {
                            key: 0,
                            severity: "secondary",
                            value: "Retired"
                          })) : u("", !0)
                        ]),
                        f.hierarchical ? (e(), s("td", rn, y(k.parent ? ne(f.code, k.parent) : "—"), 1)) : u("", !0),
                        p.value ? (e(), s("td", un, [
                          w(a(Y), {
                            type: "button",
                            disabled: !m.value || O(f.code),
                            onClick: (r) => ie(f, k, !k.retired),
                            text: "",
                            severity: "secondary",
                            size: "small"
                          }, {
                            default: x(() => [
                              X(y(k.retired ? "Restore" : "Retire"), 1)
                            ]),
                            _: 2
                          }, 1032, ["disabled", "onClick"])
                        ])) : u("", !0)
                      ], 2))), 128))
                    ])
                  ]),
                  t("ul", cn, [
                    (e(!0), s(Z, null, se(J.value[f.code], (k) => (e(), s("li", {
                      key: k.code,
                      class: je(["pim-stacked-row", { muted: k.retired }])
                    }, [
                      t("div", null, [
                        X(y(a(We)(k)) + " ", 1),
                        k.retired ? (e(), R(a(_e), {
                          key: 0,
                          severity: "secondary",
                          value: "Retired"
                        })) : u("", !0)
                      ]),
                      f.hierarchical && k.parent ? (e(), s("div", pn, "Parent: " + y(ne(f.code, k.parent)), 1)) : u("", !0),
                      p.value ? (e(), R(a(Y), {
                        key: 1,
                        type: "button",
                        disabled: !m.value || O(f.code),
                        onClick: (r) => ie(f, k, !k.retired),
                        text: "",
                        severity: "secondary",
                        size: "small"
                      }, {
                        default: x(() => [
                          X(y(k.retired ? "Restore" : "Retire"), 1)
                        ]),
                        _: 2
                      }, 1032, ["disabled", "onClick"])) : u("", !0)
                    ], 2))), 128))
                  ])
                ])) : J.value[f.code] && !O(f.code) && !j.value[f.code] ? (e(), s("p", mn, "No terms yet.")) : u("", !0),
                t("div", vn, [
                  w(a(Y), {
                    type: "button",
                    disabled: O(f.code) || !$.value[f.code],
                    onClick: (k) => F(f.code),
                    severity: "secondary",
                    outlined: "",
                    size: "small"
                  }, {
                    default: x(() => [
                      w(a(oe), {
                        icon: "tabler:chevrons-left",
                        "aria-hidden": "true"
                      }),
                      P[3] || (P[3] = X(" First terms", -1))
                    ]),
                    _: 1
                  }, 8, ["disabled", "onClick"]),
                  w(a(Y), {
                    type: "button",
                    disabled: O(f.code) || !M.value[f.code],
                    onClick: (k) => F(f.code, M.value[f.code]),
                    severity: "secondary",
                    outlined: "",
                    size: "small"
                  }, {
                    default: x(() => [
                      w(a(oe), {
                        icon: "tabler:chevron-right",
                        "aria-hidden": "true"
                      }),
                      P[4] || (P[4] = X(" Next terms", -1))
                    ]),
                    _: 1
                  }, 8, ["disabled", "onClick"])
                ]),
                p.value ? (e(), s("div", fn, [
                  w(a(lt), {
                    modelValue: I(f.code).label,
                    "onUpdate:modelValue": (k) => I(f.code).label = k,
                    disabled: !m.value || O(f.code),
                    "aria-label": "Term name in English",
                    type: "text",
                    placeholder: "Term name"
                  }, null, 8, ["modelValue", "onUpdate:modelValue", "disabled"]),
                  w(a(lt), {
                    modelValue: I(f.code).code,
                    "onUpdate:modelValue": (k) => I(f.code).code = k,
                    disabled: !m.value || O(f.code),
                    type: "text",
                    "aria-label": "Short term name",
                    placeholder: "Short name for imports",
                    class: "narrow"
                  }, null, 8, ["modelValue", "onUpdate:modelValue", "disabled"]),
                  f.hierarchical ? (e(), R(a(xe), {
                    key: 0,
                    modelValue: I(f.code).parent,
                    "onUpdate:modelValue": (k) => I(f.code).parent = k,
                    disabled: !m.value || O(f.code),
                    class: "narrow",
                    "aria-label": "Parent term",
                    placeholder: "No parent",
                    options: Ce(f.code),
                    "option-label": "label",
                    "option-value": "value",
                    appendTo: "self"
                  }, null, 8, ["modelValue", "onUpdate:modelValue", "disabled", "options"])) : u("", !0),
                  w(a(Y), {
                    type: "button",
                    disabled: !m.value || O(f.code) || !o.test(I(f.code).code),
                    onClick: (k) => ke(f),
                    severity: "secondary",
                    outlined: "",
                    size: "small"
                  }, {
                    default: x(() => [
                      w(a(oe), {
                        icon: "tabler:plus",
                        "aria-hidden": "true"
                      }),
                      P[5] || (P[5] = X(" Add term", -1))
                    ]),
                    _: 1
                  }, 8, ["disabled", "onClick"])
                ])) : u("", !0),
                w(ze, {
                  class: "pim-ia-disclosure",
                  label: "Integration keys"
                }, {
                  default: x(() => [
                    (J.value[f.code] ?? []).length ? (e(), s("dl", bn, [
                      (e(!0), s(Z, null, se(J.value[f.code], (k) => (e(), s(Z, {
                        key: k.code
                      }, [
                        t("dt", null, y(a(We)(k)), 1),
                        t("dd", null, [
                          t("code", null, y(k.code), 1)
                        ])
                      ], 64))), 128))
                    ])) : u("", !0)
                  ]),
                  _: 2
                }, 1024)
              ])) : u("", !0)
            ])
          ]),
          _: 2
        }, 1032, ["route-id", "title"]))), 128))
      ]),
      _: 2
    }, [
      p.value ? {
        name: "add",
        fn: x(() => [
          w(Me, {
            label: "Vocabulary name",
            "from-name": "",
            action: "Add vocabulary",
            existing: d.value.map((f) => f.code),
            onAdd: h
          }, {
            default: x(() => [...P[6] || (P[6] = [
              t("span", { class: "muted small" }, "Select fields pick their values from a vocabulary's terms.", -1)
            ])]),
            _: 1
          }, 8, ["existing"])
        ]),
        key: "0"
      } : void 0
    ]), 1032, ["count"]));
  }
}), yn = { class: "pim-stack" }, hn = { class: "muted small" }, kn = { class: "muted small" }, _n = { class: "pim-aspect" }, wn = { class: "pim-ia-action pim-family-fields" }, $n = { class: "pim-f" }, Cn = { class: "pim-f-label" }, xn = ["id"], Vn = ["id"], jn = { class: "pim-aspect" }, On = { class: "pim-stack tight" }, Un = { class: "pim-level-head" }, Sn = { class: "pim-fields" }, An = { class: "pim-f pim-w-half" }, Rn = { class: "pim-f-label" }, Pn = ["id"], Tn = { class: "pim-f pim-w-half" }, In = { class: "pim-f-label" }, qn = ["id"], Nn = { class: "pim-aspect" }, Dn = { class: "pim-stack tight" }, Fn = { class: "pim-level-head" }, zn = { class: "muted small" }, Bn = { class: "pim-fields" }, Mn = { class: "pim-f-label" }, Ln = ["id"], En = { class: "pim-f pim-w-half" }, Wn = { class: "pim-f-label" }, Hn = ["id"], Jn = { class: "pim-f pim-w-half" }, Kn = { class: "pim-f-label" }, Gn = ["id"], Yn = {
  key: 0,
  class: "pim-aspect pim-family-remove"
}, Zn = /* @__PURE__ */ pe({
  __name: "BuilderFamilies",
  props: {
    draft: {},
    schema: {},
    options: {}
  },
  emits: ["remove", "fields", "variant-field"],
  setup(l, { emit: v }) {
    const i = l, n = v, o = Oe();
    function p(P, f) {
      return o + "-" + P.code + "-" + f;
    }
    const m = z(() => i.schema.access.admin), d = z(() => (i.draft.families ?? []).filter((P) => P.code !== "generic")), h = z(() => {
      const P = new Set(i.draft.plugins?.map((f) => f.use));
      return Object.entries(i.schema.attributes).filter(([, f]) => f.plugin && P.has(f.plugin));
    }), B = z(() => {
      const P = (i.draft.aspects ?? []).map((k) => k.namespace), f = [...new Set(h.value.map(([k]) => k.split(".")[0]))];
      return [...P, ...f.filter((k) => !P.includes(k))].map((k) => ({ value: k, label: W(k) }));
    });
    function E(P) {
      const f = B.value, k = (P.aspects ?? []).filter((r) => !f.some((g) => g.value === r));
      return [...f, ...k.map((r) => ({ value: r, label: W(r) }))];
    }
    const G = z(() => new Map(i.options.types.map((P) => [P.id, P.form])));
    function J(P, f = []) {
      const k = /* @__PURE__ */ new Map();
      return [.../* @__PURE__ */ new Set([...P, ...f])].map((g) => {
        const [_, q] = g.split(".", 2), L = W(q ?? _);
        return k.set(L, (k.get(L) ?? 0) + 1), { value: g, label: L, group: q ? W(_) : void 0 };
      }).map(({ value: g, label: _, group: q }) => ({
        value: g,
        label: _,
        detail: k.get(_) > 1 ? q : void 0
      }));
    }
    const M = z(() => {
      const P = /* @__PURE__ */ new Map();
      function f(k, r, g = [], _ = "one") {
        const q = !!r && r !== "text" && r !== "record" && g.length === 0 && _ === "one";
        P.set(k, q);
      }
      for (const k of i.draft.aspects ?? [])
        for (const r of k.attributes ?? []) {
          const g = k.namespace + "." + r.code;
          f(g, G.value.get(r.type), r.scope, r.cardinality);
        }
      for (const [k, r] of h.value) f(k, r.form, r.scope, r.cardinality);
      return P;
    });
    function $(P) {
      return [...M.value.keys()].filter((f) => P.aspects?.includes(f.split(".")[0]));
    }
    function V(P, f, k) {
      const r = f[k] ?? [], g = new Set(I(P).flatMap((q) => [...q.axes ?? [], ...q.own ?? []])), _ = $(P).filter((q) => r.includes(q) || !g.has(q) && (k === "own" || M.value.get(q)));
      return J(_, r);
    }
    const c = z(() => i.draft.channels ?? []);
    function j(P, f) {
      return c.value.filter((k) => (!k.families?.length || k.families.includes(P.code)) && (!f || k.requirements?.includes(f))).map((k) => W(k.id));
    }
    const S = z(() => i.draft.dimensions ?? []), O = H({});
    function F(P) {
      (i.draft.families ??= []).push({ code: P, aspects: [] }), O.value[P] = !0;
    }
    function Q(P) {
      i.draft.families.splice(i.draft.families.indexOf(P), 1), i.schema.declaration.families?.some((f) => f.code === P.code) && n("remove", "families", P.code);
    }
    function I(P) {
      return P.variation ?? [];
    }
    function ne(P) {
      return I(P).map((f) => ({
        level: f,
        axes: V(P, f, "axes"),
        own: V(P, f, "own")
      }));
    }
    function Ce(P) {
      (P.variation ??= []).push({ axes: [] });
    }
    function ve(P) {
      return P.requirements ?? [];
    }
    function ke(P, f) {
      (P.requirements ??= []).push({ id: f, require: [] });
    }
    function ie(P, f) {
      return P.context?.[f] ?? "";
    }
    function K(P, f, k) {
      const r = { ...P.context ?? {} };
      k ? r[f] = k : delete r[f], Object.keys(r).length ? P.context = r : delete P.context;
    }
    return (P, f) => (e(), s("div", yn, [
      w(at, {
        count: d.value.length,
        columns: ["details"]
      }, $e({
        default: x(() => [
          (e(!0), s(Z, null, se(d.value, (k) => (e(), R(st, {
            "route-section": "families",
            "route-id": k.code,
            key: k.code,
            open: O.value[k.code],
            "onUpdate:open": (r) => O.value[k.code] = r,
            title: a(W)(k.code)
          }, {
            details: x(() => [
              t("span", hn, y($(k).length) + " fields", 1),
              I(k).length ? (e(), R(a(_e), {
                key: 0,
                severity: "secondary",
                value: I(k).length + (I(k).length === 1 ? " variant level" : " variant levels")
              }, null, 8, ["value"])) : u("", !0),
              t("span", kn, y(j(k).join(", ") || "No release channels"), 1)
            ]),
            default: x(() => [
              t("div", _n, [
                t("div", wn, [
                  t("div", $n, [
                    t("div", Cn, [
                      t("label", {
                        id: p(k, "groups")
                      }, "Field groups", 8, xn)
                    ]),
                    t("p", {
                      id: p(k, "groups-help"),
                      class: "muted small pim-axis-help"
                    }, "Choose the groups that appear on this family’s product forms.", 8, Vn),
                    w(a(dl), {
                      disabled: !m.value,
                      "aria-labelledby": p(k, "groups"),
                      "aria-describedby": p(k, "groups-help"),
                      "model-value": k.aspects ?? [],
                      options: E(k),
                      "option-label": "label",
                      "option-value": "value",
                      placeholder: "Choose field groups",
                      display: "chip",
                      "append-to": "self",
                      "onUpdate:modelValue": (r) => a(He)(k, "aspects", r)
                    }, null, 8, ["disabled", "aria-labelledby", "aria-describedby", "model-value", "options", "onUpdate:modelValue"])
                  ]),
                  k.aspects?.length ? (e(), R(a(Y), {
                    key: 0,
                    type: "button",
                    label: "View family fields",
                    severity: "secondary",
                    outlined: "",
                    size: "small",
                    onClick: (r) => n("fields", k.code)
                  }, null, 8, ["onClick"])) : u("", !0)
                ])
              ]),
              t("div", jn, [
                f[4] || (f[4] = t("header", { class: "pim-aspect-head" }, [
                  t("h3", null, "Variants")
                ], -1)),
                f[5] || (f[5] = t("p", { class: "muted small pim-axis-help" }, "Choose what makes one variant different from another. Each field can be used once.", -1)),
                t("div", On, [
                  (e(!0), s(Z, null, se(ne(k), ({ level: r, axes: g, own: _ }, q) => (e(), s("div", {
                    key: q,
                    class: "pim-level"
                  }, [
                    t("div", Un, [
                      t("strong", null, "Level " + y(q + 1), 1),
                      m.value ? (e(), R(a(Y), {
                        key: 0,
                        type: "button",
                        "aria-label": "Remove level",
                        onClick: (L) => I(k).splice(q, 1),
                        text: "",
                        severity: "secondary",
                        size: "small"
                      }, {
                        default: x(() => [
                          w(a(oe), { icon: "tabler:x" })
                        ]),
                        _: 1
                      }, 8, ["onClick"])) : u("", !0)
                    ]),
                    t("div", Sn, [
                      t("div", An, [
                        t("div", Rn, [
                          t("label", {
                            id: p(k, q + "-axes")
                          }, "Distinguish variants by", 8, Pn)
                        ]),
                        f[1] || (f[1] = t("p", { class: "muted small pim-axis-help" }, "Use a field with a single value and no dimensions, such as Integer. Text and record fields are excluded.", -1)),
                        m.value && !g.length ? (e(), s(Z, { key: 0 }, [
                          f[0] || (f[0] = t("p", { class: "muted small pim-axis-help" }, "No eligible field is available in this family. Choose its field group above, or create the field first and choose its group when you return.", -1)),
                          w(a(Y), {
                            type: "button",
                            label: "Create a field in Fields",
                            severity: "secondary",
                            outlined: "",
                            size: "small",
                            class: "pim-form-action",
                            onClick: (L) => n("variant-field", k.code)
                          }, null, 8, ["onClick"])
                        ], 64)) : (e(), R(Pe, {
                          key: 1,
                          disabled: !m.value,
                          dropdown: "",
                          labelledby: p(k, q + "-axes"),
                          "model-value": r.axes ?? [],
                          options: g,
                          placeholder: "Choose a field",
                          "onUpdate:modelValue": (L) => r.axes = L
                        }, null, 8, ["disabled", "labelledby", "model-value", "options", "onUpdate:modelValue"]))
                      ]),
                      t("div", Tn, [
                        t("div", In, [
                          t("label", {
                            id: p(k, q + "-owned")
                          }, "Other fields edited here", 8, qn)
                        ]),
                        f[2] || (f[2] = t("p", { class: "muted small pim-axis-help" }, "Other fields you edit at this level.", -1)),
                        w(Pe, {
                          disabled: !m.value,
                          dropdown: "",
                          labelledby: p(k, q + "-owned"),
                          "model-value": r.own ?? [],
                          options: _,
                          placeholder: "Add a field",
                          "onUpdate:modelValue": (L) => L.length ? r.own = L : delete r.own
                        }, null, 8, ["disabled", "labelledby", "model-value", "options", "onUpdate:modelValue"])
                      ])
                    ])
                  ]))), 128)),
                  m.value ? (e(), R(a(Y), {
                    key: 0,
                    type: "button",
                    class: "pim-add-level",
                    onClick: (r) => Ce(k),
                    severity: "secondary",
                    outlined: "",
                    size: "small"
                  }, {
                    default: x(() => [
                      w(a(oe), {
                        icon: "tabler:plus",
                        "aria-hidden": "true"
                      }),
                      f[3] || (f[3] = X(" Add level", -1))
                    ]),
                    _: 1
                  }, 8, ["onClick"])) : u("", !0)
                ])
              ]),
              t("div", Nn, [
                f[8] || (f[8] = t("header", { class: "pim-family-requirements-head" }, [
                  t("h3", null, "Release requirements"),
                  t("p", { class: "muted small" }, "Choose what products need before they can be released to a channel.")
                ], -1)),
                t("div", Dn, [
                  (e(!0), s(Z, null, se(ve(k), (r, g) => (e(), s("div", {
                    key: r.id,
                    class: "pim-level"
                  }, [
                    t("div", Fn, [
                      t("div", null, [
                        t("strong", null, y(a(W)(r.id)), 1),
                        t("p", zn, y(j(k, r.id).join(", ") || "Unused by channels"), 1)
                      ]),
                      m.value ? (e(), R(a(Y), {
                        key: 0,
                        type: "button",
                        "aria-label": "Remove requirement",
                        onClick: (_) => ve(k).splice(g, 1),
                        text: "",
                        severity: "secondary",
                        size: "small"
                      }, {
                        default: x(() => [
                          w(a(oe), { icon: "tabler:x" })
                        ]),
                        _: 1
                      }, 8, ["onClick"])) : u("", !0)
                    ]),
                    t("div", Bn, [
                      (e(!0), s(Z, null, se(S.value, (_) => (e(), s("div", {
                        key: _.name,
                        class: "pim-f pim-w-third"
                      }, [
                        t("div", Mn, [
                          t("label", {
                            id: p(k, r.id + "-context-" + _.name)
                          }, y(a(W)(_.name)), 9, Ln)
                        ]),
                        w(a(xe), {
                          disabled: !m.value,
                          "aria-labelledby": p(k, r.id + "-context-" + _.name),
                          "model-value": ie(r, _.name),
                          "onUpdate:modelValue": (q) => K(r, _.name, q),
                          options: [{ value: "", label: "not stated" }, { value: "all", label: "all members" }, ..._.members.map((q) => ({ value: q, label: String(q) }))],
                          "option-label": "label",
                          "option-value": "value",
                          appendTo: "self"
                        }, null, 8, ["disabled", "aria-labelledby", "model-value", "onUpdate:modelValue", "options"])
                      ]))), 128)),
                      t("div", En, [
                        t("div", Wn, [
                          t("label", {
                            id: p(k, r.id + "-required")
                          }, "Required", 8, Hn)
                        ]),
                        f[6] || (f[6] = t("p", { class: "muted small pim-axis-help" }, "These fields must have a value.", -1)),
                        w(Pe, {
                          disabled: !m.value,
                          dropdown: "",
                          labelledby: p(k, r.id + "-required"),
                          "model-value": r.require ?? [],
                          placeholder: "Add a required field",
                          options: J($(k), r.require),
                          "onUpdate:modelValue": (_) => a(He)(r, "require", _)
                        }, null, 8, ["disabled", "labelledby", "model-value", "options", "onUpdate:modelValue"])
                      ]),
                      t("div", Jn, [
                        t("div", Kn, [
                          t("label", {
                            id: p(k, r.id + "-authored")
                          }, "Entered for this context", 8, Gn)
                        ]),
                        f[7] || (f[7] = t("p", { class: "muted small pim-axis-help" }, "These fields need a value set directly for the selected context.", -1)),
                        w(Pe, {
                          disabled: !m.value,
                          dropdown: "",
                          labelledby: p(k, r.id + "-authored"),
                          "model-value": r.authored ?? [],
                          placeholder: "Add a field to author",
                          options: J($(k), r.authored),
                          "onUpdate:modelValue": (_) => a(He)(r, "authored", _)
                        }, null, 8, ["disabled", "labelledby", "model-value", "options", "onUpdate:modelValue"])
                      ])
                    ])
                  ]))), 128)),
                  m.value ? (e(), R(Me, {
                    key: 0,
                    label: "Requirement name",
                    action: "Add requirement",
                    "from-name": "",
                    existing: ve(k).map((r) => r.id),
                    onAdd: (r) => ke(k, r)
                  }, null, 8, ["existing", "onAdd"])) : u("", !0)
                ])
              ]),
              m.value ? (e(), s("div", Yn, [
                w(a(Y), {
                  type: "button",
                  label: "Remove family",
                  severity: "danger",
                  text: "",
                  size: "small",
                  onClick: (r) => Q(k)
                }, null, 8, ["onClick"])
              ])) : u("", !0)
            ]),
            _: 2
          }, 1032, ["route-id", "open", "onUpdate:open", "title"]))), 128))
        ]),
        _: 2
      }, [
        m.value ? {
          name: "head",
          fn: x(() => [
            w(Me, {
              label: "Family name",
              action: "Add family",
              "from-name": "",
              existing: d.value.map((k) => k.code),
              onAdd: F
            }, null, 8, ["existing"])
          ]),
          key: "0"
        } : void 0
      ]), 1032, ["count"])
    ]));
  }
}), Qn = ["inert"], Xn = {
  key: 1,
  class: "row wrap"
}, eo = {
  key: 3,
  class: "small muted"
}, to = { class: "pim-f" }, lo = ["for"], ao = ["id"], so = /* @__PURE__ */ pe({
  __name: "PrincipalList",
  props: {
    modelValue: {},
    catalogId: {},
    disabled: { type: Boolean }
  },
  emits: ["update:modelValue"],
  setup(l, { emit: v }) {
    const i = l, n = v, o = H(!1), p = H(""), m = Oe(), d = Oe(), h = H({}), B = H();
    let E = 0;
    be(() => i.modelValue, async (V) => {
      const c = ++E;
      try {
        const j = await ul(i.catalogId ?? "", V);
        c === E && (h.value = j, B.value = void 0);
      } catch (j) {
        c === E && (h.value = {}, B.value = Fe(j, "Could not load the names of these people."));
      }
    }, { immediate: !0, deep: !0 }), Ke(() => {
      E++;
    });
    function G(V) {
      return h.value[V] ?? ce(V, "Person");
    }
    Bl(async () => {
      try {
        await Yl("wc-principal-picker"), o.value = !0;
      } catch {
        o.value = !1;
      }
    });
    function J(V) {
      i.disabled || !V.trim() || i.modelValue.includes(V.trim()) || (n("update:modelValue", [...i.modelValue, V.trim()]), p.value = "");
    }
    function M(V) {
      const c = V.detail;
      if (!c || typeof c != "object") return;
      const j = c, S = j.principal_id ?? j.id;
      typeof S == "string" && J(S);
    }
    function $(V) {
      i.disabled || n("update:modelValue", i.modelValue.filter((c) => c !== V));
    }
    return (V, c) => (e(), s("div", {
      class: "pim-principal-list",
      inert: l.disabled || void 0
    }, [
      B.value ? (e(), R(ct, {
        key: 0,
        error: B.value
      }, null, 8, ["error"])) : u("", !0),
      l.modelValue.length ? (e(), s("div", Xn, [
        (e(!0), s(Z, null, se(l.modelValue, (j) => (e(), R(a(_e), {
          key: j,
          severity: "secondary"
        }, {
          default: x(() => [
            t("span", null, y(G(j)), 1),
            w(a(Y), {
              text: "",
              size: "small",
              disabled: l.disabled,
              "aria-label": "Remove " + G(j),
              onClick: (S) => $(j)
            }, {
              default: x(() => [
                w(a(oe), { icon: "tabler:x" })
              ]),
              _: 1
            }, 8, ["disabled", "aria-label", "onClick"])
          ]),
          _: 2
        }, 1024))), 128))
      ])) : u("", !0),
      o.value ? (e(), s("wc-principal-picker", {
        key: 2,
        config: "{}",
        kinds: "user",
        placeholder: "Add a person…",
        onConfigChanged: Be(M, ["stop"])
      }, null, 32)) : (e(), s("span", eo, "The person picker is unavailable.")),
      t("div", to, [
        t("label", {
          for: a(m),
          class: "small muted"
        }, "Service account ID", 8, lo),
        w(a(lt), {
          modelValue: p.value,
          "onUpdate:modelValue": c[0] || (c[0] = (j) => p.value = j),
          id: a(m),
          "aria-describedby": a(d),
          disabled: l.disabled,
          onKeydown: c[1] || (c[1] = ot(Be((j) => J(p.value), ["prevent"]), ["enter"]))
        }, null, 8, ["modelValue", "id", "aria-describedby", "disabled"]),
        t("p", {
          id: a(d),
          class: "small muted pim-axis-help"
        }, "Ask whoever manages the service account for its principal ID.", 8, ao)
      ]),
      w(a(Y), {
        type: "button",
        severity: "secondary",
        outlined: "",
        size: "small",
        class: "pim-form-action",
        disabled: l.disabled || !p.value.trim(),
        onClick: c[2] || (c[2] = (j) => J(p.value))
      }, {
        default: x(() => [
          w(a(oe), {
            icon: "tabler:plus",
            "aria-hidden": "true"
          }),
          c[3] || (c[3] = X(" Add service account", -1))
        ]),
        _: 1
      }, 8, ["disabled"])
    ], 8, Qn));
  }
}), io = { class: "pim-stack" }, no = { class: "muted small" }, oo = { class: "muted small" }, ro = { class: "pim-fields" }, uo = { class: "pim-f pim-w-half" }, co = { class: "pim-f-label" }, po = ["id"], mo = { class: "muted small pim-axis-help" }, vo = { class: "pim-f pim-w-half" }, fo = { class: "pim-f-label" }, bo = ["id"], go = { class: "muted small" }, yo = { class: "muted small" }, ho = { class: "pim-fields" }, ko = ["aria-labelledby", "aria-describedby"], _o = { class: "pim-f-label" }, wo = ["id"], $o = ["id"], Co = { key: 1 }, xo = { class: "pim-f pim-w-half" }, Vo = { class: "pim-f-label" }, jo = ["id"], Oo = { class: "pim-f pim-w-full" }, Uo = { class: "mono" }, So = { class: "pim-f pim-w-half" }, Ao = { class: "pim-f-label" }, Ro = ["id"], Po = { class: "pim-f pim-w-half" }, To = { class: "pim-f-label" }, Io = ["for"], qo = { class: "row" }, No = /* @__PURE__ */ pe({
  __name: "BuilderChannels",
  props: {
    catalogId: {},
    draft: {},
    schema: {},
    view: {}
  },
  emits: ["remove", "requirements"],
  setup(l, { emit: v }) {
    const i = l, n = v, o = Oe();
    function p(F, Q) {
      return o + "-" + F + "-" + Q;
    }
    const m = z(() => i.schema.access.admin), d = z(() => i.draft.channels ?? []), h = z(() => i.draft.sources ?? []), B = z(() => {
      const F = /* @__PURE__ */ new Map();
      for (const Q of i.draft.families ?? [])
        for (const { id: I } of Q.requirements ?? []) {
          const ne = F.get(I) ?? [];
          ne.push(W(Q.code)), F.set(I, ne);
        }
      return new Map([...F].map(([Q, I]) => [Q, W(Q) + " · " + I.join(", ")]));
    }), E = z(() => [...B.value].map(([F, Q]) => ({ value: F, label: Q }))), G = z(() => (i.draft.families ?? []).filter((F) => F.code !== "generic").map((F) => ({ value: F.code, label: W(F.code) }))), J = z(() => (i.draft.aspects ?? []).map((F) => ({ value: F.namespace, label: W(F.namespace) }))), M = H({}), $ = H({});
    function V(F) {
      const Q = F.principals?.length ?? 0;
      return Q ? Q + (Q === 1 ? " allowed account" : " allowed accounts") : "Any catalog writer";
    }
    function c(F) {
      (i.draft.channels ??= []).push({ id: F, requirements: [] }), M.value[F] = !0;
    }
    function j(F) {
      d.value.splice(d.value.indexOf(F), 1), i.schema.declaration.channels?.some((Q) => Q.id === F.id) && n("remove", "channels", F.id);
    }
    function S(F) {
      (i.draft.sources ??= []).push({ id: F, ordering: "none", writes: [] }), $.value[F] = !0;
    }
    function O(F) {
      h.value.splice(h.value.indexOf(F), 1), i.schema.declaration.sources?.some((Q) => Q.id === F.id) && n("remove", "sources", F.id);
    }
    return (F, Q) => (e(), s("div", io, [
      l.view !== "sources" ? (e(), R(at, {
        key: 0,
        count: d.value.length,
        columns: ["details"]
      }, $e({
        default: x(() => [
          (e(!0), s(Z, null, se(d.value, (I) => (e(), R(st, {
            key: I.id,
            open: M.value[I.id],
            "onUpdate:open": (ne) => M.value[I.id] = ne,
            "route-section": "channels",
            "route-id": I.id,
            title: a(W)(I.id)
          }, $e({
            details: x(() => [
              t("span", no, y(I.families?.length ? I.families.map(a(W)).join(", ") : "All families"), 1),
              t("span", oo, y(I.requirements?.length ? I.requirements.map((ne) => B.value.get(ne) ?? a(W)(ne)).join(", ") : "No release requirements"), 1)
            ]),
            default: x(() => [
              t("div", ro, [
                t("div", uo, [
                  t("div", co, [
                    t("label", {
                      id: p(I.id, "requirements")
                    }, "Release requirements", 8, po)
                  ]),
                  t("p", mo, y(E.value.length ? "Choose what products must meet before release to this channel." : "No family has defined a release requirement yet."), 1),
                  E.value.length || I.requirements?.length ? (e(), R(Pe, {
                    key: 0,
                    disabled: !m.value,
                    labelledby: p(I.id, "requirements"),
                    "model-value": I.requirements ?? [],
                    options: E.value,
                    "onUpdate:modelValue": (ne) => a(He)(I, "requirements", ne)
                  }, null, 8, ["disabled", "labelledby", "model-value", "options", "onUpdate:modelValue"])) : u("", !0),
                  m.value ? (e(), R(a(Y), {
                    key: 1,
                    type: "button",
                    label: "Create a requirement in Families",
                    severity: "secondary",
                    outlined: "",
                    size: "small",
                    class: "pim-form-action",
                    onClick: (ne) => n("requirements", I.id)
                  }, null, 8, ["onClick"])) : u("", !0)
                ]),
                t("div", vo, [
                  t("div", fo, [
                    t("label", {
                      id: p(I.id, "families")
                    }, "Families", 8, bo)
                  ]),
                  Q[0] || (Q[0] = t("p", { class: "muted small pim-axis-help" }, "Applies to every family unless you choose specific families.", -1)),
                  w(Pe, {
                    disabled: !m.value,
                    labelledby: p(I.id, "families"),
                    "model-value": I.families ?? [],
                    options: G.value,
                    "onUpdate:modelValue": (ne) => a(He)(I, "families", ne)
                  }, null, 8, ["disabled", "labelledby", "model-value", "options", "onUpdate:modelValue"])
                ])
              ])
            ]),
            _: 2
          }, [
            m.value ? {
              name: "actions",
              fn: x(() => [
                w(a(Y), {
                  type: "button",
                  onClick: (ne) => j(I),
                  "aria-label": "Remove " + a(W)(I.id),
                  text: "",
                  severity: "secondary",
                  size: "small"
                }, {
                  default: x(() => [
                    w(a(oe), { icon: "tabler:trash" })
                  ]),
                  _: 1
                }, 8, ["onClick", "aria-label"])
              ]),
              key: "0"
            } : void 0
          ]), 1032, ["open", "onUpdate:open", "route-id", "title"]))), 128))
        ]),
        _: 2
      }, [
        m.value ? {
          name: "head",
          fn: x(() => [
            w(Me, {
              label: "Channel name",
              action: "Add channel",
              "from-name": "",
              existing: d.value.map((I) => I.id),
              onAdd: c
            }, null, 8, ["existing"])
          ]),
          key: "0"
        } : void 0
      ]), 1032, ["count"])) : u("", !0),
      l.view !== "channels" ? (e(), R(at, {
        key: 1,
        count: h.value.length,
        columns: ["details"]
      }, $e({
        default: x(() => [
          (e(!0), s(Z, null, se(h.value, (I) => (e(), R(st, {
            key: I.id,
            open: $.value[I.id],
            "onUpdate:open": (ne) => $.value[I.id] = ne,
            "route-section": "sources",
            "route-id": I.id,
            title: a(W)(I.id)
          }, $e({
            details: x(() => [
              t("span", go, y(V(I)), 1),
              t("span", yo, y(I.writes?.length ? I.writes.map(a(W)).join(", ") : "No writable field groups"), 1)
            ]),
            default: x(() => [
              t("div", ho, [
                t("div", {
                  class: "pim-f pim-w-half",
                  role: "group",
                  "aria-labelledby": p(I.id, "people"),
                  "aria-describedby": p(I.id, "people-help")
                }, [
                  t("div", _o, [
                    t("label", {
                      id: p(I.id, "people")
                    }, "People and service accounts", 8, wo)
                  ]),
                  t("p", {
                    id: p(I.id, "people-help"),
                    class: "muted small pim-axis-help"
                  }, "If you leave this empty, anyone who can write to the catalog can use this source.", 8, $o),
                  m.value ? (e(), R(so, {
                    key: 0,
                    "catalog-id": l.catalogId,
                    "model-value": I.principals ?? [],
                    "onUpdate:modelValue": (ne) => a(He)(I, "principals", ne)
                  }, null, 8, ["catalog-id", "model-value", "onUpdate:modelValue"])) : (e(), s("span", Co, y(V(I)), 1))
                ], 8, ko),
                t("div", xo, [
                  t("div", Vo, [
                    t("label", {
                      id: p(I.id, "writes")
                    }, "Field groups it can update", 8, jo)
                  ]),
                  Q[1] || (Q[1] = t("p", { class: "muted small pim-axis-help" }, "If you leave this empty, this source cannot update any field values.", -1)),
                  w(Pe, {
                    disabled: !m.value,
                    labelledby: p(I.id, "writes"),
                    "model-value": I.writes ?? [],
                    options: J.value,
                    "onUpdate:modelValue": (ne) => a(He)(I, "writes", ne)
                  }, null, 8, ["disabled", "labelledby", "model-value", "options", "onUpdate:modelValue"])
                ]),
                t("div", Oo, [
                  Q[2] || (Q[2] = t("div", { class: "pim-f-label" }, [
                    t("strong", null, "Source identifier")
                  ], -1)),
                  Q[3] || (Q[3] = t("p", { class: "muted small pim-axis-help" }, [
                    X("Send this exact identifier in the "),
                    t("code", null, "source"),
                    X(" field of the update request.")
                  ], -1)),
                  t("div", null, [
                    t("code", Uo, y(I.id), 1)
                  ])
                ]),
                t("div", So, [
                  t("div", Ao, [
                    t("label", {
                      id: p(I.id, "ordering")
                    }, "Handle incoming updates", 8, Ro)
                  ]),
                  Q[4] || (Q[4] = t("p", { class: "muted small pim-axis-help" }, "Use the sender’s sequence numbers to prevent late deliveries from overwriting newer values.", -1)),
                  w(a(xe), {
                    disabled: !m.value,
                    "aria-labelledby": p(I.id, "ordering"),
                    "model-value": I.ordering ?? "none",
                    "onUpdate:modelValue": (ne) => I.ordering = ne,
                    options: [{ value: "none", label: "Use arrival order" }, { value: "sequence", label: "Use the source’s sequence" }],
                    "option-label": "label",
                    "option-value": "value",
                    appendTo: "self"
                  }, null, 8, ["disabled", "aria-labelledby", "model-value", "onUpdate:modelValue"])
                ]),
                t("div", Po, [
                  t("div", To, [
                    t("label", {
                      for: p(I.id, "audit")
                    }, "Track value changes", 8, Io)
                  ]),
                  t("div", qo, [
                    w(a(dt), {
                      disabled: !m.value,
                      "input-id": p(I.id, "audit"),
                      "model-value": I.audit !== !1,
                      "onUpdate:modelValue": (ne) => ne ? delete I.audit : I.audit = !1
                    }, null, 8, ["disabled", "input-id", "model-value", "onUpdate:modelValue"]),
                    t("span", null, y(I.audit === !1 ? "Off for this source" : "Follow catalog audit settings"), 1)
                  ])
                ])
              ])
            ]),
            _: 2
          }, [
            m.value ? {
              name: "actions",
              fn: x(() => [
                w(a(Y), {
                  type: "button",
                  onClick: (ne) => O(I),
                  "aria-label": "Remove " + a(W)(I.id),
                  text: "",
                  severity: "secondary",
                  size: "small"
                }, {
                  default: x(() => [
                    w(a(oe), { icon: "tabler:trash" })
                  ]),
                  _: 1
                }, 8, ["onClick", "aria-label"])
              ]),
              key: "0"
            } : void 0
          ]), 1032, ["open", "onUpdate:open", "route-id", "title"]))), 128))
        ]),
        _: 2
      }, [
        m.value ? {
          name: "head",
          fn: x(() => [
            w(Me, {
              label: "Source name",
              action: "Add source",
              "from-name": "",
              existing: h.value.map((I) => I.id),
              onAdd: S
            }, null, 8, ["existing"])
          ]),
          key: "0"
        } : void 0
      ]), 1032, ["count"])) : u("", !0)
    ]));
  }
}), Do = ["aria-labelledby"], Fo = {
  key: 0,
  class: "kx-settings-group-head"
}, zo = ["id"], Bo = {
  key: 0,
  class: "kx-settings-group-count"
}, Mo = { class: "kx-settings-group-list" }, el = /* @__PURE__ */ pe({
  __name: "SettingsGroup",
  props: {
    title: {},
    count: {}
  },
  setup(l) {
    const v = Oe();
    return (i, n) => (e(), s("section", {
      class: "kx-settings-group",
      "aria-labelledby": l.title ? a(v) : void 0
    }, [
      l.title ? (e(), s("div", Fo, [
        t("h2", {
          id: a(v),
          class: "kx-settings-group-title"
        }, y(l.title), 9, zo),
        l.count !== void 0 ? (e(), s("span", Bo, y(l.count), 1)) : u("", !0)
      ])) : u("", !0),
      t("div", Mo, [
        he(i.$slots, "default")
      ])
    ], 8, Do));
  }
}), Lo = { class: "kx-settings-item-head" }, Eo = { class: "kx-settings-item-main" }, Wo = { class: "kx-settings-item-line" }, Ho = { class: "kx-settings-item-title" }, Jo = {
  key: 0,
  class: "kx-settings-item-desc"
}, Ko = {
  key: 1,
  class: "kx-settings-item-meta"
}, Go = { class: "kx-settings-item-actions" }, Yo = ["aria-expanded", "aria-controls", "aria-label"], Zo = ["id", "inert"], Qo = { class: "kx-settings-item-clip" }, Xo = { class: "kx-settings-item-body" }, tl = /* @__PURE__ */ pe({
  __name: "SettingsItem",
  props: /* @__PURE__ */ gt({
    title: {},
    description: {},
    expandLabel: {},
    keepMounted: { type: Boolean }
  }, {
    open: { type: Boolean, default: !1 },
    openModifiers: {}
  }),
  emits: ["update:open"],
  setup(l) {
    const v = l, i = At(l, "open"), n = Ml(), o = Oe(), p = H(i.value);
    return be(i, (m) => {
      m && (p.value = !0);
    }), (m, d) => (e(), s("article", {
      class: je(["kx-settings-item", { "kx-settings-item-open": i.value && a(n).default }])
    }, [
      t("div", Lo, [
        t("div", Eo, [
          t("div", Wo, [
            t("h3", Ho, y(l.title), 1),
            he(m.$slots, "status")
          ]),
          l.description ? (e(), s("p", Jo, y(l.description), 1)) : u("", !0),
          a(n).meta ? (e(), s("p", Ko, [
            he(m.$slots, "meta")
          ])) : u("", !0)
        ]),
        t("div", Go, [
          a(n).default ? (e(), s("button", {
            key: 0,
            type: "button",
            class: "kx-settings-item-expand",
            "aria-expanded": i.value,
            "aria-controls": a(o),
            "aria-label": (l.expandLabel || "Details") + " " + l.title,
            onClick: d[0] || (d[0] = (h) => i.value = !i.value)
          }, [
            t("span", null, y(l.expandLabel || "Details"), 1),
            w(a(oe), {
              icon: "tabler:chevron-down",
              "aria-hidden": "true"
            })
          ], 8, Yo)) : u("", !0),
          he(m.$slots, "actions")
        ])
      ]),
      a(n).default ? (e(), R(il, {
        key: 0,
        name: "kx-settings-item-motion"
      }, {
        default: x(() => [
          p.value || v.keepMounted ? Rt((e(), s("div", {
            key: 0,
            id: a(o),
            inert: !i.value,
            class: "kx-settings-item-panel"
          }, [
            t("div", Qo, [
              t("div", Xo, [
                he(m.$slots, "default")
              ])
            ])
          ], 8, Zo)), [
            [Pt, i.value]
          ]) : u("", !0)
        ]),
        _: 3
      })) : u("", !0)
    ], 2));
  }
});
function ed(l, v, i) {
  const n = /* @__PURE__ */ new Map();
  for (const p of l) {
    const m = v(p)?.trim() ?? "", d = n.get(m);
    d ? d.push(p) : n.set(m, [p]);
  }
  const o = [...n].map(([p, m]) => ({
    title: p,
    rows: [...m.filter(i), ...m.filter((d) => !i(d))]
  }));
  return o.length === 1 && o[0].title === "" ? o : o.map((p) => p.title ? p : { ...p, title: "Other" }).sort((p, m) => p.title === "Other" ? 1 : m.title === "Other" ? -1 : p.title.localeCompare(m.title));
}
function ll(l) {
  return l.length < 2 ? l[0] ?? "" : l.slice(0, -1).join(", ") + " and " + l[l.length - 1];
}
const td = {
  failed: { label: "Setup failed", severity: "danger" },
  paused: { label: "Paused", severity: "warn" },
  degraded: { label: "Needs attention", severity: "warn" },
  catchingUp: { label: "Catching up", severity: "info" },
  config: { label: "Needs configuration", severity: "warn" },
  reset: { label: "Stopped", severity: "warn" },
  notAdmitted: { label: "Not admitted", severity: "warn" },
  uninstalled: { label: "Not installed", severity: "warn" },
  pending: { label: "Setting up", severity: "info" },
  stale: { label: "Update pending", severity: "warn" },
  cleanup: { label: "Cleanup pending", severity: "warn" }
};
function ml(l, v) {
  return !l.parked && (l.bootstrapping || l.last_seq < v);
}
function ld(l, v) {
  return !l.active || !l.installed || l.problem || l.lifecycle.state === "failed" || l.lifecycle.state === "stale" ? !1 : l.lifecycle.state === "pending" || Object.values(l.projections).some((i) => ml(i, v));
}
function ad(l, v) {
  const i = l.lifecycle.error?.code === "plugin_cleanup_unavailable", n = i ? l.lifecycle.error : l.problem ?? l.lifecycle.error, o = Object.entries(l.projections), p = o.find(([, d]) => d.parked) ?? o.find(([, d]) => d.error) ?? o.find(([, d]) => ml(d, v));
  let m;
  return i ? m = "cleanup" : l.problem?.code === "plugin_not_admitted" ? m = "notAdmitted" : l.active && !l.installed ? m = "uninstalled" : n?.code === "plugin_config_invalid" ? m = "config" : n?.code === "plugin_projection_history_pruned" ? m = "reset" : n || l.lifecycle.state === "failed" ? m = "failed" : l.active && l.lifecycle.state === "stale" ? m = "stale" : l.active && p?.[1].parked ? m = "paused" : l.active && p?.[1].error ? m = "degraded" : l.active && p ? m = "catchingUp" : l.active && l.lifecycle.state === "pending" && (m = "pending"), m ? { kind: m, ...td[m], error: n, projection: p } : void 0;
}
function sd(l) {
  return (l.problem ?? l.lifecycle.error)?.code === "plugin_interface_version_unsupported";
}
function id({
  catalogId: l,
  shouldPoll: v,
  schema: i,
  options: n,
  busy: o,
  stale: p,
  editable: m,
  saved: d,
  clearError: h,
  reportError: B
}) {
  const E = Je(), G = Je();
  be(l, G.begin), Ke(() => {
    E.begin(), G.begin();
  });
  async function J(j = !1) {
    const S = l(), O = i.value, F = E.begin();
    try {
      const [Q, I] = await Promise.all([ye.schema(S), j ? ye.schemaOptions(S) : void 0]);
      return !O || !E.current(F) || S !== l() || i.value !== O ? !1 : (O.plugins = Q.plugins, O.as_of = Q.as_of, I && (n.value = I), !0);
    } catch (Q) {
      return j && E.current(F) && S === l() && B(Q, "Could not check plugin status."), !1;
    }
  }
  async function M(j) {
    const S = l(), O = i.value?.plugins.find((Q) => Q.plugin === j && Q.active && Q.installed);
    if (!O?.config || o.value || p.value || !m.value || !await tt.confirm({
      header: "Reset background updates?",
      message: "Background updates will start from a new catalog event. Current product data will be rebuilt into the plugin’s index. Earlier events will be skipped.",
      acceptLabel: "Reset background updates",
      rejectLabel: "Cancel"
    }) || l() !== S || o.value) return;
    const F = G.begin();
    E.begin(), o.value = !0, h(), d.value = "";
    try {
      await ye.configurePlugin(S, j, et(O.config), !0), G.current(F) && await J(!0) && G.current(F) && (d.value = "Background update reset requested.");
    } catch (Q) {
      G.current(F) && B(Q, "Could not reset background updates.");
    } finally {
      G.current(F) && (o.value = !1);
    }
  }
  async function $(j, S) {
    const O = l();
    if (!(o.value || p.value || !m.value)) {
      o.value = !0, h(), d.value = "";
      try {
        await ye.resumePluginProjection(O, j, S), l() === O && await J(!0) && (d.value = "Background update resumed.");
      } catch (F) {
        l() === O && B(F, "Could not resume the background update.");
      } finally {
        l() === O && (o.value = !1);
      }
    }
  }
  async function V(j) {
    const S = l();
    if (!(o.value || p.value || !m.value) && !(!await tt.confirm({
      header: "Clear catalog app binding?",
      message: "The catalog will use the default app after this setting is saved.",
      acceptLabel: "Clear binding",
      rejectLabel: "Cancel"
    }) || l() !== S || o.value || !m.value || !i.value?.plugins.some((O) => O.references?.shell_bindings.includes(j)))) {
      o.value = !0, h(), d.value = "";
      try {
        if (await ye.updateCatalogApp(S, ""), l() !== S) return;
        await J(!0) && (d.value = "Catalog app binding cleared.");
      } catch (O) {
        l() === S && B(O, "Could not clear the catalog app binding.");
      } finally {
        l() === S && (o.value = !1);
      }
    }
  }
  const c = z(() => v() && !o.value && i.value?.plugins.some((j) => ld(j, i.value.as_of)) === !0);
  return be(c, (j, S, O) => {
    if (!j) return;
    let F, Q = !0;
    const I = () => {
      F = setTimeout(async () => {
        await J() && Q && c.value && I();
      }, 2e3);
    };
    I(), O(() => {
      Q = !1, clearTimeout(F);
    });
  }), { refreshPluginStatus: J, resetPlugin: M, resumePluginProjection: $, clearShellBinding: V };
}
const nd = { class: "pim-stack pim-plugins" }, od = {
  key: 0,
  class: "muted small",
  role: "status"
}, dd = {
  key: 1,
  class: "muted"
}, rd = { key: 0 }, ud = { key: 1 }, cd = { key: 2 }, pd = { class: "pim-stack pim-plugin-recovery" }, md = { key: 0 }, vd = { key: 1 }, fd = {
  key: 2,
  class: "small"
}, bd = { class: "row pim-plugin-action" }, gd = {
  key: 0,
  class: "small"
}, yd = {
  key: 1,
  class: "row pim-plugin-action"
}, hd = { key: 0 }, kd = { key: 1 }, _d = { key: 2 }, wd = { key: 3 }, $d = { class: "small" }, Cd = { class: "row pim-plugin-action" }, xd = { key: 0 }, Vd = { key: 1 }, jd = { class: "row pim-plugin-action" }, Od = {
  key: 4,
  class: "muted small"
}, Ud = {
  key: 6,
  class: "muted small"
}, Sd = { class: "pim-stack" }, Ad = { key: 0 }, Rd = { key: 1 }, Pd = { key: 2 }, Td = { key: 3 }, Id = { key: 4 }, qd = { key: 0 }, Nd = { key: 5 }, Dd = { key: 6 }, Fd = {
  key: 0,
  class: "pim-ia-dialog"
}, zd = { class: "pim-ia-dialog-head" }, Bd = { key: 1 }, Md = { key: 2 }, Ld = { class: "row pim-ia-dialog-actions" }, Ed = { class: "row wrap muted small" }, Wd = /* @__PURE__ */ pe({
  __name: "BuilderPlugins",
  props: {
    draft: {},
    schema: {},
    options: {},
    pluginConfigs: { default: () => ({}) },
    refusal: {},
    stale: { type: Boolean }
  },
  emits: ["remove", "reset", "resume", "refresh", "review", "clearShellBinding", "clearRefusal", "invalid-draft"],
  setup(l, { expose: v, emit: i }) {
    const n = l, o = i, p = /* @__PURE__ */ new Map([
      ["eq", "Equals"],
      ["in", "Is one of"],
      ["gt", "Greater than"],
      ["gte", "At least"],
      ["lt", "Less than"],
      ["lte", "At most"]
    ]), m = H({}), d = /* @__PURE__ */ new Map(), h = H(/* @__PURE__ */ new Set()), B = H(/* @__PURE__ */ new Set());
    be(() => B.value.size > 0, (r) => o("invalid-draft", r));
    function E(r, g, _) {
      g ? h.value.delete(r) : h.value.add(r), _ ? B.value.add(r) : B.value.delete(r);
    }
    function G() {
      const r = O.value.find(({ plugin: g, chosen: _ }) => _ && h.value.has(g.plugin) && (B.value.has(g.plugin) || Object.hasOwn(n.pluginConfigs, g.plugin) || !g.active || n.refusal?.plugin === g.plugin));
      return r ? (m.value[r.plugin.plugin] = !0, qe(() => d.get(r.plugin.plugin)?.reportValidity()), !1) : !0;
    }
    v({ reportValidity: G }), be(() => n.refusal, (r) => {
      r && (m.value[r.plugin] = !0);
    }, { immediate: !0 });
    const J = H(), M = z(() => O.value.find((r) => r.plugin.plugin === J.value)), $ = z(() => M.value?.plugin), V = z(() => n.schema.access.admin), c = z(() => n.draft.plugins ?? []), j = z(() => new Map(n.schema.plugins.map((r) => [r.plugin, r]))), S = z(() => {
      const r = /* @__PURE__ */ new Map();
      for (const [g, _] of Object.entries(n.schema.attributes)) {
        if (!_.plugin) continue;
        const q = r.get(_.plugin) ?? [];
        q.push(W(g)), r.set(_.plugin, q);
      }
      return r;
    }), O = z(() => n.options.plugins.map((r) => {
      const g = j.value.get(r.plugin) ?? r, _ = ad(g, n.schema.as_of), q = c.value.some((le) => le.use === g.plugin), L = n.refusal?.plugin === g.plugin ? n.refusal : void 0;
      return {
        option: r,
        plugin: g,
        status: _,
        chosen: q,
        refusal: L,
        title: ce(g.title ?? r.title, g.installed ? "Plugin" : "Unavailable plugin"),
        label: L || B.value.has(g.plugin) ? "Needs configuration" : !g.active && _?.kind === "failed" ? "Unavailable" : _?.label ?? (q ? g.active ? "Enabled" : "Turns on when applied" : g.active ? "Turns off when applied" : "Available"),
        severity: L || B.value.has(g.plugin) ? "warn" : _?.severity ?? (q === g.active ? q ? "success" : "secondary" : "info"),
        configurable: q && g.installed && _?.kind !== "failed" && _?.kind !== "notAdmitted" && (Object.keys(r.config_schema.properties ?? {}).length > 0 || _?.kind === "config"),
        needs: r.requires.map(I),
        usedBy: n.options.plugins.filter((le) => le.requires.includes(g.plugin) && c.value.some((fe) => fe.use === le.plugin)).map((le) => I(le.plugin)),
        open: m.value[g.plugin] ?? (q && (!g.active || !!n.pluginConfigs[g.plugin]) || !!(g.active && _ && _.kind !== "pending"))
      };
    })), F = z(() => ed(O.value, (r) => r.option.category, (r) => r.plugin.active)), Q = jt(It, void 0);
    be(() => Q?.selected.value, (r, g) => {
      for (const [_, q] of [[g, !1], [r, !0]])
        _?.startsWith("plugins/") && (m.value[_.slice(8)] = q);
    }, { immediate: !0 });
    function I(r) {
      return ce(n.options.plugins.find((g) => g.plugin === r)?.title, "Another plugin");
    }
    function ne(r, g) {
      m.value[r] = g, Q?.choose("plugins", r, g);
    }
    function Ce(r, g) {
      const _ = g.map((q) => p.get(q)).filter(Boolean);
      return [W(r), _.join(", ")].filter(Boolean).join(" · ");
    }
    function ve(r, g) {
      g && !c.value.some((_) => _.use === r) && ((n.draft.plugins ??= []).push({ use: r }), m.value[r] = !0), g || (m.value[r] = !1, n.draft.plugins = c.value.filter((_) => _.use !== r), delete n.pluginConfigs[r], n.refusal?.plugin === r && o("clearRefusal"), j.value.get(r)?.active && o("remove", "plugins", r));
    }
    function ke(r, g) {
      m.value[r] = !0;
      const _ = n.pluginConfigs[r] ?? j.value.get(r)?.config ?? {};
      n.pluginConfigs[r] = g, n.refusal?.plugin === r && JSON.stringify(_[n.refusal.field]) !== JSON.stringify(g[n.refusal.field]) && o("clearRefusal");
    }
    const ie = z(() => n.draft.scopes ?? []);
    function K(r) {
      return ie.value.includes(r.id);
    }
    function P(r, g) {
      g && !K(r) && (n.draft.scopes ??= []).push(r.id), !g && K(r) && (ie.value.splice(ie.value.indexOf(r.id), 1), n.schema.declaration.scopes?.includes(r.id) && o("remove", "scopes", r.id));
    }
    const f = z(() => {
      const r = $.value;
      if (!r) return [];
      const g = r.references;
      return [
        { label: "Fields", items: (g?.fields ?? Object.entries(n.schema.attributes).filter(([, q]) => q.plugin === r.plugin).map(([q]) => q)).map((q) => ({ id: q, title: ce(W(q), "Field") })) },
        { label: "Product filter sets", items: (g?.scopes ?? []).map((q) => ({
          id: q,
          title: ce(n.options.scopes.find((L) => L.id === q)?.title, "Unavailable filter set")
        })) },
        { label: "Catalog app binding", items: (g?.shell_bindings ?? []).map((q) => ({ id: q, title: "Catalog app" })) },
        { label: "Readiness checks", items: (g?.checks ?? []).map((q) => ({ id: q, title: "Readiness check" })) },
        { label: "Dependent plugins", items: (g?.plugins ?? []).map((q) => ({
          id: q,
          title: ce(j.value.get(q)?.title, "Dependent plugin")
        })) }
      ].filter((q) => q.items.length);
    });
    function k(r) {
      for (const g of r.references?.scopes ?? [])
        ie.value.includes(g) && (n.draft.scopes = ie.value.filter((_) => _ !== g), o("remove", "scopes", g));
      J.value = void 0, ve(r.plugin, !1), o("review");
    }
    return (r, g) => (e(), s("div", nd, [
      V.value && O.value.some((_) => _.chosen !== _.plugin.active || Object.hasOwn(l.pluginConfigs, _.plugin.plugin)) ? (e(), s("p", od, "Plugin changes take effect after you review and apply them.")) : u("", !0),
      O.value.length === 0 ? (e(), s("p", dd, "No plugin is installed.")) : u("", !0),
      (e(!0), s(Z, null, se(F.value, (_) => (e(), R(el, {
        key: _.title,
        title: _.title || void 0,
        count: _.title ? _.rows.length : void 0
      }, {
        default: x(() => [
          (e(!0), s(Z, null, se(_.rows, ({ option: q, plugin: L, status: le, chosen: fe, title: Ue, label: Le, severity: Te, refusal: Ge, configurable: D, needs: T, usedBy: N, open: U }) => (e(), R(tl, {
            key: L.plugin,
            "data-plugin": L.plugin,
            title: Ue,
            description: q.description && a(ce)(q.description, "") || void 0,
            "expand-label": D ? "Configure" : "Details",
            "keep-mounted": B.value.has(L.plugin),
            open: U,
            "onUpdate:open": (ee) => ne(L.plugin, ee)
          }, $e({
            status: x(() => [
              w(a(_e), {
                class: "kx-tag-sm pim-plugin-state",
                severity: Te,
                value: Le
              }, null, 8, ["severity", "value"])
            ]),
            default: x(() => [
              t("div", pd, [
                le?.kind === "failed" ? (e(), R(a(Ve), {
                  key: 0,
                  severity: "warn",
                  role: "alert"
                }, {
                  default: x(() => [
                    a(sd)(L) ? (e(), s("p", md, "This package uses a plugin interface this deployment cannot run. Restore a compatible package to use this plugin.")) : (e(), s("p", vd, "The catalog could not set up this plugin. Check the status after resolving the setup problem.")),
                    L.active && le.projection?.[1].parked ? (e(), s("p", fd, "Background update: Paused")) : u("", !0),
                    t("div", bd, [
                      V.value && L.references ? (e(), R(a(Y), {
                        key: 0,
                        label: "Review references",
                        severity: "secondary",
                        outlined: "",
                        size: "small",
                        onClick: (ee) => J.value = L.plugin
                      }, null, 8, ["onClick"])) : (e(), R(a(Y), {
                        key: 1,
                        label: "Check status",
                        severity: "secondary",
                        outlined: "",
                        size: "small",
                        onClick: g[0] || (g[0] = (ee) => o("refresh"))
                      }))
                    ])
                  ]),
                  _: 2
                }, 1024)) : le?.kind === "reset" ? (e(), R(a(Ve), {
                  key: 1,
                  severity: "warn"
                }, {
                  default: x(() => [
                    g[6] || (g[6] = t("p", null, "The event history this background update needs was removed.", -1)),
                    le.error?.max_pruned_seq !== void 0 ? (e(), s("p", gd, "Earliest retained position " + y(le.error.max_pruned_seq + 1) + ".", 1)) : u("", !0),
                    V.value ? (e(), s("div", yd, [
                      w(a(Y), {
                        label: "Reset background updates",
                        severity: "secondary",
                        outlined: "",
                        size: "small",
                        disabled: l.stale,
                        onClick: (ee) => o("reset", L.plugin)
                      }, null, 8, ["disabled", "onClick"])
                    ])) : u("", !0)
                  ]),
                  _: 2
                }, 1024)) : le?.projection && (le.kind === "paused" || le.kind === "degraded" || le.kind === "catchingUp") ? (e(), R(a(Ve), {
                  key: 2,
                  severity: le.kind === "catchingUp" ? "info" : "warn"
                }, {
                  default: x(() => [
                    le.projection[1].status === "paused" ? (e(), s("p", hd, "This update was paused.")) : le.kind === "paused" ? (e(), s("p", kd, "The background worker stopped.")) : le.kind === "degraded" ? (e(), s("p", _d, "The background worker reported an error.")) : (e(), s("p", wd, "This update is processing catalog changes.")),
                    t("p", $d, "Last applied position " + y(le.projection[1].last_seq) + ".", 1),
                    t("div", Cd, [
                      V.value && le.projection[1].status === "paused" ? (e(), R(a(Y), {
                        key: 0,
                        label: "Resume background update",
                        severity: "secondary",
                        outlined: "",
                        size: "small",
                        disabled: l.stale,
                        onClick: (ee) => o("resume", L.plugin, le.projection[0])
                      }, null, 8, ["disabled", "onClick"])) : le.kind === "paused" && V.value ? (e(), R(a(Y), {
                        key: 1,
                        label: "Reset background updates",
                        severity: "secondary",
                        outlined: "",
                        size: "small",
                        disabled: l.stale,
                        onClick: (ee) => o("reset", L.plugin)
                      }, null, 8, ["disabled", "onClick"])) : (e(), R(a(Y), {
                        key: 2,
                        label: "Check status",
                        severity: "secondary",
                        outlined: "",
                        size: "small",
                        onClick: g[1] || (g[1] = (ee) => o("refresh"))
                      }))
                    ])
                  ]),
                  _: 2
                }, 1032, ["severity"])) : le?.kind === "notAdmitted" || le?.kind === "uninstalled" ? (e(), R(a(Ve), {
                  key: 3,
                  severity: "warn"
                }, {
                  default: x(() => [
                    le.kind === "notAdmitted" ? (e(), s("p", xd, "This deployment has not admitted this plugin.")) : (e(), s("p", Vd, "The package was removed while it was still enabled for this catalog.")),
                    t("div", jd, [
                      w(a(Y), {
                        label: "Review references",
                        severity: "secondary",
                        outlined: "",
                        size: "small",
                        onClick: (ee) => J.value = L.plugin
                      }, null, 8, ["onClick"])
                    ])
                  ]),
                  _: 2
                }, 1024)) : u("", !0),
                S.value.get(L.plugin)?.length ? (e(), s("p", Od, " Adds fields for " + y(S.value.get(L.plugin)?.join(", ")) + ". ", 1)) : u("", !0),
                D ? (e(), R(qt, {
                  key: 5,
                  ref_for: !0,
                  ref: (ee) => {
                    ee ? a(d).set(L.plugin, ee) : a(d).delete(L.plugin);
                  },
                  disabled: !V.value,
                  schema: q.config_schema,
                  "model-value": l.pluginConfigs[L.plugin] ?? L.config ?? {},
                  problem: le?.kind === "config" && !Object.hasOwn(l.pluginConfigs, L.plugin) ? le.error : void 0,
                  "plugin-id": le?.kind === "config" ? L.plugin : void 0,
                  refusal: Ge,
                  onValidity: (ee, te) => E(L.plugin, ee, te),
                  "onUpdate:modelValue": (ee) => ke(L.plugin, ee)
                }, null, 8, ["disabled", "schema", "model-value", "problem", "plugin-id", "refusal", "onValidity", "onUpdate:modelValue"])) : !le || le.kind === "pending" ? (e(), s("p", Ud, y(fe ? "This plugin has no settings for this catalog." : "Turn the plugin on to use it in this catalog."), 1)) : u("", !0),
                w(ze, {
                  class: "small pim-ia-disclosure pim-error-code",
                  label: "Technical details"
                }, {
                  default: x(() => [
                    t("dl", Sd, [
                      t("div", null, [
                        g[7] || (g[7] = t("dt", null, "Plugin ID", -1)),
                        t("dd", null, [
                          t("code", null, y(L.plugin), 1)
                        ])
                      ]),
                      (L.interface_version ?? q.interface_version) != null ? (e(), s("div", Ad, [
                        g[8] || (g[8] = t("dt", null, "Interface version", -1)),
                        t("dd", null, y(L.interface_version ?? q.interface_version), 1)
                      ])) : u("", !0),
                      le?.error?.message ? (e(), s("div", Rd, [
                        g[9] || (g[9] = t("dt", null, "Error", -1)),
                        t("dd", null, y(le.error.message), 1)
                      ])) : u("", !0),
                      le?.error?.code ? (e(), s("div", Pd, [
                        g[10] || (g[10] = t("dt", null, "Error code", -1)),
                        t("dd", null, [
                          t("code", null, y(le.error.code), 1)
                        ])
                      ])) : u("", !0),
                      le?.error?.projection ? (e(), s("div", Td, [
                        g[11] || (g[11] = t("dt", null, "Background update", -1)),
                        t("dd", null, [
                          t("code", null, y(le.error.projection), 1)
                        ])
                      ])) : u("", !0),
                      le?.projection && (le.kind === "paused" || le.kind === "degraded" || le.kind === "catchingUp") ? (e(), s("div", Id, [
                        g[12] || (g[12] = t("dt", null, "Background update", -1)),
                        t("dd", null, [
                          t("code", null, y(le.projection[0]), 1),
                          le.projection[1].error ? (e(), s("span", qd, " · " + y(le.projection[1].error), 1)) : u("", !0)
                        ])
                      ])) : u("", !0),
                      L.installed ? (e(), s("div", Nd, [...g[13] || (g[13] = [
                        t("dt", null, "Configuration tool", -1),
                        t("dd", null, [
                          t("code", null, "PIMConfigurePlugin")
                        ], -1)
                      ])])) : u("", !0),
                      L.tools.length ? (e(), s("div", Dd, [
                        g[14] || (g[14] = t("dt", null, "Plugin tools", -1)),
                        t("dd", null, [
                          t("ul", null, [
                            (e(!0), s(Z, null, se(L.tools, (ee) => (e(), s("li", { key: ee }, [
                              t("code", null, y(ee), 1)
                            ]))), 128))
                          ])
                        ])
                      ])) : u("", !0)
                    ])
                  ]),
                  _: 2
                }, 1024)
              ])
            ]),
            _: 2
          }, [
            T.length || N.length ? {
              name: "meta",
              fn: x(() => [
                T.length ? (e(), s("span", rd, "Needs " + y(a(ll)(T)), 1)) : u("", !0),
                T.length && N.length ? (e(), s("span", ud, " · ")) : u("", !0),
                N.length ? (e(), s("span", cd, "Used by " + y(a(ll)(N)), 1)) : u("", !0)
              ]),
              key: "0"
            } : void 0,
            V.value && L.installed && (!le || le.kind === "pending") ? {
              name: "actions",
              fn: x(() => [
                w(a(dt), {
                  "aria-label": "Enable " + Ue,
                  "model-value": fe,
                  "onUpdate:modelValue": (ee) => ve(L.plugin, ee)
                }, null, 8, ["aria-label", "model-value", "onUpdate:modelValue"])
              ]),
              key: "1"
            } : void 0
          ]), 1032, ["data-plugin", "title", "description", "expand-label", "keep-mounted", "open", "onUpdate:open"]))), 128))
        ]),
        _: 2
      }, 1032, ["title", "count"]))), 128)),
      w(yt, {
        visible: !!$.value,
        label: "Plugin references",
        onClose: g[5] || (g[5] = (_) => J.value = void 0)
      }, {
        default: x(() => [
          M.value && $.value ? (e(), s("section", Fd, [
            t("header", zd, [
              t("div", null, [
                g[15] || (g[15] = t("h2", null, "Plugin references", -1)),
                t("p", null, y(M.value.title), 1)
              ])
            ]),
            f.value.length ? (e(), s(Z, { key: 0 }, [
              g[16] || (g[16] = t("p", null, "Replace or remove these references before deactivating the plugin. You can also restore the package to keep using them.", -1)),
              (e(!0), s(Z, null, se(f.value, (_) => (e(), s("div", {
                key: _.label
              }, [
                t("h3", null, y(_.label), 1),
                t("ul", null, [
                  (e(!0), s(Z, null, se(_.items, (q) => (e(), s("li", {
                    key: q.id
                  }, y(q.title), 1))), 128))
                ])
              ]))), 128))
            ], 64)) : (e(), s("p", Bd, "Use the catalog review to see what deactivating this plugin would change.")),
            $.value.references?.scopes.length && !$.value.references?.shell_bindings.length ? (e(), s("p", Md, "Reviewing removal also includes these product filter sets.")) : u("", !0),
            w(ze, {
              class: "small pim-error-code pim-ia-disclosure",
              label: "Technical details"
            }, {
              default: x(() => [
                t("p", null, [
                  g[17] || (g[17] = X("Plugin ", -1)),
                  t("code", null, y($.value.plugin), 1)
                ]),
                (e(!0), s(Z, null, se(f.value, (_) => (e(), s("div", {
                  key: _.label
                }, [
                  t("p", null, y(_.label), 1),
                  t("ul", null, [
                    (e(!0), s(Z, null, se(_.items, (q) => (e(), s("li", {
                      key: q.id
                    }, [
                      t("code", null, y(q.id), 1)
                    ]))), 128))
                  ])
                ]))), 128))
              ]),
              _: 1
            }),
            t("div", Ld, [
              V.value && $.value.references?.shell_bindings.length ? (e(), R(a(Y), {
                key: 0,
                label: "Clear catalog app binding",
                severity: "secondary",
                outlined: "",
                disabled: l.stale,
                onClick: g[2] || (g[2] = (_) => o("clearShellBinding", $.value.references.shell_bindings[0]))
              }, null, 8, ["disabled"])) : V.value ? (e(), R(a(Y), {
                key: 1,
                label: "Review removal",
                disabled: l.stale,
                onClick: g[3] || (g[3] = (_) => k($.value))
              }, null, 8, ["disabled"])) : u("", !0),
              w(a(Y), {
                label: "Close",
                severity: "secondary",
                outlined: "",
                onClick: g[4] || (g[4] = (_) => J.value = void 0)
              })
            ])
          ])) : u("", !0)
        ]),
        _: 1
      }, 8, ["visible"]),
      l.options.scopes.length ? (e(), R(el, {
        key: 2,
        title: "Product filters",
        count: l.options.scopes.length
      }, {
        default: x(() => [
          (e(!0), s(Z, null, se(l.options.scopes, (_) => (e(), R(tl, {
            key: _.id,
            title: a(ce)(_.title, "Filter set"),
            description: "Adds ways to filter products in this catalog.",
            "expand-label": "Details",
            open: !!m.value["scope:" + _.id],
            "onUpdate:open": (q) => ne("scope:" + _.id, q)
          }, $e({
            status: x(() => [
              w(a(_e), {
                class: "kx-tag-sm pim-plugin-state",
                severity: K(_) ? "success" : "secondary",
                value: K(_) ? "In use" : "Available"
              }, null, 8, ["severity", "value"])
            ]),
            default: x(() => [
              t("div", Ed, [
                g[18] || (g[18] = t("span", null, "Filters", -1)),
                (e(!0), s(Z, null, se(_.filters, (q, L) => (e(), R(a(_e), {
                  key: L,
                  class: "kx-tag-sm small",
                  severity: "secondary",
                  value: Ce(L, q.ops)
                }, null, 8, ["value"]))), 128)),
                t("span", null, y(a(W)(_.access)) + " access required", 1)
              ]),
              w(ze, {
                class: "small pim-ia-disclosure",
                label: "Technical details"
              }, {
                default: x(() => [
                  t("p", null, [
                    g[19] || (g[19] = X("Filter set ID ", -1)),
                    t("code", null, y(_.id), 1),
                    g[20] || (g[20] = X(". Product filter sets are ", -1)),
                    g[21] || (g[21] = t("code", null, "scopes", -1)),
                    g[22] || (g[22] = X(" in ", -1)),
                    g[23] || (g[23] = t("code", null, "PIMQuery", -1)),
                    g[24] || (g[24] = X("; use the ID in ", -1)),
                    g[25] || (g[25] = t("code", null, "scopes[].id", -1)),
                    g[26] || (g[26] = X(".", -1))
                  ])
                ]),
                _: 2
              }, 1024)
            ]),
            _: 2
          }, [
            V.value ? {
              name: "actions",
              fn: x(() => [
                w(a(dt), {
                  "aria-label": "Use " + a(ce)(_.title, "Filter set"),
                  "model-value": K(_),
                  "onUpdate:modelValue": (q) => P(_, q)
                }, null, 8, ["aria-label", "model-value", "onUpdate:modelValue"])
              ]),
              key: "0"
            } : void 0
          ]), 1032, ["title", "open", "onUpdate:open"]))), 128))
        ]),
        _: 1
      }, 8, ["count"])) : u("", !0)
    ]));
  }
});
async function Hd(l) {
  const v = await Hl(`/api/v1/pim-admin/catalogs/${encodeURIComponent(l)}/policy_defaults`, "policy defaults");
  if (v.audit !== "fields" && v.audit !== "off" || !["audit_days", "trash_days", "tombstone_days"].every((i) => typeof v[i] == "number" && Number.isSafeInteger(v[i])))
    throw new Error("Policy defaults are unavailable.");
  for (const [i, n] of Object.entries(vl)) {
    const o = v[i];
    if (typeof o != "number" || !Number.isSafeInteger(o) || o < n.min || o > n.max) throw new Error(`Policy ${i} is unavailable.`);
  }
  return v;
}
const vl = {
  proposal_days: {
    min: 1,
    max: 3650,
    title: "Proposal retention (days)",
    global: !1
  },
  completed_work_days: {
    min: 1,
    max: 3650,
    title: "Completed release work retention (days)",
    global: !1
  },
  abandoned_work_days: {
    min: 1,
    max: 3650,
    title: "Abandoned release work retention (days)",
    global: !1
  },
  import_days: {
    min: 1,
    max: 3650,
    title: "Completed import retention (days)",
    global: !1
  },
  pending_creation_days: {
    min: 1,
    max: 3650,
    title: "Unfinished catalog expiry (days)",
    global: !0
  },
  proposal_count: {
    min: 1,
    max: 1e3,
    title: "Proposal quota",
    global: !1
  },
  proposal_bytes: {
    min: 1024,
    max: 262144,
    title: "Proposal size (bytes)",
    global: !1
  },
  command_deadline_ms: {
    min: 100,
    max: 5e3,
    title: "Time limit per catalog change (ms)",
    global: !1
  },
  maintenance_rows: {
    min: 20,
    max: 500,
    title: "Records per cleanup pass",
    global: !0
  },
  maintenance_catalogs: {
    min: 1,
    max: 10,
    title: "Catalogs per cleanup pass",
    global: !0
  },
  rebuild_rows: {
    min: 1,
    max: 500,
    title: "Products per rebuild step",
    global: !1
  },
  job_batches: {
    min: 1,
    max: 20,
    title: "Product groups per work session",
    global: !1
  },
  import_rows: {
    min: 1,
    max: 200,
    title: "Products per import step",
    global: !1
  }
}, Jd = { class: "form" }, Kd = {
  key: 0,
  class: "muted small pim-policy-intro"
}, Gd = {
  key: 1,
  class: "muted small pim-policy-status",
  role: "status"
}, Yd = {
  key: 0,
  class: "pim-bsection-head"
}, Zd = { class: "pim-policy-copy" }, Qd = ["for"], Xd = ["id"], er = { key: 0 }, tr = {
  key: 0,
  class: "pim-policy-value"
}, lr = {
  key: 0,
  class: "muted small"
}, ar = /* @__PURE__ */ pe({
  __name: "BuilderPolicy",
  props: {
    draft: {},
    catalogId: {},
    defaults: {},
    disabled: { type: Boolean },
    defaultsOnly: { type: Boolean }
  },
  setup(l) {
    const v = l, i = H(), n = z(() => v.defaults ?? i.value), o = H(), p = H(!1);
    async function m() {
      if (!(v.defaults || v.disabled)) {
        o.value = void 0, p.value = !0;
        try {
          i.value = await Hd(v.catalogId ?? "");
        } catch (c) {
          o.value = Fe(c, "Could not read policy defaults.");
        } finally {
          p.value = !1;
        }
      }
    }
    ut(m);
    const d = z(() => v.draft.policy ?? {}), h = [
      { key: "audit", title: "Audit trail", hint: "Fields records each value change. Off records only lifecycle, schema and release history.", kind: "enum" },
      { key: "audit_days", title: "Audit retention (days)", hint: "0 uses the 365-day default. History always expires.", kind: "int", min: 0, max: 106751 },
      { key: "trash_days", title: "Trash window (days)", hint: "How long a deleted product stays restorable.", kind: "int", min: 1, max: 106751 },
      { key: "tombstone_days", title: "Deleted product notices (days)", hint: "How long feeds report a purged product as deleted.", kind: "int", min: 1, max: 106751 }
    ], B = {
      proposal_days: "How long proposals stay in this catalog before removal.",
      proposal_count: "Maximum number of stored proposals in this catalog.",
      completed_work_days: "How long finished release work stays in this catalog.",
      abandoned_work_days: "How long unfinished release work stays before removal.",
      import_days: "How long finished imports stay in this catalog.",
      pending_creation_days: "How long an unfinished catalog creation stays before removal.",
      proposal_bytes: "Maximum data size of one proposal in this catalog.",
      command_deadline_ms: "Maximum time one catalog change can run before it stops.",
      maintenance_rows: "Maximum records cleaned up in one maintenance pass.",
      maintenance_catalogs: "Maximum catalogs cleaned up in one maintenance pass.",
      rebuild_rows: "Maximum products updated together during a catalog rebuild.",
      job_batches: "Maximum groups of products processed in one background work session.",
      import_rows: "Maximum products read together from an import."
    };
    function E(c) {
      const j = vl[c];
      return { key: c, ...j, kind: "int", hint: B[c] };
    }
    h.push(...["completed_work_days", "abandoned_work_days", "import_days"].map(E));
    const G = ["proposal_days", "proposal_count"].map(E), J = ["command_deadline_ms", "rebuild_rows", "job_batches", "import_rows", "proposal_bytes", "maintenance_rows", "maintenance_catalogs", "pending_creation_days"].map(E), M = [
      { id: "retention", title: "Retention", keys: h },
      { id: "proposals", title: "Proposals", keys: G },
      { id: "advanced", title: "", keys: J }
    ], $ = z(() => [
      { value: "inherited", label: n.value ? `${n.value.audit === "fields" ? "Fields" : "Off"} (default)` : "Deployment default" },
      { value: "fields", label: "Fields" },
      { value: "off", label: "Off" }
    ]);
    function V(c, j) {
      const S = v.draft.policy ?? (v.draft.policy = {});
      S[c] = j == null || j === "" || j === "inherited" ? !1 : j;
    }
    return (c, j) => (e(), s("section", Jd, [
      l.defaultsOnly ? u("", !0) : (e(), s("p", Kd, "Empty fields inherit the deployment settings.")),
      p.value ? (e(), s("p", Gd, "Loading deployment defaults…")) : u("", !0),
      o.value ? (e(), R(ct, {
        key: 2,
        error: o.value
      }, {
        default: x(() => [
          w(a(Y), {
            severity: "secondary",
            outlined: "",
            size: "small",
            onClick: m
          }, {
            default: x(() => [...j[0] || (j[0] = [
              X("Retry", -1)
            ])]),
            _: 1
          })
        ]),
        _: 1
      }, 8, ["error"])) : u("", !0),
      (e(), s(Z, null, se(M, (S) => w(al(S.id === "advanced" ? ze : "section"), Ll({
        key: S.id,
        ref_for: !0
      }, S.id === "advanced" ? { label: "Advanced processing settings" } : { "aria-label": S.title }, {
        "data-policy-group": S.id,
        class: "pim-policy-group"
      }), {
        default: x(() => [
          S.title ? (e(), s("header", Yd, [
            t("h3", null, y(S.title), 1)
          ])) : u("", !0),
          (e(!0), s(Z, null, se(S.keys, (O) => (e(), s("div", {
            key: O.key,
            class: "pim-policy-row"
          }, [
            t("div", Zd, [
              t("label", {
                for: "pol-" + O.key
              }, y(O.title), 9, Qd),
              t("p", {
                id: "pol-help-" + O.key
              }, [
                X(y(O.hint), 1),
                O.global ? (e(), s("span", er, " Managed in deployment settings.")) : u("", !0)
              ], 8, Xd)
            ]),
            l.defaultsOnly ? (e(), s("p", tr, [
              X(y(n.value?.[O.key] === "fields" ? "Record field changes" : n.value?.[O.key] === "off" ? "Lifecycle and release history" : n.value?.[O.key] ?? "Unavailable") + " ", 1),
              d.value[O.key] !== void 0 && d.value[O.key] !== !1 ? (e(), s("span", lr, " · Catalog override applies")) : u("", !0)
            ])) : O.kind === "enum" ? (e(), R(a(xe), {
              key: 1,
              disabled: l.disabled,
              "input-id": "pol-" + O.key,
              "aria-describedby": "pol-help-" + O.key,
              class: "pim-policy-control",
              "model-value": typeof d.value[O.key] == "string" ? d.value[O.key] : "inherited",
              options: $.value,
              "option-label": "label",
              "option-value": "value",
              appendTo: "self",
              "onUpdate:modelValue": (F) => V(O.key, F)
            }, null, 8, ["disabled", "input-id", "aria-describedby", "model-value", "options", "onUpdate:modelValue"])) : (e(), R(a(Zl), {
              key: 2,
              disabled: l.disabled || O.global,
              "input-id": "pol-" + O.key,
              "aria-describedby": "pol-help-" + O.key,
              class: "pim-policy-control",
              "model-value": O.global ? Number(n.value?.[O.key] ?? 0) || null : typeof d.value[O.key] == "number" ? Number(d.value[O.key]) : null,
              min: O.min ?? (O.key === "audit_days" ? 0 : 1),
              max: O.max,
              step: 1,
              placeholder: n.value ? "Default: " + n.value[O.key] : "Deployment default",
              "onUpdate:modelValue": (F) => V(O.key, F)
            }, null, 8, ["disabled", "input-id", "aria-describedby", "model-value", "min", "max", "placeholder", "onUpdate:modelValue"]))
          ]))), 128))
        ]),
        _: 2
      }, 1040, ["data-policy-group"])), 64))
    ]));
  }
}), sr = { class: "form" }, ir = { class: "pim-aspect" }, nr = { class: "pim-aspect-head" }, or = {
  key: 0,
  class: "muted small"
}, dr = /* @__PURE__ */ pe({
  __name: "BuilderDeclaration",
  props: {
    draft: {},
    readonly: { type: Boolean }
  },
  emits: ["replace", "validity"],
  setup(l, { emit: v }) {
    const i = l, n = v, o = H(JSON.stringify(i.draft, null, 2)), p = H("");
    Ke(() => n("validity", !0)), be(() => i.draft, (d) => {
      o.value = JSON.stringify(d, null, 2), p.value = "";
    }, { deep: !0 });
    function m() {
      if (!i.readonly)
        try {
          const d = pa(o.value);
          p.value = "", n("validity", !0), n("replace", d);
        } catch (d) {
          n("validity", !1), p.value = "Invalid declaration: " + (d instanceof Error ? d.message : String(d));
        }
    }
    return (d, h) => (e(), s("section", sr, [
      t("div", ir, [
        t("header", nr, [
          h[1] || (h[1] = t("h3", null, "Declaration", -1)),
          l.readonly ? u("", !0) : (e(), s("span", or, "edits apply to the draft when the JSON parses"))
        ]),
        p.value ? (e(), R(a(Ve), {
          key: 0,
          severity: "error",
          role: "alert"
        }, {
          default: x(() => [
            X(y(p.value), 1)
          ]),
          _: 1
        })) : u("", !0),
        w(a(Ql), {
          modelValue: o.value,
          "onUpdate:modelValue": h[0] || (h[0] = (B) => o.value = B),
          readonly: l.readonly,
          "aria-label": "Catalog declaration",
          rows: "28",
          spellcheck: "false",
          onInput: m,
          onBlur: m,
          class: "mono pim-json-edit"
        }, null, 8, ["modelValue", "readonly"])
      ])
    ]));
  }
}), rr = { class: "pim-section-layout" }, ur = { class: "kx-main" }, cr = ["aria-label"], pr = { class: "pim-builder-main" }, mr = {
  key: 3,
  class: "kx-loading",
  role: "status"
}, vr = ["disabled", "inert"], fr = {
  key: 0,
  class: "form pim-card-body pad pim-ia-action"
}, br = {
  key: 0,
  class: "muted small"
}, gr = {
  key: 1,
  class: "muted small"
}, yr = { class: "pim-overview-grid" }, hr = { class: "kx-head-icon" }, kr = { class: "kx-card-id" }, _r = { class: "kx-card-name" }, wr = { class: "kx-card-meta" }, $r = { class: "kx-card-desc" }, Cr = { class: "pim-overview-actions" }, xr = { class: "pim-advanced-actions" }, Vr = { class: "pim-ia-action" }, jr = { class: "pim-ia-action" }, Or = {
  key: 2,
  class: "pim-ia-content"
}, Ur = { class: "pim-ia-dialog" }, Sr = { class: "pim-ia-dialog-head" }, Ar = {
  key: 0,
  class: "dialog-actions"
}, Rr = ["aria-labelledby"], Pr = { class: "pim-ia-dialog-head" }, Tr = ["id"], Ir = { class: "pim-ia-review-impact" }, qr = { key: 0 }, Nr = { key: 1 }, Dr = { key: 2 }, Fr = { key: 3 }, zr = { key: 4 }, Br = { key: 5 }, Mr = { key: 0 }, Lr = {
  key: 0,
  class: "pim-plan-list"
}, Er = { key: 1 }, Wr = {
  key: 1,
  class: "pim-plan-list"
}, Hr = {
  key: 2,
  class: "pim-ia-review-impact"
}, Jr = {
  key: 0,
  class: "row pim-review-confirm"
}, Kr = ["for"], Gr = { class: "dialog-actions pim-ia-dialog-actions" }, Yr = /* @__PURE__ */ pe({
  __name: "SchemaBuilder",
  props: {
    catalogId: {},
    embedded: { type: Boolean },
    title: {},
    catalog: {},
    backLabel: {},
    focusBack: { type: Boolean },
    route: {}
  },
  emits: ["applied", "back", "dirty-changed", "navigate"],
  setup(l, { emit: v }) {
    const i = l, n = v, o = {
      General: { question: "Catalog setup", items: [
        { label: "Overview", icon: "tabler:layout-dashboard" },
        { label: "History", icon: "tabler:history" }
      ] },
      Products: { question: "What does a product look like?", items: [
        { label: "Families", icon: "tabler:packages" },
        { label: "Fields", icon: "tabler:list-details" },
        { label: "Form layout", icon: "tabler:layout" }
      ] },
      Values: { question: "Which values can products use?", items: [
        { label: "Dimensions", icon: "tabler:dimensions" },
        { label: "Vocabularies", icon: "tabler:book" }
      ] },
      Channels: { question: "Where does product data come from and go?", items: [
        { label: "Channels", icon: "tabler:broadcast" },
        { label: "Sources", icon: "tabler:database-import" }
      ] },
      Access: { question: "Who can use this catalog?", items: [{ label: "Access", icon: "tabler:users" }] },
      Plugins: { question: "What can this catalog do?", items: [{ label: "Plugins", icon: "tabler:puzzle" }] }
    }, p = {
      Overview: "overview",
      History: "history",
      Families: "families",
      Fields: "fields",
      "Form layout": "form-layout",
      Dimensions: "dimensions",
      Vocabularies: "vocabularies",
      Channels: "channels",
      Sources: "sources",
      Access: "access",
      Plugins: "plugins"
    }, m = H(""), d = H("General"), h = H("Overview"), B = H(""), E = H(), G = z(() => E.value?.from === "Channels" ? "Families" : E.value ? "Fields" : void 0), J = H(), M = H(!1), $ = H(), V = H(""), c = Object.keys(o).map((C) => ({
      heading: C === "Channels" ? "Publishing and imports" : C,
      items: o[C].items.map((b) => ({ ...b, value: b.label, section: C }))
    })), j = [
      ...c.filter((C) => C.items.length > 1),
      { heading: "Manage catalog", items: c.filter((C) => C.items.length === 1).flatMap((C) => C.items) }
    ], S = j.flatMap((C) => C.items), O = z(() => _.value && q.value ? [
      { ...j[0], heading: i.title || "Catalog" },
      ...j.slice(1)
    ] : []), F = z(() => i.backLabel ? {
      value: "all-catalogs",
      label: i.embedded ? "All catalogs" : i.backLabel,
      icon: "tabler:table"
    } : void 0), Q = H();
    be(Q, (C) => {
      i.focusBack && C?.$el.querySelector(".kx-settings-rail-item")?.focus();
    }, { flush: "post", once: !0 });
    function I(C) {
      if (C === "all-catalogs") {
        n("back");
        return;
      }
      const b = S.find((A) => A.label === C);
      b && ve(b.section, b.label);
    }
    function ne(C, b, A = "") {
      const ae = h.value !== b;
      d.value = C, h.value = b, m.value = A ? p[b] + "/" + A : "", ae && (V.value = "", $.value && ($.value.scrollTop = 0));
    }
    function Ce(C, b, A = "") {
      ne(C, b, A), i.route !== void 0 && n("navigate", [p[b], ...A ? [encodeURIComponent(A)] : []].join("/"));
    }
    function ve(C, b = o[C].items[0].label) {
      (d.value !== C || h.value !== b) && (E.value = void 0, Ce(C, b));
    }
    function ke(C, b, A) {
      if (i.route === void 0 || p[h.value] !== C || !A && m.value !== C + "/" + b) return;
      const ae = _.value;
      (C === "families" ? ae?.families[b] : C === "fields" ? ae?.declaration.aspects?.some((re) => re.attributes?.some((ge) => re.namespace + "." + ge.id === b)) : C === "dimensions" ? ae?.dimensions.some((re) => re.name === b) : C === "vocabularies" ? ae?.vocabularies[b] : C === "channels" ? ae?.channels[b] : C === "sources" ? ae?.sources[b] : C === "plugins" && (q.value?.plugins.some((re) => re.plugin === b) || q.value?.scopes.some((re) => "scope:" + re.id === b))) && Ce(d.value, h.value, A ? b : "");
    }
    sl(It, { selected: m, choose: ke }), be(() => i.route, (C) => {
      if (C === void 0) return;
      const [b, A] = C.split("/"), ae = S.find((re) => p[re.label] === b);
      ae?.label !== G.value && (E.value = void 0);
      let de = "";
      try {
        A && (de = decodeURIComponent(A));
      } catch {
      }
      ae?.label === "Fields" && de && m.value !== "fields/" + de && (B.value = ""), ne(ae?.section ?? "General", ae?.label ?? "Overview", de);
    }, { immediate: !0 });
    function ie(C) {
      J.value = C, M.value = !0;
    }
    function K(C) {
      B.value = C, ve("Products", "Fields");
    }
    async function P(C, b, A = "") {
      Ce(C, b, A), await qe(), $.value?.focus({ preventScroll: !0 });
    }
    function f(C) {
      E.value = { from: "Channels", id: C };
      const b = Lt.value.find((ae) => ae.id === C)?.families, A = vt.value.filter((ae) => !b?.length || b.includes(ae.code));
      P("Products", "Families", A.length === 1 ? A[0].code : void 0);
    }
    function k(C) {
      B.value = "", E.value = { from: "Families", id: C }, P("Products", "Fields");
    }
    function r() {
      if (!E.value) return;
      const { from: C, id: b } = E.value;
      E.value = void 0, P(C === "Channels" ? "Channels" : "Products", C, b);
    }
    function g(C, b, A = b + "s") {
      return C + " " + (C === 1 ? b : A);
    }
    const _ = H(null), q = H(null), L = H({}), le = H({}), fe = H({}), Ue = H(), Le = H(), Te = H(!1), Ge = H(0), D = z(() => Object.fromEntries(Object.entries(fe.value).filter(([C]) => L.value.plugins?.some((b) => b.use === C) && !_.value?.plugins.some((b) => b.plugin === C && b.active)))), T = H(), N = H(!1), U = H(null), ee = H(!1), te = z(() => _.value?.access.admin === !0), ue = H(null), we = H(!1), Ye = H(!1), Nt = H(null), pt = Oe(), fl = {
      unchanged: "No changes",
      initial: "First schema",
      cosmetic: "Presentation only",
      additive: "New fields or options",
      semantic: "Affects product data",
      refused: "Changes blocked"
    }, bl = {
      "attribute order": "Change the order on product forms",
      added: "Add to this catalog",
      removed: "Remove from this catalog",
      adopted: "Enable these product filters",
      dropped: "Disable these product filters",
      chosen: "Enable this plugin",
      changed: "Update what this plugin adds",
      audit: "Change which updates are recorded",
      checks: "Change installed readiness checks",
      "check implementation revised": "Use the updated readiness check",
      requirements: "Change what products need before release",
      fallback: "Change where missing values come from",
      "catalog policy": "Change the catalog override",
      "variation axes": "Change which fields distinguish variants",
      cardinality: "Number of values",
      default: "Default value",
      scope: "Dimensions",
      form: "Value format",
      index: "How products can be filtered or sorted",
      type: "Field type",
      unique: "Unique values",
      width: "Change the width on product forms"
    }, Ze = H(null), Ne = H(!0), Ie = Je(), Dt = z(() => we.value && Se.value && (!$t.value.length || Ye.value) && !N.value && Ne.value && !!ue.value && ue.value.class !== "refused" && !!Ze.value?.matches(Ee.value, _.value?.schema_generation ?? -1, fe.value)), Ft = z(() => ue.value ? [...ue.value.refused, ...ue.value.changes.filter((C) => C.class !== "refused")] : []), it = Je(), kt = H(!1);
    let _t = 0;
    be([L, le, fe], () => {
      _t++, V.value = "", Ae();
    }, { deep: !0, flush: "sync" });
    async function Qe(C = !1, b = !1) {
      if (Se.value && !C) return;
      const A = it.begin(), ae = _t, de = i.catalogId, re = b ? Object.entries(fe.value).filter(([ge]) => _.value?.plugins.some((Re) => Re.plugin === ge && Re.active)) : [];
      kt.value = !0, T.value = void 0, Ue.value = void 0;
      try {
        const [ge, Re] = await Promise.all([ye.schema(de), ye.schemaOptions(de)]);
        if (!it.current(A) || ae !== _t || de !== i.catalogId) return !1;
        const De = V.value;
        return _.value = ge, q.value = Re, L.value = et(ge.declaration), le.value = {}, fe.value = Object.fromEntries(re.filter(([Rl]) => ge.plugins.some((Yt) => Yt.plugin === Rl && Yt.active))), Ae(), Ne.value = !0, N.value = !1, V.value = De, !0;
      } catch (ge) {
        return it.current(A) && (T.value = Fe(ge, "Could not load settings.")), !1;
      } finally {
        it.current(A) && (kt.value = !1);
      }
    }
    let wt = () => {
    };
    be(() => i.catalogId, (C) => {
      wt(), wt = ol(`component.${C}`, () => {
        !Se.value && !ee.value ? Qe() : h.value === "Plugins" && !ee.value && mt();
      });
    }, { immediate: !0 });
    const gl = ut(async () => {
      !Se.value && !ee.value ? await Qe() : h.value === "Plugins" && !ee.value && await mt();
    });
    Ke(() => {
      wt(), Ie.begin(), it.begin();
    });
    const { refreshPluginStatus: mt, resetPlugin: yl, resumePluginProjection: hl, clearShellBinding: kl } = id({
      catalogId: () => i.catalogId,
      shouldPoll: () => gl.value !== !1 && h.value === "Plugins",
      schema: _,
      options: q,
      busy: ee,
      stale: N,
      editable: te,
      saved: V,
      clearError: () => {
        T.value = void 0;
      },
      reportError: Ct
    });
    be(() => i.catalogId, () => {
      Ie.begin(), ee.value = !1, N.value = !1, _.value = null, q.value = null, xt(), Qe();
    });
    const _l = z(() => Object.values(Zt(L.value, le.value)).reduce((C, b) => C + (b?.length ?? 0), 0)), zt = z(() => !!_.value && (JSON.stringify(L.value) !== JSON.stringify(_.value.declaration) || _l.value > 0 || Object.keys(D.value).length > 0)), Se = z(() => Te.value || zt.value || Object.keys(fe.value).length > 0);
    be(Se, (C) => n("dirty-changed", C), { immediate: !0 });
    const vt = z(() => L.value.families?.filter((C) => C.code !== "generic") ?? []), Bt = z(() => L.value.aspects ?? []), Mt = z(() => Bt.value.reduce((C, b) => C + (b.attributes?.length ?? 0), 0)), wl = z(() => {
      const C = new Set(L.value.plugins?.map((b) => b.use));
      return Object.values(_.value?.attributes ?? {}).filter((b) => b.plugin && C.has(b.plugin)).length;
    }), $l = z(() => !Mt.value && !Bt.value.length && !vt.value.length), Lt = z(() => L.value.channels ?? []), Cl = z(() => L.value.sources ?? []), Et = z(() => _.value?.plugins.filter((C) => C.active) ?? []), Wt = z(() => i.catalog?.product_count ?? i.catalog?.item_count), xl = z(() => [
      {
        section: "Products",
        label: "Product setup",
        icon: "tabler:packages",
        summary: [
          ...typeof Wt.value == "number" ? [g(Wt.value, "product")] : [],
          g(vt.value.length, "family", "families"),
          g(Mt.value + wl.value, "field")
        ].join(" · "),
        detail: vt.value.map((C) => W(C.code)).join(", ") || "Create a family for products that share the same fields."
      },
      {
        section: "Values",
        label: "Allowed values",
        icon: "tabler:list-details",
        summary: [g(L.value.dimensions?.length ?? 0, "dimension"), g(L.value.vocabularies?.length ?? 0, "vocabulary", "vocabularies")].join(" · "),
        detail: L.value.dimensions?.map((C) => W(C.name)).join(", ") || "Add dimensions when values vary by language, region or another context."
      },
      {
        section: "Channels",
        label: "Publishing and imports",
        icon: "tabler:arrows-exchange",
        summary: [g(Lt.value.length, "channel"), g(Cl.value.length, "source")].join(" · "),
        detail: "Publish products to channels and control incoming updates through sources."
      },
      {
        section: "Plugins",
        label: "Catalog tools",
        icon: "tabler:puzzle",
        summary: g(Et.value.length, "plugin") + " enabled",
        detail: Et.value.map((C) => ce(C.title, "Catalog plugin")).join(", ") || "Open Plugins to see which tools you can enable."
      }
    ]), Vl = {
      Overview: o.General.question,
      History: "What changed in this catalog?",
      Families: "Choose what each family collects, how products vary, and what they need before release.",
      Fields: "Manage product fields and the groups that families share.",
      "Form layout": "In what order will editors see fields?",
      Dimensions: "Where can product values differ?",
      Vocabularies: "Which terms can product editors choose?",
      Channels: "Choose where each family can publish and what products need before release.",
      Sources: "Control who can send product updates and which fields each source can change.",
      Access: o.Access.question,
      Plugins: o.Plugins.question
    }, Ee = z(() => {
      const C = et(L.value), b = Zt(C, le.value);
      for (const [A, ae] of Object.entries(b)) {
        const de = C.remove ??= {};
        de[A] = [.../* @__PURE__ */ new Set([...de[A] ?? [], ...ae])];
      }
      return C;
    });
    function jl(C) {
      const [b, A] = C.split(" ", 2);
      if (b === "plugin" && A) return ce(q.value?.plugins.find((re) => re.plugin === A)?.title, "Plugin");
      if (b === "scope" && A) return ce(q.value?.scopes.find((re) => re.id === A)?.title, "Product filter set");
      if (A) return ce(W(A), W(b)) + (b === "aspect" ? " field group" : "");
      if (C.startsWith("kickside.")) return "Catalog setting";
      const [ae, de] = C.split(".", 2);
      return de ? `${ce(W(de), "Field")} (${ce(W(ae), "Field group")})` : ce(W(C), "Catalog setting");
    }
    function Ol(C) {
      return C.startsWith("renamed from ") ? "Rename from " + W(C.slice(13)) : C.startsWith("config.") ? "Change " + W(C.slice(7)) : C.endsWith(" owning level") ? "Move a field to another variant level" : bl[C] ?? W(C);
    }
    const $t = z(() => {
      const C = Ee.value.remove;
      return [
        ...C?.attributes?.length || C?.aspects?.length ? ["Removing fields deletes the values stored in those fields."] : [],
        ...C?.vocabularies?.length ? ["Removing a vocabulary deletes its saved terms."] : [],
        ...C?.channels?.length ? ["Removing a release destination withdraws products already published to it."] : []
      ];
    }), Ht = z(() => {
      const C = _.value?.declaration;
      return C ? [
        ...(L.value.channels ?? []).flatMap((b) => {
          const A = C.channels?.find((ae) => ae.id === b.id);
          return JSON.stringify(b) === JSON.stringify(A) ? [] : [{ subject: W(b.id), effect: A ? "Change which products can be released here and what they need first" : "Add a release destination" }];
        }),
        ...(Ee.value.remove?.channels ?? []).map((b) => ({ subject: W(b), effect: "Remove this release destination" })),
        ...(L.value.sources ?? []).flatMap((b) => {
          const A = C.sources?.find((ae) => ae.id === b.id);
          return JSON.stringify(b) === JSON.stringify(A) ? [] : [{ subject: W(b.id), effect: A ? "Update how this source can send product data" : "Let this source send product updates" }];
        }),
        ...(Ee.value.remove?.sources ?? []).map((b) => ({ subject: W(b), effect: "Stop accepting updates from this source" }))
      ] : [];
    }), Jt = z(() => {
      const C = Ze.value;
      if (!C) return [];
      const b = C.declaration.plugins?.filter((ae) => !_.value?.plugins.some((de) => de.plugin === ae.use && de.active)) ?? [];
      return [.../* @__PURE__ */ new Set([...b.map((ae) => ae.use), ...Object.keys(C.activeConfigs)])].flatMap((ae) => {
        const de = q.value?.plugins.find((Re) => Re.plugin === ae);
        if (!de || !Object.keys(de.config_schema.properties ?? {}).length) return [];
        const re = C.pluginConfigs[ae] ?? {}, ge = Object.entries(re).map(([Re, De]) => ht(de.config_schema, Re) + " · " + rt(De));
        if (ae in C.activeConfigs) {
          const Re = _.value?.plugins.find((De) => De.plugin === ae)?.config ?? {};
          for (const De of Object.keys(Re))
            De in re || ge.push(ht(de.config_schema, De) + " · Uses default");
        }
        return [{ id: ae, title: ce(de.title, "Plugin"), fields: ge.length ? ge : ["Uses defaults"] }];
      });
    });
    function Ct(C, b) {
      const A = Fe(C, b), ae = A.pluginConfig, de = q.value?.plugins.find((re) => re.installed && re.plugin === ae?.plugin);
      if (ae && de && L.value.plugins?.some((re) => re.use === ae.plugin)) {
        Ue.value = ae, ve("Plugins");
        return;
      }
      T.value = A, A.code === Jl && (N.value = !0, Ae());
    }
    async function Ul() {
      if (!(Se.value && !await tt.confirm({
        header: "Discard unsaved changes?",
        message: "Reloading will discard unsaved settings and plugin changes.",
        acceptLabel: "Discard and reload",
        rejectLabel: "Cancel"
      }))) {
        ee.value = !0, V.value = "";
        try {
          await Qe(!0);
        } finally {
          ee.value = !1;
        }
      }
    }
    async function Kt() {
      if (!_.value || !Se.value || !Ne.value || N.value || ee.value || (Te.value && d.value !== "Plugins" && (ve("Plugins"), await qe()), Le.value && !Le.value.reportValidity())) return;
      const C = Ie.begin(), b = {
        ...ra(Ee.value, _.value.schema_generation, fe.value),
        schemaChanges: zt.value,
        initialConfigs: et(D.value),
        activeConfigs: et(Object.fromEntries(Object.entries(fe.value).filter(([A]) => _.value?.plugins.some((ae) => ae.plugin === A && ae.active) && !Ee.value.remove?.plugins?.includes(A))))
      };
      ee.value = !0, T.value = void 0;
      try {
        const A = b.schemaChanges ? await ye.planSchema(i.catalogId, b.declaration, b.generation, b.initialConfigs) : { generation: b.generation, class: "configuration", changes: [], refused: [] };
        if (!Ie.current(C) || !b.matches(Ee.value, _.value.schema_generation, fe.value) || !Ne.value) return;
        Ze.value = b, Ye.value = !1, ue.value = A, we.value = !0, await qe(), Nt.value?.focus();
      } catch (A) {
        if (!Ie.current(C)) return;
        Ct(A, "Could not review the change."), Ae(), await qe(), U.value?.$el.focus();
      } finally {
        Ie.current(C) && (ee.value = !1);
      }
    }
    async function Sl() {
      if (!_.value || !Se.value || !Dt.value || !Ze.value) return;
      const C = i.catalogId, b = Ie.begin(), A = Ze.value, ae = () => C === i.catalogId && Ie.current(b);
      ee.value = !0, T.value = void 0, V.value = "";
      let de = !1;
      try {
        if (A.schemaChanges) {
          const re = await ye.applySchema(C, A.declaration, A.generation, A.initialConfigs);
          if (!ae()) return;
          const ge = await Qe(!0, !0);
          if (!ae() || (n("applied", re.generation), !ge)) return;
        }
        try {
          for (const [re, ge] of Object.entries(A.activeConfigs)) {
            if (await ye.configurePlugin(C, re, ge), !ae()) return;
            de = !0, delete fe.value[re];
          }
        } finally {
          de && ae() && await mt(!0);
        }
        if (!ae() || T.value) return;
        Ue.value = void 0, V.value = "Catalog changes applied.";
      } catch (re) {
        if (!ae()) return;
        Ae(), Ct(re, "Could not apply the change."), await qe(), U.value?.$el.focus();
      } finally {
        Ie.current(b) && (ee.value = !1);
      }
    }
    async function Al() {
      Se.value && !await tt.confirm({
        header: "Leave this catalog?",
        message: "Your unsaved catalog changes will be discarded.",
        acceptLabel: "Discard and open settings",
        rejectLabel: "Keep editing"
      }) || (xt(), M.value = !1, tt.navigate("/system/settings"));
    }
    function Ae() {
      we.value = !1, Ze.value = null;
    }
    function Gt() {
      M.value = !1, Ne.value = !0;
    }
    function xt() {
      E.value = void 0, fe.value = {}, Te.value = !1, Ge.value++, Ue.value = void 0, Ne.value = !0, _.value && (L.value = et(_.value.declaration)), le.value = {}, Ae(), V.value = "";
    }
    function Xe(C, b) {
      const A = le.value[C] ?? [];
      A.includes(b) || (le.value = { ...le.value, [C]: [...A, b] });
    }
    return (C, b) => (e(), s("section", {
      class: je(["pim-builder", { embedded: l.embedded }])
    }, [
      t("div", rr, [
        F.value || _.value && q.value ? (e(), R(aa, {
          key: 0,
          ref_key: "rail",
          ref: Q,
          label: "Catalog settings sections",
          value: h.value,
          groups: O.value,
          "leading-item": F.value,
          "onUpdate:value": I
        }, null, 8, ["value", "groups", "leading-item"])) : u("", !0),
        t("div", ur, [
          t("section", {
            ref_key: "content",
            ref: $,
            class: "kx-main-scroll",
            "aria-label": h.value,
            tabindex: "-1"
          }, [
            _.value && q.value ? (e(), R(ss, {
              key: 0,
              title: h.value,
              description: Vl[h.value]
            }, $e({ _: 2 }, [
              te.value && Se.value ? {
                name: "actions",
                fn: x(() => [
                  w(is, {
                    busy: ee.value,
                    "review-disabled": !Ne.value || N.value,
                    onDiscard: xt,
                    onReview: Kt
                  }, null, 8, ["busy", "review-disabled"])
                ]),
                key: "0"
              } : void 0
            ]), 1032, ["title", "description"])) : u("", !0),
            t("div", pr, [
              T.value ? (e(), R(ct, {
                key: 0,
                ref_key: "errorPanel",
                ref: U,
                error: T.value,
                tabindex: "-1"
              }, {
                default: x(() => [
                  N.value ? (e(), R(a(Y), {
                    key: 0,
                    type: "button",
                    severity: "secondary",
                    outlined: "",
                    size: "small",
                    disabled: ee.value,
                    onClick: Ul
                  }, {
                    default: x(() => [...b[15] || (b[15] = [
                      X("Reload settings", -1)
                    ])]),
                    _: 1
                  }, 8, ["disabled"])) : !_.value || !q.value ? (e(), R(a(Y), {
                    key: 1,
                    type: "button",
                    severity: "secondary",
                    outlined: "",
                    size: "small",
                    onClick: b[0] || (b[0] = (A) => Qe())
                  }, {
                    default: x(() => [...b[16] || (b[16] = [
                      X("Retry", -1)
                    ])]),
                    _: 1
                  })) : u("", !0)
                ]),
                _: 1
              }, 8, ["error"])) : u("", !0),
              V.value ? (e(), R(a(Ve), {
                key: 1,
                severity: "success",
                role: "status"
              }, {
                default: x(() => [
                  X(y(V.value), 1)
                ]),
                _: 1
              })) : u("", !0),
              _.value?.rebuilding && h.value === "Overview" ? (e(), R(a(Ve), {
                key: 2,
                severity: "info",
                role: "status"
              }, {
                default: x(() => [...b[17] || (b[17] = [
                  X("Updating product readiness", -1)
                ])]),
                _: 1
              })) : u("", !0),
              kt.value && (!_.value || !q.value) ? (e(), s("div", mr, "Loading catalog settings…")) : _.value && q.value ? (e(), s("fieldset", {
                key: 4,
                class: "pim-editor-surface",
                disabled: ee.value,
                inert: ee.value
              }, [
                te.value ? u("", !0) : (e(), R(a(Ve), {
                  key: 0,
                  severity: "info"
                }, {
                  default: x(() => [...b[18] || (b[18] = [
                    X("You can view this catalog’s settings.", -1)
                  ])]),
                  _: 1
                })),
                d.value !== "Plugins" ? (e(), s("div", {
                  key: h.value,
                  class: "pim-ia-content"
                }, [
                  E.value && h.value === G.value ? (e(), s("div", fr, [
                    t("div", null, [
                      E.value.from === "Channels" ? (e(), s("p", br, "Open the family that defines what products need before release, then add a release requirement.")) : (e(), s("p", gr, "Add a field with a single value and no dimensions, such as Integer. When you return, select its group under Field groups."))
                    ]),
                    w(a(Y), {
                      type: "button",
                      severity: "secondary",
                      outlined: "",
                      size: "small",
                      onClick: r
                    }, {
                      default: x(() => [
                        w(a(oe), {
                          icon: "tabler:arrow-left",
                          "aria-hidden": "true"
                        }),
                        X(" Back to " + y(a(W)(E.value.id)), 1)
                      ]),
                      _: 1
                    })
                  ])) : u("", !0),
                  d.value === "General" && h.value === "History" ? (e(), R(es, {
                    key: 1,
                    "catalog-id": l.catalogId,
                    "can-resolve-actors": te.value
                  }, null, 8, ["catalog-id", "can-resolve-actors"])) : d.value === "General" ? (e(), s(Z, { key: 2 }, [
                    t("div", yr, [
                      (e(!0), s(Z, null, se(xl.value, (A) => (e(), s("section", {
                        key: A.section,
                        class: "kx-card pim-overview-card"
                      }, [
                        t("span", hr, [
                          w(a(oe), {
                            icon: A.icon,
                            "aria-hidden": "true"
                          }, null, 8, ["icon"])
                        ]),
                        t("div", kr, [
                          t("h3", _r, y(A.label), 1),
                          t("p", wr, y(A.summary), 1)
                        ]),
                        t("p", $r, y(A.detail), 1),
                        t("div", Cr, [
                          w(a(Y), {
                            type: "button",
                            text: "",
                            class: "pim-overview-action",
                            onClick: (ae) => ve(A.section)
                          }, {
                            default: x(() => [
                              X(y(A.section === "Products" ? $l.value ? "Set up products" : "View families" : "View " + A.section.toLowerCase()) + " ", 1),
                              w(a(oe), {
                                icon: "tabler:arrow-right",
                                "aria-hidden": "true"
                              })
                            ]),
                            _: 2
                          }, 1032, ["onClick"]),
                          A.section === "Channels" ? (e(), R(a(Y), {
                            key: 0,
                            type: "button",
                            text: "",
                            class: "pim-overview-action",
                            onClick: b[1] || (b[1] = (ae) => ve("Channels", "Sources"))
                          }, {
                            default: x(() => [
                              b[19] || (b[19] = X(" Manage sources ", -1)),
                              w(a(oe), {
                                icon: "tabler:arrow-right",
                                "aria-hidden": "true"
                              })
                            ]),
                            _: 1
                          })) : u("", !0)
                        ])
                      ]))), 128))
                    ]),
                    w(ze, { label: "Advanced" }, {
                      default: x(() => [
                        t("div", xr, [
                          t("div", Vr, [
                            b[20] || (b[20] = t("div", null, [
                              t("h3", null, "Application defaults"),
                              t("p", null, "Review the audit, retention and processing settings this catalog inherits.")
                            ], -1)),
                            w(a(Y), {
                              label: "View defaults",
                              severity: "secondary",
                              outlined: "",
                              onClick: b[2] || (b[2] = (A) => ie("defaults"))
                            })
                          ]),
                          t("div", jr, [
                            b[21] || (b[21] = t("div", null, [
                              t("h3", null, "Technical schema"),
                              t("p", null, "Inspect the complete definition, including integration keys and settings used by installed extensions.")
                            ], -1)),
                            w(a(Y), {
                              label: "Open declaration",
                              severity: "secondary",
                              outlined: "",
                              onClick: b[3] || (b[3] = (A) => ie("declaration"))
                            })
                          ])
                        ])
                      ]),
                      _: 1
                    })
                  ], 64)) : d.value === "Products" ? (e(), s(Z, { key: 3 }, [
                    h.value === "Families" ? (e(), R(Zn, {
                      key: 0,
                      draft: L.value,
                      schema: _.value,
                      options: q.value,
                      onRemove: Xe,
                      onFields: K,
                      onVariantField: k
                    }, null, 8, ["draft", "schema", "options"])) : h.value === "Fields" ? (e(), R(zi, {
                      key: 1,
                      family: B.value,
                      "onUpdate:family": b[4] || (b[4] = (A) => B.value = A),
                      draft: L.value,
                      schema: _.value,
                      options: q.value,
                      onRemove: Xe,
                      onLayout: b[5] || (b[5] = (A) => ve("Products", "Form layout"))
                    }, null, 8, ["family", "draft", "schema", "options"])) : (e(), R(Pa, {
                      key: 2,
                      draft: L.value,
                      schema: _.value,
                      types: q.value.types,
                      onFamilies: b[6] || (b[6] = (A) => ve("Products", "Families"))
                    }, null, 8, ["draft", "schema", "types"]))
                  ], 64)) : d.value === "Values" ? (e(), s(Z, { key: 4 }, [
                    h.value === "Dimensions" ? (e(), R(Yi, {
                      key: 0,
                      draft: L.value,
                      schema: _.value,
                      onRemove: Xe
                    }, null, 8, ["draft", "schema"])) : (e(), R(gn, {
                      key: 1,
                      "catalog-id": l.catalogId,
                      draft: L.value,
                      schema: _.value,
                      onRemove: Xe
                    }, null, 8, ["catalog-id", "draft", "schema"]))
                  ], 64)) : d.value === "Channels" ? (e(), R(No, {
                    key: 5,
                    "catalog-id": l.catalogId,
                    draft: L.value,
                    schema: _.value,
                    view: h.value === "Sources" ? "sources" : "channels",
                    onRemove: Xe,
                    onRequirements: f
                  }, null, 8, ["catalog-id", "draft", "schema", "view"])) : d.value === "Access" ? (e(), R(da, {
                    key: 6,
                    "catalog-id": l.catalogId,
                    title: l.title || "Catalog",
                    access: _.value.access
                  }, null, 8, ["catalog-id", "title", "access"])) : u("", !0)
                ])) : u("", !0),
                d.value === "Plugins" || Te.value ? Rt((e(), s("div", Or, [
                  (e(), R(Wd, {
                    key: Ge.value,
                    ref_key: "pluginEditor",
                    ref: Le,
                    draft: L.value,
                    schema: _.value,
                    options: q.value,
                    "plugin-configs": fe.value,
                    refusal: Ue.value,
                    stale: N.value,
                    onRemove: Xe,
                    onReset: a(yl),
                    onClearRefusal: b[7] || (b[7] = (A) => Ue.value = void 0),
                    onInvalidDraft: b[8] || (b[8] = (A) => Te.value = A),
                    onRefresh: b[9] || (b[9] = (A) => a(mt)(!0)),
                    onResume: a(hl),
                    onReview: Kt,
                    onClearShellBinding: a(kl)
                  }, null, 8, ["draft", "schema", "options", "plugin-configs", "refusal", "stale", "onReset", "onResume", "onClearShellBinding"]))
                ], 512)), [
                  [Pt, d.value === "Plugins"]
                ]) : u("", !0),
                J.value ? (e(), R(yt, {
                  key: 3,
                  visible: M.value,
                  label: J.value === "defaults" ? "Application defaults" : "Technical schema",
                  onClose: Gt,
                  onClosed: b[12] || (b[12] = (A) => J.value = void 0)
                }, {
                  default: x(() => [
                    t("div", Ur, [
                      t("header", Sr, [
                        t("h2", null, y(J.value === "defaults" ? "Application defaults" : "Technical schema"), 1),
                        w(a(Y), {
                          type: "button",
                          "aria-label": "Close",
                          text: "",
                          severity: "secondary",
                          onClick: Gt
                        }, {
                          default: x(() => [
                            w(a(oe), {
                              icon: "tabler:x",
                              "aria-hidden": "true"
                            })
                          ]),
                          _: 1
                        })
                      ]),
                      J.value === "defaults" ? (e(), s(Z, { key: 0 }, [
                        b[22] || (b[22] = t("p", { class: "muted" }, "These settings apply across the application. Catalogs with an explicit override keep their chosen value.", -1)),
                        w(ar, {
                          "catalog-id": l.catalogId,
                          draft: L.value,
                          disabled: !te.value,
                          "defaults-only": ""
                        }, null, 8, ["catalog-id", "draft", "disabled"]),
                        te.value ? (e(), s("div", Ar, [
                          w(a(Y), {
                            type: "button",
                            label: "Open application settings",
                            severity: "secondary",
                            outlined: "",
                            onClick: Al
                          })
                        ])) : u("", !0)
                      ], 64)) : (e(), R(dr, {
                        key: 1,
                        draft: L.value,
                        readonly: !te.value,
                        onReplace: b[10] || (b[10] = (A) => L.value = A),
                        onValidity: b[11] || (b[11] = (A) => {
                          Ne.value = A, Ae();
                        })
                      }, null, 8, ["draft", "readonly"]))
                    ])
                  ]),
                  _: 1
                }, 8, ["visible", "label"])) : u("", !0)
              ], 8, vr)) : u("", !0),
              w(yt, {
                class: "pim-review-dialog",
                visible: we.value,
                busy: ee.value,
                label: "Review changes",
                onClose: Ae,
                onClosed: b[14] || (b[14] = (A) => ue.value = null)
              }, {
                default: x(() => [
                  ue.value ? (e(), s("section", {
                    key: 0,
                    class: "pim-ia-dialog pim-plan",
                    "aria-labelledby": a(pt)
                  }, [
                    t("header", Pr, [
                      t("div", null, [
                        t("h2", {
                          id: a(pt),
                          ref_key: "reviewHeading",
                          ref: Nt,
                          tabindex: "-1",
                          autofocus: ""
                        }, "Review changes", 8, Tr),
                        t("p", null, "Check what will happen when you apply this draft to " + y(l.title || "the catalog") + ".", 1)
                      ]),
                      w(a(Y), {
                        type: "button",
                        "aria-label": "Close review",
                        disabled: ee.value,
                        text: "",
                        severity: "secondary",
                        onClick: Ae
                      }, {
                        default: x(() => [
                          w(a(oe), {
                            icon: "tabler:x",
                            "aria-hidden": "true"
                          })
                        ]),
                        _: 1
                      }, 8, ["disabled"])
                    ]),
                    t("div", Ir, [
                      t("h3", null, y(ue.value.class === "configuration" ? "Plugin configuration" : fl[ue.value.class] || "Catalog changes"), 1),
                      ue.value.class === "configuration" ? (e(), s("p", qr, "These settings will apply to the enabled plugins in this catalog.")) : ue.value.class === "unchanged" ? (e(), s("p", Nr, "The catalog already matches this draft.")) : ue.value.class === "initial" ? (e(), s("p", Dr, "Product editors will use these settings for new products.")) : ue.value.class === "cosmetic" ? (e(), s("p", Fr, "Catalog settings will update. Stored product values are kept.")) : ue.value.class === "additive" ? (e(), s("p", zr, "The new options become available. Existing product values are kept.")) : ue.value.class === "semantic" ? (e(), s("p", Br, "Applying changes can recalculate product values or release readiness across this catalog.")) : ue.value.class === "refused" ? (e(), R(a(Ve), {
                        key: 6,
                        severity: "error"
                      }, {
                        default: x(() => [
                          b[23] || (b[23] = X(" These changes can’t be applied. ", -1)),
                          ue.value.migration && ue.value.refused.some((A) => _.value?.attributes[A.code]) ? (e(), s("span", Mr, " To change how a field stores values, add a new field and copy the existing values into it. Then remove the original field and give the new field its name. ")) : u("", !0)
                        ]),
                        _: 1
                      })) : u("", !0)
                    ]),
                    Ft.value.length || Ht.value.length ? (e(), s("ul", Lr, [
                      (e(!0), s(Z, null, se(Ft.value, (A, ae) => (e(), s("li", { key: ae }, [
                        A.class === "refused" ? (e(), R(a(_e), {
                          key: 0,
                          class: "kx-tag-sm small",
                          severity: "danger"
                        }, {
                          default: x(() => [...b[24] || (b[24] = [
                            X("Blocked", -1)
                          ])]),
                          _: 1
                        })) : u("", !0),
                        A.code ? (e(), s("strong", Er, y(jl(A.code)), 1)) : u("", !0),
                        t("span", null, y(Ol(A.what)), 1)
                      ]))), 128)),
                      (e(!0), s(Z, null, se(Ht.value, (A) => (e(), s("li", {
                        key: A.subject + A.effect
                      }, [
                        t("strong", null, y(A.subject), 1),
                        t("span", null, y(A.effect), 1)
                      ]))), 128))
                    ])) : u("", !0),
                    Jt.value.length ? (e(), s("ul", Wr, [
                      (e(!0), s(Z, null, se(Jt.value, (A) => (e(), s("li", {
                        key: A.id
                      }, [
                        t("strong", null, y(A.title), 1),
                        t("div", null, [
                          (e(!0), s(Z, null, se(A.fields, (ae, de) => (e(), s("p", { key: de }, y(ae), 1))), 128))
                        ])
                      ]))), 128))
                    ])) : u("", !0),
                    $t.value.length ? (e(), s("div", Hr, [
                      b[25] || (b[25] = t("h3", null, "Permanent changes", -1)),
                      (e(!0), s(Z, null, se($t.value, (A) => (e(), s("p", { key: A }, y(A), 1))), 128)),
                      ue.value.class !== "refused" ? (e(), s("div", Jr, [
                        w(a(Kl), {
                          modelValue: Ye.value,
                          "onUpdate:modelValue": b[13] || (b[13] = (A) => Ye.value = A),
                          "input-id": a(pt) + "-acknowledge",
                          binary: "",
                          disabled: ee.value
                        }, null, 8, ["modelValue", "input-id", "disabled"]),
                        t("label", {
                          for: a(pt) + "-acknowledge"
                        }, "I understand the effects of these removals", 8, Kr)
                      ])) : u("", !0)
                    ])) : u("", !0),
                    t("footer", Gr, [
                      w(a(Y), {
                        type: "button",
                        label: "Back to editing",
                        severity: "secondary",
                        outlined: "",
                        disabled: ee.value,
                        onClick: Ae
                      }, null, 8, ["disabled"]),
                      _.value?.access.admin && ue.value.class !== "refused" ? (e(), R(a(Y), {
                        key: 0,
                        disabled: !Se.value || ee.value || !Dt.value,
                        loading: ee.value,
                        onClick: Sl
                      }, {
                        default: x(() => [
                          X(y(h.value === "Form layout" ? "Apply layout" : "Apply changes"), 1)
                        ]),
                        _: 1
                      }, 8, ["disabled", "loading"])) : u("", !0)
                    ])
                  ], 8, Rr)) : u("", !0)
                ]),
                _: 1
              }, 8, ["visible", "busy"])
            ])
          ], 8, cr)
        ])
      ])
    ], 2));
  }
}), Zr = /* @__PURE__ */ pe({
  __name: "SettingsApp",
  setup(l) {
    const v = Pl(), i = Tl(), n = H(), o = z(() => v.value.catalogId ?? ""), p = Je();
    async function m() {
      const h = p.begin(), B = o.value;
      try {
        const E = await ye.catalogSummary(B);
        p.current(h) && (n.value = E);
      } catch {
        p.current(h) && (n.value = void 0);
      }
    }
    be(o, () => {
      n.value = void 0, m();
    }), ut(m), Ke(() => {
      p.begin();
    });
    function d() {
      v.value.embedded ? i("open-catalog-picker", {}) : i("navigate", { route: "" });
    }
    return (h, B) => o.value ? (e(), R(Yr, {
      key: o.value,
      "catalog-id": o.value,
      title: n.value?.title || "Catalog",
      catalog: n.value,
      embedded: a(v).embedded,
      "focus-back": a(v).focusBack,
      route: a(v).route,
      onNavigate: B[0] || (B[0] = (E) => a(i)("navigate", { route: E })),
      "back-label": a(v).embedded ? "Back to catalogs" : "Back to catalog settings",
      onBack: d,
      onDirtyChanged: B[1] || (B[1] = (E) => a(i)("dirty-change", { dirty: E }))
    }, null, 8, ["catalog-id", "title", "catalog", "embedded", "focus-back", "route", "back-label"])) : u("", !0);
  }
}), vu = { rootComponent: Zr, plugins: [Il] };
export {
  vu as config
};
