import { defineComponent as ee, ref as N, shallowRef as ce, onScopeDispose as ae, watch as J, computed as q, openBlock as m, createElementBlock as h, createElementVNode as j, toDisplayString as W, createBlock as M, unref as a, withModifiers as Y, createCommentVNode as I, useModel as ie, useId as me, createVNode as E, withDirectives as ne, Fragment as fe, renderList as ve, withCtx as X, vShow as oe, renderSlot as he, mergeModels as re, nextTick as ge, normalizeClass as we, createTextVNode as xe } from "vue";
import { loadByTagName as te } from "@wippy-fe/proxy";
import T from "primevue/button";
import Ve from "primevue/checkbox";
import Ce from "primevue/datepicker";
import Se from "primevue/inputnumber";
import se from "primevue/inputtext";
import qe from "primevue/multiselect";
import de from "primevue/select";
import { G as $e, k as Ne, l as Me, g as Be, r as Ee, u as Ie, t as Le, e as _, q as Te } from "./kanban-page-mqKZ-U8f.js";
import { Icon as ue } from "@iconify/vue";
import ze from "primevue/popover";
import De from "primevue/textarea";
const Pe = /^(```|~~~)/;
function Ue(e) {
  return e.replace(/[.*+?^${}()|[\]\\]/g, "\\$&");
}
function be(e) {
  return new RegExp("(^|[^\\w/#-])(" + Ue(e) + "-\\d+)(?![\\w-])", "g");
}
function Oe(e, r, v) {
  if (!r) return e;
  const l = be(r);
  let s = !1;
  return e.split(`
`).map((d) => Pe.test(d.trimStart()) ? (s = !s, d) : s ? d : d.split(/(`[^`]*`|\[[^\]]*\]\([^)]*\)|<[^>]+>)/).map((k, V) => V % 2 ? k : k.replace(l, (g, $, c) => {
    const b = v(c);
    return b ? $ + "[" + c + "](" + b + ")" : g;
  })).join("")).join(`
`);
}
function Re(e, r) {
  return r ? [...new Set(Array.from(e.matchAll(be(r)), (v) => v[2]))] : [];
}
function pe(e, r, v) {
  const l = e.lastIndexOf(`
`, r - 1) + 1, s = e.indexOf(`
`, v);
  return [l, s < 0 ? e.length : s];
}
function Fe(e, r, v, l) {
  const s = e.slice(r, v), d = (f, p, y) => {
    const L = s || y;
    return { text: e.slice(0, r) + f + L + p + e.slice(v), start: r + f.length, end: r + f.length + L.length };
  };
  if (l === "bold") return d("**", "**", "bold text");
  if (l === "italic") return d("_", "_", "italic text");
  if (l === "code") return s.includes(`
`) ? d("```\n", "\n```", "code") : d("`", "`", "code");
  if (l === "link") {
    const f = s || "link text", p = e.slice(0, r) + "[" + f + "](https://)" + e.slice(v), y = r + f.length + 3;
    return { text: p, start: y, end: y + 8 };
  }
  const [k, V] = pe(e, r, v), g = e.slice(k, V).split(`
`), $ = (f) => l === "bullet" ? "- " : l === "number" ? f + 1 + ". " : l === "check" ? "- [ ] " : "> ", b = g.map((f, p) => $(p) + f).join(`
`);
  return { text: e.slice(0, k) + b + e.slice(V), start: k + $(0).length, end: k + b.length };
}
const Ke = /^(\s*)(- \[[ xX]\] |[-*+] |(\d+)\. |> )(.*)$/;
function Ae(e, r) {
  const [v] = pe(e, r, r), l = e.slice(v, r), s = Ke.exec(l);
  if (!s) return;
  const [, d, k, V, g] = s;
  if (!g.trim())
    return { text: e.slice(0, v) + e.slice(r), start: v, end: v };
  const $ = V !== void 0 ? Number(V) + 1 + ". " : k.startsWith("- [") ? "- [ ] " : k, c = `
` + d + $;
  return { text: e.slice(0, r) + c + e.slice(r), start: r + c.length, end: r + c.length };
}
const je = [
  ["year", 31536e3],
  ["month", 2592e3],
  ["week", 604800],
  ["day", 86400],
  ["hour", 3600],
  ["minute", 60]
];
function $t(e, r = Date.now()) {
  const v = new Date(e).valueOf();
  if (Number.isNaN(v)) return "";
  const l = Math.round((v - r) / 1e3), s = new Intl.RelativeTimeFormat(void 0, { numeric: "auto" });
  for (const [d, k] of je)
    if (Math.abs(l) >= k) return s.format(Math.round(l / k), d);
  return "just now";
}
function Nt(e) {
  const r = new Date(e);
  return Number.isNaN(r.valueOf()) ? e : r.toLocaleString(void 0, { dateStyle: "medium", timeStyle: "short" });
}
const Je = { class: "kanban-markdown" }, We = ["data-collapsed", "data-overflowing"], He = ["source"], Ge = {
  key: 1,
  class: "kanban-markdown-body kanban-markdown-plain",
  dir: "auto"
}, Qe = 20, Xe = /* @__PURE__ */ ee({
  __name: "MarkdownView",
  props: {
    source: {},
    collapsible: { type: Boolean }
  },
  setup(e) {
    const r = e, v = $e(), l = N(!1), s = N(), d = N(!1), k = N(!1), V = ce(/* @__PURE__ */ new Map());
    let g = !0;
    ae(() => {
      g = !1;
    }), te("wc-render-markdown", { timeoutMs: 8e3 }).then(() => {
      g && (l.value = !0);
    }, () => {
    }), J([() => r.source, () => v.board.value, () => v.schema.value?.key_prefix], async ([b, f, p]) => {
      const y = Re(b, p).slice(0, Qe);
      if (!f || !y.length) return;
      const L = await Promise.all(y.map((C) => v.resolve(C).then((D) => [C, D], () => {
      })));
      !g || f !== v.board.value || (V.value = new Map(L.filter((C) => !!C)));
    }, { immediate: !0 });
    const $ = q(() => {
      const b = v.board.value, f = V.value;
      return !b || !f.size ? r.source : Oe(
        r.source,
        v.schema.value?.key_prefix,
        (p) => f.has(p) ? new URL(Ne + "/" + Me(b, f.get(p)), document.baseURI).href : void 0
      );
    });
    let c;
    return J(s, (b) => {
      if (c?.disconnect(), !b || !r.collapsible) return;
      c = new ResizeObserver(() => {
        k.value = b.scrollHeight > b.clientHeight + 1;
      }), c.observe(b);
      const f = b.firstElementChild;
      f && c.observe(f);
    }), ae(() => c?.disconnect()), (b, f) => (m(), h("div", Je, [
      j("div", {
        ref_key: "content",
        ref: s,
        class: "kanban-markdown-content",
        "data-collapsed": e.collapsible && !d.value || void 0,
        "data-overflowing": k.value || void 0
      }, [
        l.value ? (m(), h("wc-render-markdown", {
          key: 0,
          class: "kanban-markdown-body",
          source: $.value
        }, null, 8, He)) : (m(), h("div", Ge, W(e.source), 1))
      ], 8, We),
      e.collapsible && (k.value || d.value) ? (m(), M(a(T), {
        key: 0,
        type: "button",
        text: "",
        size: "small",
        class: "kanban-markdown-more",
        label: d.value ? "Show less" : "Show more",
        "aria-expanded": d.value,
        onClick: f[0] || (f[0] = Y((p) => d.value = !d.value, ["stop"]))
      }, null, 8, ["label", "aria-expanded"])) : I("", !0)
    ]));
  }
}), Ye = ["data-open", "data-disabled"], Ze = ["aria-label"], _e = {
  class: "kanban-editor-modes",
  role: "group",
  "aria-label": "Editor mode"
}, et = { class: "kanban-editor-tools" }, tt = ["aria-label"], lt = {
  key: 2,
  class: "kanban-editor-foot"
}, at = { class: "kanban-editor-hint" }, it = {
  key: 1,
  role: "status"
}, nt = /* @__PURE__ */ ee({
  __name: "MarkdownEditor",
  props: /* @__PURE__ */ re({
    label: {},
    placeholder: {},
    disabled: { type: Boolean },
    compact: { type: Boolean },
    submitLabel: {},
    autofocus: { type: Boolean }
  }, {
    modelValue: { default: "" },
    modelModifiers: {},
    mentions: { default: () => [] },
    mentionsModifiers: {}
  }),
  emits: /* @__PURE__ */ re(["submit", "cancel"], ["update:modelValue", "update:mentions"]),
  setup(e, { expose: r, emit: v }) {
    const l = e, s = ie(e, "modelValue"), d = ie(e, "mentions"), k = v, V = me(), g = N(), $ = N(), c = N("write"), b = N(!1), f = N(!1), p = ce(), y = q(() => !l.compact || b.value || !!s.value || c.value === "preview"), L = Be(() => p.value ? [p.value] : []), C = [
      { format: "bold", icon: "tabler:bold", label: "Bold", keys: "B" },
      { format: "italic", icon: "tabler:italic", label: "Italic", keys: "I" },
      { format: "code", icon: "tabler:code", label: "Code", keys: "E" },
      { format: "link", icon: "tabler:link", label: "Link", keys: "K" },
      { format: "bullet", icon: "tabler:list", label: "Bulleted list" },
      { format: "number", icon: "tabler:list-numbers", label: "Numbered list" },
      { format: "check", icon: "tabler:list-check", label: "Checklist" },
      { format: "quote", icon: "tabler:quote", label: "Quote" }
    ], D = /mac/i.test(navigator.platform) ? "⌘" : "Ctrl+";
    function B() {
      return g.value?.querySelector("textarea") ?? void 0;
    }
    function z(i) {
      b.value = i.relatedTarget instanceof Node && !!g.value?.contains(i.relatedTarget);
    }
    async function O(i) {
      s.value = i.text, await ge();
      const n = B();
      n?.focus(), n?.setSelectionRange(i.start, i.end);
    }
    function H(i) {
      const n = B();
      !n || l.disabled || O(Fe(s.value, n.selectionStart, n.selectionEnd, i));
    }
    function P(i) {
      const n = B();
      if (!n || i.isComposing) return;
      const o = i.metaKey || i.ctrlKey;
      if (o && i.key === "Enter") {
        i.preventDefault(), s.value.trim() && k("submit");
        return;
      }
      if (i.key === "Escape") {
        i.preventDefault(), i.stopPropagation(), k("cancel");
        return;
      }
      if (o && !i.altKey) {
        const w = C.find((R) => R.keys === i.key.toUpperCase());
        if (w) {
          i.preventDefault(), H(w.format);
          return;
        }
      }
      if (i.key === "Enter" && !i.shiftKey && n.selectionStart === n.selectionEnd) {
        const w = Ae(s.value, n.selectionStart);
        w && (i.preventDefault(), O(w));
      }
    }
    function Z(i) {
      const n = i.target, o = n.selectionStart;
      i.data === "@" && (o === 1 || /\s/.test(s.value[o - 2] ?? "")) && G(n);
    }
    async function G(i) {
      try {
        await te("wc-principal-picker"), f.value = !0;
      } catch {
        f.value = !1;
      }
      $.value?.show(new Event("click"), i ?? B());
    }
    function U(i) {
      const n = i.detail, o = n?.type, w = n?.id ?? n?.principal_id;
      o !== "user" && o !== "group" || !w || (p.value = { kind: o, id: w });
    }
    return J(() => p.value && L(p.value), async (i) => {
      const n = p.value;
      if (!n || !i) return;
      p.value = void 0, $.value?.hide(), d.value.some((Q) => Q.id === n.id && Q.kind === n.kind) || (d.value = [...d.value, n]);
      const w = B()?.selectionStart ?? s.value.length, R = s.value[w - 1] === "@", F = "@" + i.replace(/\s+/g, " ") + " ", K = R ? w - 1 : w;
      await O({ text: s.value.slice(0, K) + F + s.value.slice(w), start: K + F.length, end: K + F.length });
    }), r({ focus: () => B()?.focus() }), (i, n) => (m(), h("div", {
      ref_key: "root",
      ref: g,
      class: "kanban-editor",
      "data-open": y.value || void 0,
      "data-disabled": e.disabled || void 0,
      onFocusin: n[6] || (n[6] = (o) => b.value = !0),
      onFocusout: z
    }, [
      y.value ? (m(), h("div", {
        key: 0,
        class: "kanban-editor-bar",
        role: "toolbar",
        "aria-label": e.label + " formatting"
      }, [
        j("div", _e, [
          E(a(T), {
            type: "button",
            text: "",
            size: "small",
            label: "Write",
            "aria-pressed": c.value === "write",
            onClick: n[0] || (n[0] = (o) => c.value = "write")
          }, null, 8, ["aria-pressed"]),
          E(a(T), {
            type: "button",
            text: "",
            size: "small",
            label: "Preview",
            "aria-pressed": c.value === "preview",
            disabled: !s.value.trim(),
            onClick: n[1] || (n[1] = (o) => c.value = "preview")
          }, null, 8, ["aria-pressed", "disabled"])
        ]),
        ne(j("div", et, [
          (m(), h(fe, null, ve(C, (o) => E(a(T), {
            key: o.format,
            type: "button",
            text: "",
            size: "small",
            severity: "secondary",
            class: "kanban-editor-tool",
            "aria-label": o.label,
            title: o.label + (o.keys ? " (" + a(D) + o.keys + ")" : ""),
            disabled: e.disabled,
            onMousedown: n[2] || (n[2] = Y(() => {
            }, ["prevent"])),
            onClick: (w) => H(o.format)
          }, {
            icon: X(() => [
              E(a(ue), {
                icon: o.icon,
                "aria-hidden": "true"
              }, null, 8, ["icon"])
            ]),
            _: 2
          }, 1032, ["aria-label", "title", "disabled", "onClick"])), 64)),
          E(a(T), {
            type: "button",
            text: "",
            size: "small",
            severity: "secondary",
            class: "kanban-editor-tool",
            "aria-label": "Mention someone",
            title: "Mention someone (@)",
            disabled: e.disabled,
            onMousedown: n[3] || (n[3] = Y(() => {
            }, ["prevent"])),
            onClick: n[4] || (n[4] = (o) => G(o.currentTarget))
          }, {
            icon: X(() => [
              E(a(ue), {
                icon: "tabler:at",
                "aria-hidden": "true"
              })
            ]),
            _: 1
          }, 8, ["disabled"])
        ], 512), [
          [oe, c.value === "write"]
        ])
      ], 8, Ze)) : I("", !0),
      ne(E(a(De), {
        id: a(V),
        modelValue: s.value,
        "onUpdate:modelValue": n[5] || (n[5] = (o) => s.value = o),
        class: "kanban-editor-input",
        "aria-label": e.label,
        placeholder: e.placeholder,
        disabled: e.disabled,
        rows: y.value ? 4 : 1,
        "auto-resize": "",
        fluid: "",
        dir: "auto",
        autofocus: e.autofocus,
        onKeydown: P,
        onInput: Z
      }, null, 8, ["id", "modelValue", "aria-label", "placeholder", "disabled", "rows", "autofocus"]), [
        [oe, c.value === "write"]
      ]),
      c.value === "preview" ? (m(), h("div", {
        key: 1,
        class: "kanban-editor-preview",
        tabindex: "0",
        "aria-label": e.label + " preview"
      }, [
        E(Xe, { source: s.value }, null, 8, ["source"])
      ], 8, tt)) : I("", !0),
      y.value ? (m(), h("div", lt, [
        j("small", at, "Markdown supported · " + W(a(D)) + "Enter to " + W((e.submitLabel ?? "save").toLowerCase()), 1),
        he(i.$slots, "actions")
      ])) : I("", !0),
      E(a(ze), {
        ref_key: "mentionPopover",
        ref: $,
        "append-to": "self",
        pt: { root: { class: "kanban-mention-popover" } },
        "aria-label": "Mention someone"
      }, {
        default: X(() => [
          f.value ? (m(), h("wc-principal-picker", {
            key: 0,
            "aria-label": "Mention someone",
            value: "{}",
            kinds: "user,group",
            placeholder: "Search people…",
            onConfigChanged: U
          }, null, 32)) : (m(), h("span", it, "The people picker is unavailable."))
        ]),
        _: 1
      }, 512)
    ], 40, Ye));
  }
}), ot = ["tabindex"], rt = ["for"], st = {
  key: 0,
  "aria-hidden": "true"
}, dt = ["inert"], ut = ["id", "aria-label", "value", "placeholder"], ct = ["role"], mt = {
  key: 3,
  class: "issue-selected-principals"
}, ft = {
  key: 0,
  role: "alert"
}, Mt = /* @__PURE__ */ ee({
  __name: "FieldControl",
  props: {
    field: {},
    modelValue: { type: [String, Number, Boolean, Object, Array, null] },
    required: { type: Boolean },
    disabled: { type: Boolean },
    autofocus: { type: Boolean },
    inline: { type: Boolean },
    board: {},
    work: {}
  },
  emits: ["update:modelValue"],
  setup(e, { expose: r, emit: v }) {
    const l = e, s = v, d = me(), k = N(), V = N(!1), g = N(!1), $ = q(() => Ee.includes(l.field.code)), c = q(() => ["set", "list"].includes(l.field.cardinality ?? "")), b = q(() => l.field.type === "principal" || l.field.form === "principal"), f = q(() => l.field.type === "item"), p = q(() => [...l.field.options ?? []].sort((t, u) => (t.order ?? 0) - (u.order ?? 0)).map((t) => ({ id: t.id, label: t.label ?? t.id }))), y = q(() => typeof l.modelValue == "string" ? l.modelValue : void 0), L = q(() => typeof l.modelValue == "number" ? l.modelValue : void 0), C = q(() => Array.isArray(l.modelValue) ? l.modelValue : []), D = q(() => {
      if (!y.value) return;
      const t = new Date(/^\d{4}-\d{2}-\d{2}$/.test(y.value) ? y.value + "T00:00:00" : y.value);
      return Number.isNaN(t.valueOf()) ? void 0 : t;
    }), B = q(() => {
      const t = l.modelValue;
      return t && typeof t == "object" && "item" in t ? t : void 0;
    }), z = Ie((t) => {
      const u = l.field.config?.item_type, x = l.field.config?.item_states, S = [
        ...u ? [{ field: "type", op: "eq", value: u }] : [],
        ...x?.length ? [{ field: "state", op: "in", value: x }] : []
      ], A = S.length > 1 ? { and: S } : S[0];
      return Te(l.work, l.board, { where: A, limit: 20, after: t });
    }, (t) => t.id), { rows: O, after: H, error: P } = z, Z = q(() => {
      const t = O.value.map((u) => ({ id: u.id, label: u.key + " · " + Le(u) }));
      return B.value && !t.some((u) => u.id === B.value?.item) && t.push({ id: B.value.item, label: "Current reference" }), t;
    }), G = q(() => c.value ? "{}" : JSON.stringify(l.modelValue ?? {})), U = q(() => l.inline ? "self" : "body"), i = N("");
    J(() => l.modelValue, (t) => {
      if (c.value && !b.value && !p.value.length && !f.value) {
        const u = Array.isArray(t) ? t.map(String) : [];
        JSON.stringify(n(i.value)) !== JSON.stringify(u) && (i.value = u.join(", "));
      }
    }, { immediate: !0 }), J(b, async (t, u, x) => {
      if (!t) return;
      let S = !0;
      x(() => {
        S = !1;
      });
      try {
        await te("wc-principal-picker"), S && (V.value = !0);
      } catch {
        S && (g.value = !0);
      }
    }, { immediate: !0 });
    function n(t) {
      return t.split(",").map((u) => u.trim()).filter(Boolean);
    }
    function o(t) {
      s("update:modelValue", t ?? void 0);
    }
    function w(t) {
      i.value = t ?? "";
      const u = n(i.value);
      ["int", "dec"].includes(l.field.form ?? "") ? o(u.map(Number).filter(Number.isFinite)) : o(u);
    }
    function R(t) {
      const u = t.detail, x = u?.type, S = u?.id ?? u?.principal_id;
      if (x !== "user" && x !== "group" || !S) return;
      const A = { kind: x, id: S };
      c.value ? C.value.some((le) => _(le)?.id === S && _(le)?.kind === x) || o([...C.value, A]) : o(A);
    }
    function F(t) {
      o(C.value.filter((u, x) => x !== t));
    }
    function K(t) {
      o(t ? { board: l.board, item: t } : void 0);
    }
    function Q(t) {
      typeof t == "string" || t == null ? o(t) : t instanceof Date && o(t.toISOString());
    }
    function ke(t) {
      return _(t)?.kind === "group" ? "Selected group" : "Selected person";
    }
    function ye() {
      ((b.value ? void 0 : k.value?.querySelector('input, textarea, [role="combobox"], button')) ?? k.value)?.focus({ preventScroll: !0 });
    }
    return r({ focus: ye }), (t, u) => (m(), h("div", {
      ref_key: "root",
      ref: k,
      class: "issue-field-control",
      tabindex: e.inline ? -1 : void 0
    }, [
      j("label", {
        for: a(d),
        class: we({ "kanban-visually-hidden": e.inline })
      }, [
        xe(W(e.field.title) + " ", 1),
        e.required ? (m(), h("span", st, "*")) : I("", !0)
      ], 10, rt),
      b.value ? (m(), h("div", {
        key: 0,
        inert: e.disabled || void 0,
        class: "issue-principal-picker"
      }, [
        V.value ? (m(), h("wc-principal-picker", {
          key: 0,
          id: a(d),
          "aria-label": e.field.title,
          value: G.value,
          kinds: "user,group",
          placeholder: c.value ? "Add a person or group…" : "Person or group",
          onConfigChanged: R
        }, null, 40, ut)) : (m(), h("span", {
          key: 1,
          role: g.value ? "alert" : "status"
        }, W(g.value ? "The principal picker is unavailable." : "Loading people…"), 9, ct)),
        !c.value && e.modelValue && !e.required ? (m(), M(a(T), {
          key: 2,
          type: "button",
          size: "small",
          text: "",
          label: "Clear " + e.field.title,
          onClick: u[0] || (u[0] = (x) => o(void 0))
        }, null, 8, ["label"])) : I("", !0),
        c.value && C.value.length ? (m(), h("ul", mt, [
          (m(!0), h(fe, null, ve(C.value, (x, S) => (m(), h("li", { key: S }, [
            E(a(T), {
              type: "button",
              size: "small",
              text: "",
              label: "Remove " + ke(x).toLowerCase() + " " + (S + 1),
              onClick: (A) => F(S)
            }, null, 8, ["label", "onClick"])
          ]))), 128))
        ])) : I("", !0)
      ], 8, dt)) : c.value && p.value.length ? (m(), M(a(qe), {
        key: 1,
        class: "issue-field-select",
        "input-id": a(d),
        "aria-label": e.field.title,
        "aria-required": e.required,
        "model-value": C.value,
        options: p.value,
        "option-label": "label",
        "option-value": "id",
        disabled: e.disabled,
        "append-to": U.value,
        fluid: "",
        "onUpdate:modelValue": o
      }, null, 8, ["input-id", "aria-label", "aria-required", "model-value", "options", "disabled", "append-to"])) : p.value.length ? (m(), M(a(de), {
        key: 2,
        class: "issue-field-select",
        "input-id": a(d),
        "aria-label": e.field.title,
        "aria-required": e.required,
        "model-value": y.value,
        options: p.value,
        "option-label": "label",
        "option-value": "id",
        placeholder: e.field.code === "priority" ? "Select priority" : "Choose an option",
        "show-clear": !e.required,
        disabled: e.disabled,
        "append-to": U.value,
        fluid: "",
        "onUpdate:modelValue": o
      }, null, 8, ["input-id", "aria-label", "aria-required", "model-value", "options", "placeholder", "show-clear", "disabled", "append-to"])) : f.value ? (m(), M(a(de), {
        key: 3,
        "input-id": a(d),
        "aria-label": e.field.title,
        "aria-required": e.required,
        "model-value": B.value?.item,
        options: Z.value,
        "option-label": "label",
        "option-value": "id",
        "show-clear": !e.required,
        disabled: e.disabled,
        "append-to": U.value,
        fluid: "",
        onShow: u[2] || (u[2] = (x) => !a(z).loaded.value && a(z).load()),
        "onUpdate:modelValue": K
      }, {
        footer: X(() => [
          a(P) ? (m(), h("span", ft, "Could not load references.")) : I("", !0),
          a(H) || a(P) ? (m(), M(a(T), {
            key: 1,
            type: "button",
            text: "",
            size: "small",
            label: a(P) ? "Retry" : "Load more",
            onClick: u[1] || (u[1] = Y((x) => a(P) ? a(z).retry() : a(z).load(!0), ["stop"]))
          }, null, 8, ["label"])) : I("", !0)
        ]),
        _: 1
      }, 8, ["input-id", "aria-label", "aria-required", "model-value", "options", "show-clear", "disabled", "append-to"])) : c.value ? (m(), M(a(se), {
        key: 4,
        id: a(d),
        "model-value": i.value,
        placeholder: "Separate values with commas",
        required: e.required,
        disabled: e.disabled,
        fluid: "",
        "onUpdate:modelValue": w
      }, null, 8, ["id", "model-value", "required", "disabled"])) : e.field.form === "int" || e.field.form === "dec" ? (m(), M(a(Se), {
        key: 5,
        "input-id": a(d),
        "aria-label": e.field.title,
        "model-value": L.value,
        "max-fraction-digits": e.field.form === "int" ? 0 : 16,
        "use-grouping": !1,
        required: e.required,
        disabled: e.disabled,
        fluid: "",
        "onUpdate:modelValue": o
      }, null, 8, ["input-id", "aria-label", "model-value", "max-fraction-digits", "required", "disabled"])) : e.field.form === "time" ? (m(), M(a(Ce), {
        key: 6,
        "input-id": a(d),
        "aria-label": e.field.title,
        "model-value": D.value,
        "date-format": "yy-mm-dd",
        "show-time": e.field.config?.format !== "date",
        required: e.required,
        disabled: e.disabled,
        "append-to": U.value,
        fluid: "",
        "update-model-type": e.field.config?.format === "date" ? "string" : "date",
        "onUpdate:modelValue": Q
      }, null, 8, ["input-id", "aria-label", "model-value", "show-time", "required", "disabled", "append-to", "update-model-type"])) : e.field.form === "bool" ? (m(), M(a(Ve), {
        key: 7,
        "input-id": a(d),
        "model-value": e.modelValue === !0,
        binary: "",
        disabled: e.disabled,
        "onUpdate:modelValue": o
      }, null, 8, ["input-id", "model-value", "disabled"])) : $.value ? (m(), M(nt, {
        key: 8,
        "model-value": y.value ?? "",
        label: e.field.title,
        disabled: e.disabled,
        placeholder: "Write " + e.field.title.toLowerCase() + "…",
        "onUpdate:modelValue": o
      }, null, 8, ["model-value", "label", "disabled", "placeholder"])) : (m(), M(a(se), {
        key: 9,
        id: a(d),
        "model-value": y.value,
        required: e.required,
        disabled: e.disabled,
        autofocus: e.autofocus,
        dir: "auto",
        fluid: "",
        "onUpdate:modelValue": o
      }, null, 8, ["id", "model-value", "required", "disabled", "autofocus"]))
    ], 8, ot));
  }
});
export {
  Mt as _,
  Xe as a,
  nt as b,
  Nt as e,
  $t as r
};
