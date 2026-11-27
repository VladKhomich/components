import { defineComponent as Re, ref as O, computed as P, openBlock as t, createElementBlock as u, Fragment as X, renderList as te, createBlock as A, unref as e, withCtx as _, createElementVNode as b, toDisplayString as g, createCommentVNode as v, useId as Oe, watch as pe, nextTick as ze, createVNode as k, isRef as Ge, resolveDynamicComponent as Pa, normalizeClass as ta, shallowRef as se, createTextVNode as ae, withModifiers as Me, shallowReactive as Sa, onScopeDispose as za, withKeys as Ia, normalizeStyle as Aa, mergeProps as qe, normalizeProps as Ra, guardReactiveProps as Ea, renderSlot as qa } from "vue";
import { Icon as re } from "@iconify/vue";
import { _ as Da } from "./Disclosure.vue_vue_type_script_setup_true_lang-Dr2H22gw.js";
import { e as ia, r as La, u as $e, g as la, h as Ma, b as oe, j as Na, k as Ne, l as Ke, t as Ie, s as Ae, i as Je, q as Ka, c as Oa, m as me, n as Ta, o as Ye, v as Fa, w as Ba, x as Va, y as Ua, z as Qe, A as Ze, B as _e, C as ja, D as Wa, K as Ha, E as Xa, a as Ga, d as Ja, F as ea } from "./kanban-page-mqKZ-U8f.js";
import S from "primevue/button";
import Ya from "primevue/popover";
import { _ as Qa } from "./IssueStatus.vue_vue_type_script_setup_true_lang-DGHjBxZ-.js";
import { _ as na, a as sa, e as De, r as Ce, b as aa } from "./FieldControl.vue_vue_type_script_setup_true_lang-CMm0GWOH.js";
import Za from "primevue/tag";
import { api as _a } from "@wippy-fe/proxy";
const et = {
  key: 0,
  class: "issue-field-values"
}, at = { dir: "auto" }, tt = {
  key: 1,
  class: "issue-field-value",
  dir: "auto"
}, ke = /* @__PURE__ */ Re({
  __name: "FieldDisplay",
  props: {
    field: {},
    value: { type: [String, Number, Boolean, Object, Array, null] },
    name: { type: Function }
  },
  setup(i) {
    const T = i, d = O(!1), c = P(() => Array.isArray(T.value) ? T.value.slice(0, d.value ? void 0 : 4) : []), R = P(() => Array.isArray(T.value) ? T.value.length - 4 : 0);
    function w(y) {
      if (y == null || y === "") return "—";
      const x = ia(y);
      if (x) return T.name?.(x) ?? (x.kind === "group" ? "Group unavailable" : "Person unavailable");
      if (typeof y == "object") return "Referenced item";
      if (typeof y == "boolean") return y ? "Yes" : "No";
      const E = T.field?.options?.find((C) => C.id === y);
      if (E) return E.label ?? E.id;
      if (T.field?.form === "time" && typeof y == "string") {
        const C = new Date(/^\d{4}-\d{2}-\d{2}$/.test(y) ? y + "T00:00:00" : y);
        if (!Number.isNaN(C.valueOf())) return C.toLocaleDateString(void 0, { month: "short", day: "numeric", year: "numeric" });
      }
      return String(y);
    }
    return (y, x) => Array.isArray(i.value) && i.value.length ? (t(), u("span", et, [
      (t(!0), u(X, null, te(c.value, (E, C) => (t(), A(e(Za), {
        key: C,
        class: "kx-tag-sm",
        severity: "secondary"
      }, {
        default: _(() => [
          b("span", at, g(w(E)), 1)
        ]),
        _: 2
      }, 1024))), 128)),
      R.value > 0 ? (t(), A(e(S), {
        key: 0,
        type: "button",
        text: "",
        size: "small",
        label: d.value ? "Show fewer" : "Show " + R.value + " more",
        "aria-label": (d.value ? "Show fewer " : "Show " + R.value + " more ") + (i.field?.title ?? "values"),
        "aria-expanded": d.value,
        onClick: x[0] || (x[0] = (E) => d.value = !d.value)
      }, null, 8, ["label", "aria-label", "aria-expanded"])) : v("", !0)
    ])) : (t(), u("span", tt, g(w(Array.isArray(i.value) ? void 0 : i.value)), 1));
  }
}), it = {
  key: 0,
  class: "kanban-issue-form-actions"
}, lt = {
  key: 1,
  class: "kanban-rich-field"
}, nt = ["aria-disabled"], st = {
  key: 2,
  class: "kanban-rich-empty"
}, ot = ["aria-label", "title", "aria-disabled"], ut = ["aria-label", "aria-disabled"], rt = ["id"], dt = ["id"], Pe = /* @__PURE__ */ Re({
  __name: "IssueField",
  props: {
    field: {},
    value: { type: [String, Number, Boolean, Object, Array, null] },
    editable: { type: Boolean },
    editing: { type: Boolean },
    saving: { type: Boolean },
    heading: {},
    board: {},
    work: {},
    name: { type: Function }
  },
  emits: ["edit", "commit", "cancel", "input"],
  setup(i, { emit: T }) {
    const d = i, c = T, R = O(), w = O(), y = O(), x = Oe(), E = P(() => Array.isArray(d.value) && d.value.length > 4), C = P(() => La.includes(d.field.code)), L = P(() => typeof d.value == "string" ? d.value : "");
    let f = !1;
    pe(() => d.editing, async ($) => {
      await ze(), $ ? y.value?.focus() : f && w.value?.focus({ preventScroll: !0 }), f = !1;
    });
    function V($) {
      $.relatedTarget instanceof Node && R.value?.contains($.relatedTarget) || ze(() => {
        d.editing && c("commit");
      });
    }
    function G($) {
      if (!d.saving) {
        if ($.key === "Escape") {
          $.preventDefault(), $.stopPropagation(), f = !0, c("cancel");
          return;
        }
        $.key !== "Enter" || $.shiftKey || $.isComposing || !($.target instanceof Element) || $.target.closest("button, wc-principal-picker") || C.value && !$.metaKey && !$.ctrlKey || ($.target instanceof HTMLTextAreaElement && $.preventDefault(), ze(() => {
          !d.editing || R.value?.querySelector('[aria-expanded="true"]') || (f = !0, c("commit"));
        }));
      }
    }
    return ($, M) => i.editing ? (t(), u("div", {
      key: 0,
      ref_key: "editor",
      ref: R,
      class: "kanban-inline-editor",
      onFocusout: V,
      onKeydownCapture: G
    }, [
      k(na, {
        ref_key: "control",
        ref: y,
        field: i.field,
        "model-value": i.value,
        board: i.board,
        work: i.work,
        inline: "",
        disabled: i.saving,
        "onUpdate:modelValue": M[0] || (M[0] = (m) => c("input", m))
      }, null, 8, ["field", "model-value", "board", "work", "disabled"]),
      C.value ? (t(), u("div", it, [
        k(e(S), {
          type: "button",
          label: "Cancel",
          severity: "secondary",
          text: "",
          size: "small",
          disabled: i.saving,
          onClick: M[1] || (M[1] = (m) => {
            Ge(f) ? f.value = !0 : f = !0, c("cancel");
          })
        }, null, 8, ["disabled"]),
        k(e(S), {
          type: "button",
          label: "Save",
          size: "small",
          loading: i.saving,
          onClick: M[2] || (M[2] = (m) => {
            Ge(f) ? f.value = !0 : f = !0, c("commit");
          })
        }, null, 8, ["loading"])
      ])) : v("", !0)
    ], 544)) : C.value && i.heading === void 0 ? (t(), u("div", lt, [
      L.value ? (t(), A(sa, {
        key: 0,
        source: L.value,
        collapsible: i.field.code === "description"
      }, null, 8, ["source", "collapsible"])) : i.editable ? (t(), u("button", {
        key: 1,
        type: "button",
        class: "kanban-rich-empty kx-focus-outline",
        "aria-disabled": i.saving || void 0,
        onClick: M[3] || (M[3] = (m) => !i.saving && c("edit"))
      }, "Add " + g(i.field.title.toLowerCase()) + "…", 9, nt)) : (t(), u("p", st, "No " + g(i.field.title.toLowerCase()) + ".", 1)),
      i.editable && L.value ? (t(), u("button", {
        key: 3,
        ref_key: "trigger",
        ref: w,
        type: "button",
        class: "kx-iconbtn kx-focus-outline kanban-rich-edit",
        "aria-label": "Edit " + i.field.title,
        title: "Edit " + i.field.title,
        "aria-disabled": i.saving || void 0,
        onClick: M[4] || (M[4] = (m) => !i.saving && c("edit"))
      }, [
        k(e(re), {
          icon: "tabler:pencil",
          "aria-hidden": "true"
        })
      ], 8, ot)) : v("", !0)
    ])) : (t(), A(Pa(i.heading !== void 0 ? "h2" : "div"), {
      key: 2,
      class: ta({ "kanban-issue-title kx-title": i.heading !== void 0 }),
      "aria-labelledby": i.heading !== void 0 ? e(x) : void 0
    }, {
      default: _(() => [
        i.editable && E.value ? (t(), A(ke, {
          key: 0,
          field: i.field,
          value: i.value,
          name: i.name
        }, null, 8, ["field", "value", "name"])) : v("", !0),
        i.editable ? (t(), u("button", {
          key: 1,
          ref_key: "trigger",
          ref: w,
          type: "button",
          class: "kanban-inline-value kx-focus-outline",
          "aria-label": "Edit " + i.field.title,
          "aria-disabled": i.saving || void 0,
          onClick: M[5] || (M[5] = (m) => !i.saving && c("edit"))
        }, [
          i.heading !== void 0 ? (t(), u("span", {
            key: 0,
            id: e(x),
            dir: "auto"
          }, g(i.heading), 9, rt)) : E.value ? (t(), A(e(re), {
            key: 1,
            icon: "tabler:pencil",
            "aria-hidden": "true"
          })) : (t(), A(ke, {
            key: 2,
            field: i.field,
            value: i.value,
            name: i.name
          }, null, 8, ["field", "value", "name"]))
        ], 8, ut)) : i.heading !== void 0 ? (t(), u("span", {
          key: 2,
          id: e(x),
          dir: "auto"
        }, g(i.heading), 9, dt)) : (t(), A(ke, {
          key: 3,
          field: i.field,
          value: i.value,
          name: i.name
        }, null, 8, ["field", "value", "name"]))
      ]),
      _: 1
    }, 8, ["class", "aria-labelledby"]));
  }
});
let Se;
async function ct() {
  const { data: i } = await _a.get("/api/v1/user/me");
  return i.user?.id;
}
function oa() {
  const i = Se ?? ct();
  return Se = i, i.catch(() => {
    Se === i && (Se = void 0);
  }), i;
}
const vt = {
  class: "issue-streams",
  "aria-label": "Issue activity"
}, mt = ["id"], ft = {
  class: "issue-activity-filter",
  role: "group",
  "aria-label": "Show activity"
}, bt = {
  key: 1,
  role: "status",
  class: "kanban-issue-pending"
}, yt = {
  key: 2,
  role: "alert"
}, kt = {
  key: 3,
  role: "alert"
}, pt = {
  key: 4,
  class: "kanban-rich-empty"
}, gt = {
  key: 5,
  class: "issue-timeline"
}, ht = { class: "issue-comment-card" }, wt = { class: "issue-comment-head" }, xt = ["datetime", "title"], $t = ["title"], Ct = {
  key: 1,
  class: "issue-comment-actions"
}, Pt = {
  key: 0,
  class: "kx-notice issue-comment-confirm",
  role: "alert"
}, St = { class: "issue-event-text" }, zt = ["datetime", "title"], It = ["id"], At = {
  key: 0,
  role: "status"
}, Rt = {
  key: 1,
  role: "alert"
}, Et = { key: 2 }, qt = {
  key: 3,
  class: "issue-stream-list"
}, Dt = ["href", "onClick"], Lt = {
  key: 5,
  role: "status"
}, Mt = {
  key: 6,
  role: "alert"
}, Nt = { key: 7 }, Kt = {
  key: 8,
  class: "issue-stream-list"
}, Ot = ["href", "aria-label", "onClick"], Tt = { key: 1 }, Ft = /* @__PURE__ */ Re({
  __name: "IssueStreams",
  props: {
    work: {},
    board: {},
    item: {},
    schema: {},
    writable: { type: Boolean },
    locked: { type: Boolean },
    sequence: {},
    submit: { type: Function }
  },
  emits: ["open", "denied"],
  setup(i, { emit: T }) {
    const d = i, c = T, R = Oe(), w = [{ value: "activity", label: "Activity" }, { value: "relationships", label: "Relationships" }], y = O("activity"), x = O(""), E = se([]), C = O("all"), L = O(), f = O(), V = O(""), G = se([]), $ = O(Date.now());
    oa().then((s) => {
      L.value = s;
    }, () => {
    });
    const M = () => ({ item: { id: d.item.id }, limit: Je }), m = (s) => c("denied", s), h = $e(async (s) => {
      const n = await d.work.boardRead(d.board, "list_comments", { ...M(), after: s });
      return { rows: n.comments, after: n.after };
    }, (s) => s.id, m), D = $e(async (s) => {
      const n = await d.work.boardRead(d.board, "list_history", { ...M(), before: s });
      return { rows: n.entries, after: n.next };
    }, (s) => s.seq + ":" + s.n, m), N = $e((s) => Ka(d.work, d.board, {
      where: { field: "parent", op: "eq", value: d.item.id },
      order: [{ field: "rank", dir: "asc" }],
      limit: Je,
      after: s
    }), (s) => s.id, m), K = $e(async (s) => {
      const n = await d.work.boardRead(d.board, "list_links", { ...M(), after: s });
      return { rows: n.links, after: n.after };
    }, (s) => JSON.stringify([s.type, s.source, s.target]), m), H = la(() => [
      ...h.rows.value.map((s) => s.author),
      ...D.rows.value.map((s) => s.actor)
    ]), ie = P(() => K.rows.value.map((s) => {
      const n = "item" in s.source && s.source.board === d.board && s.source.item === d.item.id, l = d.schema.relation_types.find((I) => I.id === s.type);
      return { label: (n ? l?.outward : l?.inward) ?? s.type, peer: n ? s.target : s.source };
    }));
    function J(s, n = !1) {
      y.value = s;
      const l = (I) => {
        (n || !I.loaded.value && !I.pending.value) && I.load();
      };
      s === "activity" && (l(h), l(D)), s === "relationships" && (l(N), l(K));
    }
    pe(() => d.item.id, () => {
      for (const s of [h, D, N, K]) s.reset();
      x.value = "", E.value = [], f.value = void 0, J("activity");
    }, { immediate: !0 }), pe(() => d.sequence, () => {
      $.value = Date.now(), J(y.value, !0);
    });
    async function F() {
      const s = x.value.trim();
      if (d.locked || !d.writable || !s) return;
      const n = s.includes("@") ? E.value : [];
      await d.submit([{ op: "comment", item: d.item.id, body: s, ...n.length ? { mentions: n } : {} }], () => {
        x.value = "", E.value = [], h.load();
      });
    }
    const B = P(() => {
      const s = [];
      if (C.value !== "history")
        for (const n of h.rows.value) s.push({ kind: "comment", at: n.created_at, key: "c" + n.id, comment: n });
      if (C.value !== "comments")
        for (const n of D.rows.value)
          n.kind.startsWith("comment") || s.push({ kind: "history", at: n.at, key: "h" + n.seq + ":" + n.n, entry: n });
      return s.sort((n, l) => n.at.localeCompare(l.at));
    });
    function p(s) {
      f.value = s.id, V.value = s.body, G.value = s.mentions ?? [];
    }
    async function le(s) {
      const n = V.value.trim();
      d.locked || !n || await d.submit([{ op: "comment", item: d.item.id, comment: s.id, body: n, mentions: G.value }], () => {
        f.value = void 0, h.load();
      });
    }
    const de = O();
    async function ue(s) {
      d.locked || await d.submit([{ op: "comment", item: d.item.id, comment: s.id, delete: !0 }], () => {
        de.value = void 0, h.load();
      });
    }
    function Y(s, n, l = d.board) {
      s.ctrlKey || s.metaKey || s.shiftKey || s.altKey || (s.preventDefault(), d.locked || c("open", n, l));
    }
    function be(s) {
      return s.kind === "state" ? "Changed status" : s.field ? "Changed " + (d.schema.fields.find((n) => n.code === s.field)?.title ?? s.field) : s.kind === "approval.recorded" ? "Recorded an approval" : s.kind === "created" ? "Created the issue" : s.kind.replace(/[._]/g, " ");
    }
    return (s, n) => (t(), u("section", vt, [
      k(Ma, {
        value: y.value,
        label: "Issue sections",
        items: w.map((l) => ({ ...l, controls: e(R) + "-" + l.value })),
        "onUpdate:value": J
      }, null, 8, ["value", "items"]),
      y.value === "activity" ? (t(), u("div", {
        key: 0,
        id: e(R) + "-activity",
        role: "tabpanel",
        "aria-label": "Activity",
        class: "issue-activity"
      }, [
        b("div", ft, [
          (t(), u(X, null, te(["all", "comments", "history"], (l) => k(e(S), {
            key: l,
            type: "button",
            text: "",
            size: "small",
            severity: "secondary",
            label: l === "all" ? "All" : l === "comments" ? "Comments" : "History",
            "aria-pressed": C.value === l,
            onClick: (I) => C.value = l
          }, null, 8, ["label", "aria-pressed", "onClick"])), 64))
        ]),
        C.value !== "comments" && e(D).after.value ? (t(), A(e(S), {
          key: 0,
          text: "",
          size: "small",
          label: "Show earlier activity",
          loading: e(D).pending.value,
          onClick: n[0] || (n[0] = (l) => e(D).load(!0))
        }, null, 8, ["loading"])) : v("", !0),
        e(h).pending.value && !e(h).loaded.value || e(D).pending.value && !e(D).loaded.value ? (t(), u("p", bt, "Loading activity…")) : v("", !0),
        e(h).error.value ? (t(), u("div", yt, [
          ae(g(e(oe)(e(h).error.value).message) + " ", 1),
          k(e(S), {
            text: "",
            size: "small",
            label: "Retry comments",
            onClick: n[1] || (n[1] = (l) => e(h).retry())
          })
        ])) : v("", !0),
        e(D).error.value ? (t(), u("div", kt, [
          ae(g(e(oe)(e(D).error.value).message) + " ", 1),
          k(e(S), {
            text: "",
            size: "small",
            label: "Retry history",
            onClick: n[2] || (n[2] = (l) => e(D).retry())
          })
        ])) : e(h).loaded.value && e(D).loaded.value && !B.value.length ? (t(), u("p", pt, g(C.value === "history" ? "No history yet." : "No comments yet."), 1)) : v("", !0),
        B.value.length ? (t(), u("ol", gt, [
          (t(!0), u(X, null, te(B.value, (l) => (t(), u("li", {
            key: l.key,
            class: ta(l.kind === "comment" ? "issue-comment-entry" : "issue-event-entry")
          }, [
            l.kind === "comment" ? (t(), u(X, { key: 0 }, [
              k(Na, {
                id: l.comment.author,
                name: e(H)(l.comment.author)
              }, null, 8, ["id", "name"]),
              b("div", ht, [
                b("div", wt, [
                  b("strong", null, g(e(H)(l.comment.author) ?? "Person unavailable"), 1),
                  b("time", {
                    datetime: l.comment.created_at,
                    title: e(De)(l.comment.created_at)
                  }, g(e(Ce)(l.comment.created_at, $.value)), 9, xt),
                  l.comment.edited_at ? (t(), u("span", {
                    key: 0,
                    class: "issue-comment-edited",
                    title: "Edited " + e(De)(l.comment.edited_at)
                  }, "edited", 8, $t)) : v("", !0),
                  i.writable && L.value === l.comment.author && f.value !== l.comment.id ? (t(), u("span", Ct, [
                    k(e(S), {
                      type: "button",
                      text: "",
                      size: "small",
                      severity: "secondary",
                      label: "Edit",
                      "aria-label": "Edit comment from " + e(Ce)(l.comment.created_at, $.value),
                      disabled: i.locked,
                      onClick: (I) => p(l.comment)
                    }, null, 8, ["aria-label", "disabled", "onClick"]),
                    k(e(S), {
                      type: "button",
                      text: "",
                      size: "small",
                      severity: "secondary",
                      label: "Delete",
                      "aria-label": "Delete comment from " + e(Ce)(l.comment.created_at, $.value),
                      disabled: i.locked,
                      onClick: (I) => de.value = l.comment.id
                    }, null, 8, ["aria-label", "disabled", "onClick"])
                  ])) : v("", !0)
                ]),
                de.value === l.comment.id ? (t(), u("div", Pt, [
                  n[16] || (n[16] = b("span", null, "Delete this comment?", -1)),
                  k(e(S), {
                    type: "button",
                    size: "small",
                    severity: "danger",
                    label: "Delete comment",
                    disabled: i.locked,
                    onClick: (I) => ue(l.comment)
                  }, null, 8, ["disabled", "onClick"]),
                  k(e(S), {
                    type: "button",
                    size: "small",
                    text: "",
                    severity: "secondary",
                    label: "Keep",
                    onClick: n[3] || (n[3] = (I) => de.value = void 0)
                  })
                ])) : v("", !0),
                f.value === l.comment.id ? (t(), A(aa, {
                  key: 1,
                  modelValue: V.value,
                  "onUpdate:modelValue": n[5] || (n[5] = (I) => V.value = I),
                  mentions: G.value,
                  "onUpdate:mentions": n[6] || (n[6] = (I) => G.value = I),
                  label: "Edit comment",
                  "submit-label": "Save",
                  autofocus: "",
                  disabled: i.locked,
                  onSubmit: (I) => le(l.comment),
                  onCancel: n[7] || (n[7] = (I) => f.value = void 0)
                }, {
                  actions: _(() => [
                    k(e(S), {
                      type: "button",
                      text: "",
                      size: "small",
                      severity: "secondary",
                      label: "Cancel",
                      onClick: n[4] || (n[4] = (I) => f.value = void 0)
                    }),
                    k(e(S), {
                      type: "button",
                      size: "small",
                      label: "Save",
                      disabled: i.locked || !V.value.trim(),
                      onClick: (I) => le(l.comment)
                    }, null, 8, ["disabled", "onClick"])
                  ]),
                  _: 2
                }, 1032, ["modelValue", "mentions", "disabled", "onSubmit"])) : (t(), A(sa, {
                  key: 2,
                  source: l.comment.body
                }, null, 8, ["source"]))
              ])
            ], 64)) : (t(), u(X, { key: 1 }, [
              n[18] || (n[18] = b("span", {
                class: "issue-event-dot",
                "aria-hidden": "true"
              }, null, -1)),
              b("span", St, [
                b("strong", null, g(e(H)(l.entry.actor) ?? "Person unavailable"), 1),
                ae(" " + g(be(l.entry).charAt(0).toLowerCase() + be(l.entry).slice(1)) + " ", 1),
                l.entry.kind !== "created" && (l.entry.before != null || l.entry.after != null) ? (t(), u(X, { key: 0 }, [
                  k(ke, {
                    value: l.entry.before,
                    name: e(H)
                  }, null, 8, ["value", "name"]),
                  n[17] || (n[17] = b("span", { "aria-label": "changed to" }, "→", -1)),
                  k(ke, {
                    value: l.entry.after,
                    name: e(H)
                  }, null, 8, ["value", "name"])
                ], 64)) : v("", !0),
                b("time", {
                  datetime: l.entry.at,
                  title: e(De)(l.entry.at)
                }, g(e(Ce)(l.entry.at, $.value)), 9, zt)
              ])
            ], 64))
          ], 2))), 128))
        ])) : v("", !0),
        C.value !== "history" && e(h).after.value ? (t(), A(e(S), {
          key: 6,
          text: "",
          label: "Load more comments",
          size: "small",
          loading: e(h).pending.value,
          onClick: n[8] || (n[8] = (l) => e(h).load(!0))
        }, null, 8, ["loading"])) : v("", !0),
        i.writable && C.value !== "history" ? (t(), u("form", {
          key: 7,
          class: "issue-comment",
          onSubmit: Me(F, ["prevent"])
        }, [
          k(aa, {
            modelValue: x.value,
            "onUpdate:modelValue": n[9] || (n[9] = (l) => x.value = l),
            mentions: E.value,
            "onUpdate:mentions": n[10] || (n[10] = (l) => E.value = l),
            label: "Add a comment",
            placeholder: "Add a comment…",
            "submit-label": "Comment",
            compact: "",
            disabled: i.locked,
            onSubmit: F,
            onCancel: n[11] || (n[11] = (l) => x.value = "")
          }, {
            actions: _(() => [
              k(e(S), {
                type: "submit",
                label: "Comment",
                "aria-label": "Post comment",
                size: "small",
                disabled: i.locked || !x.value.trim()
              }, null, 8, ["disabled"])
            ]),
            _: 1
          }, 8, ["modelValue", "mentions", "disabled"])
        ], 32)) : v("", !0)
      ], 8, mt)) : y.value === "relationships" ? (t(), u("div", {
        key: 1,
        id: e(R) + "-relationships",
        role: "tabpanel",
        "aria-label": "Relationships"
      }, [
        n[19] || (n[19] = b("h3", null, "Child issues", -1)),
        e(N).pending.value && !e(N).loaded.value ? (t(), u("p", At, "Loading child issues…")) : v("", !0),
        e(N).error.value ? (t(), u("div", Rt, [
          ae(g(e(oe)(e(N).error.value).message) + " ", 1),
          k(e(S), {
            text: "",
            size: "small",
            label: "Retry child issues",
            onClick: n[12] || (n[12] = (l) => e(N).retry())
          })
        ])) : e(N).loaded.value && !e(N).rows.value.length ? (t(), u("p", Et, "No child issues.")) : v("", !0),
        e(N).rows.value.length ? (t(), u("ul", qt, [
          (t(!0), u(X, null, te(e(N).rows.value, (l) => (t(), u("li", {
            key: l.id
          }, [
            b("a", {
              class: "kanban-issue-link",
              href: e(Ne) + "/" + e(Ke)(i.board, l.id),
              onClick: (I) => Y(I, l.id)
            }, g(l.key) + " · " + g(e(Ie)(l)), 9, Dt),
            b("small", null, g(e(Ae)(i.schema, l)), 1)
          ]))), 128))
        ])) : v("", !0),
        e(N).after.value ? (t(), A(e(S), {
          key: 4,
          text: "",
          label: "Load more children",
          size: "small",
          loading: e(N).pending.value,
          onClick: n[13] || (n[13] = (l) => e(N).load(!0))
        }, null, 8, ["loading"])) : v("", !0),
        n[20] || (n[20] = b("h3", null, "Linked issues", -1)),
        e(K).pending.value && !e(K).loaded.value ? (t(), u("p", Lt, "Loading links…")) : v("", !0),
        e(K).error.value ? (t(), u("div", Mt, [
          ae(g(e(oe)(e(K).error.value).message) + " ", 1),
          k(e(S), {
            text: "",
            size: "small",
            label: "Retry links",
            onClick: n[14] || (n[14] = (l) => e(K).retry())
          })
        ])) : e(K).loaded.value && !ie.value.length ? (t(), u("p", Nt, "No linked issues.")) : v("", !0),
        ie.value.length ? (t(), u("ul", Kt, [
          (t(!0), u(X, null, te(ie.value, (l, I) => (t(), u("li", { key: I }, [
            ae(g(l.label) + " ", 1),
            "item" in l.peer ? (t(), u("a", {
              key: 0,
              class: "kanban-issue-link",
              href: e(Ne) + "/" + e(Ke)(l.peer.board, l.peer.item),
              "aria-label": l.label + ", open linked issue " + (I + 1),
              onClick: (ye) => Y(ye, l.peer.item, l.peer.board)
            }, "Open issue", 8, Ot)) : (t(), u("span", Tt, "Unavailable issue"))
          ]))), 128))
        ])) : v("", !0),
        e(K).after.value ? (t(), A(e(S), {
          key: 9,
          text: "",
          label: "Load more links",
          size: "small",
          loading: e(K).pending.value,
          onClick: n[15] || (n[15] = (l) => e(K).load(!0))
        }, null, 8, ["loading"])) : v("", !0)
      ], 8, It)) : v("", !0)
    ]));
  }
}), fe = 320, Le = 760, Bt = 320;
function Vt(i) {
  const T = O(480), d = O(Le), c = P(() => Math.max(fe, Math.min(d.value, T.value)));
  let R, w = !1, y = !1, x;
  function E() {
    if (R)
      try {
        localStorage.setItem(R, String(T.value));
      } catch {
      }
  }
  async function C() {
    try {
      const m = await oa();
      if (!m) return;
      if (R = "work-kanban.issue-panel-width." + m, y) E();
      else {
        const h = Number(localStorage.getItem(R));
        Number.isFinite(h) && h >= fe && h <= Le && (T.value = h);
      }
    } catch {
    }
  }
  pe(i, (m, h, D) => {
    if (!m) return;
    const N = (H) => {
      d.value = Math.max(fe, Math.min(Le, H - Bt));
    }, K = new ResizeObserver(([H]) => N(H.contentRect.width));
    K.observe(m), D(() => K.disconnect()), w || (w = !0, C());
  }, { immediate: !0, flush: "post" });
  function L(m) {
    T.value = Math.max(fe, Math.min(d.value, Math.round(m))), y = !0;
  }
  function f() {
    const m = i();
    return m && getComputedStyle(m).direction === "rtl" ? -1 : 1;
  }
  function V(m) {
    if (m.button !== 0 || !m.isPrimary) return;
    const h = m.currentTarget;
    h.focus({ preventScroll: !0 }), h.setPointerCapture(m.pointerId), x = { id: m.pointerId, x: m.clientX, width: c.value, direction: f() }, m.preventDefault();
  }
  function G(m) {
    x?.id === m.pointerId && L(x.width + (x.x - m.clientX) * x.direction);
  }
  function $(m) {
    x?.id === m.pointerId && (x = void 0, y && E());
  }
  function M(m) {
    const h = (m.shiftKey ? 64 : 16) * f(), D = {
      ArrowLeft: c.value + h,
      ArrowRight: c.value - h,
      Home: fe,
      End: d.value
    };
    Object.hasOwn(D, m.key) && (m.preventDefault(), L(D[m.key]), E());
  }
  return { width: c, minimum: fe, available: d, start: V, move: G, stop: $, key: M };
}
const Ut = ["data-full-page", "role", "aria-labelledby"], jt = ["aria-controls", "aria-valuemin", "aria-valuemax", "aria-valuenow"], Wt = ["id", "data-scrolled"], Ht = { class: "kx-drawer-h kanban-issue-header" }, Xt = ["id"], Gt = ["title"], Jt = { class: "kanban-issue-header-actions" }, Yt = { class: "kx-drawer-b kanban-issue-body" }, Qt = {
  key: 0,
  class: "kx-notice error kanban-issue-problem",
  role: "alert"
}, Zt = {
  key: 0,
  class: "kanban-issue-breadcrumb",
  "aria-label": "Parent issue"
}, _t = ["href", "aria-disabled"], ei = {
  key: 2,
  class: "kanban-issue-pending",
  role: "status"
}, ai = {
  key: 2,
  class: "kanban-issue-title kx-title",
  dir: "auto"
}, ti = {
  key: 3,
  class: "kx-notice error kanban-issue-problem",
  role: "alert"
}, ii = { key: 0 }, li = { class: "kanban-issue-fields" }, ni = {
  key: 0,
  class: "kanban-status-anchor"
}, si = ["data-status-tone"], oi = { class: "kanban-status-options" }, ui = ["id"], ri = {
  key: 2,
  class: "kanban-issue-approval"
}, di = { key: 0 }, ci = { class: "kx-head-sub" }, vi = { class: "kanban-issue-form-actions" }, mi = { class: "kanban-issue-fields" }, fi = { class: "kx-head-sub" }, bi = {
  key: 7,
  class: "kanban-issue-description",
  "aria-label": "Description"
}, yi = { class: "kx-head-sub" }, zi = /* @__PURE__ */ Re({
  __name: "IssueDrawer",
  props: {
    board: {},
    schema: {},
    work: {},
    issue: {},
    sequence: {},
    plannedMove: {},
    fullPage: { type: Boolean },
    copyStatus: {},
    surface: {},
    summaryItem: {},
    summaryAssignee: {},
    initialIssue: { type: Function }
  },
  emits: ["close", "open", "copy", "changed", "denied", "moveFinished", "fullPage"],
  setup(i, { expose: T, emit: d }) {
    const c = i, R = d, w = se(), y = se(), x = O(!1), E = se(), C = se(), L = se(), f = Vt(() => c.surface), V = O(), G = O(!1), $ = O(), M = O(!1);
    function m(a) {
      M.value = a.currentTarget.scrollTop > 0;
    }
    const h = Oe(), D = ea(), N = ea(), K = Sa(/* @__PURE__ */ new Map()), H = P(() => c.issue ? K.get(c.issue) : void 0), ie = P(() => H.value?.saving ?? !1), J = P(() => H.value?.command.uncertain ?? !1), F = P(() => ie.value || J.value), B = P(() => Oa(c.schema)), p = P(() => {
      const a = c.summaryItem;
      if (w.value?.item.id === c.issue) return w.value?.item;
      if (!a || a.id !== c.issue || me(C.value)) return;
      const { id: r, key: o, type: z, state: j, version: W, parent: Z } = a, q = { title: Ta(a) };
      Object.hasOwn(a.values, "assignee") && (q.assignee = Ye(a.values.assignee));
      const ee = Object.fromEntries(Object.keys(q).map((we) => [we, "visible"]));
      return { id: r, key: o, type: z, state: j, version: W, parent: Z, values: q, value_states: ee };
    }), le = P(() => B.value.item_types.find((a) => a.id === p.value?.type)), de = P(() => B.value.processes.find((a) => a.id === le.value?.process)), ue = P(() => de.value?.states.find((a) => a.id === p.value?.state)), Y = P(() => p.value ? Fa(B.value, p.value) : []), be = P(() => Y.value.filter((a) => w.value?.field_edit?.[a.code] === "editable")), s = P(() => Y.value.filter((a) => Ba(a) || ue.value?.require?.includes(a.code))), n = P(() => Y.value.filter((a) => !s.value.includes(a))), l = P(() => w.value ? Va(B.value, w.value) : []), I = P(() => Y.value.find((a) => a.code === "title") ?? Y.value.find((a) => a.code === "name")), ye = P(() => Y.value.find((a) => a.code === "description")), ua = P(() => s.value.filter((a) => !["title", "name", "description"].includes(a.code))), Q = se(), ne = P(() => c.board.access.write && w.value?.access.write === !0), ra = P(() => c.summaryAssignee && Ye(c.summaryItem?.values.assignee));
    function Te(a) {
      const r = ra.value, o = ia(a);
      if (r && o?.id === r.id && o.kind === r.kind) return c.summaryAssignee;
    }
    const da = la(() => [
      ...Y.value.filter((a) => a.type === "principal" || a.form === "principal").map((a) => p.value?.values[a.code]),
      ...p.value?.gate?.approvals.map((a) => a.principal) ?? []
    ].filter((a) => !Te(a))), ca = (a) => Te(a) ?? da(a), U = O(), va = P(() => B.value.fields.filter((a) => U.value?.fields.includes(a.code))), ma = P(() => c.plannedMove?.operations.find((a) => a.op === "transition"));
    function Fe() {
      w.value = void 0, y.value = void 0, U.value = void 0, Q.value = void 0;
    }
    function Be(a) {
      me(a) && (D(), N(), Fe(), x.value = !1, C.value = a, R("denied", a));
    }
    async function Ve(a) {
      const r = N();
      if (E.value = void 0, y.value = void 0, !!a)
        try {
          const o = await _e(c.work, c.board.board_id, a);
          r() && (y.value = o.item);
        } catch (o) {
          r() && !me(o) && (E.value = o);
        }
    }
    async function ce(a, r = !1) {
      const o = c.issue;
      if (!o) return;
      const z = D();
      x.value = !0, C.value = void 0;
      try {
        const j = c.board.board_id, W = c.board.access.write, q = await ((r ? c.initialIssue?.(j, o, W, a) : void 0) ?? _e(c.work, j, o, W, a));
        if (!z()) return;
        w.value = q, !q.access.write && !J.value && (U.value = void 0, Q.value = void 0), (a === void 0 || y.value?.id !== q.item.parent) && Ve(q.item.parent);
        const ee = ma.value;
        if (ee && ee.item === o && !U.value) {
          const we = ja(q.transitions).find((xe) => xe.id === ee.transition && xe.region === ee.region);
          we ? Xe(we, c.plannedMove?.operations.map((xe) => ({ ...xe }))) : L.value = new Error("This issue cannot move to that status. Review its workflow and try again.");
        }
      } catch (j) {
        z() && (C.value = j, Be(j));
      } finally {
        z() && (x.value = !1);
      }
    }
    T({
      openedItem: P(() => w.value?.item),
      refresh: (a) => {
        if (c.issue && !me(C.value)) return ce(a);
      }
    });
    function fa(a) {
      D(), N(), V.value?.hide(), Fe(), x.value = !1, E.value = void 0, C.value = void 0, L.value = H.value?.problem, a && (ce(c.sequence, !0), ze(() => {
        $.value?.focus({ preventScroll: !0 });
        const r = $.value?.parentElement;
        r && (r.scrollTop = 0);
      }));
    }
    pe(
      [() => c.issue, () => c.sequence, () => c.board.access.write, () => c.plannedMove],
      ([a, r, o, z], [j, W, Z, q]) => {
        a !== j ? fa(a) : a && (r !== W || o !== Z || z && z !== q) && ce(r);
      },
      { immediate: !0 }
    ), za(() => {
      D(), N();
    });
    function Ue(a, r) {
      F.value || R("open", a, r);
    }
    function ba(a) {
      a.ctrlKey || a.metaKey || a.shiftKey || a.altKey || (a.preventDefault(), y.value && Ue(y.value.id));
    }
    function je() {
      F.value || R("close");
    }
    function ya() {
      $.value?.focus({ preventScroll: !0 }), ce();
    }
    function ka(a) {
      a.defaultPrevented || F.value || (G.value ? V.value?.hide() : U.value ? Ee() : je());
    }
    function pa(a) {
      !p.value || !We(a) || F.value || U.value || Q.value || (Q.value = { field: a.code, item: p.value, value: p.value.values[a.code] }, L.value = void 0);
    }
    function We(a) {
      return ne.value && be.value.includes(a);
    }
    function ge(a) {
      const r = Q.value, o = r?.field === a.code;
      return {
        field: a,
        value: o ? r.value : p.value?.values[a.code],
        editable: We(a),
        editing: o,
        saving: F.value || !!U.value,
        board: c.board.board_id,
        work: c.work,
        name: ca,
        onEdit: () => pa(a),
        onInput: ga,
        onCommit: ha,
        onCancel: he
      };
    }
    function ga(a) {
      Q.value && (Q.value = { ...Q.value, value: a });
    }
    function he() {
      Q.value = void 0, L.value = void 0;
    }
    async function ha() {
      const a = Q.value;
      if (!a || F.value) return;
      if (!be.value.some((o) => o.code === a.field)) return he();
      const r = Wa(a.item.values, { [a.field]: a.value }, [a.field]);
      if (!r.values && !r.clear) return he();
      await ve([{ op: "set", item: a.item.id, expect_version: a.item.version, ...r }], he);
    }
    function Ee() {
      U.value = void 0, L.value = void 0, c.plannedMove && R("moveFinished");
    }
    function He(a) {
      return [h, "transition", a.id, a.region].filter(Boolean).join("-");
    }
    function wa(a) {
      V.value?.hide(), Xe(a);
    }
    function xa() {
      V.value?.hide(), p.value && ve([{ op: "approve", item: p.value.id, visit: p.value.visit, decision: "approve" }]);
    }
    async function ve(a, r, o = !1) {
      if (!ne.value || ie.value || !p.value || J.value && !o) return !1;
      const z = p.value.id, j = c.board.board_id, W = H.value ?? {
        command: new Ha((q) => Ja(c.work, j, q)),
        saving: !1,
        success: r
      };
      K.set(z, { ...W, saving: !0 }), L.value = void 0;
      let Z;
      try {
        const q = await W.command.submit({ ops: a }), ee = q.seq ?? q.as_of;
        return c.issue === z && (W.success?.(), await ce(ee)), R("changed", ee), !0;
      } catch (q) {
        return Z = q, c.issue === z && (L.value = q, me(q) && (w.value && (w.value = { ...w.value, access: { ...w.value.access, write: !1 }, field_edit: void 0 }), await ce())), me(q) && R("denied", q), !1;
      } finally {
        W.command.uncertain ? K.set(z, { ...W, saving: !1, problem: Z }) : K.delete(z);
      }
    }
    async function $a() {
      J.value && await ve([], void 0, !0);
    }
    function Xe(a, r) {
      if (!w.value || !ne.value || F.value) return;
      const o = Xa(B.value, w.value, a.id, a.region);
      if (!o) return;
      const z = w.value.item, [j, ...W] = r ?? [{ op: "transition", item: z.id, transition: a.id, region: a.region }], Z = [{ ...j, expect_version: z.version }, ...W];
      !o.length && !r ? ve(Z) : U.value = { fields: o.map((q) => q.code), values: {}, operations: Z };
    }
    function Ca() {
      const a = U.value;
      if (!a || !ne.value || F.value || a.fields.some((z) => !Ga(a.values[z]))) return;
      const [r, ...o] = a.operations;
      ve([{ ...r, values: a.values }, ...o], Ee);
    }
    return (a, r) => i.issue ? (t(), u("aside", {
      key: 0,
      class: "kx-drawer kanban-issue-drawer",
      "data-full-page": i.fullPage || void 0,
      style: Aa({ "--kanban-issue-width": e(f).width.value + "px" }),
      role: i.fullPage ? "region" : "dialog",
      "aria-labelledby": e(h) + "-identity",
      onKeydown: Ia(ka, ["esc"])
    }, [
      i.fullPage ? v("", !0) : (t(), u("div", {
        key: 0,
        class: "kanban-issue-resizer",
        role: "separator",
        tabindex: "0",
        "aria-label": "Issue panel width",
        "aria-orientation": "vertical",
        "aria-controls": e(h) + "-panel",
        "aria-valuemin": e(f).minimum,
        "aria-valuemax": e(f).available.value,
        "aria-valuenow": e(f).width.value,
        onPointerdown: r[0] || (r[0] = //@ts-ignore
        (...o) => e(f).start && e(f).start(...o)),
        onPointermove: r[1] || (r[1] = //@ts-ignore
        (...o) => e(f).move && e(f).move(...o)),
        onPointerup: r[2] || (r[2] = //@ts-ignore
        (...o) => e(f).stop && e(f).stop(...o)),
        onPointercancel: r[3] || (r[3] = //@ts-ignore
        (...o) => e(f).stop && e(f).stop(...o)),
        onLostpointercapture: r[4] || (r[4] = //@ts-ignore
        (...o) => e(f).stop && e(f).stop(...o)),
        onKeydown: r[5] || (r[5] = //@ts-ignore
        (...o) => e(f).key && e(f).key(...o))
      }, null, 40, jt)),
      b("div", {
        id: e(h) + "-panel",
        class: "kanban-issue-scroll",
        "data-scrolled": M.value || void 0,
        onScrollPassive: m
      }, [
        b("header", Ht, [
          p.value ? (t(), A(Ua, {
            key: 0,
            type: p.value.type,
            label: le.value?.title
          }, null, 8, ["type", "label"])) : v("", !0),
          b("div", {
            id: e(h) + "-identity",
            ref_key: "header",
            ref: $,
            class: "kx-drawer-title kx-focus-outline kanban-issue-identity",
            tabindex: "-1"
          }, [
            b("span", null, g(p.value?.key ?? "Issue details"), 1)
          ], 8, Xt),
          le.value ? (t(), u("span", {
            key: 1,
            class: "kanban-issue-kind kx-head-sub",
            title: le.value.title
          }, g(le.value.title), 9, Gt)) : v("", !0),
          b("div", Jt, [
            p.value ? (t(), A(e(S), {
              key: 0,
              type: "button",
              severity: "secondary",
              text: "",
              class: "kanban-icon-action",
              "aria-label": i.fullPage ? "Open side panel" : "Open full page",
              title: i.fullPage ? "Open side panel" : "Open full page",
              disabled: F.value,
              onClick: r[6] || (r[6] = (o) => R("fullPage", !i.fullPage))
            }, {
              icon: _(() => [
                k(e(re), {
                  icon: i.fullPage ? "tabler:layout-sidebar-right" : "tabler:maximize",
                  "aria-hidden": "true"
                }, null, 8, ["icon"])
              ]),
              _: 1
            }, 8, ["aria-label", "title", "disabled"])) : v("", !0),
            p.value ? (t(), A(e(S), {
              key: 1,
              type: "button",
              severity: "secondary",
              text: "",
              class: "kanban-icon-action",
              "aria-label": "Copy link",
              title: i.copyStatus || "Copy link",
              onClick: r[7] || (r[7] = (o) => R("copy"))
            }, {
              icon: _(() => [
                k(e(re), {
                  icon: i.copyStatus === "Issue link copied." ? "tabler:check" : "tabler:link",
                  "aria-hidden": "true"
                }, null, 8, ["icon"])
              ]),
              _: 1
            }, 8, ["title"])) : v("", !0),
            k(e(S), {
              type: "button",
              severity: "secondary",
              text: "",
              class: "kanban-icon-action",
              "aria-label": "Close issue details",
              title: "Close issue details",
              disabled: F.value,
              onClick: je
            }, {
              icon: _(() => [
                k(e(re), {
                  icon: "tabler:x",
                  "aria-hidden": "true"
                })
              ]),
              _: 1
            }, 8, ["disabled"])
          ])
        ]),
        b("div", Yt, [
          C.value ? (t(), u("div", Qt, [
            ae(g(e(oe)(C.value, B.value).message) + " ", 1),
            k(e(S), {
              type: "button",
              text: "",
              size: "small",
              label: "Retry issue",
              onClick: ya
            })
          ])) : v("", !0),
          x.value && !p.value ? (t(), A(Qe, {
            key: 1,
            variant: "issue",
            label: "Loading issue…"
          })) : v("", !0),
          p.value ? (t(), u(X, { key: 2 }, [
            p.value.parent ? (t(), u("nav", Zt, [
              k(e(re), {
                icon: "tabler:hierarchy-2",
                "aria-hidden": "true"
              }),
              y.value ? (t(), u("a", {
                key: 0,
                class: "kanban-issue-link",
                href: e(Ne) + "/" + e(Ke)(i.board.board_id, y.value.id),
                "aria-disabled": F.value || void 0,
                onClick: ba
              }, g(y.value.key) + " · " + g(e(Ie)(y.value)), 9, _t)) : E.value ? (t(), u(X, { key: 1 }, [
                r[12] || (r[12] = b("span", null, "Parent issue could not be loaded.", -1)),
                k(e(S), {
                  type: "button",
                  text: "",
                  size: "small",
                  label: "Retry parent",
                  onClick: r[8] || (r[8] = (o) => Ve(p.value.parent))
                })
              ], 64)) : (t(), u("span", ei, "Loading parent issue…"))
            ])) : v("", !0),
            I.value ? (t(), A(Pe, qe({ key: 1 }, ge(I.value), {
              heading: e(Ie)(p.value)
            }), null, 16, ["heading"])) : (t(), u("h2", ai, g(e(Ie)(p.value)), 1)),
            L.value ? (t(), u("div", ti, [
              ae(g(e(oe)(L.value, B.value).message) + " ", 1),
              e(oe)(L.value, B.value).code ? (t(), u("small", ii, g(e(oe)(L.value, B.value).code), 1)) : v("", !0),
              J.value ? (t(), A(e(S), {
                key: 1,
                type: "button",
                text: "",
                size: "small",
                label: "Retry change",
                loading: ie.value,
                onClick: $a
              }, null, 8, ["loading"])) : v("", !0)
            ])) : v("", !0),
            b("dl", li, [
              b("div", null, [
                r[13] || (r[13] = b("dt", { class: "kx-head-sub" }, "Status", -1)),
                b("dd", null, [
                  ne.value && (l.value.length || p.value.gate?.can_approve) ? (t(), u("div", ni, [
                    k(e(S), {
                      type: "button",
                      size: "small",
                      severity: "secondary",
                      class: "kanban-status-trigger",
                      "aria-label": "Status: " + e(Ae)(B.value, p.value),
                      "aria-haspopup": "dialog",
                      "aria-expanded": G.value,
                      disabled: F.value || !!U.value,
                      onClick: r[9] || (r[9] = Me((o) => V.value?.toggle(o), ["stop"]))
                    }, {
                      default: _(() => [
                        b("span", {
                          class: "kanban-column-signal",
                          "data-status-tone": e(Ze)(ue.value),
                          "aria-hidden": "true"
                        }, null, 8, si),
                        b("span", null, g(e(Ae)(B.value, p.value)), 1),
                        k(e(re), {
                          icon: "tabler:chevron-down",
                          "aria-hidden": "true"
                        })
                      ]),
                      _: 1
                    }, 8, ["aria-label", "aria-expanded", "disabled"]),
                    k(e(Ya), {
                      ref_key: "statusPopover",
                      ref: V,
                      "append-to": "self",
                      "aria-label": "Change status",
                      pt: { root: { class: "kanban-status-popover" } },
                      onShow: r[10] || (r[10] = (o) => G.value = !0),
                      onHide: r[11] || (r[11] = (o) => G.value = !1)
                    }, {
                      default: _(() => [
                        b("ul", oi, [
                          (t(!0), u(X, null, te(l.value, ({ edge: o, reason: z }, j) => (t(), u("li", {
                            key: o.id + ":" + (o.region ?? "")
                          }, [
                            k(e(S), {
                              type: "button",
                              text: "",
                              severity: "secondary",
                              size: "small",
                              label: o.name,
                              autofocus: j === 0,
                              "aria-disabled": z ? !0 : void 0,
                              "aria-describedby": z ? He(o) : void 0,
                              onClick: (W) => !z && wa(o)
                            }, null, 8, ["label", "autofocus", "aria-disabled", "aria-describedby", "onClick"]),
                            z ? (t(), u("small", {
                              key: 0,
                              id: He(o)
                            }, g(z), 9, ui)) : v("", !0)
                          ]))), 128))
                        ]),
                        p.value.gate?.can_approve ? (t(), A(e(S), {
                          key: 0,
                          type: "button",
                          text: "",
                          severity: "secondary",
                          size: "small",
                          label: "Approve",
                          onClick: xa
                        })) : v("", !0)
                      ]),
                      _: 1
                    }, 512)
                  ])) : (t(), A(Qa, {
                    key: 1,
                    label: e(Ae)(B.value, p.value),
                    tone: e(Ze)(ue.value)
                  }, null, 8, ["label", "tone"])),
                  p.value.gate ? (t(), u("small", ri, [
                    ae(g(p.value.gate.approvals.filter((o) => o.decision === "approve").length) + " approvals", 1),
                    ue.value?.release_when?.approvals ? (t(), u("span", di, " of " + g(ue.value.release_when.approvals.min) + " required", 1)) : v("", !0)
                  ])) : v("", !0)
                ])
              ]),
              (t(!0), u(X, null, te(ua.value, (o) => (t(), u("div", {
                key: o.code
              }, [
                b("dt", ci, g(o.title), 1),
                b("dd", null, [
                  k(Pe, qe({ ref_for: !0 }, ge(o)), null, 16)
                ])
              ]))), 128))
            ]),
            x.value && !w.value ? (t(), A(Qe, {
              key: 4,
              variant: "issue",
              label: "Loading issue details…"
            })) : v("", !0),
            U.value ? (t(), u("form", {
              key: 5,
              class: "kanban-issue-edit",
              onSubmit: Me(Ca, ["prevent"])
            }, [
              r[14] || (r[14] = b("h3", null, "Confirm status change", -1)),
              (t(!0), u(X, null, te(va.value, (o) => (t(), A(na, {
                key: o.code,
                modelValue: U.value.values[o.code],
                "onUpdate:modelValue": (z) => U.value.values[o.code] = z,
                field: o,
                work: i.work,
                board: i.board.board_id,
                required: "",
                disabled: F.value || !ne.value
              }, null, 8, ["modelValue", "onUpdate:modelValue", "field", "work", "board", "disabled"]))), 128)),
              b("div", vi, [
                k(e(S), {
                  type: "button",
                  label: "Cancel",
                  severity: "secondary",
                  text: "",
                  size: "small",
                  disabled: F.value,
                  onClick: Ee
                }, null, 8, ["disabled"]),
                k(e(S), {
                  type: "submit",
                  label: "Confirm move",
                  size: "small",
                  loading: ie.value,
                  disabled: !ne.value || J.value
                }, null, 8, ["loading", "disabled"])
              ])
            ], 32)) : v("", !0),
            n.value.length ? (t(), A(Da, {
              key: 6,
              label: "More fields"
            }, {
              default: _(() => [
                b("dl", mi, [
                  (t(!0), u(X, null, te(n.value, (o) => (t(), u("div", {
                    key: o.code
                  }, [
                    b("dt", fi, g(o.title), 1),
                    b("dd", null, [
                      k(Pe, qe({ ref_for: !0 }, ge(o)), null, 16)
                    ])
                  ]))), 128))
                ])
              ]),
              _: 1
            })) : v("", !0),
            ye.value ? (t(), u("section", bi, [
              b("h3", yi, g(ye.value.title), 1),
              k(Pe, Ra(Ea(ge(ye.value))), null, 16)
            ])) : v("", !0),
            w.value ? (t(), A(Ft, {
              key: 8,
              item: w.value.item,
              schema: B.value,
              board: i.board.board_id,
              work: i.work,
              writable: ne.value,
              locked: F.value || !!U.value,
              sequence: i.sequence,
              submit: ve,
              onOpen: Ue,
              onDenied: Be
            }, null, 8, ["item", "schema", "board", "work", "writable", "locked", "sequence"])) : v("", !0),
            w.value ? qa(a.$slots, "extensions", {
              issue: w.value.item
            }, void 0, void 0, 9) : v("", !0)
          ], 64)) : v("", !0)
        ])
      ], 40, Wt)
    ], 44, Ut)) : v("", !0);
  }
});
export {
  zi as default
};
