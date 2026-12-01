import { defineComponent as X, openBlock as t, createElementBlock as s, createElementVNode as d, createVNode as c, unref as e, toDisplayString as f, renderSlot as ce, createTextVNode as D, createCommentVNode as h, createBlock as Z, createSlots as ve, withCtx as B, normalizeClass as re, Fragment as q, ref as u, computed as M, watch as E, withModifiers as ne, renderList as te, onUnmounted as fe, useId as me, isRef as ke, nextTick as be } from "vue";
import { u as pe, a as de, e as ye, b as ge, c as he, d as we } from "./mount-BjEzswH5.js";
import "pinia";
import { on as _e, host as oe, define as Ce } from "@wippy-fe/proxy";
import U from "primevue/button";
import $e from "primevue/iconfield";
import xe from "primevue/inputicon";
import le from "primevue/inputtext";
import { u as Se, a as Be, c as Ve, p as Ie, _ as Le, e as ie, w as se, f as ue, l as Ue, b as J, d as Ae } from "./usePackDiscovery-zeOQlV5t.js";
import { Icon as T } from "@iconify/vue";
import De from "primevue/selectbutton";
import Re from "primevue/toggleswitch";
import Te from "primevue/textarea";
const Ne = { class: "kx-empty" }, qe = { class: "kx-empty-ico" }, Ee = { class: "kx-empty-title" }, Oe = {
  key: 0,
  class: "kx-empty-sub"
}, Fe = /* @__PURE__ */ X({
  __name: "EmptyState",
  props: {
    icon: {},
    title: {},
    hint: {},
    cta: {},
    ctaIcon: {}
  },
  emits: ["cta"],
  setup(k) {
    return (x, m) => (t(), s("div", Ne, [
      d("div", qe, [
        c(e(T), {
          icon: k.icon,
          "aria-hidden": "true"
        }, null, 8, ["icon"])
      ]),
      d("div", Ee, f(k.title), 1),
      k.hint || x.$slots.hint ? (t(), s("p", Oe, [
        ce(x.$slots, "hint", {}, () => [
          D(f(k.hint), 1)
        ])
      ])) : h("", !0),
      k.cta ? (t(), Z(e(U), {
        key: 1,
        label: k.cta,
        onClick: m[0] || (m[0] = (S) => x.$emit("cta"))
      }, ve({ _: 2 }, [
        k.ctaIcon ? {
          name: "icon",
          fn: B(({ class: S }) => [
            c(e(T), {
              icon: k.ctaIcon,
              class: re(S),
              "aria-hidden": "true"
            }, null, 8, ["icon", "class"])
          ]),
          key: "0"
        } : void 0
      ]), 1032, ["label"])) : h("", !0)
    ]));
  }
}), Pe = /* @__PURE__ */ X({
  __name: "SettingsDirectoryActions",
  props: {
    createLabel: {}
  },
  emits: ["create", "defaults"],
  setup(k) {
    return (x, m) => (t(), s(q, null, [
      c(e(U), {
        type: "button",
        text: "",
        "aria-label": k.createLabel,
        title: k.createLabel,
        onClick: m[0] || (m[0] = (S) => x.$emit("create"))
      }, {
        icon: B(() => [
          c(e(T), {
            icon: "tabler:plus",
            "aria-hidden": "true"
          })
        ]),
        _: 1
      }, 8, ["aria-label", "title"]),
      c(e(U), {
        type: "button",
        text: "",
        "aria-label": "Application defaults",
        title: "Application defaults",
        onClick: m[1] || (m[1] = (S) => x.$emit("defaults"))
      }, {
        icon: B(() => [
          c(e(T), {
            icon: "tabler:settings",
            "aria-hidden": "true"
          })
        ]),
        _: 1
      })
    ], 64));
  }
}), je = { class: "work-stack work-tight" }, ze = { class: "work-muted work-small" }, Ke = { class: "work-muted work-small" }, We = { class: "work-stack work-tight" }, Je = { class: "work-stack work-tight" }, Me = { class: "work-stack work-tight" }, Ze = { class: "work-muted work-small" }, Ge = {
  key: 0,
  class: "work-muted",
  role: "status"
}, He = {
  key: 1,
  class: "kx-err work-alert-actions"
}, Ye = { role: "alert" }, Qe = { class: "work-pack-choice" }, Xe = { class: "work-row" }, ea = {
  key: 0,
  class: "work-muted work-small"
}, aa = { class: "work-muted work-small" }, ta = {
  key: 0,
  class: "work-pack-unavailable"
}, la = {
  key: 2,
  class: "work-row work-small"
}, sa = ["disabled"], oa = ["disabled", "schema", "config", "choices", "onConfigChanged", "onValidityChanged"], ia = {
  key: 1,
  role: "alert",
  class: "kx-err"
}, ra = {
  key: 2,
  role: "status",
  class: "work-muted work-small"
}, na = { class: "work-settings-card work-stack work-tight" }, da = {
  key: 0,
  class: "work-muted work-small"
}, ua = { class: "work-mono work-muted" }, ca = { class: "work-muted work-small" }, va = {
  key: 2,
  class: "kx-err",
  role: "alert"
}, fa = { class: "work-dialog-actions" }, ma = /* @__PURE__ */ X({
  __name: "CreateBoard",
  props: {
    visible: { type: Boolean }
  },
  emits: ["close", "created"],
  setup(k, { emit: x }) {
    const m = k, S = x, b = u(""), w = u(""), V = u("WORK"), _ = u(""), v = u(!1), i = u(1), r = u(!1), $ = u(""), { packs: N, loading: ee, error: G, load: z, reset: O } = Se(), C = u(""), L = u({}), I = u(/* @__PURE__ */ new Set()), H = {}, F = M(() => {
      const p = N.value.find((a) => a.id === _.value);
      return !p || !Be(p) ? [] : p.plugins.flatMap((a) => a.config_schema && Ve(a.config_schema).length ? [{ id: a.plugin, title: a.title || "Required plugin", schema: a.config_schema }] : []);
    }), P = pe("wc-schema-form"), K = u(/* @__PURE__ */ new Set());
    E(F, (p) => {
      K.value = new Set(p.map((a) => a.id)), p.length && P.load();
    }, { immediate: !0 }), E(_, () => {
      L.value = {}, I.value.clear();
    });
    function Y(p, a) {
      K.value.delete(p), a.valid ? I.value.delete(p) : I.value.add(p);
    }
    let A = crypto.randomUUID(), R = "";
    const Q = M(() => [{ id: "", title: "Empty board", description: "Set up the fields and process in Board settings.", icon: "tabler:square", version: "", disabled: !1 }, ...N.value.map(Ie)]), j = M(() => Q.value.find((p) => p.id === _.value)), W = M(() => !!b.value.trim() && /^[A-Z][A-Z0-9]{1,9}$/.test(V.value) && !!j.value && !j.value.disabled && !I.value.size && (i.value === 1 || !K.value.size));
    E(() => m.visible, (p) => {
      O(), p && (C.value = "", L.value = {}, I.value.clear(), i.value = 1, $.value = "", b.value = "", w.value = "", V.value = "WORK", _.value = "", v.value = !1, A = crypto.randomUUID(), R = "", z());
    }, { immediate: !0 });
    async function ae() {
      if (!W.value || r.value) return;
      if (i.value === 1) {
        i.value = 2;
        return;
      }
      r.value = !0, $.value = "";
      const p = _.value ? { pack: _.value, version: j.value?.version, starter: v.value, ...Object.keys(L.value).length ? { plugin_configs: L.value } : {} } : {}, a = { key_prefix: V.value }, o = JSON.stringify([b.value.trim(), w.value, a, p]);
      R && R !== o && (A = crypto.randomUUID()), R = o;
      try {
        if (!C.value) {
          const l = await se.createBoard(b.value.trim(), a, A, p);
          C.value = l.board_id;
        }
        w.value && await se.updateBoard(C.value, { description: w.value }), S("created", C.value), S("close");
      } catch (l) {
        $.value = (C.value ? "Board created. Description was not saved. " : "") + ue(l, "Could not save the board.");
      } finally {
        r.value = !1;
      }
    }
    return (p, a) => (t(), Z(Le, {
      visible: k.visible,
      label: "New board",
      busy: r.value,
      onClose: a[8] || (a[8] = (o) => S("close"))
    }, {
      default: B(() => [
        d("form", {
          class: "work-dialog-box",
          onSubmit: ne(ae, ["prevent"])
        }, [
          d("header", je, [
            d("span", ze, "Step " + f(i.value) + " of 2", 1),
            d("h2", null, f(i.value === 1 ? "Name your board" : "Choose a pack"), 1),
            d("p", Ke, f(i.value === 1 ? "Give this work a home and a recognizable item key." : "Packs give your board a starting process and settings you can edit later."), 1)
          ]),
          i.value === 1 ? (t(), s(q, { key: 0 }, [
            d("label", We, [
              a[9] || (a[9] = D("Title", -1)),
              c(e(le), {
                id: "board-title",
                modelValue: b.value,
                "onUpdate:modelValue": a[0] || (a[0] = (o) => b.value = o),
                autofocus: "",
                required: "",
                disabled: r.value || !!C.value,
                placeholder: "Team delivery"
              }, null, 8, ["modelValue", "disabled"])
            ]),
            d("label", Je, [
              a[10] || (a[10] = D("Description", -1)),
              c(e(Te), {
                id: "board-description",
                modelValue: w.value,
                "onUpdate:modelValue": a[1] || (a[1] = (o) => w.value = o),
                rows: "3",
                disabled: r.value || !!C.value,
                placeholder: "What does this board help the team deliver?"
              }, null, 8, ["modelValue", "disabled"])
            ]),
            d("label", Me, [
              a[11] || (a[11] = D("Item key prefix", -1)),
              c(e(le), {
                id: "board-prefix",
                modelValue: V.value,
                "onUpdate:modelValue": a[2] || (a[2] = (o) => V.value = o),
                required: "",
                pattern: "[A-Z][A-Z0-9]{1,9}",
                maxlength: "10",
                disabled: r.value || !!C.value
              }, null, 8, ["modelValue", "disabled"])
            ]),
            d("p", Ze, " Keys look like " + f(V.value || "WORK") + "-1. The prefix must be unique in this installation. ", 1)
          ], 64)) : (t(), s(q, { key: 1 }, [
            e(ee) ? (t(), s("p", Ge, "Loading packs…")) : h("", !0),
            e(G) ? (t(), s("div", He, [
              d("p", Ye, f(e(G)), 1),
              c(e(U), {
                label: "Reload packs",
                severity: "secondary",
                outlined: "",
                onClick: a[3] || (a[3] = (o) => e(z)())
              })
            ])) : h("", !0),
            c(e(De), {
              modelValue: _.value,
              "onUpdate:modelValue": a[4] || (a[4] = (o) => _.value = o),
              class: "work-pack-choices",
              options: Q.value,
              optionLabel: "title",
              optionValue: "id",
              optionDisabled: "disabled",
              allowEmpty: !1,
              disabled: r.value || !!C.value,
              "aria-label": "Board pack"
            }, {
              option: B(({ option: o }) => [
                d("span", Qe, [
                  d("span", Xe, [
                    c(e(T), {
                      icon: o.icon,
                      "aria-hidden": "true"
                    }, null, 8, ["icon"]),
                    d("strong", null, f(o.title), 1),
                    o.version ? (t(), s("span", ea, f(o.version), 1)) : h("", !0)
                  ]),
                  d("span", aa, f(o.description), 1),
                  o.disabled ? (t(), s("span", ta, f(o.unavailable), 1)) : h("", !0)
                ])
              ]),
              _: 1
            }, 8, ["modelValue", "options", "disabled"]),
            _.value ? (t(), s("label", la, [
              c(e(Re), {
                modelValue: v.value,
                "onUpdate:modelValue": a[5] || (a[5] = (o) => v.value = o),
                disabled: r.value || !!C.value,
                "aria-label": "Include starter items"
              }, null, 8, ["modelValue", "disabled"]),
              a[12] || (a[12] = D("Include starter items", -1))
            ])) : h("", !0),
            F.value.length ? (t(), s("fieldset", {
              key: 3,
              disabled: r.value || !!C.value,
              class: "work-settings-fieldset work-stack"
            }, [
              (t(!0), s(q, null, te(F.value, (o) => (t(), s("section", {
                key: _.value + ":" + o.id,
                class: "work-settings-card work-stack work-tight"
              }, [
                d("h3", null, f(o.title), 1),
                e(P).state.value === "ready" ? (t(), s("wc-schema-form", {
                  key: 0,
                  class: "work-config-widget",
                  disabled: r.value || !!C.value || void 0,
                  schema: JSON.stringify(o.schema),
                  config: JSON.stringify(L.value[o.id] ?? H),
                  choices: JSON.stringify({ board_item_types: [] }),
                  onConfigChanged: (l) => L.value[o.id] = e(ie)(l),
                  onValidityChanged: (l) => Y(o.id, e(ie)(l))
                }, null, 40, oa)) : e(P).state.value === "failed" ? (t(), s("p", ia, [
                  a[13] || (a[13] = D("The configuration form is unavailable. ", -1)),
                  c(e(U), {
                    label: "Reload configuration form",
                    severity: "secondary",
                    outlined: "",
                    size: "small",
                    onClick: a[6] || (a[6] = (l) => e(P).load())
                  })
                ])) : (t(), s("p", ra, "The configuration form is loading."))
              ]))), 128))
            ], 8, sa)) : h("", !0),
            d("div", na, [
              d("strong", null, f(b.value), 1),
              w.value ? (t(), s("p", da, f(w.value), 1)) : h("", !0),
              d("span", ua, f(V.value) + "-1", 1),
              d("p", ca, f(j.value?.title), 1)
            ])
          ], 64)),
          $.value ? (t(), s("p", va, f($.value), 1)) : h("", !0),
          d("footer", fa, [
            c(e(U), {
              label: i.value === 1 ? "Cancel" : "Back",
              severity: "secondary",
              disabled: r.value || !!C.value,
              onClick: a[7] || (a[7] = (o) => i.value === 1 ? S("close") : i.value = 1),
              outlined: ""
            }, null, 8, ["label", "disabled"]),
            c(e(U), {
              type: "submit",
              label: i.value === 1 ? "Continue" : C.value ? "Save description" : "Create board",
              loading: r.value,
              disabled: !W.value || r.value
            }, null, 8, ["label", "loading", "disabled"])
          ])
        ], 32)
      ]),
      _: 1
    }, 8, ["visible", "busy"]));
  }
});
function ka() {
  const k = u([]), x = u(!0), m = u(""), S = u(""), b = u(!1), w = M(() => k.value.filter((i) => `${i.title} ${i.description ?? ""} ${i.key_prefix ?? ""}`.toLocaleLowerCase().includes(S.value.trim().toLocaleLowerCase()))), V = Ue();
  async function _(i = !1) {
    const r = V();
    i && (x.value = !0, m.value = "");
    try {
      const $ = await se.boards();
      if (!r()) return;
      k.value = $, b.value = !0, m.value = "";
    } catch ($) {
      r() && (m.value = ue($, "Could not load boards."));
    } finally {
      r() && (x.value = !1);
    }
  }
  const v = /* @__PURE__ */ new Map();
  return E(k, (i) => {
    for (const [r, $] of v) i.some((N) => N.board_id === r) || ($(), v.delete(r));
    for (const r of i) v.has(r.board_id) || v.set(r.board_id, _e(`component.${r.board_id}`, () => {
      _();
    }));
  }), de(_), fe(() => {
    V();
    for (const i of v.values()) i();
  }), { boards: k, loading: x, error: m, search: S, visibleBoards: w, hasLoaded: b, load: _ };
}
const ba = {
  key: 0,
  class: "kx-loading",
  role: "status"
}, pa = {
  key: 1,
  class: "kx-err work-alert-actions"
}, ya = { role: "alert" }, ga = {
  key: 0,
  class: "picker-group"
}, ha = { class: "picker-list" }, wa = ["aria-label", "aria-describedby", "aria-current", "disabled", "onClick"], _a = { class: "picker-name" }, Ca = ["id"], $a = {
  key: 3,
  class: "picker-message",
  role: "status"
}, xa = ["route", "board-id", "focus-back"], Sa = {
  key: 1,
  class: "kx-loading",
  role: "status"
}, Ba = {
  key: 2,
  class: "kx-err",
  role: "alert"
}, Va = /* @__PURE__ */ X({
  __name: "AdminApp",
  props: {
    route: {}
  },
  emits: ["navigate", "dirty-change"],
  setup(k, { emit: x }) {
    const m = k, S = x, b = u(!1), w = u(!1);
    async function V() {
      if (w.value) return !1;
      if (!b.value) return !0;
      w.value = !0;
      try {
        return await oe.confirm({ header: "Discard changes?", message: "Your unsaved board settings will be discarded.", acceptLabel: "Discard", rejectLabel: "Keep editing" });
      } finally {
        w.value = !1;
      }
    }
    const _ = u(!1), v = u(""), i = u(""), r = u(!1), $ = u(!1), N = u(!0), ee = u(), G = u(), z = u(), { boards: O, loading: C, error: L, search: I, visibleBoards: H, hasLoaded: F, load: P } = ka(), K = me(), Y = M(() => [
      { heading: "Available", boards: H.value.filter((l) => J(l.access)) },
      { heading: "Admin access required", boards: H.value.filter((l) => !J(l.access)) }
    ].filter((l) => l.boards.length));
    let A = !0;
    E(I, () => {
      A = !1;
    });
    const R = u("");
    E(b, (l) => S("dirty-change", l), { flush: "sync" });
    function Q(l) {
      m.route !== void 0 && l !== m.route && S("navigate", l);
    }
    function j(l) {
      const n = v.value;
      !n || m.route === void 0 || (R.value = l, Q(l ? encodeURIComponent(n) + "/" + l : encodeURIComponent(n)));
    }
    function W(l, n = !0) {
      A = !1, _.value = n, n && ee.value?.focus({ preventScroll: !0 }), i.value = v.value = l, j("general");
    }
    E(() => m.route, (l) => {
      if (l === void 0) return;
      const [n, ...g] = l.split("/");
      let y;
      try {
        y = decodeURIComponent(n ?? "");
      } catch {
        return;
      }
      y && (A = !1), y !== v.value && (v.value = y, y && (i.value = y), _.value = !1, b.value = !1), R.value = g.join("/");
    }, { immediate: !0 });
    async function ae() {
      return await V() ? (b.value = !1, v.value = "", R.value = "", Q(""), await be(), (G.value?.querySelector('[aria-current="true"]') ?? z.value?.querySelector("input"))?.focus(), !0) : !1;
    }
    function p() {
      A = !1, r.value = !0;
    }
    E(O, (l) => {
      if (i.value && !l.some((g) => g.board_id === i.value && J(g.access)) && (i.value = v.value = "", b.value = !1), !A) return;
      A = !1;
      const n = l[0];
      l.length === 1 && n && J(n.access) && W(n.board_id, !1);
    });
    async function a() {
      N.value = !0;
      try {
        $.value = await ye("kickside-work-board-settings");
      } finally {
        N.value = !1;
      }
    }
    de(async () => {
      $.value || await a();
    });
    async function o(l) {
      r.value = !1, await P(), W(l);
    }
    return (l, n) => (t(), s("main", {
      class: re(["kx-shell kx-settings-shell work-admin-shell", { "work-board-selected": v.value && $.value }])
    }, [
      !v.value || !$.value ? (t(), Z(Ae, {
        key: 0,
        settings: "",
        class: "work-board-directory",
        title: "Boards",
        count: e(F) ? e(O).length : void 0
      }, {
        actions: B(() => [
          c(Pe, {
            "create-label": "Create board",
            onCreate: p,
            onDefaults: n[0] || (n[0] = (g) => e(oe).navigate("/system/settings"))
          })
        ]),
        toolbar: B(() => [
          d("div", {
            ref_key: "searchField",
            ref: z,
            class: "picker-search"
          }, [
            c(e($e), null, {
              default: B(() => [
                c(e(xe), null, {
                  default: B(() => [
                    c(e(T), {
                      icon: "tabler:search",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                }),
                c(e(le), {
                  type: "search",
                  modelValue: e(I),
                  "onUpdate:modelValue": n[1] || (n[1] = (g) => ke(I) ? I.value = g : null),
                  class: "picker-search-input",
                  "aria-label": "Search boards",
                  placeholder: "Search boards…"
                }, null, 8, ["modelValue"]),
                e(I) ? (t(), Z(e(U), {
                  key: 0,
                  type: "button",
                  text: "",
                  severity: "secondary",
                  class: "picker-search-clear",
                  "aria-label": "Clear search",
                  onClick: n[2] || (n[2] = (g) => {
                    I.value = "", z.value?.querySelector("input")?.focus();
                  })
                }, {
                  icon: B(() => [
                    c(e(T), {
                      icon: "tabler:x",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                })) : h("", !0)
              ]),
              _: 1
            })
          ], 512)
        ]),
        default: B(() => [
          e(C) ? (t(), s("p", ba, "Loading boards…")) : e(L) ? (t(), s("div", pa, [
            d("p", ya, f(e(L)), 1),
            c(e(U), {
              label: "Retry",
              severity: "secondary",
              outlined: "",
              onClick: n[3] || (n[3] = (g) => e(P)(!0))
            }, {
              icon: B(() => [
                c(e(T), {
                  icon: "tabler:refresh",
                  "aria-hidden": "true"
                })
              ]),
              _: 1
            })
          ])) : h("", !0),
          Y.value.length ? (t(), s("ul", {
            key: 2,
            ref_key: "list",
            ref: G,
            class: "picker-list"
          }, [
            (t(!0), s(q, null, te(Y.value, (g) => (t(), s("li", {
              key: g.heading
            }, [
              Y.value.length > 1 || g.heading !== "Available" ? (t(), s("h2", ga, f(g.heading), 1)) : h("", !0),
              d("ul", ha, [
                (t(!0), s(q, null, te(g.boards, (y) => (t(), s("li", {
                  key: y.board_id
                }, [
                  d("button", {
                    type: "button",
                    class: "picker-row work-rail-row",
                    "aria-label": "Settings for " + (y.title || "Untitled board"),
                    "aria-describedby": e(K) + "-" + y.board_id,
                    "aria-current": i.value === y.board_id ? "true" : void 0,
                    disabled: !e(J)(y.access),
                    onClick: (Ua) => W(y.board_id)
                  }, [
                    d("span", _a, f(y.title || "Untitled board"), 1),
                    d("span", {
                      id: e(K) + "-" + y.board_id,
                      class: "work-sr-only"
                    }, [
                      y.key_prefix ? (t(), s(q, { key: 0 }, [
                        D(f(y.key_prefix) + " · ", 1)
                      ], 64)) : h("", !0),
                      D(f(y.open_count ?? 0) + "/" + f(y.item_count ?? 0) + " open", 1),
                      e(J)(y.access) ? h("", !0) : (t(), s(q, { key: 1 }, [
                        D(" · Admin access required")
                      ], 64))
                    ], 8, Ca)
                  ], 8, wa)
                ]))), 128))
              ])
            ]))), 128))
          ], 512)) : h("", !0),
          e(F) && !e(C) && !e(L) && !e(H).length ? (t(), s("p", $a, f(e(O).length ? "No boards match. Try another name or key." : "Create a board or ask a board administrator to grant you access."), 1)) : h("", !0)
        ]),
        _: 1
      }, 8, ["count"])) : h("", !0),
      d("section", {
        ref_key: "detail",
        ref: ee,
        class: "work-admin-main",
        "aria-label": "Board settings detail",
        tabindex: "-1"
      }, [
        v.value && $.value ? (t(), s("kickside-work-board-settings", {
          route: m.route === void 0 ? void 0 : R.value,
          onNavigate: n[4] || (n[4] = ne((g) => j(g.detail.route), ["stop"])),
          key: v.value,
          "board-id": v.value,
          embedded: "true",
          "focus-back": String(_.value),
          onBackToBoards: ae,
          onDirtyChange: n[5] || (n[5] = (g) => b.value = g.detail.dirty)
        }, null, 40, xa)) : v.value && N.value ? (t(), s("p", Sa, "Loading board settings…")) : v.value ? (t(), s("p", Ba, [
          n[7] || (n[7] = D("Board settings are unavailable.", -1)),
          c(e(U), {
            label: "Back to boards",
            severity: "secondary",
            text: "",
            onClick: ae
          }),
          c(e(U), {
            label: "Reload settings",
            severity: "secondary",
            outlined: "",
            onClick: a
          }, {
            icon: B(() => [
              c(e(T), { icon: "tabler:refresh" })
            ]),
            _: 1
          })
        ])) : e(F) && !e(L) ? (t(), Z(Fe, {
          key: 3,
          icon: "tabler:adjustments",
          title: e(O).length ? "Choose a board" : "No boards yet",
          hint: e(O).length ? "Select a board to manage its items, workflow, access and plugins." : "Create a board to set up its items, workflow, access and plugins."
        }, null, 8, ["title", "hint"])) : h("", !0)
      ], 512),
      c(ma, {
        visible: r.value,
        onClose: n[6] || (n[6] = (g) => r.value = !1),
        onCreated: o
      }, null, 8, ["visible"])
    ], 2));
  }
}), Ia = /* @__PURE__ */ X({
  __name: "AdminRoot",
  setup(k) {
    const x = ge(), m = he();
    return (S, b) => (t(), Z(Va, {
      route: e(x).route,
      onNavigate: b[0] || (b[0] = (w) => e(m)("navigate", { route: w })),
      onDirtyChange: b[1] || (b[1] = (w) => e(m)("dirty-change", { dirty: w }))
    }, null, 8, ["route"]));
  }
}), La = we(Ia, { type: "object", properties: { route: { type: "string", default: "" } } });
Ce(import.meta.url, La);
//# sourceMappingURL=admin.js.map
