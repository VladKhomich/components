import { u as de, a as ce, b as ve, P as fe } from "./wc-runtime-DRGsYlWr.js";
import { defineComponent as X, openBlock as t, createElementBlock as s, createElementVNode as u, createVNode as c, unref as e, toDisplayString as f, renderSlot as me, createTextVNode as A, createCommentVNode as h, createBlock as Z, createSlots as ke, withCtx as V, normalizeClass as re, Fragment as q, ref as d, computed as W, watch as O, withModifiers as ne, renderList as te, onUnmounted as be, useId as pe, onMounted as ye, isRef as ge, nextTick as he } from "vue";
import { on as we, host as oe } from "@wippy-fe/proxy";
import U from "primevue/button";
import _e from "primevue/iconfield";
import Ce from "primevue/inputicon";
import le from "primevue/inputtext";
import { u as $e, a as xe, c as Se, p as Ve, _ as Be, e as ie, w as se, f as ue, l as Ie, b as J, d as Le } from "./usePackDiscovery-FybHp_Cg.js";
import { Icon as T } from "@iconify/vue";
import Ue from "primevue/selectbutton";
import De from "primevue/toggleswitch";
import Ae from "primevue/textarea";
import { u as Re, e as Te } from "./mount-BIPmh404.js";
const Ne = { class: "kx-empty" }, qe = { class: "kx-empty-ico" }, Oe = { class: "kx-empty-title" }, Pe = {
  key: 0,
  class: "kx-empty-sub"
}, Ee = /* @__PURE__ */ X({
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
    return ($, m) => (t(), s("div", Ne, [
      u("div", qe, [
        c(e(T), {
          icon: k.icon,
          "aria-hidden": "true"
        }, null, 8, ["icon"])
      ]),
      u("div", Oe, f(k.title), 1),
      k.hint || $.$slots.hint ? (t(), s("p", Pe, [
        me($.$slots, "hint", {}, () => [
          A(f(k.hint), 1)
        ])
      ])) : h("", !0),
      k.cta ? (t(), Z(e(U), {
        key: 1,
        label: k.cta,
        onClick: m[0] || (m[0] = (x) => $.$emit("cta"))
      }, ke({ _: 2 }, [
        k.ctaIcon ? {
          name: "icon",
          fn: V(({ class: x }) => [
            c(e(T), {
              icon: k.ctaIcon,
              class: re(x),
              "aria-hidden": "true"
            }, null, 8, ["icon", "class"])
          ]),
          key: "0"
        } : void 0
      ]), 1032, ["label"])) : h("", !0)
    ]));
  }
}), Fe = /* @__PURE__ */ X({
  __name: "SettingsDirectoryActions",
  props: {
    createLabel: {}
  },
  emits: ["create", "defaults"],
  setup(k) {
    return ($, m) => (t(), s(q, null, [
      c(e(U), {
        type: "button",
        text: "",
        "aria-label": k.createLabel,
        title: k.createLabel,
        onClick: m[0] || (m[0] = (x) => $.$emit("create"))
      }, {
        icon: V(() => [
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
        onClick: m[1] || (m[1] = (x) => $.$emit("defaults"))
      }, {
        icon: V(() => [
          c(e(T), {
            icon: "tabler:settings",
            "aria-hidden": "true"
          })
        ]),
        _: 1
      })
    ], 64));
  }
}), ze = { class: "work-stack work-tight" }, Ke = { class: "work-muted work-small" }, Me = { class: "work-muted work-small" }, je = { class: "work-stack work-tight" }, Je = { class: "work-stack work-tight" }, We = { class: "work-stack work-tight" }, Ze = { class: "work-muted work-small" }, Ge = {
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
}, na = { class: "work-settings-card work-stack work-tight" }, ua = {
  key: 0,
  class: "work-muted work-small"
}, da = { class: "work-mono work-muted" }, ca = { class: "work-muted work-small" }, va = {
  key: 2,
  class: "kx-err",
  role: "alert"
}, fa = { class: "work-dialog-actions" }, ma = /* @__PURE__ */ X({
  __name: "CreateBoard",
  props: {
    visible: { type: Boolean }
  },
  emits: ["close", "created"],
  setup(k, { emit: $ }) {
    const m = k, x = $, b = d(""), w = d(""), B = d("WORK"), _ = d(""), v = d(!1), i = d(1), r = d(!1), S = d(""), { packs: N, loading: ee, error: G, load: K, reset: P } = $e(), C = d(""), L = d({}), I = d(/* @__PURE__ */ new Set()), H = {}, E = W(() => {
      const p = N.value.find((a) => a.id === _.value);
      return !p || !xe(p) ? [] : p.plugins.flatMap((a) => a.config_schema && Se(a.config_schema).length ? [{ id: a.plugin, title: a.title || "Required plugin", schema: a.config_schema }] : []);
    }), F = Re("wc-schema-form"), M = d(/* @__PURE__ */ new Set());
    O(E, (p) => {
      M.value = new Set(p.map((a) => a.id)), p.length && F.load();
    }, { immediate: !0 }), O(_, () => {
      L.value = {}, I.value.clear();
    });
    function Y(p, a) {
      M.value.delete(p), a.valid ? I.value.delete(p) : I.value.add(p);
    }
    let D = crypto.randomUUID(), R = "";
    const Q = W(() => [{ id: "", title: "Empty board", description: "Set up the fields and process in Board settings.", icon: "tabler:square", version: "", disabled: !1 }, ...N.value.map(Ve)]), z = W(() => Q.value.find((p) => p.id === _.value)), j = W(() => !!b.value.trim() && /^[A-Z][A-Z0-9]{1,9}$/.test(B.value) && !!z.value && !z.value.disabled && !I.value.size && (i.value === 1 || !M.value.size));
    O(() => m.visible, (p) => {
      P(), p && (C.value = "", L.value = {}, I.value.clear(), i.value = 1, S.value = "", b.value = "", w.value = "", B.value = "WORK", _.value = "", v.value = !1, D = crypto.randomUUID(), R = "", K());
    }, { immediate: !0 });
    async function ae() {
      if (!j.value || r.value) return;
      if (i.value === 1) {
        i.value = 2;
        return;
      }
      r.value = !0, S.value = "";
      const p = _.value ? { pack: _.value, version: z.value?.version, starter: v.value, ...Object.keys(L.value).length ? { plugin_configs: L.value } : {} } : {}, a = { key_prefix: B.value }, o = JSON.stringify([b.value.trim(), w.value, a, p]);
      R && R !== o && (D = crypto.randomUUID()), R = o;
      try {
        if (!C.value) {
          const l = await se.createBoard(b.value.trim(), a, D, p);
          C.value = l.board_id;
        }
        w.value && await se.updateBoard(C.value, { description: w.value }), x("created", C.value), x("close");
      } catch (l) {
        S.value = (C.value ? "Board created. Description was not saved. " : "") + ue(l, "Could not save the board.");
      } finally {
        r.value = !1;
      }
    }
    return (p, a) => (t(), Z(Be, {
      visible: k.visible,
      label: "New board",
      busy: r.value,
      onClose: a[8] || (a[8] = (o) => x("close"))
    }, {
      default: V(() => [
        u("form", {
          class: "work-dialog-box",
          onSubmit: ne(ae, ["prevent"])
        }, [
          u("header", ze, [
            u("span", Ke, "Step " + f(i.value) + " of 2", 1),
            u("h2", null, f(i.value === 1 ? "Name your board" : "Choose a pack"), 1),
            u("p", Me, f(i.value === 1 ? "Give this work a home and a recognizable item key." : "Packs give your board a starting process and settings you can edit later."), 1)
          ]),
          i.value === 1 ? (t(), s(q, { key: 0 }, [
            u("label", je, [
              a[9] || (a[9] = A("Title", -1)),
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
            u("label", Je, [
              a[10] || (a[10] = A("Description", -1)),
              c(e(Ae), {
                id: "board-description",
                modelValue: w.value,
                "onUpdate:modelValue": a[1] || (a[1] = (o) => w.value = o),
                rows: "3",
                disabled: r.value || !!C.value,
                placeholder: "What does this board help the team deliver?"
              }, null, 8, ["modelValue", "disabled"])
            ]),
            u("label", We, [
              a[11] || (a[11] = A("Item key prefix", -1)),
              c(e(le), {
                id: "board-prefix",
                modelValue: B.value,
                "onUpdate:modelValue": a[2] || (a[2] = (o) => B.value = o),
                required: "",
                pattern: "[A-Z][A-Z0-9]{1,9}",
                maxlength: "10",
                disabled: r.value || !!C.value
              }, null, 8, ["modelValue", "disabled"])
            ]),
            u("p", Ze, " Keys look like " + f(B.value || "WORK") + "-1. The prefix must be unique in this installation. ", 1)
          ], 64)) : (t(), s(q, { key: 1 }, [
            e(ee) ? (t(), s("p", Ge, "Loading packs…")) : h("", !0),
            e(G) ? (t(), s("div", He, [
              u("p", Ye, f(e(G)), 1),
              c(e(U), {
                label: "Reload packs",
                severity: "secondary",
                outlined: "",
                onClick: a[3] || (a[3] = (o) => e(K)())
              })
            ])) : h("", !0),
            c(e(Ue), {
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
              option: V(({ option: o }) => [
                u("span", Qe, [
                  u("span", Xe, [
                    c(e(T), {
                      icon: o.icon,
                      "aria-hidden": "true"
                    }, null, 8, ["icon"]),
                    u("strong", null, f(o.title), 1),
                    o.version ? (t(), s("span", ea, f(o.version), 1)) : h("", !0)
                  ]),
                  u("span", aa, f(o.description), 1),
                  o.disabled ? (t(), s("span", ta, f(o.unavailable), 1)) : h("", !0)
                ])
              ]),
              _: 1
            }, 8, ["modelValue", "options", "disabled"]),
            _.value ? (t(), s("label", la, [
              c(e(De), {
                modelValue: v.value,
                "onUpdate:modelValue": a[5] || (a[5] = (o) => v.value = o),
                disabled: r.value || !!C.value,
                "aria-label": "Include starter items"
              }, null, 8, ["modelValue", "disabled"]),
              a[12] || (a[12] = A("Include starter items", -1))
            ])) : h("", !0),
            E.value.length ? (t(), s("fieldset", {
              key: 3,
              disabled: r.value || !!C.value,
              class: "work-settings-fieldset work-stack"
            }, [
              (t(!0), s(q, null, te(E.value, (o) => (t(), s("section", {
                key: _.value + ":" + o.id,
                class: "work-settings-card work-stack work-tight"
              }, [
                u("h3", null, f(o.title), 1),
                e(F).state.value === "ready" ? (t(), s("wc-schema-form", {
                  key: 0,
                  class: "work-config-widget",
                  disabled: r.value || !!C.value || void 0,
                  schema: JSON.stringify(o.schema),
                  config: JSON.stringify(L.value[o.id] ?? H),
                  choices: JSON.stringify({ board_item_types: [] }),
                  onConfigChanged: (l) => L.value[o.id] = e(ie)(l),
                  onValidityChanged: (l) => Y(o.id, e(ie)(l))
                }, null, 40, oa)) : e(F).state.value === "failed" ? (t(), s("p", ia, [
                  a[13] || (a[13] = A("The configuration form is unavailable. ", -1)),
                  c(e(U), {
                    label: "Reload configuration form",
                    severity: "secondary",
                    outlined: "",
                    size: "small",
                    onClick: a[6] || (a[6] = (l) => e(F).load())
                  })
                ])) : (t(), s("p", ra, "The configuration form is loading."))
              ]))), 128))
            ], 8, sa)) : h("", !0),
            u("div", na, [
              u("strong", null, f(b.value), 1),
              w.value ? (t(), s("p", ua, f(w.value), 1)) : h("", !0),
              u("span", da, f(B.value) + "-1", 1),
              u("p", ca, f(z.value?.title), 1)
            ])
          ], 64)),
          S.value ? (t(), s("p", va, f(S.value), 1)) : h("", !0),
          u("footer", fa, [
            c(e(U), {
              label: i.value === 1 ? "Cancel" : "Back",
              severity: "secondary",
              disabled: r.value || !!C.value,
              onClick: a[7] || (a[7] = (o) => i.value === 1 ? x("close") : i.value = 1),
              outlined: ""
            }, null, 8, ["label", "disabled"]),
            c(e(U), {
              type: "submit",
              label: i.value === 1 ? "Continue" : C.value ? "Save description" : "Create board",
              loading: r.value,
              disabled: !j.value || r.value
            }, null, 8, ["label", "loading", "disabled"])
          ])
        ], 32)
      ]),
      _: 1
    }, 8, ["visible", "busy"]));
  }
});
function ka() {
  const k = d([]), $ = d(!0), m = d(""), x = d(""), b = d(!1), w = W(() => k.value.filter((i) => `${i.title} ${i.description ?? ""} ${i.key_prefix ?? ""}`.toLocaleLowerCase().includes(x.value.trim().toLocaleLowerCase()))), B = Ie();
  async function _(i = !1) {
    const r = B();
    i && ($.value = !0, m.value = "");
    try {
      const S = await se.boards();
      if (!r()) return;
      k.value = S, b.value = !0, m.value = "";
    } catch (S) {
      r() && (m.value = ue(S, "Could not load boards."));
    } finally {
      r() && ($.value = !1);
    }
  }
  const v = /* @__PURE__ */ new Map();
  return O(k, (i) => {
    for (const [r, S] of v) i.some((N) => N.board_id === r) || (S(), v.delete(r));
    for (const r of i) v.has(r.board_id) || v.set(r.board_id, we(`component.${r.board_id}`, () => {
      _();
    }));
  }), de(_), be(() => {
    B();
    for (const i of v.values()) i();
  }), { boards: k, loading: $, error: m, search: x, visibleBoards: w, hasLoaded: b, load: _ };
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
}, Va = {
  key: 2,
  class: "kx-err",
  role: "alert"
}, Ba = /* @__PURE__ */ X({
  __name: "AdminApp",
  props: {
    route: {}
  },
  emits: ["navigate", "dirty-change"],
  setup(k, { emit: $ }) {
    const m = k, x = $, b = d(!1), w = d(!1);
    async function B() {
      if (w.value) return !1;
      if (!b.value) return !0;
      w.value = !0;
      try {
        return await oe.confirm({ header: "Discard changes?", message: "Your unsaved board settings will be discarded.", acceptLabel: "Discard", rejectLabel: "Keep editing" });
      } finally {
        w.value = !1;
      }
    }
    const _ = d(!1), v = d(""), i = d(""), r = d(!1), S = d(!1), N = d(!0), ee = d(), G = d(), K = d(), { boards: P, loading: C, error: L, search: I, visibleBoards: H, hasLoaded: E, load: F } = ka(), M = pe(), Y = W(() => [
      { heading: "Available", boards: H.value.filter((l) => J(l.access)) },
      { heading: "Admin access required", boards: H.value.filter((l) => !J(l.access)) }
    ].filter((l) => l.boards.length));
    let D = !0;
    O(I, () => {
      D = !1;
    });
    const R = d("");
    O(b, (l) => x("dirty-change", l), { flush: "sync" });
    function Q(l) {
      m.route !== void 0 && l !== m.route && x("navigate", l);
    }
    function z(l) {
      const n = v.value;
      !n || m.route === void 0 || (R.value = l, Q(l ? encodeURIComponent(n) + "/" + l : encodeURIComponent(n)));
    }
    function j(l, n = !0) {
      D = !1, _.value = n, n && ee.value?.focus({ preventScroll: !0 }), i.value = v.value = l, z("general");
    }
    O(() => m.route, (l) => {
      if (l === void 0) return;
      const [n, ...g] = l.split("/");
      let y;
      try {
        y = decodeURIComponent(n ?? "");
      } catch {
        return;
      }
      y && (D = !1), y !== v.value && (v.value = y, y && (i.value = y), _.value = !1, b.value = !1), R.value = g.join("/");
    }, { immediate: !0 });
    async function ae() {
      return await B() ? (b.value = !1, v.value = "", R.value = "", Q(""), await he(), (G.value?.querySelector('[aria-current="true"]') ?? K.value?.querySelector("input"))?.focus(), !0) : !1;
    }
    function p() {
      D = !1, r.value = !0;
    }
    O(P, (l) => {
      if (i.value && !l.some((g) => g.board_id === i.value && J(g.access)) && (i.value = v.value = "", b.value = !1), !D) return;
      D = !1;
      const n = l[0];
      l.length === 1 && n && J(n.access) && j(n.board_id, !1);
    });
    async function a() {
      N.value = !0;
      try {
        S.value = await Te("kickside-work-board-settings");
      } finally {
        N.value = !1;
      }
    }
    ye(a);
    async function o(l) {
      r.value = !1, await F(), j(l);
    }
    return (l, n) => (t(), s("main", {
      class: re(["kx-shell kx-settings-shell work-admin-shell", { "work-board-selected": v.value && S.value }])
    }, [
      !v.value || !S.value ? (t(), Z(Le, {
        key: 0,
        settings: "",
        class: "work-board-directory",
        title: "Boards",
        count: e(E) ? e(P).length : void 0
      }, {
        actions: V(() => [
          c(Fe, {
            "create-label": "Create board",
            onCreate: p,
            onDefaults: n[0] || (n[0] = (g) => e(oe).navigate("/system/settings"))
          })
        ]),
        toolbar: V(() => [
          u("div", {
            ref_key: "searchField",
            ref: K,
            class: "picker-search"
          }, [
            c(e(_e), null, {
              default: V(() => [
                c(e(Ce), null, {
                  default: V(() => [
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
                  "onUpdate:modelValue": n[1] || (n[1] = (g) => ge(I) ? I.value = g : null),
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
                    I.value = "", K.value?.querySelector("input")?.focus();
                  })
                }, {
                  icon: V(() => [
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
        default: V(() => [
          e(C) ? (t(), s("p", ba, "Loading boards…")) : e(L) ? (t(), s("div", pa, [
            u("p", ya, f(e(L)), 1),
            c(e(U), {
              label: "Retry",
              severity: "secondary",
              outlined: "",
              onClick: n[3] || (n[3] = (g) => e(F)(!0))
            }, {
              icon: V(() => [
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
              u("ul", ha, [
                (t(!0), s(q, null, te(g.boards, (y) => (t(), s("li", {
                  key: y.board_id
                }, [
                  u("button", {
                    type: "button",
                    class: "picker-row work-rail-row",
                    "aria-label": "Settings for " + (y.title || "Untitled board"),
                    "aria-describedby": e(M) + "-" + y.board_id,
                    "aria-current": i.value === y.board_id ? "true" : void 0,
                    disabled: !e(J)(y.access),
                    onClick: (La) => j(y.board_id)
                  }, [
                    u("span", _a, f(y.title || "Untitled board"), 1),
                    u("span", {
                      id: e(M) + "-" + y.board_id,
                      class: "work-sr-only"
                    }, [
                      y.key_prefix ? (t(), s(q, { key: 0 }, [
                        A(f(y.key_prefix) + " · ", 1)
                      ], 64)) : h("", !0),
                      A(f(y.open_count ?? 0) + "/" + f(y.item_count ?? 0) + " open", 1),
                      e(J)(y.access) ? h("", !0) : (t(), s(q, { key: 1 }, [
                        A(" · Admin access required")
                      ], 64))
                    ], 8, Ca)
                  ], 8, wa)
                ]))), 128))
              ])
            ]))), 128))
          ], 512)) : h("", !0),
          e(E) && !e(C) && !e(L) && !e(H).length ? (t(), s("p", $a, f(e(P).length ? "No boards match. Try another name or key." : "Create a board or ask a board administrator to grant you access."), 1)) : h("", !0)
        ]),
        _: 1
      }, 8, ["count"])) : h("", !0),
      u("section", {
        ref_key: "detail",
        ref: ee,
        class: "work-admin-main",
        "aria-label": "Board settings detail",
        tabindex: "-1"
      }, [
        v.value && S.value ? (t(), s("kickside-work-board-settings", {
          route: m.route === void 0 ? void 0 : R.value,
          onNavigate: n[4] || (n[4] = ne((g) => z(g.detail.route), ["stop"])),
          key: v.value,
          "board-id": v.value,
          embedded: "true",
          "focus-back": String(_.value),
          onBackToBoards: ae,
          onDirtyChange: n[5] || (n[5] = (g) => b.value = g.detail.dirty)
        }, null, 40, xa)) : v.value && N.value ? (t(), s("p", Sa, "Loading board settings…")) : v.value ? (t(), s("p", Va, [
          n[7] || (n[7] = A("Board settings are unavailable.", -1)),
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
            icon: V(() => [
              c(e(T), { icon: "tabler:refresh" })
            ]),
            _: 1
          })
        ])) : e(E) && !e(L) ? (t(), Z(Ee, {
          key: 3,
          icon: "tabler:adjustments",
          title: e(P).length ? "Choose a board" : "No boards yet",
          hint: e(P).length ? "Select a board to manage its items, workflow, access and plugins." : "Create a board to set up its items, workflow, access and plugins."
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
    const $ = ce(), m = ve();
    return (x, b) => (t(), Z(Ba, {
      route: e($).route,
      onNavigate: b[0] || (b[0] = (w) => e(m)("navigate", { route: w })),
      onDirtyChange: b[1] || (b[1] = (w) => e(m)("dirty-change", { dirty: w }))
    }, null, 8, ["route"]));
  }
}), Ma = { rootComponent: Ia, plugins: [fe] };
export {
  Ma as config
};
