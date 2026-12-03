import { u as wi, a as $i, b as Vi, P as xi } from "./wc-runtime-UUwuoPn6.js";
import { defineComponent as ge, useModel as ql, openBlock as n, createBlock as K, unref as r, withCtx as j, createVNode as b, createTextVNode as G, toDisplayString as E, renderSlot as Be, mergeModels as Wl, computed as F, resolveDynamicComponent as Va, normalizeProps as Ci, guardReactiveProps as Si, createSlots as xa, createElementVNode as s, normalizeClass as dt, createElementBlock as f, Fragment as X, renderList as se, createCommentVNode as A, inject as tl, useId as gt, useSlots as Eo, watch as ke, Transition as Gl, withDirectives as vt, vShow as Vt, ref as z, onBeforeUnmount as wt, onMounted as Sa, onUnmounted as Kl, resolveComponent as Oo, withKeys as je, withModifiers as Pe, nextTick as mt, normalizeStyle as Ti, watchEffect as Ro, provide as Po, reactive as Ii } from "vue";
import Di from "primevue/accordion";
import Ui from "primevue/accordioncontent";
import Ai from "primevue/accordionheader";
import Ei from "primevue/accordionpanel";
import Oi from "primevue/listbox";
import { m as Ba, g as uo, s as fe, h as Ri, t as Ge, d as Pi, i as Xt, j as Oe, k as Ke, n as Gt, r as co, w as xt, f as rt, l as ia, o as nt, q as No, v as Mo, x as Nt, y as Fo, c as Hl, z as al, e as Ka, A as Ta, B as Ni, C as Ha, D as Dl, E as Mi, F as ta, G as Fi, H as Li, _ as Ul, I as vo, J as Bi, K as zi, L as Lo, M as ji, N as qi, u as Wi, a as Gi, p as Ki, O as aa, P as Hi, Q as fo, R as Ji, S as ml, T as Yi, U as Xi, V as mo, W as Zi, X as Qi } from "./usePackDiscovery-PxQ7aP-Z.js";
import Y from "primevue/button";
import { Icon as ce } from "@iconify/vue";
import { api as Al, host as Bo, on as _i } from "@wippy-fe/proxy";
import Rt from "primevue/checkbox";
import en from "primevue/radiobutton";
import Xe from "primevue/tag";
import lt from "primevue/toggleswitch";
import sa from "primevue/textarea";
import Ie from "primevue/inputtext";
import ve from "primevue/select";
import Ct from "primevue/inputnumber";
import { e as Pt, u as zo } from "./mount-BIPmh404.js";
import Jl from "primevue/selectbutton";
import jo from "primevue/message";
const pl = (e, a) => e.x > a.x && e.x < a.x + a.width && e.y > a.y && e.y < a.y + a.height;
function tn(e, a, t) {
  return e.x === a.x ? e.x > t.x && e.x < t.x + t.width && Math.max(e.y, a.y) > t.y && Math.min(e.y, a.y) < t.y + t.height : e.y > t.y && e.y < t.y + t.height && Math.max(e.x, a.x) > t.x && Math.min(e.x, a.x) < t.x + t.width;
}
function jt(e, a, t) {
  const l = [.../* @__PURE__ */ new Set([e.x, a.x, ...t.flatMap((T) => [T.x, T.x + T.width])])].sort((T, V) => T - V), o = [.../* @__PURE__ */ new Set([e.y, a.y, ...t.flatMap((T) => [T.y, T.y + T.height])])].sort((T, V) => T - V);
  l.unshift(l[0] - 24), l.push(l.at(-1) + 24), o.unshift(o[0] - 24), o.push(o.at(-1) + 24);
  const d = l.length, v = o.indexOf(a.y) * d + l.indexOf(a.x), m = o.indexOf(e.y) * d + l.indexOf(e.x), g = (T) => ({ x: l[T % d], y: o[Math.floor(T / d)] }), i = /* @__PURE__ */ new Map(), c = /* @__PURE__ */ new Map(), u = [];
  function I(T) {
    u.push(T);
    let V = u.length - 1;
    for (; V; ) {
      const O = V - 1 >> 1;
      if (u[O].priority <= T.priority) break;
      u[V] = u[O], V = O;
    }
    u[V] = T;
  }
  function h() {
    const T = u[0], V = u.pop();
    if (u.length) {
      let O = 0;
      for (; O * 2 + 1 < u.length; ) {
        let R = O * 2 + 1;
        if (R + 1 < u.length && u[R + 1].priority < u[R].priority && R++, V.priority <= u[R].priority) break;
        u[O] = u[R], O = R;
      }
      u[O] = V;
    }
    return T;
  }
  const y = (T) => Math.abs(T.x - a.x) + Math.abs(T.y - a.y);
  for (const T of [0, 1]) {
    const V = m * 2 + T;
    i.set(V, 0), I({ key: V, cost: 0, priority: y(e) });
  }
  const p = /* @__PURE__ */ new Map(), k = /* @__PURE__ */ new Map();
  for (; u.length; ) {
    const T = h(), V = Math.floor(T.key / 2), O = T.key % 2;
    if (T.cost !== i.get(T.key)) continue;
    if (V === v) {
      const Z = [];
      let ie = T.key;
      for (; ie !== void 0; )
        Z.push(g(Math.floor(ie / 2))), ie = c.get(ie);
      return qo(Z.reverse());
    }
    const R = g(V), W = V % d, oe = Math.floor(V / d);
    for (const [Z, ie] of [[W > 0 ? V - 1 : -1, 0], [W + 1 < d ? V + 1 : -1, 0], [oe > 0 ? V - d : -1, 1], [oe + 1 < o.length ? V + d : -1, 1]]) {
      if (Z < 0) continue;
      const re = g(Z);
      if (p.has(Z) || p.set(Z, !t.some((M) => pl(re, M))), !p.get(Z)) continue;
      const de = `${Math.min(V, Z)}:${Math.max(V, Z)}`;
      if (k.has(de) || k.set(de, !t.some((M) => tn(R, re, M))), !k.get(de)) continue;
      const ue = T.cost + Math.abs(R.x - re.x) + Math.abs(R.y - re.y) + (O === ie ? 0 : 18), te = Z * 2 + ie;
      ue >= (i.get(te) ?? 1 / 0) || (i.set(te, ue), c.set(te, T.key), I({ key: te, cost: ue, priority: ue + y(re) }));
    }
  }
  throw new Error("Process map has no collision-free route between its ports: " + JSON.stringify({ start: e, end: a, startInside: t.filter((T) => pl(e, T)), endInside: t.filter((T) => pl(a, T)) }));
}
function qo(e) {
  const a = [];
  for (const t of e) {
    const l = a.at(-1), o = a.at(-2);
    l && l.x === t.x && l.y === t.y || (o && l && (o.x === l.x && l.x === t.x || o.y === l.y && l.y === t.y) && a.pop(), a.push(t));
  }
  return a;
}
const ca = (e) => Array.from(e).reduce((a, t) => a + (/[^\x20-\x7e]/u.test(t) ? 16 : /[MW@%]/.test(t) ? 11 : /[ilI.,:;!| ']/.test(t) ? 4 : 7.5), 0);
function la(e, a = 28) {
  const t = [];
  let l = "";
  for (const o of e.split(/\s+/u))
    for (let d = 0; d < o.length; d += a) {
      const v = o.slice(d, d + a);
      l && l.length + v.length + 1 > a && (t.push(l), l = ""), l = l ? l + " " + v : v;
    }
  return [...t, l].filter(Boolean);
}
function Pa(e) {
  if (e = qo(e), !e.length) return "";
  let a = `M ${e[0].x} ${e[0].y}`;
  for (let l = 1; l < e.length - 1; l++) {
    const o = e[l - 1], d = e[l], v = e[l + 1], m = Math.hypot(d.x - o.x, d.y - o.y), g = Math.hypot(v.x - d.x, v.y - d.y), i = Math.min(8, m / 3, g / 3);
    i && (a += ` L ${d.x + (o.x - d.x) * i / m} ${d.y + (o.y - d.y) * i / m} Q ${d.x} ${d.y} ${d.x + (v.x - d.x) * i / g} ${d.y + (v.y - d.y) * i / g}`);
  }
  const t = e.at(-1);
  return a + ` L ${t.x} ${t.y}`;
}
function an(e, a = {}, t = { width: 1400, height: 480 }) {
  const l = t.direction ?? (t.width < 750 || Ba(e).length > 8 ? "TB" : "LR"), o = t.direction === "LR" && Ba(e).length > 6, d = new uo.graphlib.Graph({ multigraph: !0 });
  d.setGraph({ rankdir: l, ranker: "network-simplex", acyclicer: "greedy", nodesep: 32, edgesep: 32, ranksep: 24, marginx: 32, marginy: 32 }), d.setDefaultEdgeLabel(() => ({}));
  const v = Ba(e), m = new Map(v.map((C, x) => [C.id, x])), g = e.states.map((C) => {
    const x = (e.transitions ?? []).filter((D) => D.from === "any" && D.to === C.id), S = la(fe(C), o ? 13 : 28), w = la(Ri(C, e), o ? 13 : 28), P = x.flatMap((D) => la(Ge(D) + " works from any state")), N = a.policy?.wip?.[C.id]?.limit, U = N === void 0 ? 0 : ca(" · limit " + N), $ = Math.max(o ? 122 : 168, ...S.map((D) => ca(D) + 58), ...w.map((D, H) => ca(D) + 32 + (H === w.length - 1 ? U : 0)), ...P.map((D) => ca(D) + 32)), q = Math.max(80, 42 + S.length * 18 + w.length * 16 + P.length * 18);
    return d.setNode(C.id, { width: $ + (l === "LR" ? 36 : 0), height: q + (l === "TB" ? 36 : 0) }), { state: C, x: 0, y: 0, width: $, height: q, title: S, caption: w, badges: x, row: m.has(C.id) ? 0 : 1 };
  }), i = new Set(g.map((C) => C.state.id)), c = (e.transitions ?? []).flatMap((C) => C.from === "any" ? [] : C.from.filter((x) => i.has(x) && i.has(C.to)).map((x) => {
    const S = `${C.id}-${x}`, w = la(Ge(C), o ? 12 : 28), P = Math.max(o ? 60 : 72, ...w.map((U) => ca(U) + 24)), N = Math.max(24, w.length * 16 + 10);
    return { transition: C, from: x, key: S, lines: w, width: P, height: N };
  })), u = /* @__PURE__ */ new Set(), I = /* @__PURE__ */ new Set(), h = new Set(c.filter((C) => C.from === C.transition.to || C.transition.to === e.initial || ["completed", "canceled"].includes(g.find((x) => x.state.id === C.from).state.category)).map((C) => C.key));
  function y(C) {
    if (!I.has(C)) {
      u.add(C);
      for (const x of c.filter((S) => S.from === C))
        h.has(x.key) || (u.has(x.transition.to) ? h.add(x.key) : y(x.transition.to));
      u.delete(C), I.add(C);
    }
  }
  y(e.initial);
  for (const C of g) y(C.state.id);
  for (const C of c) if (!h.has(C.key)) {
    const x = m.get(C.from), S = m.get(C.transition.to);
    d.setEdge(C.from, C.transition.to, { width: C.width, height: C.height, labelpos: "c", weight: x !== void 0 && S === x + 1 ? 100 : 1 }, C.key);
  }
  for (const C of e.transitions ?? []) if (C.from === "any" && i.has(e.initial) && i.has(C.to) && !m.has(C.to)) {
    const x = e.states.find((S) => S.id === C.to);
    d.setEdge(e.initial, C.to, { minlen: ["completed", "canceled"].includes(x.category) ? Math.max(1, v.length - 1) : 1 }, `any:${C.id}`);
  }
  const p = e.states.flatMap((C) => (C.regions ?? []).filter((x) => i.has(x.initial)).map((x, S) => {
    const w = `lane:${C.id}:${S}`;
    return d.setEdge(C.id, x.initial, {}, w), { state: C, region: x, key: w };
  }));
  if (!g.length) return { nodes: g, edges: [], parallels: [], main: v, direction: l, width: 320, height: 160 };
  uo.layout(d);
  for (const C of g) Object.assign(C, { x: d.node(C.state.id).x, y: d.node(C.state.id).y });
  const k = l === "TB", T = c.filter((C) => !h.has(C.key)).map((C) => d.edge({ v: C.from, w: C.transition.to, name: C.key })), V = [...g, ...T], O = Math.max(...V.map((C) => C.x + C.width / 2)), R = Math.max(...V.map((C) => C.y + C.height / 2)), W = (C) => g.find((x) => x.state.id === C), oe = c.filter((C) => h.has(C.key)).sort((C, x) => {
    const S = k ? "y" : "x";
    return Math.abs(W(C.from)[S] - W(C.transition.to)[S]) - Math.abs(W(x.from)[S] - W(x.transition.to)[S]);
  }), Z = /* @__PURE__ */ new Map(), ie = Math.max(0, ...oe.map((C) => C.width));
  let re = R + 32;
  for (const [C, x] of oe.entries()) {
    const S = W(x.from), w = W(x.transition.to), P = k ? O + 16 + ie + 28 + C * 18 : re + x.height / 2, N = k ? O + 16 + ie / 2 : (S.x + w.x) / 2;
    let U = k ? S.y + S.height / 2 + 18 : P;
    if (k) for (const $ of [...Z.values()].sort((q, D) => q.y - D.y))
      U + x.height / 2 + 10 > $.y - $.height / 2 - 10 && U - x.height / 2 - 10 < $.y + $.height / 2 + 10 && (U = $.y + $.height / 2 + 24 + x.height / 2);
    Z.set(x.key, { x: N, y: U, corridor: P, height: x.height }), re = P + x.height / 2 + 24;
  }
  const de = c.map((C) => ({ ...C, ...Z.get(C.key) ?? d.edge({ v: C.from, w: C.transition.to, name: C.key }) })), ue = (C, x) => ({ x: C.x - C.width / 2 - x, y: C.y - C.height / 2 - x, width: C.width + x * 2, height: C.height + x * 2 }), te = [...g.map((C) => ue(C, 12)), ...de.map((C) => ue(C, 10))], M = (C, x) => ({
    start: k ? { x: C.x, y: C.y + C.height / 2 } : { x: C.x + C.width / 2, y: C.y },
    end: k ? { x: x.x, y: x.y - x.height / 2 } : { x: x.x - x.width / 2, y: x.y }
  }), _ = (C, x) => k ? { x: C.x, y: C.y + x } : { x: C.x + x, y: C.y }, L = de.map((C) => {
    const x = g.find((Ve) => Ve.state.id === C.from), S = g.find((Ve) => Ve.state.id === C.transition.to), { start: w, end: P } = M(x, S), N = h.has(C.key), U = _(w, 18), $ = _(P, -18), q = (N || !k ? C.width : C.height) / 2 + 10, D = N ? { x: C.x + (k ? -q : q), y: C.y } : _(C, -q), H = N ? { x: C.x + (k ? q : -q), y: C.y } : _(C, q);
    let ne;
    if (N) {
      const { corridor: Ve } = Z.get(C.key), He = k ? { x: Ve, y: C.y } : { x: U.x, y: Ve }, Ze = k ? { x: Ve, y: $.y } : { x: $.x, y: Ve };
      ne = k ? [
        [w, ...jt(U, D, te)],
        [H, He, Ze, ...jt(Ze, $, te), P]
      ] : [
        [w, ...jt(U, He, te), D],
        [H, ...jt(Ze, $, te), P]
      ];
    } else ne = [
      [w, ...jt(U, D, te)],
      [...jt(H, $, te), P]
    ];
    const ye = N ? "return" : m.get(C.transition.to) === (m.get(C.from) ?? -2) + 1 ? "main" : "forward";
    return { ...C, points: ne.flat(), segments: ne, path: ne.map(Pa).join(" "), type: ye, targetOffset: 0 };
  }), ee = p.map((C) => {
    const x = g.find((U) => U.state.id === C.state.id), S = g.find((U) => U.state.id === C.region.initial), { start: w, end: P } = M(x, S), N = [w, ...jt(_(w, 18), _(P, -18), te), P];
    return { state: C.state, key: C.key, points: N, path: Pa(N) };
  }), he = [...g.flatMap((C) => [{ x: C.x - C.width / 2, y: C.y - C.height / 2 }, { x: C.x + C.width / 2, y: C.y + C.height / 2 }]), ...L.flatMap((C) => [...C.points, { x: C.x - C.width / 2, y: C.y - C.height / 2 }, { x: C.x + C.width / 2, y: C.y + C.height / 2 }]), ...ee.flatMap((C) => C.points)], xe = 32 - Math.min(...he.map((C) => C.x)), Ue = 32 - Math.min(...he.map((C) => C.y)), Ae = Math.max(...he.map((C) => C.x)) + xe + 32, Se = Math.max(...he.map((C) => C.y)) + Ue + 32, we = (C) => ({ x: C.x + xe, y: C.y + Ue });
  for (const C of g) Object.assign(C, we(C));
  for (const C of L)
    Object.assign(C, we(C)), C.segments = C.segments.map((x) => x.map(we)), C.points = C.segments.flat(), C.path = C.segments.map(Pa).join(" ");
  for (const C of ee)
    C.points = C.points.map(we), C.path = Pa(C.points);
  return { nodes: g, edges: L, parallels: ee, main: v, direction: l, width: Ae, height: Se };
}
const Me = /* @__PURE__ */ ge({
  __name: "Disclosure",
  props: /* @__PURE__ */ Wl({
    label: {}
  }, {
    open: { type: Boolean, default: !1 },
    openModifiers: {}
  }),
  emits: ["update:open"],
  setup(e) {
    const a = ql(e, "open");
    return (t, l) => (n(), K(r(Di), {
      class: "kx-disclosure",
      value: a.value ? "content" : void 0,
      "onUpdate:value": l[0] || (l[0] = (o) => a.value = o === "content")
    }, {
      default: j(() => [
        b(r(Ei), {
          class: "kx-disclosure-panel",
          value: "content"
        }, {
          default: j(() => [
            b(r(Ai), { class: "kx-disclosure-toggle" }, {
              default: j(() => [
                G(E(e.label), 1)
              ]),
              _: 1
            }),
            b(r(Ui), { pt: {
              transition: { name: "kx-disclosure-motion" },
              contentWrapper: { class: "kx-disclosure-content" }
            } }, {
              default: j(() => [
                Be(t.$slots, "default")
              ]),
              _: 3
            })
          ]),
          _: 3
        })
      ]),
      _: 3
    }, 8, ["value"]));
  }
}), ln = ["aria-label"], on = {
  key: 0,
  class: "kx-settings-rail-group"
}, nn = ["aria-current", "onClick"], sn = { class: "kx-settings-rail-label" }, rn = /* @__PURE__ */ ge({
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
  setup(e) {
    const a = e, t = F(() => a.leadingItem ? [{ items: [a.leadingItem] }, ...a.groups] : a.groups);
    function l(o) {
      const d = [...o.currentTarget.querySelectorAll(".kx-settings-rail-item")], v = d.indexOf(o.target);
      if (v < 0) return;
      let m;
      switch (o.key) {
        case "ArrowDown":
        case "ArrowRight":
          m = (v + 1) % d.length;
          break;
        case "ArrowUp":
        case "ArrowLeft":
          m = (v + d.length - 1) % d.length;
          break;
        case "Home":
          m = 0;
          break;
        case "End":
          m = d.length - 1;
          break;
        default:
          return;
      }
      o.preventDefault(), d[m]?.focus();
    }
    return (o, d) => (n(), K(Va(e.title ? Pi : "div"), Ci(Si(e.title ? { title: e.title, count: e.count, settings: !0 } : { class: "kx-settings-rail-standalone" })), xa({
      default: j(() => [
        s("nav", {
          class: dt(["kx-settings-rail", { "kx-settings-rail-framed": e.title }]),
          "aria-label": e.label,
          onKeydown: l
        }, [
          (n(!0), f(X, null, se(t.value, (v, m) => (n(), f("div", {
            key: v.items[0]?.value ?? m,
            class: dt(["kx-settings-rail-section", { "kx-settings-rail-leading": e.leadingItem && m === 0 }])
          }, [
            v.heading ? (n(), f("div", on, E(v.heading), 1)) : A("", !0),
            (n(!0), f(X, null, se(v.items, (g) => (n(), f("button", {
              key: g.value,
              type: "button",
              class: "kx-settings-rail-item",
              "aria-current": g.value === e.value ? "true" : void 0,
              onClick: (i) => o.$emit("update:value", g.value)
            }, [
              g.icon ? (n(), K(r(ce), {
                key: 0,
                class: "kx-settings-rail-icon",
                icon: g.icon,
                "aria-hidden": "true"
              }, null, 8, ["icon"])) : A("", !0),
              s("span", sn, E(g.label), 1)
            ], 8, nn))), 128))
          ], 2))), 128))
        ], 42, ln)
      ]),
      _: 2
    }, [
      e.title && o.$slots.actions ? {
        name: "actions",
        fn: j(() => [
          Be(o.$slots, "actions")
        ]),
        key: "0"
      } : void 0
    ]), 1040));
  }
}), Wo = Symbol("work-navigation");
function dn() {
  return tl(Wo, () => {
  });
}
function un(e) {
  if (e.name === "boards") return "";
  const a = encodeURIComponent(e.board);
  return e.name === "settings" ? `${a}/settings` : a;
}
const Zt = (e) => `/api/v1/work/boards/${encodeURIComponent(e)}`, po = (e) => ({
  declaration: e.declaration,
  expected_generation: e.expected_generation,
  plugin_configs: e.plugin_configs,
  ...Object.keys(e.resolutions).length ? { resolutions: e.resolutions } : {}
}), Jt = {
  packPlan: (e, a) => Xt(`${Zt(e)}/pack_plan`, a, "Pack plan"),
  packApply: (e, a, t) => Xt(`${Zt(e)}/pack_apply`, { ...a, key: t }, "Apply pack"),
  plan: (e, a) => Xt(`${Zt(e)}/plan_schema`, po(a), "Schema plan"),
  apply: (e, a, t) => Xt(`${Zt(e)}/apply_schema`, { ...po(a), key: t }, "Apply schema"),
  resume: (e) => Xt(`${Zt(e)}/resume_migration`, {}, "Resume migration"),
  configure: (e, a, t) => Xt(`${Zt(e)}/configure_plugin`, { plugin: a, ...t === void 0 ? {} : { config: t } }, "Configure plugin")
}, cn = {
  class: "work-settings-card work-stack",
  "aria-label": "Fields with saved values"
}, vn = ["disabled"], fn = { key: 0 }, mn = { class: "work-small" }, pn = ["aria-label"], gn = { class: "work-muted work-small" }, hn = { key: 0 }, bn = {
  key: 0,
  class: "work-row work-field-removal-confirm"
}, yn = {
  key: 1,
  class: "work-muted work-small",
  role: "status"
}, kn = /* @__PURE__ */ ge({
  __name: "FieldRemovals",
  props: {
    removals: {},
    original: {},
    draft: {},
    choices: {},
    disabled: { type: Boolean },
    dropConfirmed: { type: Boolean }
  },
  emits: ["choose", "update:dropConfirmed"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = gt(), d = [
      { value: "keep", label: "Keep the field" },
      { value: "archive", label: "Archive the values" },
      { value: "drop", label: "Delete the values" }
    ], v = F(() => t.removals.map((u) => {
      const I = t.original.fields?.find((k) => k.code === u.code) ?? t.draft.fields?.find((k) => k.code === u.code), h = u.item_type ? t.original.item_types?.find((k) => k.id === u.item_type) : void 0, y = u.item_type ? h?.title || Oe(u.item_type) : "", p = t.choices[u.path ?? ""] ?? "keep";
      return { change: u, path: u.path ?? "", field: I ? Ke(I) : Oe(u.code), typeTitle: y, choice: p };
    })), m = F(() => v.value.filter((u) => u.choice === "drop")), g = F(() => v.value.some((u) => u.choice === "keep")), i = (u) => u === void 0 ? "Items" : u === 1 ? "1 item" : u.toLocaleString() + " items";
    function c(u, I) {
      return u === "archive" ? I ? `${I} items stop showing the field. Saved values stay stored and return if the field is added back.` : "The field is removed. Saved values stay stored and return if the field is added back." : u === "drop" ? "Saved values are deleted. Audit history follows the board’s retention settings." : "Nothing changes for this field. To apply the rest of the draft, choose Archive or Delete.";
    }
    return (u, I) => (n(), f("section", cn, [
      I[4] || (I[4] = s("h3", { class: "work-row-title" }, "Fields with saved values", -1)),
      I[5] || (I[5] = s("p", { class: "work-muted work-small" }, "This draft removes fields that items still use. Choose what happens to their values.", -1)),
      (n(!0), f(X, null, se(v.value, (h, y) => (n(), f("fieldset", {
        key: h.path,
        class: "work-field-removal work-stack work-tight",
        disabled: e.disabled
      }, [
        s("legend", null, [
          s("strong", null, E(h.field), 1),
          h.typeTitle ? (n(), f("span", fn, " · " + E(h.typeTitle), 1)) : A("", !0)
        ]),
        s("p", mn, E(i(h.change.count)) + " on this board " + E(h.change.count === 1 ? "holds a value" : "hold values") + " in this field" + E(h.typeTitle ? "; " + h.typeTitle + " items lose it." : "."), 1),
        s("div", {
          class: "work-row work-wrap",
          role: "radiogroup",
          "aria-label": "What happens to " + h.field + " values"
        }, [
          (n(), f(X, null, se(d, (p) => s("label", {
            key: p.value,
            class: "work-row work-field-removal-choice"
          }, [
            b(r(en), {
              "input-id": r(o) + "-" + y + "-" + p.value,
              name: r(o) + "-" + y,
              value: p.value,
              "model-value": h.choice,
              "onUpdate:modelValue": (k) => l("choose", h.path, k)
            }, null, 8, ["input-id", "name", "value", "model-value", "onUpdate:modelValue"]),
            s("span", null, E(p.label), 1)
          ])), 64))
        ], 8, pn),
        s("p", gn, E(c(h.choice, h.typeTitle)), 1),
        b(Me, {
          class: "work-small",
          label: "Technical details"
        }, {
          default: j(() => [
            s("p", null, [
              I[2] || (I[2] = G("Field ", -1)),
              s("code", null, E(h.change.code), 1),
              h.change.item_type ? (n(), f("span", hn, [
                I[1] || (I[1] = G(" · item type ", -1)),
                s("code", null, E(h.change.item_type), 1)
              ])) : A("", !0)
            ]),
            s("p", null, [
              I[3] || (I[3] = G("Resolution path ", -1)),
              s("code", null, E(h.path), 1)
            ])
          ]),
          _: 2
        }, 1024)
      ], 8, vn))), 128)),
      m.value.length ? (n(), f("label", bn, [
        b(r(Rt), {
          binary: "",
          "model-value": e.dropConfirmed,
          disabled: e.disabled,
          "onUpdate:modelValue": I[0] || (I[0] = (h) => l("update:dropConfirmed", h))
        }, null, 8, ["model-value", "disabled"]),
        s("span", null, "Delete the saved values in " + E(m.value.map((h) => h.field).join(", ")) + ". This cannot be undone.", 1)
      ])) : A("", !0),
      g.value ? (n(), f("p", yn, "Fields set to Keep block this draft. Discard the draft to keep everything as it is.")) : A("", !0)
    ]));
  }
}), Yl = /* @__PURE__ */ ge({
  __name: "ContentAction",
  props: {
    as: { default: "button" },
    disabled: { type: Boolean },
    role: { default: "button" }
  },
  emits: ["activate"],
  setup(e, { emit: a }) {
    const t = e, l = a;
    function o(v) {
      if (t.disabled || v.defaultPrevented) return;
      const m = v.target;
      if (m instanceof Element && m !== v.currentTarget) {
        const g = m.closest('[data-work-action], button, a, input, textarea, [role="combobox"], [role="checkbox"], [role="switch"], details');
        if (g && g !== v.currentTarget) return;
      }
      l("activate", v);
    }
    function d(v) {
      v.target !== v.currentTarget || !["Enter", " "].includes(v.key) || (v.preventDefault(), t.disabled || l("activate", v));
    }
    return (v, m) => (n(), K(Va(e.as), {
      "data-work-action": "",
      class: "work-content-action",
      type: e.as === "button" ? "button" : void 0,
      role: e.role,
      tabindex: e.disabled ? -1 : 0,
      disabled: e.as === "button" ? e.disabled : void 0,
      "aria-disabled": e.disabled || void 0,
      onClick: o,
      onKeydown: d
    }, {
      default: j(() => [
        Be(v.$slots, "default")
      ]),
      _: 3
    }, 40, ["type", "role", "tabindex", "disabled", "aria-disabled"]));
  }
}), ll = Symbol("section row"), wn = { class: "work-definition" }, $n = {
  key: 0,
  class: "work-definition-handle"
}, Vn = { class: "work-definition-lead" }, xn = ["title"], Cn = {
  key: 0,
  class: "work-definition-description"
}, Sn = { class: "work-definition-details" }, Tn = { class: "work-definition-code" }, In = ["title"], Dn = { class: "work-definition-kind" }, Un = {
  key: 0,
  class: "work-definition-kind-label"
}, An = { class: "work-definition-kind-value" }, En = { class: "work-definition-flags" }, On = { class: "work-definition-usage" }, Rn = { class: "work-definition-actions" }, Pn = ["inert"], Ja = /* @__PURE__ */ ge({
  __name: "DefinitionRow",
  props: /* @__PURE__ */ Wl({
    title: {},
    code: {},
    kind: {},
    kindLabel: {},
    description: {},
    initialOpen: { type: Boolean },
    routeSection: {},
    routeId: {}
  }, {
    open: { type: Boolean, default: !1 },
    openModifiers: {}
  }),
  emits: ["update:open"],
  setup(e) {
    const a = e, t = ql(e, "open");
    a.initialOpen && (t.value = !0);
    const l = Eo(), o = tl(ll, void 0);
    function d(m) {
      return !!a.routeSection && !!a.routeId && m === a.routeSection + "/" + a.routeId;
    }
    ke(() => o?.selected.value, (m, g) => {
      d(m) ? t.value = !0 : d(g) && (t.value = !1);
    }, { immediate: !0 });
    function v() {
      t.value = !t.value, a.routeSection && a.routeId && o?.choose(a.routeSection, a.routeId, t.value);
    }
    return (m, g) => (n(), f("article", wn, [
      s("header", {
        class: dt(["work-definition-head", { "work-definition-has-handle": r(l).handle }])
      }, [
        r(l).handle ? (n(), f("div", $n, [
          Be(m.$slots, "handle")
        ])) : A("", !0),
        s("div", Vn, [
          b(Yl, {
            class: "work-definition-toggle",
            "aria-expanded": t.value,
            onActivate: v
          }, {
            default: j(() => [
              b(r(ce), {
                icon: "tabler:chevron-right",
                "aria-hidden": "true"
              }),
              s("span", {
                class: "work-row-title",
                title: e.title
              }, E(e.title), 9, xn)
            ]),
            _: 1
          }, 8, ["aria-expanded"]),
          e.description ? (n(), f("p", Cn, E(e.description), 1)) : A("", !0)
        ]),
        s("div", Sn, [
          s("span", Tn, [
            e.code ? (n(), f("code", {
              key: 0,
              class: "work-mono",
              title: e.code
            }, E(e.code), 9, In)) : A("", !0)
          ]),
          s("span", Dn, [
            e.kind ? (n(), K(r(Xe), {
              key: 0,
              severity: "secondary"
            }, {
              default: j(() => [
                e.kindLabel ? (n(), f("span", Un, E(e.kindLabel) + ":", 1)) : A("", !0),
                s("span", An, E(e.kind), 1)
              ]),
              _: 1
            })) : A("", !0),
            Be(m.$slots, "status")
          ]),
          s("span", En, [
            Be(m.$slots, "flags")
          ]),
          s("div", On, [
            Be(m.$slots, "usage")
          ])
        ]),
        s("div", Rn, [
          Be(m.$slots, "actions")
        ])
      ], 2),
      b(Gl, {
        name: "work-panel",
        persisted: ""
      }, {
        default: j(() => [
          vt(s("div", {
            inert: !t.value,
            class: "work-definition-body work-stack"
          }, [
            Be(m.$slots, "default")
          ], 8, Pn), [
            [Vt, t.value]
          ])
        ]),
        _: 3
      })
    ]));
  }
}), Nn = { class: "work-definition-scroll" }, Mn = {
  key: 0,
  class: "work-definition-columns",
  "aria-hidden": "true"
}, Fn = { key: 0 }, Ln = { class: "work-definition-usage" }, Ya = /* @__PURE__ */ ge({
  __name: "DefinitionList",
  props: {
    count: {},
    columns: {}
  },
  setup(e) {
    return (a, t) => (n(), f("div", Nn, [
      s("div", {
        class: dt(["work-field-builder", "work-definitions-" + e.columns])
      }, [
        e.count > 3 && e.columns !== "plugins" ? (n(), f("div", Mn, [
          t[0] || (t[0] = s("span", null, null, -1)),
          t[1] || (t[1] = s("span", null, "Name", -1)),
          t[2] || (t[2] = s("span", { class: "work-definition-code" }, "Identifier", -1)),
          s("span", null, E(e.columns === "types" ? "Workflow" : "Kind"), 1),
          e.columns === "fields" ? (n(), f("span", Fn, "Details")) : A("", !0),
          s("span", Ln, E(e.columns === "fields" ? "Used by" : "Details"), 1),
          t[3] || (t[3] = s("span", null, null, -1))
        ])) : A("", !0),
        Be(a.$slots, "default")
      ], 2)
    ]));
  }
}), Bn = { class: "work-stack work-tight" }, zn = {
  key: 0,
  class: "work-small work-muted"
}, jn = {
  key: 1,
  role: "alert",
  class: "work-error"
}, qn = { class: "work-json-example" }, Mt = /* @__PURE__ */ ge({
  __name: "JsonInput",
  props: {
    label: {},
    modelValue: {},
    shape: {},
    hint: {},
    example: {},
    commit: { type: Function }
  },
  emits: ["update:modelValue", "validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = z(""), d = z("");
    ke(() => t.modelValue, (m) => {
      o.value = m === void 0 ? "" : JSON.stringify(m, null, 2), d.value = "", l("validity", !0);
    }, { immediate: !0 }), wt(() => l("validity", !0));
    function v(m) {
      o.value = m;
      try {
        const g = m.trim() ? JSON.parse(m) : void 0;
        if (g !== void 0 && t.shape === "object" && (!g || typeof g != "object" || Array.isArray(g))) throw new Error("Enter a JSON object.");
        if (g !== void 0 && t.shape === "array" && !Array.isArray(g)) throw new Error("Enter a JSON array.");
        if (t.commit) {
          const i = t.commit(g);
          if (i) throw new Error(i);
        } else l("update:modelValue", g);
        d.value = "", l("validity", !0);
      } catch (g) {
        d.value = g instanceof Error ? g.message : "Invalid JSON.", l("validity", !1);
      }
    }
    return (m, g) => (n(), K(Me, {
      class: "work-json-disclosure",
      label: `Edit as JSON · ${e.label}`
    }, {
      default: j(() => [
        s("label", Bn, [
          s("span", null, E(e.label), 1),
          e.hint ? (n(), f("span", zn, E(e.hint), 1)) : A("", !0),
          b(r(sa), {
            class: "work-json-input",
            rows: "3",
            "aria-label": e.label,
            value: o.value,
            "aria-invalid": !!d.value,
            onInput: g[0] || (g[0] = (i) => v(i.target.value))
          }, null, 8, ["aria-label", "value", "aria-invalid"]),
          d.value ? (n(), f("span", jn, E(d.value), 1)) : A("", !0)
        ]),
        g[1] || (g[1] = s("p", { class: "work-small work-muted" }, "Example", -1)),
        s("pre", qn, E(JSON.stringify(e.example ?? (e.shape === "array" ? [] : {}), null, 2)), 1)
      ]),
      _: 1
    }, 8, ["label"]));
  }
}), Wn = [
  { code: "key", form: "text", index: "key" },
  { code: "type", form: "text", index: "key" },
  { code: "state", form: "text", index: "key" },
  { code: "category", form: "text", index: "key" },
  { code: "rank", form: "text", index: "key" },
  { code: "parent", form: "text", index: "key" },
  { code: "created_at", form: "time", index: "key" },
  { code: "updated_at", form: "time", index: "key" }
];
function Gn(e) {
  const a = e.compiled.processes?.flatMap((t) => t.states.map((l) => ({ id: l.id, label: l.name }))) ?? [];
  return [...Wn.filter((t) => t.code !== "rank").map((t) => t.code === "state" ? { ...t, type: "option", options: a } : t.code === "category" ? { ...t, type: "option", options: ["triage", "backlog", "unstarted", "started", "completed", "canceled"].map((l) => ({ id: l })) } : t), ...(e.compiled.fields ?? []).filter((t) => t.index && t.index !== "none")];
}
function Kn(e) {
  if (e?.cardinality && e.cardinality !== "one") return ["has", "in", "nin", "is_null", ...e.type === "principal" ? ["member_of"] : []];
  const a = ["eq", "neq", "in", "nin", "is_null", ...e?.type === "principal" ? ["member_of"] : []];
  return e && (["int", "number", "dec", "time", "quantity"].includes(e.form ?? "") || e.index === "number") && a.push("lt", "lte", "gt", "gte", "between"), e?.form === "text" && e.type !== "option" && a.push("contains", "starts_with"), a;
}
const Hn = { class: "work-field-control" }, Jn = ["id"], Yn = {
  key: 1,
  class: "work-stack work-tight"
}, Xn = { class: "work-chips" }, Zn = {
  key: 5,
  class: "work-row"
}, Qn = ["inert"], _n = ["value"], es = {
  key: 1,
  class: "work-muted"
}, ts = ["inert"], as = ["value"], ls = {
  key: 1,
  class: "work-muted"
}, os = {
  key: 11,
  class: "work-stack work-tight"
}, is = {
  class: "work-stack work-tight",
  "aria-label": "Matching items"
}, ns = { class: "work-mono" }, ss = {
  key: 15,
  class: "work-error work-small",
  role: "alert"
}, Go = /* @__PURE__ */ ge({
  __name: "FieldControl",
  props: {
    boardId: {},
    field: {},
    modelValue: {},
    disabled: { type: Boolean },
    inputId: {},
    editorTag: {},
    linkTag: {}
  },
  emits: ["update:modelValue", "validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = F(() => t.inputId ?? `field-${t.field.code}`), d = F(() => !!t.field.cardinality && t.field.cardinality !== "one"), v = F(() => Array.isArray(t.modelValue) ? t.modelValue : []), m = F(() => t.modelValue == null ? "" : typeof t.modelValue == "object" ? Gt(t.modelValue) : String(t.modelValue)), g = F(() => {
      const C = t.modelValue;
      return C && typeof C == "object" && "ref" in C && Array.isArray(C.ref) ? String(C.ref[1] ?? "") : "";
    }), i = F(() => t.disabled || co(t.field)), c = z(!1), u = z(!1), I = z(!1), h = z(""), y = z(""), p = z([]), k = ia(), T = z([]);
    let V = 0, O;
    const R = /* @__PURE__ */ new Set();
    ke(v, (C) => {
      T.value = O ?? C.map((x, S) => T.value[S] ?? V++), O = void 0;
    }, { immediate: !0 });
    function W(C) {
      l("update:modelValue", C);
    }
    function oe(C, x) {
      const S = [...v.value];
      S[C] = x, W(S);
    }
    function Z(C, x) {
      x ? R.delete(C) : R.add(C), l("validity", !R.size);
    }
    function ie(C) {
      R.delete(T.value[C]), l("validity", !R.size), O = T.value.filter((x, S) => S !== C), W(v.value.filter((x, S) => S !== C));
    }
    function re() {
      O = [...T.value, V++], W([...v.value, t.field.form === "bool" ? !1 : t.field.form === "record" ? {} : ""]);
    }
    function de(C) {
      const x = C.detail, S = x?.principal_id ?? x?.id;
      W(S ? { kind: x.type ?? "user", id: S } : void 0);
    }
    function ue(C) {
      const x = C.detail;
      W(x?.thread_id ? { ref: ["component", x.thread_id] } : void 0);
    }
    const te = z("");
    let M = "";
    ke(() => t.modelValue, (C) => {
      const x = JSON.stringify(C ?? {}, null, 2);
      x !== M && (M = x, te.value = x, h.value = "", l("validity", !0));
    }, { immediate: !0 });
    function _(C) {
      te.value = C;
      try {
        const x = JSON.parse(C);
        if (!x || typeof x != "object" || Array.isArray(x)) throw new Error("Enter a JSON object.");
        if (t.field.type === "rich_text" && !("type" in x && typeof x.type == "string")) throw new Error("The document needs a type.");
        M = JSON.stringify(x, null, 2), h.value = "", l("validity", !0), W(x);
      } catch (x) {
        h.value = x instanceof Error ? x.message : "Invalid JSON.", l("validity", !1);
      }
    }
    function L(C) {
      if (!C) {
        l("validity", !0), W(void 0);
        return;
      }
      const x = Number.isFinite(Number(C)) && (t.field.form !== "int" || Number.isSafeInteger(Number(C)));
      l("validity", x), x && W(t.field.form === "int" ? Number(C) : C);
    }
    const ee = F(() => t.field.config?.format === "date");
    function he(C) {
      W(C ? ee.value ? C : new Date(C).toISOString() : void 0);
    }
    const xe = F(() => {
      if (typeof t.modelValue != "string") return "";
      if (ee.value) return t.modelValue.slice(0, 10);
      const C = new Date(t.modelValue);
      return Number.isNaN(C.getTime()) ? "" : new Date(C.getTime() - C.getTimezoneOffset() * 6e4).toISOString().slice(0, 16);
    });
    function Ue(C) {
      W(C.detail?.ref);
    }
    function Ae(C) {
      W(C.detail?.value);
    }
    let Se;
    ke(y, () => {
      const C = k();
      if (clearTimeout(Se), !y.value.trim()) {
        p.value = [];
        return;
      }
      Se = setTimeout(async () => {
        try {
          const x = y.value.trim(), S = /^[A-Z][A-Z0-9]{1,9}-[0-9]+$/.test(x) ? [(await xt.item(t.boardId, { key: x })).item] : (await xt.query(t.boardId, { where: { field: "title", op: "contains", value: x }, limit: 8 })).items;
          C() && (p.value = S, h.value = "");
        } catch (x) {
          C() && (h.value = rt(x, "Could not search items."));
        }
      }, 200);
    });
    function we(C) {
      W({ board: t.boardId, item: C.id }), y.value = "", p.value = [];
    }
    Sa(async () => {
      t.field.type === "principal" ? c.value = await Pt("wc-principal-picker") : t.field.config?.target === "component" && (c.value = await Pt("wc-component-picker"));
    });
    for (const [C, x] of [[() => t.editorTag, I], [() => t.linkTag, u]])
      ke(C, async (S, w, P) => {
        let N = !0;
        if (P(() => {
          N = !1;
        }), x.value = !1, S) {
          const U = await Pt(S);
          N && (x.value = U);
        }
      }, { immediate: !0 });
    return Kl(() => {
      clearTimeout(Se), k();
    }), (C, x) => {
      const S = Oo("FieldControl", !0);
      return n(), f("div", Hn, [
        r(co)(e.field) ? (n(), f("output", {
          key: 0,
          id: o.value,
          class: "work-read-value"
        }, E(r(Gt)(e.modelValue, e.field)), 9, Jn)) : d.value ? (n(), f("div", Yn, [
          s("div", Xn, [
            (n(!0), f(X, null, se(v.value, (w, P) => (n(), K(r(Xe), {
              key: T.value[P],
              class: "kx-tag-sm",
              severity: "secondary"
            }, {
              default: j(() => [
                G(E(r(Gt)(w, e.field)) + " ", 1),
                b(r(Y), {
                  type: "button",
                  class: "work-icon-button",
                  disabled: i.value,
                  "aria-label": "Remove value " + (P + 1),
                  onClick: (N) => ie(P),
                  severity: "secondary",
                  text: "",
                  size: "small"
                }, {
                  default: j(() => [
                    b(r(ce), {
                      icon: "tabler:x",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                }, 8, ["disabled", "aria-label", "onClick"])
              ]),
              _: 2
            }, 1024))), 128))
          ]),
          (n(!0), f(X, null, se(v.value, (w, P) => (n(), f("div", {
            key: T.value[P],
            class: "work-stack work-tight"
          }, [
            b(S, {
              "board-id": e.boardId,
              field: { ...e.field, cardinality: "one" },
              "model-value": w,
              "input-id": o.value + "-" + T.value[P],
              disabled: i.value,
              "editor-tag": e.editorTag,
              "link-tag": e.linkTag,
              "onUpdate:modelValue": (N) => oe(P, N),
              onValidity: (N) => Z(T.value[P], N)
            }, null, 8, ["board-id", "field", "model-value", "input-id", "disabled", "editor-tag", "link-tag", "onUpdate:modelValue", "onValidity"])
          ]))), 128)),
          b(r(Y), {
            label: "Add value",
            severity: "secondary",
            size: "small",
            disabled: i.value,
            onClick: re,
            outlined: ""
          }, {
            icon: j(() => [
              b(r(ce), {
                icon: "tabler:plus",
                "aria-hidden": "true"
              })
            ]),
            _: 1
          }, 8, ["disabled"])
        ])) : e.editorTag && I.value ? (n(), K(Va(e.editorTag), {
          key: 2,
          "board-id": e.boardId,
          value: JSON.stringify(e.modelValue ?? null),
          config: JSON.stringify(e.field.config ?? {}),
          readonly: i.value || void 0,
          onChange: Ae
        }, null, 40, ["board-id", "value", "config", "readonly"])) : e.linkTag && u.value ? (n(), K(Va(e.linkTag), {
          key: 3,
          "board-id": e.boardId,
          kind: e.field.config?.target ?? e.field.type,
          value: JSON.stringify(e.modelValue ?? null),
          readonly: i.value || void 0,
          onChange: Ue
        }, null, 40, ["board-id", "kind", "value", "readonly"])) : e.field.type === "option" ? (n(), K(r(ve), {
          key: 4,
          placeholder: "Not set",
          inputId: o.value,
          "model-value": e.modelValue ?? "",
          disabled: i.value,
          "onUpdate:modelValue": x[0] || (x[0] = (w) => W(w || void 0)),
          appendTo: "self",
          optionLabel: "label",
          optionValue: "value",
          optionDisabled: "disabled",
          options: [{ label: "Not set", value: "", disabled: !1 }, ...(e.field.options ?? []).map((w) => ({ label: w.label ?? w.id, value: w.id, disabled: !1 }))]
        }, null, 8, ["inputId", "model-value", "disabled", "options"])) : e.field.form === "bool" ? (n(), f("label", Zn, [
          b(r(Rt), {
            inputId: o.value,
            "model-value": e.modelValue === !0,
            disabled: i.value,
            "onUpdate:modelValue": x[1] || (x[1] = (w) => W(w)),
            binary: ""
          }, null, 8, ["inputId", "model-value", "disabled"]),
          G(E(e.modelValue === !0 ? "Yes" : e.modelValue === !1 ? "No" : "Not set"), 1)
        ])) : e.field.form === "int" ? (n(), K(r(Ct), {
          key: 6,
          inputId: o.value,
          "model-value": m.value === "" ? null : Number(m.value),
          disabled: i.value,
          "onUpdate:modelValue": x[2] || (x[2] = (w) => L(w == null ? "" : String(w))),
          useGrouping: !1
        }, null, 8, ["inputId", "model-value", "disabled"])) : e.field.form === "dec" ? (n(), K(r(Ie), {
          key: 7,
          id: o.value,
          inputmode: "decimal",
          "model-value": m.value,
          disabled: i.value,
          "onUpdate:modelValue": x[3] || (x[3] = (w) => L(w ?? ""))
        }, null, 8, ["id", "model-value", "disabled"])) : e.field.form === "time" ? (n(), K(r(Ie), {
          key: 8,
          id: o.value,
          type: ee.value ? "date" : "datetime-local",
          value: xe.value,
          disabled: i.value,
          onInput: x[4] || (x[4] = (w) => he(w.target.value))
        }, null, 8, ["id", "type", "value", "disabled"])) : e.field.type === "principal" ? (n(), f("div", {
          key: 9,
          inert: i.value || void 0,
          class: "work-stack work-tight"
        }, [
          c.value ? (n(), f("wc-principal-picker", {
            key: 0,
            value: JSON.stringify(e.modelValue ?? {}),
            kinds: "user,group",
            onConfigChanged: de
          }, null, 40, _n)) : (n(), f("span", es, E(r(Gt)(e.modelValue, e.field)) + " · Person picker is unavailable.", 1))
        ], 8, Qn)) : e.field.config?.target === "component" ? (n(), f("div", {
          key: 10,
          inert: i.value || void 0
        }, [
          c.value ? (n(), f("wc-component-picker", {
            key: 0,
            value: JSON.stringify({ thread_id: g.value }),
            onChange: ue
          }, null, 40, as)) : (n(), f("span", ls, "Component picker is unavailable."))
        ], 8, ts)) : e.field.type === "item" ? (n(), f("div", os, [
          b(r(Xe), {
            class: "kx-tag-sm",
            severity: "secondary"
          }, {
            default: j(() => [
              G(E(r(Gt)(e.modelValue, e.field)), 1)
            ]),
            _: 1
          }),
          b(r(Ie), {
            id: o.value,
            modelValue: y.value,
            "onUpdate:modelValue": x[5] || (x[5] = (w) => y.value = w),
            disabled: i.value,
            placeholder: "Search a title or enter an item key",
            "aria-label": "Search items"
          }, null, 8, ["id", "modelValue", "disabled"]),
          s("div", is, [
            (n(!0), f(X, null, se(p.value, (w) => (n(), K(Yl, {
              key: w.id,
              class: "work-match-item",
              disabled: i.value,
              onActivate: (P) => we(w)
            }, {
              default: j(() => [
                s("code", ns, E(w.key), 1),
                s("span", null, E(r(Gt)(w.values.title)), 1)
              ]),
              _: 2
            }, 1032, ["disabled", "onActivate"]))), 128))
          ]),
          e.modelValue ? (n(), K(r(Y), {
            key: 0,
            label: "Clear reference",
            severity: "secondary",
            size: "small",
            disabled: i.value,
            onClick: x[6] || (x[6] = (w) => W(void 0)),
            outlined: ""
          }, {
            icon: j(() => [
              b(r(ce), {
                icon: "tabler:list-check",
                "aria-hidden": "true"
              })
            ]),
            _: 1
          }, 8, ["disabled"])) : A("", !0)
        ])) : e.field.form === "record" || e.field.type === "rich_text" || e.field.form === "quantity" || e.field.form === "ref" ? (n(), K(r(sa), {
          key: 12,
          id: o.value,
          "model-value": te.value,
          rows: "3",
          disabled: i.value,
          "aria-invalid": !!h.value,
          "onUpdate:modelValue": x[7] || (x[7] = (w) => _(w ?? ""))
        }, null, 8, ["id", "model-value", "disabled", "aria-invalid"])) : e.field.code === "description" ? (n(), K(r(sa), {
          key: 13,
          id: o.value,
          "model-value": m.value,
          rows: "4",
          disabled: i.value,
          "onUpdate:modelValue": x[8] || (x[8] = (w) => W(w))
        }, null, 8, ["id", "model-value", "disabled"])) : (n(), K(r(Ie), {
          key: 14,
          id: o.value,
          "model-value": m.value,
          disabled: i.value,
          "onUpdate:modelValue": x[9] || (x[9] = (w) => W(w))
        }, null, 8, ["id", "model-value", "disabled"])),
        h.value ? (n(), f("span", ss, E(h.value), 1)) : A("", !0)
      ]);
    };
  }
}), rs = { class: "work-stack work-tight work-operand-control" }, ds = { class: "work-row work-small" }, us = {
  key: 1,
  class: "work-muted work-small"
}, cs = {
  key: 2,
  class: "work-stack work-tight"
}, vs = { class: "work-small" }, fs = {
  key: 0,
  class: "work-error work-small",
  role: "alert"
}, va = /* @__PURE__ */ ge({
  __name: "OperandControl",
  props: {
    boardId: {},
    field: {},
    modelValue: {},
    multiple: { type: Boolean },
    label: {},
    disabled: { type: Boolean }
  },
  emits: ["update:modelValue", "validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = F(() => "$actor" in nt(t.modelValue) ? "actor" : "$now" in nt(t.modelValue) ? "now" : "literal"), d = z(""), v = z("");
    ke(() => t.modelValue, (i) => {
      d.value = JSON.stringify(i ?? []), v.value = "";
    }, { immediate: !0 });
    function m(i) {
      l("update:modelValue", i === "actor" ? { $actor: "id" } : i === "now" ? { $now: "P0D" } : void 0), l("validity", !0);
    }
    function g(i) {
      d.value = i;
      try {
        const c = JSON.parse(i);
        if (!Array.isArray(c)) throw new Error("Enter a JSON list.");
        v.value = "", l("validity", !0), l("update:modelValue", c);
      } catch (c) {
        v.value = c instanceof Error ? c.message : "Invalid values.", l("validity", !1);
      }
    }
    return (i, c) => (n(), f("div", rs, [
      s("label", ds, [
        G(E(e.label), 1),
        b(r(ve), {
          "aria-label": e.label + " operand",
          "model-value": o.value,
          disabled: e.disabled,
          "onUpdate:modelValue": c[0] || (c[0] = (u) => m(u)),
          appendTo: "self",
          optionLabel: "label",
          optionValue: "value",
          optionDisabled: "disabled",
          options: [{ label: "Value", value: "literal", disabled: !1 }, { label: "Current actor ($actor)", value: "actor", disabled: !1 }, { label: "Current time ($now)", value: "now", disabled: !1 }]
        }, null, 8, ["aria-label", "model-value", "disabled"])
      ]),
      o.value === "now" ? (n(), K(r(Ie), {
        key: 0,
        "aria-label": e.label + " time offset",
        value: r(nt)(e.modelValue).$now,
        disabled: e.disabled,
        placeholder: "-P7D",
        onInput: c[1] || (c[1] = (u) => l("update:modelValue", { $now: u.target.value }))
      }, null, 8, ["aria-label", "value", "disabled"])) : o.value === "actor" ? (n(), f("span", us, "The signed-in actor’s id")) : e.multiple ? (n(), f("div", cs, [
        s("label", vs, [
          c[5] || (c[5] = G("Values as JSON (operands may appear in the list)", -1)),
          b(r(sa), {
            class: "work-mono",
            "aria-label": e.label + " values",
            value: d.value,
            disabled: e.disabled,
            rows: "2",
            onInput: c[2] || (c[2] = (u) => g(u.target.value))
          }, null, 8, ["aria-label", "value", "disabled"])
        ]),
        v.value ? (n(), f("p", fs, E(v.value), 1)) : A("", !0)
      ])) : (n(), K(Go, {
        key: 3,
        "board-id": e.boardId,
        field: { ...e.field, cardinality: "one" },
        "model-value": e.modelValue,
        disabled: e.disabled,
        "input-id": e.label.replace(/[^a-z0-9]/gi, "-"),
        "onUpdate:modelValue": c[3] || (c[3] = (u) => l("update:modelValue", u)),
        onValidity: c[4] || (c[4] = (u) => l("validity", u))
      }, null, 8, ["board-id", "field", "model-value", "disabled", "input-id"]))
    ]));
  }
}), ms = ["disabled"], ps = { class: "work-small work-mono" }, gs = { class: "work-row work-small" }, hs = { class: "work-row work-wrap" }, bs = { key: 3 }, ys = { class: "work-row work-wrap" }, ks = { class: "work-row" }, ws = { class: "work-row" }, $s = { class: "work-row" }, Vs = {
  key: 3,
  class: "work-row work-wrap"
}, xs = { class: "work-row work-wrap" }, Cs = /* @__PURE__ */ ge({
  __name: "FilterNode",
  props: {
    boardId: {},
    schema: {},
    modelValue: {},
    path: {},
    depth: {},
    disabled: { type: Boolean }
  },
  emits: ["update:modelValue", "validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = F(() => t.path ?? "where"), d = F(() => t.depth ?? 1), v = F(() => ["and", "or", "not", "history", "match", "rel", "children"].find((te) => te in t.modelValue) ?? "field"), m = F(() => Gn(t.schema)), g = F(() => m.value.find((te) => te.code === t.modelValue.field) ?? { code: "value", form: "text" }), i = F(() => nt(t.modelValue.history)), c = F(() => m.value.find((te) => te.code === i.value.field) ?? { code: "history", form: "text" }), u = F(() => Array.isArray(t.modelValue[v.value]) ? t.modelValue[v.value] : []), I = {
      eq: "Equals",
      neq: "Does not equal",
      in: "Is one of",
      nin: "Is none of",
      lt: "Less than",
      lte: "At most",
      gt: "Greater than",
      gte: "At least",
      between: "Between",
      has: "Includes",
      is_null: "Is empty",
      contains: "Contains",
      starts_with: "Starts with",
      member_of: "Is a member of"
    }, h = {
      field: "Field value",
      and: "All conditions",
      or: "Any condition",
      not: "Condition is false",
      history: "Value history",
      rel: "Linked items",
      children: "Child items",
      match: "Search text"
    }, y = () => ({ field: "category", op: "eq", value: "unstarted" }), p = z(/* @__PURE__ */ new Set());
    function k(te, M) {
      M ? p.value.delete(te) : p.value.add(te), l("validity", p.value.size === 0);
    }
    ke(v, () => {
      p.value.clear(), l("validity", !0);
    });
    function T(te) {
      const M = /* @__PURE__ */ new Set();
      for (const _ of p.value) {
        const L = Number(_);
        !Number.isNaN(L) && L !== te && M.add(String(L > te ? L - 1 : L));
      }
      p.value = M, l("validity", M.size === 0), O({ [v.value]: u.value.filter((_, L) => L !== te) });
    }
    function V(te) {
      l("update:modelValue", te);
    }
    function O(te) {
      V({ ...t.modelValue, ...te });
    }
    function R(te) {
      V(te === "field" ? y() : te === "and" || te === "or" ? { [te]: [y()] } : te === "not" ? { not: y() } : te === "history" ? { history: { field: "state", changed: !0 } } : te === "match" ? { match: "" } : te === "children" ? { children: !0, q: "some", where: y() } : { rel: t.schema.compiled.relation_types?.[0]?.id ?? "", dir: "outward", q: "some", where: y() });
    }
    function W(te, M) {
      O({ [v.value]: u.value.map((_, L) => L === te ? M : _) });
    }
    function oe(te, M) {
      const _ = { ...i.value };
      M === void 0 ? (delete _[te], k(te, !0)) : _[te] = M, O({ history: _ });
    }
    function Z(te) {
      p.value.clear(), l("validity", !0);
      const M = { ...i.value };
      delete M.was, delete M.changed, delete M.from, delete M.to, M[te] = te === "changed" ? !0 : "", O({ history: M });
    }
    const ie = { code: "actor", form: "text" }, re = { code: "at", form: "time" }, de = F(() => Array.isArray(i.value.during) ? i.value.during : []);
    function ue(te, M) {
      const _ = [...de.value];
      _[te] = M, oe("during", _);
    }
    return (te, M) => {
      const _ = Oo("FilterNode", !0);
      return n(), f("fieldset", {
        class: "work-filter-node",
        disabled: e.disabled
      }, [
        s("legend", ps, E(o.value), 1),
        s("label", gs, [
          M[21] || (M[21] = G("Condition", -1)),
          b(r(ve), {
            "aria-label": o.value + " condition",
            "model-value": v.value,
            "onUpdate:modelValue": M[0] || (M[0] = (L) => R(L)),
            appendTo: "self",
            optionLabel: "label",
            optionValue: "value",
            optionDisabled: "disabled",
            options: Object.entries(h).map(([L, ee]) => ({ label: ee, value: L, disabled: d.value >= 6 && ["and", "or", "not", "rel", "children"].includes(L) }))
          }, null, 8, ["aria-label", "model-value", "options"])
        ]),
        v.value === "and" || v.value === "or" ? (n(), f(X, { key: 0 }, [
          (n(!0), f(X, null, se(u.value, (L, ee) => (n(), f("div", {
            key: ee,
            class: "work-stack work-tight"
          }, [
            b(_, {
              "board-id": e.boardId,
              schema: e.schema,
              "model-value": L,
              path: o.value + "." + v.value + "[" + ee + "]",
              depth: d.value + 1,
              "onUpdate:modelValue": (he) => W(ee, he),
              onValidity: (he) => k(String(ee), he)
            }, null, 8, ["board-id", "schema", "model-value", "path", "depth", "onUpdate:modelValue", "onValidity"]),
            b(r(Y), {
              label: "Remove condition",
              size: "small",
              severity: "secondary",
              onClick: (he) => T(ee),
              outlined: ""
            }, {
              icon: j(() => [
                b(r(ce), {
                  icon: "tabler:trash",
                  "aria-hidden": "true"
                })
              ]),
              _: 1
            }, 8, ["onClick"])
          ]))), 128)),
          b(r(Y), {
            label: "Add condition",
            size: "small",
            severity: "secondary",
            disabled: d.value >= 6,
            onClick: M[1] || (M[1] = (L) => O({ [v.value]: [...u.value, y()] })),
            outlined: ""
          }, {
            icon: j(() => [
              b(r(ce), {
                icon: "tabler:plus",
                "aria-hidden": "true"
              })
            ]),
            _: 1
          }, 8, ["disabled"])
        ], 64)) : v.value === "not" ? (n(), K(_, {
          key: 1,
          "board-id": e.boardId,
          schema: e.schema,
          "model-value": r(nt)(e.modelValue.not),
          path: o.value + ".not",
          depth: d.value + 1,
          "onUpdate:modelValue": M[2] || (M[2] = (L) => O({ not: L })),
          onValidity: M[3] || (M[3] = (L) => k("nested", L))
        }, null, 8, ["board-id", "schema", "model-value", "path", "depth"])) : v.value === "field" ? (n(), f(X, { key: 2 }, [
          s("div", hs, [
            s("label", null, [
              M[22] || (M[22] = G("Field", -1)),
              b(r(ve), {
                "aria-label": o.value + " field",
                "model-value": e.modelValue.field,
                "onUpdate:modelValue": M[4] || (M[4] = (L) => O({ field: L, op: "eq", value: void 0 })),
                appendTo: "self",
                optionLabel: "label",
                optionValue: "value",
                optionDisabled: "disabled",
                options: [...(m.value ?? []).map((L) => ({ label: r(Ke)(L), value: L.code, disabled: !1 }))]
              }, null, 8, ["aria-label", "model-value", "options"])
            ]),
            s("label", null, [
              M[23] || (M[23] = G("Comparison", -1)),
              b(r(ve), {
                "aria-label": o.value + " operator",
                "model-value": e.modelValue.op,
                "onUpdate:modelValue": M[5] || (M[5] = (L) => O({ op: L, value: L === "is_null" ? !0 : void 0 })),
                appendTo: "self",
                optionLabel: "label",
                optionValue: "value",
                options: r(Kn)(g.value).map((L) => ({ value: L, label: I[L] }))
              }, null, 8, ["aria-label", "model-value", "options"])
            ])
          ]),
          b(va, {
            "board-id": e.boardId,
            field: e.modelValue.op === "is_null" ? { code: "null", form: "bool" } : g.value,
            "model-value": e.modelValue.value,
            multiple: ["in", "nin", "between"].includes(String(e.modelValue.op)),
            label: o.value + " value",
            "onUpdate:modelValue": M[6] || (M[6] = (L) => O({ value: L })),
            onValidity: M[7] || (M[7] = (L) => k("value", L))
          }, null, 8, ["board-id", "field", "model-value", "multiple", "label"])
        ], 64)) : v.value === "match" ? (n(), f("label", bs, [
          M[24] || (M[24] = G("Search", -1)),
          b(r(Ie), {
            "aria-label": o.value + " search",
            value: e.modelValue.match,
            onInput: M[8] || (M[8] = (L) => O({ match: L.target.value }))
          }, null, 8, ["aria-label", "value"])
        ])) : v.value === "history" ? (n(), f(X, { key: 4 }, [
          s("div", ys, [
            s("label", null, [
              M[25] || (M[25] = G("Field", -1)),
              b(r(ve), {
                "aria-label": o.value + " history field",
                "model-value": i.value.field,
                "onUpdate:modelValue": M[9] || (M[9] = (L) => oe("field", L)),
                appendTo: "self",
                optionLabel: "label",
                optionValue: "value",
                optionDisabled: "disabled",
                options: [...(m.value ?? []).map((L) => ({ label: r(Ke)(L), value: L.code, disabled: !1 }))]
              }, null, 8, ["aria-label", "model-value", "options"])
            ]),
            s("label", null, [
              M[26] || (M[26] = G("History", -1)),
              b(r(ve), {
                "aria-label": o.value + " history mode",
                "model-value": i.value.changed ? "changed" : "was",
                "onUpdate:modelValue": M[10] || (M[10] = (L) => Z(L)),
                appendTo: "self",
                optionLabel: "label",
                optionValue: "value",
                optionDisabled: "disabled",
                options: [{ label: "Changed", value: "changed", disabled: !1 }, { label: "Was", value: "was", disabled: !1 }]
              }, null, 8, ["aria-label", "model-value"])
            ])
          ]),
          i.value.changed ? (n(), f(X, { key: 0 }, se(["from", "to"], (L) => s("div", { key: L }, [
            s("label", ks, [
              b(r(Rt), {
                "model-value": L in i.value,
                "aria-label": "Constrain " + L,
                "onUpdate:modelValue": (ee) => oe(L, ee ? "" : void 0),
                binary: ""
              }, null, 8, ["model-value", "aria-label", "onUpdate:modelValue"]),
              G(E(L), 1)
            ]),
            L in i.value ? (n(), K(va, {
              key: 0,
              "board-id": e.boardId,
              field: c.value,
              "model-value": i.value[L],
              label: o.value + " history " + L,
              "onUpdate:modelValue": (ee) => oe(L, ee),
              onValidity: (ee) => k(L, ee)
            }, null, 8, ["board-id", "field", "model-value", "label", "onUpdate:modelValue", "onValidity"])) : A("", !0)
          ])), 64)) : (n(), K(va, {
            key: 1,
            "board-id": e.boardId,
            field: c.value,
            "model-value": i.value.was,
            label: o.value + " history was",
            "onUpdate:modelValue": M[11] || (M[11] = (L) => oe("was", L)),
            onValidity: M[12] || (M[12] = (L) => k("was", L))
          }, null, 8, ["board-id", "field", "model-value", "label"])),
          s("label", ws, [
            b(r(Rt), {
              "model-value": "by" in i.value,
              "aria-label": "Constrain actor",
              "onUpdate:modelValue": M[13] || (M[13] = (L) => oe("by", L ? { $actor: "id" } : void 0)),
              binary: ""
            }, null, 8, ["model-value"]),
            M[27] || (M[27] = G("By actor", -1))
          ]),
          "by" in i.value ? (n(), K(va, {
            key: 2,
            "board-id": e.boardId,
            field: ie,
            "model-value": i.value.by,
            label: o.value + " history by",
            "onUpdate:modelValue": M[14] || (M[14] = (L) => oe("by", L))
          }, null, 8, ["board-id", "model-value", "label"])) : A("", !0),
          s("label", $s, [
            b(r(Rt), {
              "model-value": "during" in i.value,
              "aria-label": "Constrain time window",
              "onUpdate:modelValue": M[15] || (M[15] = (L) => oe("during", L ? [{ $now: "-P30D" }, { $now: "P0D" }] : void 0)),
              binary: ""
            }, null, 8, ["model-value"]),
            M[28] || (M[28] = G("During", -1))
          ]),
          "during" in i.value ? (n(), f("div", Vs, [
            (n(), f(X, null, se(["start", "end"], (L, ee) => b(va, {
              key: L,
              "board-id": e.boardId,
              field: re,
              "model-value": de.value[ee],
              label: o.value + " during " + L,
              "onUpdate:modelValue": (he) => ue(ee, he)
            }, null, 8, ["board-id", "model-value", "label", "onUpdate:modelValue"])), 64))
          ])) : A("", !0)
        ], 64)) : (n(), f(X, { key: 5 }, [
          s("div", xs, [
            v.value === "rel" ? (n(), f(X, { key: 0 }, [
              s("label", null, [
                M[29] || (M[29] = G("Relation", -1)),
                b(r(ve), {
                  "model-value": e.modelValue.rel,
                  "onUpdate:modelValue": M[16] || (M[16] = (L) => O({ rel: L })),
                  appendTo: "self",
                  optionLabel: "label",
                  optionValue: "value",
                  optionDisabled: "disabled",
                  options: [...(e.schema.compiled.relation_types ?? []).map((L) => ({ label: L.outward ?? L.id, value: L.id, disabled: !1 }))]
                }, null, 8, ["model-value", "options"])
              ]),
              s("label", null, [
                M[30] || (M[30] = G("Direction", -1)),
                b(r(ve), {
                  "model-value": e.modelValue.dir,
                  "onUpdate:modelValue": M[17] || (M[17] = (L) => O({ dir: L })),
                  appendTo: "self",
                  optionLabel: "label",
                  optionValue: "value",
                  optionDisabled: "disabled",
                  options: [{ label: "Outward", value: "outward", disabled: !1 }, { label: "Inward", value: "inward", disabled: !1 }]
                }, null, 8, ["model-value"])
              ])
            ], 64)) : A("", !0),
            s("label", null, [
              M[31] || (M[31] = G("Quantifier", -1)),
              b(r(ve), {
                "model-value": e.modelValue.q,
                "onUpdate:modelValue": M[18] || (M[18] = (L) => O({ q: L })),
                appendTo: "self",
                options: ["some", "every", "none"]
              }, null, 8, ["model-value"])
            ])
          ]),
          b(_, {
            "board-id": e.boardId,
            schema: e.schema,
            "model-value": r(nt)(e.modelValue.where),
            path: o.value + ".where",
            depth: d.value + 1,
            "onUpdate:modelValue": M[19] || (M[19] = (L) => O({ where: L })),
            onValidity: M[20] || (M[20] = (L) => k("nested", L))
          }, null, 8, ["board-id", "schema", "model-value", "path", "depth"])
        ], 64))
      ], 8, ms);
    };
  }
}), Ss = { class: "work-stack work-tight" }, Ts = { class: "work-row work-small" }, Xl = /* @__PURE__ */ ge({
  __name: "ConditionEditor",
  props: {
    modelValue: {},
    draft: {},
    boardId: {},
    label: {}
  },
  emits: ["update:modelValue", "validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = F(() => ({ declaration: t.draft, compiled: t.draft, generation: 0, as_of: 0, key_prefix: "" })), d = /* @__PURE__ */ new Set();
    function v(g, i) {
      i ? d.delete(g) : d.add(g), l("validity", !d.size);
    }
    function m(g) {
      l("update:modelValue", g ? { field: t.draft.fields?.[0]?.code ?? "state", op: "eq" } : void 0), g || (d.clear(), l("validity", !0));
    }
    return wt(() => l("validity", !0)), (g, i) => (n(), f("section", Ss, [
      s("label", Ts, [
        b(r(lt), {
          "model-value": e.modelValue != null,
          "aria-label": e.label,
          "onUpdate:modelValue": m
        }, null, 8, ["model-value", "aria-label"]),
        G(E(e.label), 1)
      ]),
      e.modelValue != null ? (n(), K(Cs, {
        key: 0,
        schema: o.value,
        "board-id": e.boardId ?? "",
        "model-value": r(nt)(e.modelValue),
        path: e.label,
        "onUpdate:modelValue": i[0] || (i[0] = (c) => l("update:modelValue", c)),
        onValidity: i[1] || (i[1] = (c) => v("structured", c))
      }, null, 8, ["schema", "board-id", "model-value", "path"])) : A("", !0),
      e.modelValue != null ? (n(), K(Mt, {
        key: 1,
        label: e.label + " predicate",
        "model-value": e.modelValue,
        hint: "Use any predicate accepted by Work, including installed or deeply nested forms.",
        "onUpdate:modelValue": i[2] || (i[2] = (c) => l("update:modelValue", c)),
        onValidity: i[3] || (i[3] = (c) => v("raw", c))
      }, null, 8, ["label", "model-value"])) : A("", !0)
    ]));
  }
}), Is = {
  key: 0,
  class: "kx-err",
  role: "alert"
}, Ds = ["aria-label"], Us = { class: "work-field-label" }, As = {
  key: 0,
  class: "work-chips"
}, Es = ["kinds"], Os = {
  key: 2,
  class: "work-muted work-small"
}, Zl = /* @__PURE__ */ ge({
  __name: "PrincipalsPicker",
  props: {
    modelValue: {},
    label: {},
    kinds: {},
    boardId: {}
  },
  emits: ["update:modelValue"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = z(!1), d = z(0), v = F(() => t.modelValue ?? []), { principalLabel: m, rememberPrincipal: g, nameError: i } = No(() => t.boardId ?? "", () => v.value);
    Sa(async () => {
      o.value = await Pt("wc-principal-picker");
    });
    function c(u) {
      const I = u.detail, h = I?.principal_id ?? I?.id;
      if (!h) return;
      const y = { kind: I.type ?? "user", id: h };
      I.label && g(y, I.label), v.value.some((p) => p.id === h && p.kind === y.kind) || l("update:modelValue", [...v.value, y]), d.value++;
    }
    return (u, I) => (n(), f(X, null, [
      r(i) ? (n(), f("p", Is, E(r(i)), 1)) : A("", !0),
      s("section", {
        class: "work-stack work-tight work-principals-picker",
        "aria-label": e.label
      }, [
        s("h4", Us, E(e.label), 1),
        v.value.length ? (n(), f("div", As, [
          (n(!0), f(X, null, se(v.value, (h, y) => (n(), K(r(Xe), {
            key: h.kind + h.id,
            severity: "secondary",
            class: "kx-tag-sm"
          }, {
            default: j(() => [
              G(E(r(m)(h)), 1),
              b(r(Y), {
                text: "",
                severity: "secondary",
                size: "small",
                "aria-label": "Remove " + r(m)(h),
                onClick: (p) => l("update:modelValue", v.value.filter((k, T) => T !== y))
              }, {
                default: j(() => [
                  b(r(ce), { icon: "tabler:x" })
                ]),
                _: 1
              }, 8, ["aria-label", "onClick"])
            ]),
            _: 2
          }, 1024))), 128))
        ])) : A("", !0),
        o.value ? (n(), f("wc-principal-picker", {
          key: d.value,
          kinds: e.kinds ?? "user,group",
          onConfigChanged: c
        }, null, 40, Es)) : (n(), f("p", Os, "People and group picker is unavailable."))
      ], 8, Ds)
    ], 64));
  }
}), Rs = { class: "work-stack work-tight" }, El = /* @__PURE__ */ ge({
  __name: "HoldersPicker",
  props: {
    modelValue: {},
    label: {},
    boardId: {}
  },
  emits: ["update:modelValue", "validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = F(() => (t.modelValue ?? []).flatMap((v) => "user" in v ? [{ kind: "user", id: v.user }] : "group" in v ? [{ kind: "group", id: v.group }] : []));
    function d(v) {
      const m = [...(t.modelValue ?? []).filter((g) => "field" in g || "service" in g), ...v.map((g) => g.kind === "group" ? { group: g.id } : { user: g.id })];
      l("update:modelValue", m.length ? m : void 0);
    }
    return (v, m) => (n(), f("div", Rs, [
      b(Zl, {
        "board-id": e.boardId,
        label: e.label,
        "model-value": o.value,
        "onUpdate:modelValue": d
      }, null, 8, ["board-id", "label", "model-value"]),
      b(Mt, {
        label: e.label + " rules",
        "model-value": e.modelValue,
        shape: "array",
        example: [{ group: "selected-group" }],
        "onUpdate:modelValue": m[0] || (m[0] = (g) => l("update:modelValue", g)),
        onValidity: m[1] || (m[1] = (g) => l("validity", g))
      }, null, 8, ["label", "model-value"])
    ]));
  }
}), Ps = ["disabled"], Ns = { class: "work-chips" }, Ms = {
  key: 1,
  class: "work-muted work-small"
}, pt = /* @__PURE__ */ ge({
  __name: "ChipPicker",
  props: {
    label: {},
    options: {},
    modelValue: {},
    disabled: { type: Boolean }
  },
  emits: ["update:modelValue"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = z(""), d = F(() => t.options.map((g) => typeof g == "string" ? { value: g } : g)), v = F(() => d.value.filter((g) => (g.label ?? Oe(g.value)).toLocaleLowerCase().includes(o.value.toLocaleLowerCase())));
    function m(g) {
      if (t.disabled) return;
      const i = t.modelValue ?? [];
      l("update:modelValue", i.includes(g) ? i.filter((c) => c !== g) : [...i, g]);
    }
    return (g, i) => (n(), f("fieldset", {
      class: "work-chip-picker",
      disabled: e.disabled
    }, [
      s("legend", null, E(e.label), 1),
      e.options.length > 10 ? (n(), K(r(Ie), {
        key: 0,
        modelValue: o.value,
        "onUpdate:modelValue": i[0] || (i[0] = (c) => o.value = c),
        type: "search",
        "aria-label": "Find " + e.label.toLowerCase(),
        placeholder: "Find a choice…"
      }, null, 8, ["modelValue", "aria-label"])) : A("", !0),
      s("div", Ns, [
        b(r(Jl), {
          "model-value": e.modelValue ?? [],
          options: v.value.map((c) => ({ value: c.value, label: c.label ?? r(Oe)(c.value) })),
          optionLabel: "label",
          optionValue: "value",
          multiple: "",
          disabled: e.disabled,
          "aria-label": e.label,
          "onUpdate:modelValue": i[1] || (i[1] = (c) => l("update:modelValue", c ?? []))
        }, null, 8, ["model-value", "options", "disabled", "aria-label"]),
        (n(!0), f(X, null, se(e.modelValue?.filter((c) => !d.value.some((u) => u.value === c)) ?? [], (c) => (n(), K(r(Y), {
          severity: "secondary",
          text: "",
          size: "small",
          key: c,
          type: "button",
          class: "work-choice work-unavailable",
          "aria-label": "Remove unavailable " + c,
          onClick: (u) => m(c)
        }, {
          default: j(() => [
            G(E(r(Oe)(c)) + " · unavailable ×", 1)
          ]),
          _: 2
        }, 1032, ["aria-label", "onClick"]))), 128))
      ]),
      e.options.length ? A("", !0) : (n(), f("span", Ms, "No choices declared."))
    ], 8, Ps));
  }
}), Fs = ["onKeydown"], Ls = { class: "work-stack work-tight" }, Bs = { class: "work-row work-wrap" }, zs = ["id"], Ca = /* @__PURE__ */ ge({
  __name: "AddDefinitionRow",
  props: {
    action: {},
    label: {},
    maxlength: {},
    regular: { type: Boolean },
    openOnEntry: { type: Boolean },
    validate: { type: Function }
  },
  emits: ["open", "add", "cancel"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = z(), d = z(!1), v = z(""), m = gt(), g = F(() => v.value.trim()), i = F(() => g.value ? t.validate?.(g.value) : void 0);
    async function c() {
      l("open"), d.value = !0, await mt(), o.value?.querySelector("input")?.focus();
    }
    async function u() {
      v.value = "", d.value = !1, await mt(), o.value?.querySelector("button")?.focus();
    }
    function I() {
      !g.value || i.value || (l("add", g.value), u());
    }
    function h() {
      l("cancel"), u();
    }
    return ke(() => t.openOnEntry, (y, p) => {
      y ? c() : p && d.value && u();
    }, { immediate: !0 }), (y, p) => (n(), f("div", {
      ref_key: "row",
      ref: o,
      class: "work-add-definition"
    }, [
      d.value ? (n(), f("div", {
        key: 1,
        class: "work-add-editor",
        onKeydown: je(Pe(h, ["stop", "prevent"]), ["esc"])
      }, [
        s("label", Ls, [
          G(E(e.label) + " ", 1),
          b(r(Ie), {
            modelValue: v.value,
            "onUpdate:modelValue": p[0] || (p[0] = (k) => v.value = k),
            "aria-label": e.label,
            maxlength: e.maxlength,
            invalid: !!i.value,
            "aria-describedby": i.value ? r(m) : void 0,
            onKeydown: je(Pe(I, ["stop", "prevent"]), ["enter"])
          }, null, 8, ["modelValue", "aria-label", "maxlength", "invalid", "aria-describedby", "onKeydown"])
        ]),
        Be(y.$slots, "default"),
        s("div", Bs, [
          b(r(Y), {
            type: "button",
            label: e.action,
            size: e.regular ? void 0 : "small",
            disabled: !g.value || !!i.value,
            onClick: I
          }, null, 8, ["label", "size", "disabled"]),
          b(r(Y), {
            type: "button",
            label: "Cancel",
            text: "",
            severity: "secondary",
            size: e.regular ? void 0 : "small",
            onClick: h
          }, null, 8, ["size"])
        ]),
        i.value ? (n(), f("p", {
          key: 0,
          id: r(m),
          class: "work-error work-small",
          role: "status"
        }, E(i.value), 9, zs)) : A("", !0)
      ], 40, Fs)) : (n(), K(r(Y), {
        key: 0,
        type: "button",
        label: e.action,
        "aria-expanded": "false",
        severity: "secondary",
        outlined: "",
        size: e.regular ? void 0 : "small",
        onClick: c
      }, {
        icon: j(() => [
          b(r(ce), {
            icon: "tabler:plus",
            "aria-hidden": "true"
          })
        ]),
        _: 1
      }, 8, ["label", "size"]))
    ], 512));
  }
});
/**!
 * Sortable 1.15.7
 * @author	RubaXa   <trash@rubaxa.org>
 * @author	owenm    <owen23355@gmail.com>
 * @license MIT
 */
function js(e, a, t) {
  return (a = Ks(a)) in e ? Object.defineProperty(e, a, {
    value: t,
    enumerable: !0,
    configurable: !0,
    writable: !0
  }) : e[a] = t, e;
}
function Tt() {
  return Tt = Object.assign ? Object.assign.bind() : function(e) {
    for (var a = 1; a < arguments.length; a++) {
      var t = arguments[a];
      for (var l in t) ({}).hasOwnProperty.call(t, l) && (e[l] = t[l]);
    }
    return e;
  }, Tt.apply(null, arguments);
}
function go(e, a) {
  var t = Object.keys(e);
  if (Object.getOwnPropertySymbols) {
    var l = Object.getOwnPropertySymbols(e);
    a && (l = l.filter(function(o) {
      return Object.getOwnPropertyDescriptor(e, o).enumerable;
    })), t.push.apply(t, l);
  }
  return t;
}
function kt(e) {
  for (var a = 1; a < arguments.length; a++) {
    var t = arguments[a] != null ? arguments[a] : {};
    a % 2 ? go(Object(t), !0).forEach(function(l) {
      js(e, l, t[l]);
    }) : Object.getOwnPropertyDescriptors ? Object.defineProperties(e, Object.getOwnPropertyDescriptors(t)) : go(Object(t)).forEach(function(l) {
      Object.defineProperty(e, l, Object.getOwnPropertyDescriptor(t, l));
    });
  }
  return e;
}
function qs(e, a) {
  if (e == null) return {};
  var t, l, o = Ws(e, a);
  if (Object.getOwnPropertySymbols) {
    var d = Object.getOwnPropertySymbols(e);
    for (l = 0; l < d.length; l++) t = d[l], a.indexOf(t) === -1 && {}.propertyIsEnumerable.call(e, t) && (o[t] = e[t]);
  }
  return o;
}
function Ws(e, a) {
  if (e == null) return {};
  var t = {};
  for (var l in e) if ({}.hasOwnProperty.call(e, l)) {
    if (a.indexOf(l) !== -1) continue;
    t[l] = e[l];
  }
  return t;
}
function Gs(e, a) {
  if (typeof e != "object" || !e) return e;
  var t = e[Symbol.toPrimitive];
  if (t !== void 0) {
    var l = t.call(e, a);
    if (typeof l != "object") return l;
    throw new TypeError("@@toPrimitive must return a primitive value.");
  }
  return (a === "string" ? String : Number)(e);
}
function Ks(e) {
  var a = Gs(e, "string");
  return typeof a == "symbol" ? a : a + "";
}
function Ol(e) {
  "@babel/helpers - typeof";
  return Ol = typeof Symbol == "function" && typeof Symbol.iterator == "symbol" ? function(a) {
    return typeof a;
  } : function(a) {
    return a && typeof Symbol == "function" && a.constructor === Symbol && a !== Symbol.prototype ? "symbol" : typeof a;
  }, Ol(e);
}
var Hs = "1.15.7";
function St(e) {
  if (typeof window < "u" && window.navigator)
    return !!/* @__PURE__ */ navigator.userAgent.match(e);
}
var It = St(/(?:Trident.*rv[ :]?11\.|msie|iemobile|Windows Phone)/i), Ia = St(/Edge/i), ho = St(/firefox/i), ba = St(/safari/i) && !St(/chrome/i) && !St(/android/i), Ql = St(/iP(ad|od|hone)/i), Ko = St(/chrome/i) && St(/android/i), Ho = {
  capture: !1,
  passive: !1
};
function De(e, a, t) {
  e.addEventListener(a, t, !It && Ho);
}
function Te(e, a, t) {
  e.removeEventListener(a, t, !It && Ho);
}
function Xa(e, a) {
  if (a) {
    if (a[0] === ">" && (a = a.substring(1)), e)
      try {
        if (e.matches)
          return e.matches(a);
        if (e.msMatchesSelector)
          return e.msMatchesSelector(a);
        if (e.webkitMatchesSelector)
          return e.webkitMatchesSelector(a);
      } catch {
        return !1;
      }
    return !1;
  }
}
function Jo(e) {
  return e.host && e !== document && e.host.nodeType && e.host !== e ? e.host : e.parentNode;
}
function ft(e, a, t, l) {
  if (e) {
    t = t || document;
    do {
      if (a != null && (a[0] === ">" ? e.parentNode === t && Xa(e, a) : Xa(e, a)) || l && e === t)
        return e;
      if (e === t) break;
    } while (e = Jo(e));
  }
  return null;
}
var bo = /\s+/g;
function ot(e, a, t) {
  if (e && a)
    if (e.classList)
      e.classList[t ? "add" : "remove"](a);
    else {
      var l = (" " + e.className + " ").replace(bo, " ").replace(" " + a + " ", " ");
      e.className = (l + (t ? " " + a : "")).replace(bo, " ");
    }
}
function me(e, a, t) {
  var l = e && e.style;
  if (l) {
    if (t === void 0)
      return document.defaultView && document.defaultView.getComputedStyle ? t = document.defaultView.getComputedStyle(e, "") : e.currentStyle && (t = e.currentStyle), a === void 0 ? t : t[a];
    !(a in l) && a.indexOf("webkit") === -1 && (a = "-webkit-" + a), l[a] = t + (typeof t == "string" ? "" : "px");
  }
}
function na(e, a) {
  var t = "";
  if (typeof e == "string")
    t = e;
  else
    do {
      var l = me(e, "transform");
      l && l !== "none" && (t = l + " " + t);
    } while (!a && (e = e.parentNode));
  var o = window.DOMMatrix || window.WebKitCSSMatrix || window.CSSMatrix || window.MSCSSMatrix;
  return o && new o(t);
}
function Yo(e, a, t) {
  if (e) {
    var l = e.getElementsByTagName(a), o = 0, d = l.length;
    if (t)
      for (; o < d; o++)
        t(l[o], o);
    return l;
  }
  return [];
}
function yt() {
  var e = document.scrollingElement;
  return e || document.documentElement;
}
function qe(e, a, t, l, o) {
  if (!(!e.getBoundingClientRect && e !== window)) {
    var d, v, m, g, i, c, u;
    if (e !== window && e.parentNode && e !== yt() ? (d = e.getBoundingClientRect(), v = d.top, m = d.left, g = d.bottom, i = d.right, c = d.height, u = d.width) : (v = 0, m = 0, g = window.innerHeight, i = window.innerWidth, c = window.innerHeight, u = window.innerWidth), (a || t) && e !== window && (o = o || e.parentNode, !It))
      do
        if (o && o.getBoundingClientRect && (me(o, "transform") !== "none" || t && me(o, "position") !== "static")) {
          var I = o.getBoundingClientRect();
          v -= I.top + parseInt(me(o, "border-top-width")), m -= I.left + parseInt(me(o, "border-left-width")), g = v + d.height, i = m + d.width;
          break;
        }
      while (o = o.parentNode);
    if (l && e !== window) {
      var h = na(o || e), y = h && h.a, p = h && h.d;
      h && (v /= p, m /= y, u /= y, c /= p, g = v + c, i = m + u);
    }
    return {
      top: v,
      left: m,
      bottom: g,
      right: i,
      width: u,
      height: c
    };
  }
}
function yo(e, a, t) {
  for (var l = Ot(e, !0), o = qe(e)[a]; l; ) {
    var d = qe(l)[t], v = void 0;
    if (v = o >= d, !v) return l;
    if (l === yt()) break;
    l = Ot(l, !1);
  }
  return !1;
}
function ra(e, a, t, l) {
  for (var o = 0, d = 0, v = e.children; d < v.length; ) {
    if (v[d].style.display !== "none" && v[d] !== pe.ghost && (l || v[d] !== pe.dragged) && ft(v[d], t.draggable, e, !1)) {
      if (o === a)
        return v[d];
      o++;
    }
    d++;
  }
  return null;
}
function _l(e, a) {
  for (var t = e.lastElementChild; t && (t === pe.ghost || me(t, "display") === "none" || a && !Xa(t, a)); )
    t = t.previousElementSibling;
  return t || null;
}
function st(e, a) {
  var t = 0;
  if (!e || !e.parentNode)
    return -1;
  for (; e = e.previousElementSibling; )
    e.nodeName.toUpperCase() !== "TEMPLATE" && e !== pe.clone && (!a || Xa(e, a)) && t++;
  return t;
}
function ko(e) {
  var a = 0, t = 0, l = yt();
  if (e)
    do {
      var o = na(e), d = o.a, v = o.d;
      a += e.scrollLeft * d, t += e.scrollTop * v;
    } while (e !== l && (e = e.parentNode));
  return [a, t];
}
function Js(e, a) {
  for (var t in e)
    if (e.hasOwnProperty(t)) {
      for (var l in a)
        if (a.hasOwnProperty(l) && a[l] === e[t][l]) return Number(t);
    }
  return -1;
}
function Ot(e, a) {
  if (!e || !e.getBoundingClientRect) return yt();
  var t = e, l = !1;
  do
    if (t.clientWidth < t.scrollWidth || t.clientHeight < t.scrollHeight) {
      var o = me(t);
      if (t.clientWidth < t.scrollWidth && (o.overflowX == "auto" || o.overflowX == "scroll") || t.clientHeight < t.scrollHeight && (o.overflowY == "auto" || o.overflowY == "scroll")) {
        if (!t.getBoundingClientRect || t === document.body) return yt();
        if (l || a) return t;
        l = !0;
      }
    }
  while (t = t.parentNode);
  return yt();
}
function Ys(e, a) {
  if (e && a)
    for (var t in a)
      a.hasOwnProperty(t) && (e[t] = a[t]);
  return e;
}
function gl(e, a) {
  return Math.round(e.top) === Math.round(a.top) && Math.round(e.left) === Math.round(a.left) && Math.round(e.height) === Math.round(a.height) && Math.round(e.width) === Math.round(a.width);
}
var ya;
function Xo(e, a) {
  return function() {
    if (!ya) {
      var t = arguments, l = this;
      t.length === 1 ? e.call(l, t[0]) : e.apply(l, t), ya = setTimeout(function() {
        ya = void 0;
      }, a);
    }
  };
}
function Xs() {
  clearTimeout(ya), ya = void 0;
}
function Zo(e, a, t) {
  e.scrollLeft += a, e.scrollTop += t;
}
function Qo(e) {
  var a = window.Polymer, t = window.jQuery || window.Zepto;
  return a && a.dom ? a.dom(e).cloneNode(!0) : t ? t(e).clone(!0)[0] : e.cloneNode(!0);
}
function _o(e, a, t) {
  var l = {};
  return Array.from(e.children).forEach(function(o) {
    var d, v, m, g;
    if (!(!ft(o, a.draggable, e, !1) || o.animated || o === t)) {
      var i = qe(o);
      l.left = Math.min((d = l.left) !== null && d !== void 0 ? d : 1 / 0, i.left), l.top = Math.min((v = l.top) !== null && v !== void 0 ? v : 1 / 0, i.top), l.right = Math.max((m = l.right) !== null && m !== void 0 ? m : -1 / 0, i.right), l.bottom = Math.max((g = l.bottom) !== null && g !== void 0 ? g : -1 / 0, i.bottom);
    }
  }), l.width = l.right - l.left, l.height = l.bottom - l.top, l.x = l.left, l.y = l.top, l;
}
var at = "Sortable" + (/* @__PURE__ */ new Date()).getTime();
function Zs() {
  var e = [], a;
  return {
    captureAnimationState: function() {
      if (e = [], !!this.options.animation) {
        var l = [].slice.call(this.el.children);
        l.forEach(function(o) {
          if (!(me(o, "display") === "none" || o === pe.ghost)) {
            e.push({
              target: o,
              rect: qe(o)
            });
            var d = kt({}, e[e.length - 1].rect);
            if (o.thisAnimationDuration) {
              var v = na(o, !0);
              v && (d.top -= v.f, d.left -= v.e);
            }
            o.fromRect = d;
          }
        });
      }
    },
    addAnimationState: function(l) {
      e.push(l);
    },
    removeAnimationState: function(l) {
      e.splice(Js(e, {
        target: l
      }), 1);
    },
    animateAll: function(l) {
      var o = this;
      if (!this.options.animation) {
        clearTimeout(a), typeof l == "function" && l();
        return;
      }
      var d = !1, v = 0;
      e.forEach(function(m) {
        var g = 0, i = m.target, c = i.fromRect, u = qe(i), I = i.prevFromRect, h = i.prevToRect, y = m.rect, p = na(i, !0);
        p && (u.top -= p.f, u.left -= p.e), i.toRect = u, i.thisAnimationDuration && gl(I, u) && !gl(c, u) && // Make sure animatingRect is on line between toRect & fromRect
        (y.top - u.top) / (y.left - u.left) === (c.top - u.top) / (c.left - u.left) && (g = _s(y, I, h, o.options)), gl(u, c) || (i.prevFromRect = c, i.prevToRect = u, g || (g = o.options.animation), o.animate(i, y, u, g)), g && (d = !0, v = Math.max(v, g), clearTimeout(i.animationResetTimer), i.animationResetTimer = setTimeout(function() {
          i.animationTime = 0, i.prevFromRect = null, i.fromRect = null, i.prevToRect = null, i.thisAnimationDuration = null;
        }, g), i.thisAnimationDuration = g);
      }), clearTimeout(a), d ? a = setTimeout(function() {
        typeof l == "function" && l();
      }, v) : typeof l == "function" && l(), e = [];
    },
    animate: function(l, o, d, v) {
      if (v) {
        me(l, "transition", ""), me(l, "transform", "");
        var m = na(this.el), g = m && m.a, i = m && m.d, c = (o.left - d.left) / (g || 1), u = (o.top - d.top) / (i || 1);
        l.animatingX = !!c, l.animatingY = !!u, me(l, "transform", "translate3d(" + c + "px," + u + "px,0)"), this.forRepaintDummy = Qs(l), me(l, "transition", "transform " + v + "ms" + (this.options.easing ? " " + this.options.easing : "")), me(l, "transform", "translate3d(0,0,0)"), typeof l.animated == "number" && clearTimeout(l.animated), l.animated = setTimeout(function() {
          me(l, "transition", ""), me(l, "transform", ""), l.animated = !1, l.animatingX = !1, l.animatingY = !1;
        }, v);
      }
    }
  };
}
function Qs(e) {
  return e.offsetWidth;
}
function _s(e, a, t, l) {
  return Math.sqrt(Math.pow(a.top - e.top, 2) + Math.pow(a.left - e.left, 2)) / Math.sqrt(Math.pow(a.top - t.top, 2) + Math.pow(a.left - t.left, 2)) * l.animation;
}
var Qt = [], hl = {
  initializeByDefault: !0
}, Da = {
  mount: function(a) {
    for (var t in hl)
      hl.hasOwnProperty(t) && !(t in a) && (a[t] = hl[t]);
    Qt.forEach(function(l) {
      if (l.pluginName === a.pluginName)
        throw "Sortable: Cannot mount plugin ".concat(a.pluginName, " more than once");
    }), Qt.push(a);
  },
  pluginEvent: function(a, t, l) {
    var o = this;
    this.eventCanceled = !1, l.cancel = function() {
      o.eventCanceled = !0;
    };
    var d = a + "Global";
    Qt.forEach(function(v) {
      t[v.pluginName] && (t[v.pluginName][d] && t[v.pluginName][d](kt({
        sortable: t
      }, l)), t.options[v.pluginName] && t[v.pluginName][a] && t[v.pluginName][a](kt({
        sortable: t
      }, l)));
    });
  },
  initializePlugins: function(a, t, l, o) {
    Qt.forEach(function(m) {
      var g = m.pluginName;
      if (!(!a.options[g] && !m.initializeByDefault)) {
        var i = new m(a, t, a.options);
        i.sortable = a, i.options = a.options, a[g] = i, Tt(l, i.defaults);
      }
    });
    for (var d in a.options)
      if (a.options.hasOwnProperty(d)) {
        var v = this.modifyOption(a, d, a.options[d]);
        typeof v < "u" && (a.options[d] = v);
      }
  },
  getEventProperties: function(a, t) {
    var l = {};
    return Qt.forEach(function(o) {
      typeof o.eventProperties == "function" && Tt(l, o.eventProperties.call(t[o.pluginName], a));
    }), l;
  },
  modifyOption: function(a, t, l) {
    var o;
    return Qt.forEach(function(d) {
      a[d.pluginName] && d.optionListeners && typeof d.optionListeners[t] == "function" && (o = d.optionListeners[t].call(a[d.pluginName], l));
    }), o;
  }
};
function er(e) {
  var a = e.sortable, t = e.rootEl, l = e.name, o = e.targetEl, d = e.cloneEl, v = e.toEl, m = e.fromEl, g = e.oldIndex, i = e.newIndex, c = e.oldDraggableIndex, u = e.newDraggableIndex, I = e.originalEvent, h = e.putSortable, y = e.extraEventProperties;
  if (a = a || t && t[at], !!a) {
    var p, k = a.options, T = "on" + l.charAt(0).toUpperCase() + l.substr(1);
    window.CustomEvent && !It && !Ia ? p = new CustomEvent(l, {
      bubbles: !0,
      cancelable: !0
    }) : (p = document.createEvent("Event"), p.initEvent(l, !0, !0)), p.to = v || t, p.from = m || t, p.item = o || t, p.clone = d, p.oldIndex = g, p.newIndex = i, p.oldDraggableIndex = c, p.newDraggableIndex = u, p.originalEvent = I, p.pullMode = h ? h.lastPutMode : void 0;
    var V = kt(kt({}, y), Da.getEventProperties(l, a));
    for (var O in V)
      p[O] = V[O];
    t && t.dispatchEvent(p), k[T] && k[T].call(a, p);
  }
}
var tr = ["evt"], tt = function(a, t) {
  var l = arguments.length > 2 && arguments[2] !== void 0 ? arguments[2] : {}, o = l.evt, d = qs(l, tr);
  Da.pluginEvent.bind(pe)(a, t, kt({
    dragEl: le,
    parentEl: Le,
    ghostEl: be,
    rootEl: Ne,
    nextEl: Kt,
    lastDownEl: za,
    cloneEl: Fe,
    cloneHidden: Et,
    dragStarted: fa,
    putSortable: Ye,
    activeSortable: pe.active,
    originalEvent: o,
    oldIndex: oa,
    oldDraggableIndex: ka,
    newIndex: it,
    newDraggableIndex: At,
    hideGhostForTarget: li,
    unhideGhostForTarget: oi,
    cloneNowHidden: function() {
      Et = !0;
    },
    cloneNowShown: function() {
      Et = !1;
    },
    dispatchSortableEvent: function(m) {
      et({
        sortable: t,
        name: m,
        originalEvent: o
      });
    }
  }, d));
};
function et(e) {
  er(kt({
    putSortable: Ye,
    cloneEl: Fe,
    targetEl: le,
    rootEl: Ne,
    oldIndex: oa,
    oldDraggableIndex: ka,
    newIndex: it,
    newDraggableIndex: At
  }, e));
}
var le, Le, be, Ne, Kt, za, Fe, Et, oa, it, ka, At, Na, Ye, ea = !1, Za = !1, Qa = [], qt, ct, bl, yl, wo, $o, fa, _t, wa, $a = !1, Ma = !1, ja, _e, kl = [], Rl = !1, _a = [], ol = typeof document < "u", Fa = Ql, Vo = Ia || It ? "cssFloat" : "float", ar = ol && !Ko && !Ql && "draggable" in document.createElement("div"), ei = (function() {
  if (ol) {
    if (It)
      return !1;
    var e = document.createElement("x");
    return e.style.cssText = "pointer-events:auto", e.style.pointerEvents === "auto";
  }
})(), ti = function(a, t) {
  var l = me(a), o = parseInt(l.width) - parseInt(l.paddingLeft) - parseInt(l.paddingRight) - parseInt(l.borderLeftWidth) - parseInt(l.borderRightWidth), d = ra(a, 0, t), v = ra(a, 1, t), m = d && me(d), g = v && me(v), i = m && parseInt(m.marginLeft) + parseInt(m.marginRight) + qe(d).width, c = g && parseInt(g.marginLeft) + parseInt(g.marginRight) + qe(v).width;
  if (l.display === "flex")
    return l.flexDirection === "column" || l.flexDirection === "column-reverse" ? "vertical" : "horizontal";
  if (l.display === "grid")
    return l.gridTemplateColumns.split(" ").length <= 1 ? "vertical" : "horizontal";
  if (d && m.float && m.float !== "none") {
    var u = m.float === "left" ? "left" : "right";
    return v && (g.clear === "both" || g.clear === u) ? "vertical" : "horizontal";
  }
  return d && (m.display === "block" || m.display === "flex" || m.display === "table" || m.display === "grid" || i >= o && l[Vo] === "none" || v && l[Vo] === "none" && i + c > o) ? "vertical" : "horizontal";
}, lr = function(a, t, l) {
  var o = l ? a.left : a.top, d = l ? a.right : a.bottom, v = l ? a.width : a.height, m = l ? t.left : t.top, g = l ? t.right : t.bottom, i = l ? t.width : t.height;
  return o === m || d === g || o + v / 2 === m + i / 2;
}, or = function(a, t) {
  var l;
  return Qa.some(function(o) {
    var d = o[at].options.emptyInsertThreshold;
    if (!(!d || _l(o))) {
      var v = qe(o), m = a >= v.left - d && a <= v.right + d, g = t >= v.top - d && t <= v.bottom + d;
      if (m && g)
        return l = o;
    }
  }), l;
}, ai = function(a) {
  function t(d, v) {
    return function(m, g, i, c) {
      var u = m.options.group.name && g.options.group.name && m.options.group.name === g.options.group.name;
      if (d == null && (v || u))
        return !0;
      if (d == null || d === !1)
        return !1;
      if (v && d === "clone")
        return d;
      if (typeof d == "function")
        return t(d(m, g, i, c), v)(m, g, i, c);
      var I = (v ? m : g).options.group.name;
      return d === !0 || typeof d == "string" && d === I || d.join && d.indexOf(I) > -1;
    };
  }
  var l = {}, o = a.group;
  (!o || Ol(o) != "object") && (o = {
    name: o
  }), l.name = o.name, l.checkPull = t(o.pull, !0), l.checkPut = t(o.put), l.revertClone = o.revertClone, a.group = l;
}, li = function() {
  !ei && be && me(be, "display", "none");
}, oi = function() {
  !ei && be && me(be, "display", "");
};
ol && !Ko && document.addEventListener("click", function(e) {
  if (Za)
    return e.preventDefault(), e.stopPropagation && e.stopPropagation(), e.stopImmediatePropagation && e.stopImmediatePropagation(), Za = !1, !1;
}, !0);
var Wt = function(a) {
  if (le) {
    a = a.touches ? a.touches[0] : a;
    var t = or(a.clientX, a.clientY);
    if (t) {
      var l = {};
      for (var o in a)
        a.hasOwnProperty(o) && (l[o] = a[o]);
      l.target = l.rootEl = t, l.preventDefault = void 0, l.stopPropagation = void 0, t[at]._onDragOver(l);
    }
  }
}, ir = function(a) {
  le && le.parentNode[at]._isOutsideThisEl(a.target);
};
function pe(e, a) {
  if (!(e && e.nodeType && e.nodeType === 1))
    throw "Sortable: `el` must be an HTMLElement, not ".concat({}.toString.call(e));
  this.el = e, this.options = a = Tt({}, a), e[at] = this;
  var t = {
    group: null,
    sort: !0,
    disabled: !1,
    store: null,
    handle: null,
    draggable: /^[uo]l$/i.test(e.nodeName) ? ">li" : ">*",
    swapThreshold: 1,
    // percentage; 0 <= x <= 1
    invertSwap: !1,
    // invert always
    invertedSwapThreshold: null,
    // will be set to same as swapThreshold if default
    removeCloneOnHide: !0,
    direction: function() {
      return ti(e, this.options);
    },
    ghostClass: "sortable-ghost",
    chosenClass: "sortable-chosen",
    dragClass: "sortable-drag",
    ignore: "a, img",
    filter: null,
    preventOnFilter: !0,
    animation: 0,
    easing: null,
    setData: function(v, m) {
      v.setData("Text", m.textContent);
    },
    dropBubble: !1,
    dragoverBubble: !1,
    dataIdAttr: "data-id",
    delay: 0,
    delayOnTouchOnly: !1,
    touchStartThreshold: (Number.parseInt ? Number : window).parseInt(window.devicePixelRatio, 10) || 1,
    forceFallback: !1,
    fallbackClass: "sortable-fallback",
    fallbackOnBody: !1,
    fallbackTolerance: 0,
    fallbackOffset: {
      x: 0,
      y: 0
    },
    // Disabled on Safari: #1571; Enabled on Safari IOS: #2244
    supportPointer: pe.supportPointer !== !1 && "PointerEvent" in window && (!ba || Ql),
    emptyInsertThreshold: 5
  };
  Da.initializePlugins(this, e, t);
  for (var l in t)
    !(l in a) && (a[l] = t[l]);
  ai(a);
  for (var o in this)
    o.charAt(0) === "_" && typeof this[o] == "function" && (this[o] = this[o].bind(this));
  this.nativeDraggable = a.forceFallback ? !1 : ar, this.nativeDraggable && (this.options.touchStartThreshold = 1), a.supportPointer ? De(e, "pointerdown", this._onTapStart) : (De(e, "mousedown", this._onTapStart), De(e, "touchstart", this._onTapStart)), this.nativeDraggable && (De(e, "dragover", this), De(e, "dragenter", this)), Qa.push(this.el), a.store && a.store.get && this.sort(a.store.get(this) || []), Tt(this, Zs());
}
pe.prototype = /** @lends Sortable.prototype */
{
  constructor: pe,
  _isOutsideThisEl: function(a) {
    !this.el.contains(a) && a !== this.el && (_t = null);
  },
  _getDirection: function(a, t) {
    return typeof this.options.direction == "function" ? this.options.direction.call(this, a, t, le) : this.options.direction;
  },
  _onTapStart: function(a) {
    if (a.cancelable) {
      var t = this, l = this.el, o = this.options, d = o.preventOnFilter, v = a.type, m = a.touches && a.touches[0] || a.pointerType && a.pointerType === "touch" && a, g = (m || a).target, i = a.target.shadowRoot && (a.path && a.path[0] || a.composedPath && a.composedPath()[0]) || g, c = o.filter;
      if (fr(l), !le && !(/mousedown|pointerdown/.test(v) && a.button !== 0 || o.disabled) && !i.isContentEditable && !(!this.nativeDraggable && ba && g && g.tagName.toUpperCase() === "SELECT") && (g = ft(g, o.draggable, l, !1), !(g && g.animated) && za !== g)) {
        if (oa = st(g), ka = st(g, o.draggable), typeof c == "function") {
          if (c.call(this, a, g, this)) {
            et({
              sortable: t,
              rootEl: i,
              name: "filter",
              targetEl: g,
              toEl: l,
              fromEl: l
            }), tt("filter", t, {
              evt: a
            }), d && a.preventDefault();
            return;
          }
        } else if (c && (c = c.split(",").some(function(u) {
          if (u = ft(i, u.trim(), l, !1), u)
            return et({
              sortable: t,
              rootEl: u,
              name: "filter",
              targetEl: g,
              fromEl: l,
              toEl: l
            }), tt("filter", t, {
              evt: a
            }), !0;
        }), c)) {
          d && a.preventDefault();
          return;
        }
        o.handle && !ft(i, o.handle, l, !1) || this._prepareDragStart(a, m, g);
      }
    }
  },
  _prepareDragStart: function(a, t, l) {
    var o = this, d = o.el, v = o.options, m = d.ownerDocument, g;
    if (l && !le && l.parentNode === d) {
      var i = qe(l);
      if (Ne = d, le = l, Le = le.parentNode, Kt = le.nextSibling, za = l, Na = v.group, pe.dragged = le, qt = {
        target: le,
        clientX: (t || a).clientX,
        clientY: (t || a).clientY
      }, wo = qt.clientX - i.left, $o = qt.clientY - i.top, this._lastX = (t || a).clientX, this._lastY = (t || a).clientY, le.style["will-change"] = "all", g = function() {
        if (tt("delayEnded", o, {
          evt: a
        }), pe.eventCanceled) {
          o._onDrop();
          return;
        }
        o._disableDelayedDragEvents(), !ho && o.nativeDraggable && (le.draggable = !0), o._triggerDragStart(a, t), et({
          sortable: o,
          name: "choose",
          originalEvent: a
        }), ot(le, v.chosenClass, !0);
      }, v.ignore.split(",").forEach(function(c) {
        Yo(le, c.trim(), wl);
      }), De(m, "dragover", Wt), De(m, "mousemove", Wt), De(m, "touchmove", Wt), v.supportPointer ? (De(m, "pointerup", o._onDrop), !this.nativeDraggable && De(m, "pointercancel", o._onDrop)) : (De(m, "mouseup", o._onDrop), De(m, "touchend", o._onDrop), De(m, "touchcancel", o._onDrop)), ho && this.nativeDraggable && (this.options.touchStartThreshold = 4, le.draggable = !0), tt("delayStart", this, {
        evt: a
      }), v.delay && (!v.delayOnTouchOnly || t) && (!this.nativeDraggable || !(Ia || It))) {
        if (pe.eventCanceled) {
          this._onDrop();
          return;
        }
        v.supportPointer ? (De(m, "pointerup", o._disableDelayedDrag), De(m, "pointercancel", o._disableDelayedDrag)) : (De(m, "mouseup", o._disableDelayedDrag), De(m, "touchend", o._disableDelayedDrag), De(m, "touchcancel", o._disableDelayedDrag)), De(m, "mousemove", o._delayedDragTouchMoveHandler), De(m, "touchmove", o._delayedDragTouchMoveHandler), v.supportPointer && De(m, "pointermove", o._delayedDragTouchMoveHandler), o._dragStartTimer = setTimeout(g, v.delay);
      } else
        g();
    }
  },
  _delayedDragTouchMoveHandler: function(a) {
    var t = a.touches ? a.touches[0] : a;
    Math.max(Math.abs(t.clientX - this._lastX), Math.abs(t.clientY - this._lastY)) >= Math.floor(this.options.touchStartThreshold / (this.nativeDraggable && window.devicePixelRatio || 1)) && this._disableDelayedDrag();
  },
  _disableDelayedDrag: function() {
    le && wl(le), clearTimeout(this._dragStartTimer), this._disableDelayedDragEvents();
  },
  _disableDelayedDragEvents: function() {
    var a = this.el.ownerDocument;
    Te(a, "mouseup", this._disableDelayedDrag), Te(a, "touchend", this._disableDelayedDrag), Te(a, "touchcancel", this._disableDelayedDrag), Te(a, "pointerup", this._disableDelayedDrag), Te(a, "pointercancel", this._disableDelayedDrag), Te(a, "mousemove", this._delayedDragTouchMoveHandler), Te(a, "touchmove", this._delayedDragTouchMoveHandler), Te(a, "pointermove", this._delayedDragTouchMoveHandler);
  },
  _triggerDragStart: function(a, t) {
    t = t || a.pointerType == "touch" && a, !this.nativeDraggable || t ? this.options.supportPointer ? De(document, "pointermove", this._onTouchMove) : t ? De(document, "touchmove", this._onTouchMove) : De(document, "mousemove", this._onTouchMove) : (De(le, "dragend", this), De(Ne, "dragstart", this._onDragStart));
    try {
      document.selection ? qa(function() {
        document.selection.empty();
      }) : window.getSelection().removeAllRanges();
    } catch {
    }
  },
  _dragStarted: function(a, t) {
    if (ea = !1, Ne && le) {
      tt("dragStarted", this, {
        evt: t
      }), this.nativeDraggable && De(document, "dragover", ir);
      var l = this.options;
      !a && ot(le, l.dragClass, !1), ot(le, l.ghostClass, !0), pe.active = this, a && this._appendGhost(), et({
        sortable: this,
        name: "start",
        originalEvent: t
      });
    } else
      this._nulling();
  },
  _emulateDragOver: function() {
    if (ct) {
      this._lastX = ct.clientX, this._lastY = ct.clientY, li();
      for (var a = document.elementFromPoint(ct.clientX, ct.clientY), t = a; a && a.shadowRoot && (a = a.shadowRoot.elementFromPoint(ct.clientX, ct.clientY), a !== t); )
        t = a;
      if (le.parentNode[at]._isOutsideThisEl(a), t)
        do {
          if (t[at]) {
            var l = void 0;
            if (l = t[at]._onDragOver({
              clientX: ct.clientX,
              clientY: ct.clientY,
              target: a,
              rootEl: t
            }), l && !this.options.dragoverBubble)
              break;
          }
          a = t;
        } while (t = Jo(t));
      oi();
    }
  },
  _onTouchMove: function(a) {
    if (qt) {
      var t = this.options, l = t.fallbackTolerance, o = t.fallbackOffset, d = a.touches ? a.touches[0] : a, v = be && na(be, !0), m = be && v && v.a, g = be && v && v.d, i = Fa && _e && ko(_e), c = (d.clientX - qt.clientX + o.x) / (m || 1) + (i ? i[0] - kl[0] : 0) / (m || 1), u = (d.clientY - qt.clientY + o.y) / (g || 1) + (i ? i[1] - kl[1] : 0) / (g || 1);
      if (!pe.active && !ea) {
        if (l && Math.max(Math.abs(d.clientX - this._lastX), Math.abs(d.clientY - this._lastY)) < l)
          return;
        this._onDragStart(a, !0);
      }
      if (be) {
        v ? (v.e += c - (bl || 0), v.f += u - (yl || 0)) : v = {
          a: 1,
          b: 0,
          c: 0,
          d: 1,
          e: c,
          f: u
        };
        var I = "matrix(".concat(v.a, ",").concat(v.b, ",").concat(v.c, ",").concat(v.d, ",").concat(v.e, ",").concat(v.f, ")");
        me(be, "webkitTransform", I), me(be, "mozTransform", I), me(be, "msTransform", I), me(be, "transform", I), bl = c, yl = u, ct = d;
      }
      a.cancelable && a.preventDefault();
    }
  },
  _appendGhost: function() {
    if (!be) {
      var a = this.options.fallbackOnBody ? document.body : Ne, t = qe(le, !0, Fa, !0, a), l = this.options;
      if (Fa) {
        for (_e = a; me(_e, "position") === "static" && me(_e, "transform") === "none" && _e !== document; )
          _e = _e.parentNode;
        _e !== document.body && _e !== document.documentElement ? (_e === document && (_e = yt()), t.top += _e.scrollTop, t.left += _e.scrollLeft) : _e = yt(), kl = ko(_e);
      }
      be = le.cloneNode(!0), ot(be, l.ghostClass, !1), ot(be, l.fallbackClass, !0), ot(be, l.dragClass, !0), me(be, "transition", ""), me(be, "transform", ""), me(be, "box-sizing", "border-box"), me(be, "margin", 0), me(be, "top", t.top), me(be, "left", t.left), me(be, "width", t.width), me(be, "height", t.height), me(be, "opacity", "0.8"), me(be, "position", Fa ? "absolute" : "fixed"), me(be, "zIndex", "100000"), me(be, "pointerEvents", "none"), pe.ghost = be, a.appendChild(be), me(be, "transform-origin", wo / parseInt(be.style.width) * 100 + "% " + $o / parseInt(be.style.height) * 100 + "%");
    }
  },
  _onDragStart: function(a, t) {
    var l = this, o = a.dataTransfer, d = l.options;
    if (tt("dragStart", this, {
      evt: a
    }), pe.eventCanceled) {
      this._onDrop();
      return;
    }
    tt("setupClone", this), pe.eventCanceled || (Fe = Qo(le), Fe.removeAttribute("id"), Fe.draggable = !1, Fe.style["will-change"] = "", this._hideClone(), ot(Fe, this.options.chosenClass, !1), pe.clone = Fe), l.cloneId = qa(function() {
      tt("clone", l), !pe.eventCanceled && (l.options.removeCloneOnHide || Ne.insertBefore(Fe, le), l._hideClone(), et({
        sortable: l,
        name: "clone"
      }));
    }), !t && ot(le, d.dragClass, !0), t ? (Za = !0, l._loopId = setInterval(l._emulateDragOver, 50)) : (Te(document, "mouseup", l._onDrop), Te(document, "touchend", l._onDrop), Te(document, "touchcancel", l._onDrop), o && (o.effectAllowed = "move", d.setData && d.setData.call(l, o, le)), De(document, "drop", l), me(le, "transform", "translateZ(0)")), ea = !0, l._dragStartId = qa(l._dragStarted.bind(l, t, a)), De(document, "selectstart", l), fa = !0, window.getSelection().removeAllRanges(), ba && me(document.body, "user-select", "none");
  },
  // Returns true - if no further action is needed (either inserted or another condition)
  _onDragOver: function(a) {
    var t = this.el, l = a.target, o, d, v, m = this.options, g = m.group, i = pe.active, c = Na === g, u = m.sort, I = Ye || i, h, y = this, p = !1;
    if (Rl) return;
    function k(xe, Ue) {
      tt(xe, y, kt({
        evt: a,
        isOwner: c,
        axis: h ? "vertical" : "horizontal",
        revert: v,
        dragRect: o,
        targetRect: d,
        canSort: u,
        fromSortable: I,
        target: l,
        completed: V,
        onMove: function(Se, we) {
          return La(Ne, t, le, o, Se, qe(Se), a, we);
        },
        changed: O
      }, Ue));
    }
    function T() {
      k("dragOverAnimationCapture"), y.captureAnimationState(), y !== I && I.captureAnimationState();
    }
    function V(xe) {
      return k("dragOverCompleted", {
        insertion: xe
      }), xe && (c ? i._hideClone() : i._showClone(y), y !== I && (ot(le, Ye ? Ye.options.ghostClass : i.options.ghostClass, !1), ot(le, m.ghostClass, !0)), Ye !== y && y !== pe.active ? Ye = y : y === pe.active && Ye && (Ye = null), I === y && (y._ignoreWhileAnimating = l), y.animateAll(function() {
        k("dragOverAnimationComplete"), y._ignoreWhileAnimating = null;
      }), y !== I && (I.animateAll(), I._ignoreWhileAnimating = null)), (l === le && !le.animated || l === t && !l.animated) && (_t = null), !m.dragoverBubble && !a.rootEl && l !== document && (le.parentNode[at]._isOutsideThisEl(a.target), !xe && Wt(a)), !m.dragoverBubble && a.stopPropagation && a.stopPropagation(), p = !0;
    }
    function O() {
      it = st(le), At = st(le, m.draggable), et({
        sortable: y,
        name: "change",
        toEl: t,
        newIndex: it,
        newDraggableIndex: At,
        originalEvent: a
      });
    }
    if (a.preventDefault !== void 0 && a.cancelable && a.preventDefault(), l = ft(l, m.draggable, t, !0), k("dragOver"), pe.eventCanceled) return p;
    if (le.contains(a.target) || l.animated && l.animatingX && l.animatingY || y._ignoreWhileAnimating === l)
      return V(!1);
    if (Za = !1, i && !m.disabled && (c ? u || (v = Le !== Ne) : Ye === this || (this.lastPutMode = Na.checkPull(this, i, le, a)) && g.checkPut(this, i, le, a))) {
      if (h = this._getDirection(a, l) === "vertical", o = qe(le), k("dragOverValid"), pe.eventCanceled) return p;
      if (v)
        return Le = Ne, T(), this._hideClone(), k("revert"), pe.eventCanceled || (Kt ? Ne.insertBefore(le, Kt) : Ne.appendChild(le)), V(!0);
      var R = _l(t, m.draggable);
      if (!R || dr(a, h, this) && !R.animated) {
        if (R === le)
          return V(!1);
        if (R && t === a.target && (l = R), l && (d = qe(l)), La(Ne, t, le, o, l, d, a, !!l) !== !1)
          return T(), R && R.nextSibling ? t.insertBefore(le, R.nextSibling) : t.appendChild(le), Le = t, O(), V(!0);
      } else if (R && rr(a, h, this)) {
        var W = ra(t, 0, m, !0);
        if (W === le)
          return V(!1);
        if (l = W, d = qe(l), La(Ne, t, le, o, l, d, a, !1) !== !1)
          return T(), t.insertBefore(le, W), Le = t, O(), V(!0);
      } else if (l.parentNode === t) {
        d = qe(l);
        var oe = 0, Z, ie = le.parentNode !== t, re = !lr(le.animated && le.toRect || o, l.animated && l.toRect || d, h), de = h ? "top" : "left", ue = yo(l, "top", "top") || yo(le, "top", "top"), te = ue ? ue.scrollTop : void 0;
        _t !== l && (Z = d[de], $a = !1, Ma = !re && m.invertSwap || ie), oe = ur(a, l, d, h, re ? 1 : m.swapThreshold, m.invertedSwapThreshold == null ? m.swapThreshold : m.invertedSwapThreshold, Ma, _t === l);
        var M;
        if (oe !== 0) {
          var _ = st(le);
          do
            _ -= oe, M = Le.children[_];
          while (M && (me(M, "display") === "none" || M === be));
        }
        if (oe === 0 || M === l)
          return V(!1);
        _t = l, wa = oe;
        var L = l.nextElementSibling, ee = !1;
        ee = oe === 1;
        var he = La(Ne, t, le, o, l, d, a, ee);
        if (he !== !1)
          return (he === 1 || he === -1) && (ee = he === 1), Rl = !0, setTimeout(sr, 30), T(), ee && !L ? t.appendChild(le) : l.parentNode.insertBefore(le, ee ? L : l), ue && Zo(ue, 0, te - ue.scrollTop), Le = le.parentNode, Z !== void 0 && !Ma && (ja = Math.abs(Z - qe(l)[de])), O(), V(!0);
      }
      if (t.contains(le))
        return V(!1);
    }
    return !1;
  },
  _ignoreWhileAnimating: null,
  _offMoveEvents: function() {
    Te(document, "mousemove", this._onTouchMove), Te(document, "touchmove", this._onTouchMove), Te(document, "pointermove", this._onTouchMove), Te(document, "dragover", Wt), Te(document, "mousemove", Wt), Te(document, "touchmove", Wt);
  },
  _offUpEvents: function() {
    var a = this.el.ownerDocument;
    Te(a, "mouseup", this._onDrop), Te(a, "touchend", this._onDrop), Te(a, "pointerup", this._onDrop), Te(a, "pointercancel", this._onDrop), Te(a, "touchcancel", this._onDrop), Te(document, "selectstart", this);
  },
  _onDrop: function(a) {
    var t = this.el, l = this.options;
    if (it = st(le), At = st(le, l.draggable), tt("drop", this, {
      evt: a
    }), Le = le && le.parentNode, it = st(le), At = st(le, l.draggable), pe.eventCanceled) {
      this._nulling();
      return;
    }
    ea = !1, Ma = !1, $a = !1, clearInterval(this._loopId), clearTimeout(this._dragStartTimer), Pl(this.cloneId), Pl(this._dragStartId), this.nativeDraggable && (Te(document, "drop", this), Te(t, "dragstart", this._onDragStart)), this._offMoveEvents(), this._offUpEvents(), ba && me(document.body, "user-select", ""), me(le, "transform", ""), a && (fa && (a.cancelable && a.preventDefault(), !l.dropBubble && a.stopPropagation()), be && be.parentNode && be.parentNode.removeChild(be), (Ne === Le || Ye && Ye.lastPutMode !== "clone") && Fe && Fe.parentNode && Fe.parentNode.removeChild(Fe), le && (this.nativeDraggable && Te(le, "dragend", this), wl(le), le.style["will-change"] = "", fa && !ea && ot(le, Ye ? Ye.options.ghostClass : this.options.ghostClass, !1), ot(le, this.options.chosenClass, !1), et({
      sortable: this,
      name: "unchoose",
      toEl: Le,
      newIndex: null,
      newDraggableIndex: null,
      originalEvent: a
    }), Ne !== Le ? (it >= 0 && (et({
      rootEl: Le,
      name: "add",
      toEl: Le,
      fromEl: Ne,
      originalEvent: a
    }), et({
      sortable: this,
      name: "remove",
      toEl: Le,
      originalEvent: a
    }), et({
      rootEl: Le,
      name: "sort",
      toEl: Le,
      fromEl: Ne,
      originalEvent: a
    }), et({
      sortable: this,
      name: "sort",
      toEl: Le,
      originalEvent: a
    })), Ye && Ye.save()) : it !== oa && it >= 0 && (et({
      sortable: this,
      name: "update",
      toEl: Le,
      originalEvent: a
    }), et({
      sortable: this,
      name: "sort",
      toEl: Le,
      originalEvent: a
    })), pe.active && ((it == null || it === -1) && (it = oa, At = ka), et({
      sortable: this,
      name: "end",
      toEl: Le,
      originalEvent: a
    }), this.save()))), this._nulling();
  },
  _nulling: function() {
    tt("nulling", this), Ne = le = Le = be = Kt = Fe = za = Et = qt = ct = fa = it = At = oa = ka = _t = wa = Ye = Na = pe.dragged = pe.ghost = pe.clone = pe.active = null;
    var a = this.el;
    _a.forEach(function(t) {
      a.contains(t) && (t.checked = !0);
    }), _a.length = bl = yl = 0;
  },
  handleEvent: function(a) {
    switch (a.type) {
      case "drop":
      case "dragend":
        this._onDrop(a);
        break;
      case "dragenter":
      case "dragover":
        le && (this._onDragOver(a), nr(a));
        break;
      case "selectstart":
        a.preventDefault();
        break;
    }
  },
  /**
   * Serializes the item into an array of string.
   * @returns {String[]}
   */
  toArray: function() {
    for (var a = [], t, l = this.el.children, o = 0, d = l.length, v = this.options; o < d; o++)
      t = l[o], ft(t, v.draggable, this.el, !1) && a.push(t.getAttribute(v.dataIdAttr) || vr(t));
    return a;
  },
  /**
   * Sorts the elements according to the array.
   * @param  {String[]}  order  order of the items
   */
  sort: function(a, t) {
    var l = {}, o = this.el;
    this.toArray().forEach(function(d, v) {
      var m = o.children[v];
      ft(m, this.options.draggable, o, !1) && (l[d] = m);
    }, this), t && this.captureAnimationState(), a.forEach(function(d) {
      l[d] && (o.removeChild(l[d]), o.appendChild(l[d]));
    }), t && this.animateAll();
  },
  /**
   * Save the current sorting
   */
  save: function() {
    var a = this.options.store;
    a && a.set && a.set(this);
  },
  /**
   * For each element in the set, get the first element that matches the selector by testing the element itself and traversing up through its ancestors in the DOM tree.
   * @param   {HTMLElement}  el
   * @param   {String}       [selector]  default: `options.draggable`
   * @returns {HTMLElement|null}
   */
  closest: function(a, t) {
    return ft(a, t || this.options.draggable, this.el, !1);
  },
  /**
   * Set/get option
   * @param   {string} name
   * @param   {*}      [value]
   * @returns {*}
   */
  option: function(a, t) {
    var l = this.options;
    if (t === void 0)
      return l[a];
    var o = Da.modifyOption(this, a, t);
    typeof o < "u" ? l[a] = o : l[a] = t, a === "group" && ai(l);
  },
  /**
   * Destroy
   */
  destroy: function() {
    tt("destroy", this);
    var a = this.el;
    a[at] = null, Te(a, "mousedown", this._onTapStart), Te(a, "touchstart", this._onTapStart), Te(a, "pointerdown", this._onTapStart), this.nativeDraggable && (Te(a, "dragover", this), Te(a, "dragenter", this)), Array.prototype.forEach.call(a.querySelectorAll("[draggable]"), function(t) {
      t.removeAttribute("draggable");
    }), this._onDrop(), this._disableDelayedDragEvents(), Qa.splice(Qa.indexOf(this.el), 1), this.el = a = null;
  },
  _hideClone: function() {
    if (!Et) {
      if (tt("hideClone", this), pe.eventCanceled) return;
      me(Fe, "display", "none"), this.options.removeCloneOnHide && Fe.parentNode && Fe.parentNode.removeChild(Fe), Et = !0;
    }
  },
  _showClone: function(a) {
    if (a.lastPutMode !== "clone") {
      this._hideClone();
      return;
    }
    if (Et) {
      if (tt("showClone", this), pe.eventCanceled) return;
      le.parentNode == Ne && !this.options.group.revertClone ? Ne.insertBefore(Fe, le) : Kt ? Ne.insertBefore(Fe, Kt) : Ne.appendChild(Fe), this.options.group.revertClone && this.animate(le, Fe), me(Fe, "display", ""), Et = !1;
    }
  }
};
function nr(e) {
  e.dataTransfer && (e.dataTransfer.dropEffect = "move"), e.cancelable && e.preventDefault();
}
function La(e, a, t, l, o, d, v, m) {
  var g, i = e[at], c = i.options.onMove, u;
  return window.CustomEvent && !It && !Ia ? g = new CustomEvent("move", {
    bubbles: !0,
    cancelable: !0
  }) : (g = document.createEvent("Event"), g.initEvent("move", !0, !0)), g.to = a, g.from = e, g.dragged = t, g.draggedRect = l, g.related = o || a, g.relatedRect = d || qe(a), g.willInsertAfter = m, g.originalEvent = v, e.dispatchEvent(g), c && (u = c.call(i, g, v)), u;
}
function wl(e) {
  e.draggable = !1;
}
function sr() {
  Rl = !1;
}
function rr(e, a, t) {
  var l = qe(ra(t.el, 0, t.options, !0)), o = _o(t.el, t.options, be), d = 10;
  return a ? e.clientX < o.left - d || e.clientY < l.top && e.clientX < l.right : e.clientY < o.top - d || e.clientY < l.bottom && e.clientX < l.left;
}
function dr(e, a, t) {
  var l = qe(_l(t.el, t.options.draggable)), o = _o(t.el, t.options, be), d = 10;
  return a ? e.clientX > o.right + d || e.clientY > l.bottom && e.clientX > l.left : e.clientY > o.bottom + d || e.clientX > l.right && e.clientY > l.top;
}
function ur(e, a, t, l, o, d, v, m) {
  var g = l ? e.clientY : e.clientX, i = l ? t.height : t.width, c = l ? t.top : t.left, u = l ? t.bottom : t.right, I = !1;
  if (!v) {
    if (m && ja < i * o) {
      if (!$a && (wa === 1 ? g > c + i * d / 2 : g < u - i * d / 2) && ($a = !0), $a)
        I = !0;
      else if (wa === 1 ? g < c + ja : g > u - ja)
        return -wa;
    } else if (g > c + i * (1 - o) / 2 && g < u - i * (1 - o) / 2)
      return cr(a);
  }
  return I = I || v, I && (g < c + i * d / 2 || g > u - i * d / 2) ? g > c + i / 2 ? 1 : -1 : 0;
}
function cr(e) {
  return st(le) < st(e) ? 1 : -1;
}
function vr(e) {
  for (var a = e.tagName + e.className + e.src + e.href + e.textContent, t = a.length, l = 0; t--; )
    l += a.charCodeAt(t);
  return l.toString(36);
}
function fr(e) {
  _a.length = 0;
  for (var a = e.getElementsByTagName("input"), t = a.length; t--; ) {
    var l = a[t];
    l.checked && _a.push(l);
  }
}
function qa(e) {
  return setTimeout(e, 0);
}
function Pl(e) {
  return clearTimeout(e);
}
ol && De(document, "touchmove", function(e) {
  (pe.active || ea) && e.cancelable && e.preventDefault();
});
pe.utils = {
  on: De,
  off: Te,
  css: me,
  find: Yo,
  is: function(a, t) {
    return !!ft(a, t, a, !1);
  },
  extend: Ys,
  throttle: Xo,
  closest: ft,
  toggleClass: ot,
  clone: Qo,
  index: st,
  nextTick: qa,
  cancelNextTick: Pl,
  detectDirection: ti,
  getChild: ra,
  expando: at
};
pe.get = function(e) {
  return e[at];
};
pe.mount = function() {
  for (var e = arguments.length, a = new Array(e), t = 0; t < e; t++)
    a[t] = arguments[t];
  a[0].constructor === Array && (a = a[0]), a.forEach(function(l) {
    if (!l.prototype || !l.prototype.constructor)
      throw "Sortable: Mounted plugin must be a constructor function, not ".concat({}.toString.call(l));
    l.utils && (pe.utils = kt(kt({}, pe.utils), l.utils)), Da.mount(l);
  });
};
pe.create = function(e, a) {
  return new pe(e, a);
};
pe.version = Hs;
var ze = [], ma, Nl, Ml = !1, $l, Vl, el, pa;
function mr() {
  function e() {
    this.defaults = {
      scroll: !0,
      forceAutoScrollFallback: !1,
      scrollSensitivity: 30,
      scrollSpeed: 10,
      bubbleScroll: !0
    };
    for (var a in this)
      a.charAt(0) === "_" && typeof this[a] == "function" && (this[a] = this[a].bind(this));
  }
  return e.prototype = {
    dragStarted: function(t) {
      var l = t.originalEvent;
      this.sortable.nativeDraggable ? De(document, "dragover", this._handleAutoScroll) : this.options.supportPointer ? De(document, "pointermove", this._handleFallbackAutoScroll) : l.touches ? De(document, "touchmove", this._handleFallbackAutoScroll) : De(document, "mousemove", this._handleFallbackAutoScroll);
    },
    dragOverCompleted: function(t) {
      var l = t.originalEvent;
      !this.options.dragOverBubble && !l.rootEl && this._handleAutoScroll(l);
    },
    drop: function() {
      this.sortable.nativeDraggable ? Te(document, "dragover", this._handleAutoScroll) : (Te(document, "pointermove", this._handleFallbackAutoScroll), Te(document, "touchmove", this._handleFallbackAutoScroll), Te(document, "mousemove", this._handleFallbackAutoScroll)), xo(), Wa(), Xs();
    },
    nulling: function() {
      el = Nl = ma = Ml = pa = $l = Vl = null, ze.length = 0;
    },
    _handleFallbackAutoScroll: function(t) {
      this._handleAutoScroll(t, !0);
    },
    _handleAutoScroll: function(t, l) {
      var o = this, d = (t.touches ? t.touches[0] : t).clientX, v = (t.touches ? t.touches[0] : t).clientY, m = document.elementFromPoint(d, v);
      if (el = t, l || this.options.forceAutoScrollFallback || Ia || It || ba) {
        xl(t, this.options, m, l);
        var g = Ot(m, !0);
        Ml && (!pa || d !== $l || v !== Vl) && (pa && xo(), pa = setInterval(function() {
          var i = Ot(document.elementFromPoint(d, v), !0);
          i !== g && (g = i, Wa()), xl(t, o.options, i, l);
        }, 10), $l = d, Vl = v);
      } else {
        if (!this.options.bubbleScroll || Ot(m, !0) === yt()) {
          Wa();
          return;
        }
        xl(t, this.options, Ot(m, !1), !1);
      }
    }
  }, Tt(e, {
    pluginName: "scroll",
    initializeByDefault: !0
  });
}
function Wa() {
  ze.forEach(function(e) {
    clearInterval(e.pid);
  }), ze = [];
}
function xo() {
  clearInterval(pa);
}
var xl = Xo(function(e, a, t, l) {
  if (a.scroll) {
    var o = (e.touches ? e.touches[0] : e).clientX, d = (e.touches ? e.touches[0] : e).clientY, v = a.scrollSensitivity, m = a.scrollSpeed, g = yt(), i = !1, c;
    Nl !== t && (Nl = t, Wa(), ma = a.scroll, c = a.scrollFn, ma === !0 && (ma = Ot(t, !0)));
    var u = 0, I = ma;
    do {
      var h = I, y = qe(h), p = y.top, k = y.bottom, T = y.left, V = y.right, O = y.width, R = y.height, W = void 0, oe = void 0, Z = h.scrollWidth, ie = h.scrollHeight, re = me(h), de = h.scrollLeft, ue = h.scrollTop;
      h === g ? (W = O < Z && (re.overflowX === "auto" || re.overflowX === "scroll" || re.overflowX === "visible"), oe = R < ie && (re.overflowY === "auto" || re.overflowY === "scroll" || re.overflowY === "visible")) : (W = O < Z && (re.overflowX === "auto" || re.overflowX === "scroll"), oe = R < ie && (re.overflowY === "auto" || re.overflowY === "scroll"));
      var te = W && (Math.abs(V - o) <= v && de + O < Z) - (Math.abs(T - o) <= v && !!de), M = oe && (Math.abs(k - d) <= v && ue + R < ie) - (Math.abs(p - d) <= v && !!ue);
      if (!ze[u])
        for (var _ = 0; _ <= u; _++)
          ze[_] || (ze[_] = {});
      (ze[u].vx != te || ze[u].vy != M || ze[u].el !== h) && (ze[u].el = h, ze[u].vx = te, ze[u].vy = M, clearInterval(ze[u].pid), (te != 0 || M != 0) && (i = !0, ze[u].pid = setInterval(function() {
        l && this.layer === 0 && pe.active._onTouchMove(el);
        var L = ze[this.layer].vy ? ze[this.layer].vy * m : 0, ee = ze[this.layer].vx ? ze[this.layer].vx * m : 0;
        typeof c == "function" && c.call(pe.dragged.parentNode[at], ee, L, e, el, ze[this.layer].el) !== "continue" || Zo(ze[this.layer].el, ee, L);
      }.bind({
        layer: u
      }), 24))), u++;
    } while (a.bubbleScroll && I !== g && (I = Ot(I, !1)));
    Ml = i;
  }
}, 30), ii = function(a) {
  var t = a.originalEvent, l = a.putSortable, o = a.dragEl, d = a.activeSortable, v = a.dispatchSortableEvent, m = a.hideGhostForTarget, g = a.unhideGhostForTarget;
  if (t) {
    var i = l || d;
    m();
    var c = t.changedTouches && t.changedTouches.length ? t.changedTouches[0] : t, u = document.elementFromPoint(c.clientX, c.clientY);
    g(), i && !i.el.contains(u) && (v("spill"), this.onSpill({
      dragEl: o,
      putSortable: l
    }));
  }
};
function eo() {
}
eo.prototype = {
  startIndex: null,
  dragStart: function(a) {
    var t = a.oldDraggableIndex;
    this.startIndex = t;
  },
  onSpill: function(a) {
    var t = a.dragEl, l = a.putSortable;
    this.sortable.captureAnimationState(), l && l.captureAnimationState();
    var o = ra(this.sortable.el, this.startIndex, this.options);
    o ? this.sortable.el.insertBefore(t, o) : this.sortable.el.appendChild(t), this.sortable.animateAll(), l && l.animateAll();
  },
  drop: ii
};
Tt(eo, {
  pluginName: "revertOnSpill"
});
function to() {
}
to.prototype = {
  onSpill: function(a) {
    var t = a.dragEl, l = a.putSortable, o = l || this.sortable;
    o.captureAnimationState(), t.parentNode && t.parentNode.removeChild(t), o.animateAll();
  },
  drop: ii
};
Tt(to, {
  pluginName: "removeOnSpill"
});
pe.mount(new mr());
pe.mount(to, eo);
function pr(e, a) {
  const t = e.oldDraggableIndex ?? e.oldIndex;
  e.item.remove();
  const l = [...e.from.children].filter((o) => o.matches(a));
  e.from.insertBefore(e.item, l[t ?? l.length] ?? null);
}
function ni(e) {
  const a = /* @__PURE__ */ new Map();
  function t(l) {
    a.get(l)?.destroy(), a.delete(l);
  }
  return wt(() => {
    for (const l of a.keys()) t(l);
  }), {
    mounted(l) {
      const o = l.querySelector(".work-field-builder") ?? l;
      a.set(l, new pe(o, {
        draggable: ".work-reorder-entry",
        handle: ".work-reorder-handle",
        forceFallback: !0,
        fallbackOnBody: !1,
        ghostClass: "work-drag-ghost",
        onEnd(d) {
          const v = d.oldDraggableIndex, m = d.newDraggableIndex;
          pr(d, ".work-reorder-entry"), v !== void 0 && m !== void 0 && v !== m && e(v, m);
        }
      }));
    },
    unmounted: t
  };
}
const gr = { class: "work-stack work-tight work-option-builder" }, hr = { class: "work-stack work-tight" }, br = { class: "work-stack work-tight work-small" }, yr = { class: "work-stack work-tight work-small" }, kr = { class: "work-stack work-tight" }, wr = { class: "work-stack work-tight work-small" }, $r = { class: "work-row" }, Vr = { class: "work-stack work-tight work-small" }, xr = { class: "work-row" }, Cr = {
  key: 0,
  class: "kx-err",
  role: "alert"
}, Sr = { class: "work-add-option" }, Tr = {
  key: 0,
  class: "work-muted work-small"
}, Ir = /* @__PURE__ */ ge({
  __name: "OptionsEditor",
  props: {
    field: {}
  },
  emits: ["validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = "options:" + gt(), d = F(() => t.field.options ?? []), v = F(() => d.value.every((u, I) => !!u.id && d.value.findIndex((h) => h.id === u.id) === I));
    ke(v, (u) => l("validity", u, o), { immediate: !0 }), wt(() => l("validity", !0, o));
    function m(u, I) {
      Fo(d.value, u, I - u), d.value.forEach((h, y) => h.order = y);
    }
    const g = ni(m), i = ["primary", "success", "info", "warn", "danger", "secondary"];
    function c() {
      let u = d.value.length + 1;
      for (; d.value.some((I) => I.id === `option_${u}`); ) u++;
      (t.field.options ??= []).push({ id: `option_${u}`, label: "New option", order: d.value.length });
    }
    return (u, I) => (n(), f("section", gr, [
      I[4] || (I[4] = s("header", { class: "work-row" }, [
        s("h4", null, "Options"),
        s("span", { class: "work-muted work-small" }, "Renaming a choice keeps it selected on existing items."),
        s("span", { class: "work-spacer" })
      ], -1)),
      vt((n(), f("div", hr, [
        (n(!0), f(X, null, se(d.value, (h, y) => (n(), f("div", {
          key: y,
          class: "work-option-row work-reorder-entry"
        }, [
          b(r(Y), {
            type: "button",
            class: "work-icon-button work-reorder-handle",
            "aria-label": "Drag option; arrow keys reorder",
            onKeydown: [
              je(Pe((p) => m(y, y - 1), ["prevent"]), ["up"]),
              je(Pe((p) => m(y, y + 1), ["prevent"]), ["down"])
            ],
            severity: "secondary",
            text: "",
            size: "small"
          }, {
            default: j(() => [
              b(r(ce), {
                icon: "tabler:grip-vertical",
                "aria-hidden": "true"
              })
            ]),
            _: 1
          }, 8, ["onKeydown"]),
          s("label", br, [
            I[0] || (I[0] = G("Label", -1)),
            b(r(Ie), {
              modelValue: h.label,
              "onUpdate:modelValue": (p) => h.label = p,
              "aria-label": "Option label"
            }, null, 8, ["modelValue", "onUpdate:modelValue"])
          ]),
          b(Me, {
            class: "work-disclosure",
            label: "Advanced"
          }, {
            default: j(() => [
              s("label", yr, [
                I[1] || (I[1] = G("Integration identifier", -1)),
                b(r(Ie), {
                  modelValue: h.id,
                  "onUpdate:modelValue": (p) => h.id = p,
                  class: "work-option-code",
                  required: "",
                  "aria-label": "Option ID"
                }, null, 8, ["modelValue", "onUpdate:modelValue"])
              ])
            ]),
            _: 2
          }, 1024),
          s("div", kr, [
            s("label", wr, [
              I[2] || (I[2] = G("Color", -1)),
              s("span", $r, [
                s("span", {
                  class: dt(["work-color-swatch", "work-swatch-" + (h.color || "secondary")]),
                  "aria-hidden": "true"
                }, null, 2),
                b(r(ve), {
                  modelValue: h.color,
                  "onUpdate:modelValue": (p) => h.color = p,
                  "aria-label": "Option color",
                  appendTo: "self",
                  optionLabel: "label",
                  optionValue: "value",
                  optionDisabled: "disabled",
                  options: [{ label: "Default", value: void 0, disabled: !1 }, ...(i ?? []).map((p) => ({ label: p, value: p, disabled: !1 }))]
                }, null, 8, ["modelValue", "onUpdate:modelValue", "options"])
              ])
            ]),
            s("label", Vr, [
              I[3] || (I[3] = G("Category", -1)),
              b(r(ve), {
                "model-value": h.category,
                "aria-label": "Option category",
                appendTo: "self",
                optionLabel: "label",
                optionValue: "value",
                showClear: "",
                options: ["triage", "backlog", ...r(Mo)].map((p) => ({ label: r(Nt)(p), value: p })),
                "onUpdate:modelValue": (p) => h.category = p || void 0
              }, null, 8, ["model-value", "options", "onUpdate:modelValue"])
            ])
          ]),
          s("div", xr, [
            b(r(Y), {
              "aria-label": "Option earlier",
              severity: "secondary",
              size: "small",
              disabled: y === 0,
              onClick: (p) => m(y, y - 1),
              text: ""
            }, {
              default: j(() => [
                b(r(ce), {
                  icon: "tabler:arrow-up",
                  "aria-hidden": "true"
                })
              ]),
              _: 1
            }, 8, ["disabled", "onClick"]),
            b(r(Y), {
              "aria-label": "Option later",
              severity: "secondary",
              size: "small",
              disabled: y === d.value.length - 1,
              onClick: (p) => m(y, y + 1),
              text: ""
            }, {
              default: j(() => [
                b(r(ce), {
                  icon: "tabler:arrow-down",
                  "aria-hidden": "true"
                })
              ]),
              _: 1
            }, 8, ["disabled", "onClick"]),
            b(r(Y), {
              label: "Remove",
              "aria-label": "Remove option",
              severity: "secondary",
              text: "",
              size: "small",
              onClick: (p) => d.value.splice(y, 1)
            }, {
              icon: j(() => [
                b(r(ce), {
                  icon: "tabler:trash",
                  "aria-hidden": "true"
                })
              ]),
              _: 1
            }, 8, ["onClick"])
          ])
        ]))), 128)),
        v.value ? A("", !0) : (n(), f("p", Cr, "Each choice needs a unique integration identifier.")),
        s("div", Sr, [
          b(r(Y), {
            label: "Add option",
            severity: "secondary",
            size: "small",
            onClick: c,
            outlined: ""
          }, {
            icon: j(() => [
              b(r(ce), {
                icon: "tabler:plus",
                "aria-hidden": "true"
              })
            ]),
            _: 1
          })
        ])
      ])), [
        [r(g)]
      ]),
      d.value.length ? A("", !0) : (n(), f("p", Tr, "Add the choices people can select for this field."))
    ]));
  }
}), Dr = {
  class: "work-stack",
  "aria-label": "Fields editor"
}, Ur = { class: "work-form-actions work-wrap" }, Ar = { class: "work-stack work-tight" }, Er = {
  key: 0,
  class: "work-settings-card work-muted"
}, Or = { class: "work-muted work-small" }, Rr = {
  key: 0,
  class: "work-error work-small",
  role: "alert"
}, Pr = { class: "work-settings-grid work-field-properties" }, Nr = { class: "work-stack work-tight" }, Mr = { class: "work-stack work-tight" }, Fr = { class: "work-stack work-tight" }, Lr = {
  key: 1,
  class: "work-stack work-tight"
}, Br = ["schema", "config", "onConfigChanged", "onValidityChanged", "onVnodeBeforeUnmount"], zr = {
  key: 1,
  role: "alert",
  class: "kx-err"
}, jr = {
  key: 2,
  role: "status",
  class: "work-muted work-small"
}, qr = {
  key: 4,
  class: "work-stack work-tight"
}, Wr = {
  key: 5,
  class: "work-stack work-tight"
}, Gr = { class: "work-stack work-tight" }, Kr = { class: "work-stack work-tight" }, Hr = { class: "work-stack work-tight" }, Jr = { class: "work-stack work-tight" }, Yr = { class: "work-stack" }, Xr = { class: "work-stack work-tight" }, Zr = { class: "work-stack work-tight" }, Qr = { class: "work-stack work-tight work-field-history" }, _r = { class: "work-settings-list" }, ed = { class: "work-settings-row" }, td = { class: "work-settings-row" }, ad = { class: "work-stack" }, ld = { class: "work-stack" }, od = /* @__PURE__ */ ge({
  __name: "FieldsEditor",
  props: {
    draft: {},
    compiled: {},
    guardRemoval: { type: Function },
    issues: {},
    boardId: {},
    installedTypes: {},
    itemType: {},
    createForItemType: { type: Boolean }
  },
  emits: ["validity", "update:itemType", "created", "cancel-creation"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = F(() => t.draft.fields ?? []), d = z("text"), v = z([]), m = F(() => (t.draft.item_types ?? []).map((x) => ({ value: x.id, label: x.title || Oe(x.id) }))), g = F(() => t.draft.item_types?.find((x) => x.id === t.itemType)), i = F(() => (t.compiled?.fields ?? []).filter((x) => x.plugin)), c = F(() => new Set(i.value.map((x) => x.code))), u = F(() => o.value.map((x, S) => ({ field: x, index: S })).filter(({ field: x }) => !c.value.has(x.code) && (!g.value || g.value.fields.includes(x.code)))), I = F(() => {
      const x = t.compiled?.item_types?.find((S) => S.id === g.value?.id);
      return i.value.filter((S) => !x || x.fields.includes(S.code));
    }), h = z(""), y = z({}), p = ni((x, S) => {
      const w = u.value[x]?.index, P = u.value[S]?.index;
      w !== void 0 && P !== void 0 && xe(w, P - w);
    });
    function k(x) {
      return (t.draft.item_types ?? []).filter((S) => S.fields.includes(x)).map((S) => S.title || Oe(S.id));
    }
    async function T(x) {
      if (!h.value) {
        h.value = x.code;
        try {
          const S = await t.guardRemoval?.("fields", x.code);
          y.value[x.code] = S ?? "", S || Ta(t.draft, "fields", x.code);
        } finally {
          h.value = "";
        }
      }
    }
    const V = Object.entries({ text: "Text", int: "Whole number", dec: "Decimal number", quantity: "Measurement", bool: "Yes or no", time: "Date or time", ref: "Reference", record: "Structured data", option: "Choice", principal: "Person or group", item: "Work item", rank: "Order", rich_text: "Formatted text", formula: "Formula", rollup: "Related item calculation", counter: "Counter" }).map(([x, S]) => ({ value: x, label: S })), O = [{ label: "None", value: "none" }, { label: "Exact matches", value: "key" }, { label: "Numeric ranges", value: "number" }], R = ["int", "dec", "quantity"], W = F(() => new Map(t.installedTypes?.filter((x) => !V.some((S) => S.value === x.id)).map((x) => [x.id, x]))), oe = F(() => [...V, ...Array.from(W.value.values(), (x) => ({ value: x.id, label: x.title }))]), Z = {}, ie = zo("wc-schema-form");
    ke(() => o.value.some((x) => ue(x)), (x) => {
      x && ie.load();
    }, { immediate: !0 });
    function re(x) {
      return x.type && x.type !== "value" ? x.type : x.form ?? "text";
    }
    function de(x) {
      return x.type ? W.value.get(x.type) : void 0;
    }
    function ue(x) {
      const S = de(x)?.config_schema;
      return S && Hl(S).length ? S : void 0;
    }
    function te(x) {
      const S = de(x);
      return !!S?.config_schema || ["dec", "quantity", "ref", "time", "record"].includes(S?.form ?? x.form ?? "") || !!x.config;
    }
    function M(x) {
      const S = de(x), w = S?.form ?? x.form ?? "text";
      return O.filter(({ value: P }) => P === "none" || (!S?.indexes || S.indexes.includes(P)) && w !== "record" && (P !== "number" || R.includes(w) || x.type === "option"));
    }
    function _(x) {
      x.index && !M(x).some((S) => S.value === x.index) && delete x.index;
    }
    function L(x, S) {
      const w = W.value.get(S);
      if (w) {
        if (w.id === x.type) return;
        x.type = w.id, x.form = w.form, delete x.options, delete x.config, _(x);
        return;
      }
      de(x) && delete x.config;
      const P = { option: "text", principal: "ref", item: "ref", rank: "text", rich_text: "text", formula: "int", rollup: "int", counter: "int" };
      P[S] ? (x.type = S, x.form = P[S]) : (delete x.type, x.form = S), S !== "option" ? delete x.options : x.options ??= [], S === "rich_text" && (x.config = { format: "json" }), _(x);
    }
    function ee(x, S) {
      x.form = S, _(x);
    }
    function he(x, S) {
      const w = { ...x.config };
      S ? w.item_type = S : delete w.item_type, x.config = Object.keys(w).length ? w : void 0;
    }
    function xe(x, S) {
      Fo(o.value, x, S);
      for (const w of t.draft.item_types ?? []) {
        const P = new Set(w.fields), N = o.value.filter((U) => !c.value.has(U.code) && P.has(U.code)).map((U) => U.code);
        w.fields = [...N, ...w.fields.filter((U) => !N.includes(U))];
      }
    }
    function Ue(x, S, w) {
      const P = o.value.find((U) => U.code === x.code), N = { ...P?.access, [S]: w };
      !N.read && !N.write ? t.draft.fields = o.value.filter((U) => U.code !== x.code) : P ? P.access = N : (t.draft.fields ??= []).push({ id: x.id, code: x.code, access: N });
    }
    function Ae(x, S) {
      try {
        Ni(t.draft, x, S.value), delete y.value[x.code];
      } catch (w) {
        y.value[x.code] = w.message, S.value = x.code;
      }
    }
    function Se() {
      d.value = "text", v.value = g.value ? [g.value.id] : [];
    }
    function we(x) {
      const S = x.normalize("NFKD").replace(/\p{Mark}/gu, "").toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, ""), w = (/^[a-z]/.test(S) ? S : `field_${S || "new"}`).slice(0, 40);
      let P = w, N = 2;
      for (; c.value.has(P) || o.value.some(($) => $.code === P); ) {
        const $ = "_" + N++;
        P = w.slice(0, 40 - $.length) + $;
      }
      const U = { code: P, title: x, form: "text", cardinality: "one" };
      L(U, d.value), (t.draft.fields ??= []).push(U);
      for (const $ of t.draft.item_types ?? []) v.value.includes($.id) && $.fields.push(P);
      g.value && !v.value.includes(g.value.id) && l("update:itemType", ""), C.value = P, l("created");
    }
    const C = z("");
    return (x, S) => (n(), f("section", Dr, [
      s("div", Ur, [
        b(r(ve), {
          "model-value": g.value?.id ?? "",
          "aria-label": "Filter fields by item type",
          placeholder: "All item types",
          appendTo: "self",
          optionLabel: "label",
          optionValue: "value",
          options: [{ value: "", label: "All item types" }, ...m.value],
          "onUpdate:modelValue": S[0] || (S[0] = (w) => l("update:itemType", w))
        }, null, 8, ["model-value", "options"]),
        b(Ca, {
          action: "Add field",
          label: "Field name",
          maxlength: 255,
          regular: "",
          "open-on-entry": e.createForItemType,
          onOpen: Se,
          onAdd: we,
          onCancel: S[3] || (S[3] = (w) => l("cancel-creation"))
        }, {
          default: j(() => [
            s("label", Ar, [
              S[6] || (S[6] = G("Kind", -1)),
              b(r(ve), {
                modelValue: d.value,
                "onUpdate:modelValue": S[1] || (S[1] = (w) => d.value = w),
                "aria-label": "New field kind",
                appendTo: "self",
                options: oe.value,
                optionLabel: "label",
                optionValue: "value"
              }, null, 8, ["modelValue", "options"])
            ]),
            m.value.length ? (n(), K(pt, {
              key: 0,
              label: "Show on item types",
              options: m.value,
              modelValue: v.value,
              "onUpdate:modelValue": S[2] || (S[2] = (w) => v.value = w)
            }, null, 8, ["options", "modelValue"])) : A("", !0)
          ]),
          _: 1
        }, 8, ["open-on-entry"])
      ]),
      !u.value.length && !I.value.length ? (n(), f("p", Er, "No fields here yet. Add a field to capture information.")) : A("", !0),
      vt((n(), K(Ya, {
        columns: "fields",
        count: u.value.length
      }, {
        default: j(() => [
          (n(!0), f(X, null, se(u.value, ({ field: w, index: P }) => (n(), K(Ja, {
            "route-section": "fields",
            "route-id": w.code,
            title: r(Ke)(w),
            "initial-open": C.value === w.code,
            kind: de(w)?.title || r(V).find((N) => N.value === re(w))?.label || r(Oe)(re(w)),
            key: w.id ?? P,
            class: "work-field-row work-reorder-entry work-stack"
          }, {
            handle: j(() => [
              b(r(Y), {
                type: "button",
                class: "work-reorder-handle work-icon-button",
                "aria-label": "Drag " + r(Ke)(w) + " or use the arrow keys to reorder",
                onKeydown: [
                  je(Pe((N) => xe(P, -1), ["prevent"]), ["up"]),
                  je(Pe((N) => xe(P, 1), ["prevent"]), ["down"])
                ],
                severity: "secondary",
                text: "",
                size: "small"
              }, {
                default: j(() => [
                  b(r(ce), {
                    icon: "tabler:grip-vertical",
                    "aria-hidden": "true"
                  })
                ]),
                _: 1
              }, 8, ["aria-label", "onKeydown"])
            ]),
            flags: j(() => [
              w.track ? (n(), K(r(Xe), {
                key: 0,
                class: "kx-tag-sm",
                severity: "secondary",
                value: "Tracked"
              })) : A("", !0),
              w.intervals ? (n(), K(r(Xe), {
                key: 1,
                class: "kx-tag-sm",
                severity: "secondary",
                value: "Intervals"
              })) : A("", !0)
            ]),
            usage: j(() => [
              s("span", Or, E(k(w.code).length ? k(w.code).join(", ") : "Unused"), 1)
            ]),
            actions: j(() => [
              b(r(Y), {
                "aria-label": "Move " + r(Ke)(w) + " earlier",
                severity: "secondary",
                disabled: P === 0,
                onClick: (N) => xe(P, -1),
                text: "",
                size: "small"
              }, {
                default: j(() => [
                  b(r(ce), {
                    icon: "tabler:arrow-up",
                    "aria-hidden": "true"
                  })
                ]),
                _: 1
              }, 8, ["aria-label", "disabled", "onClick"]),
              b(r(Y), {
                "aria-label": "Move " + r(Ke)(w) + " later",
                severity: "secondary",
                disabled: P === o.value.length - 1,
                onClick: (N) => xe(P, 1),
                text: "",
                size: "small"
              }, {
                default: j(() => [
                  b(r(ce), {
                    icon: "tabler:arrow-down",
                    "aria-hidden": "true"
                  })
                ]),
                _: 1
              }, 8, ["aria-label", "disabled", "onClick"])
            ]),
            default: j(() => [
              y.value[w.code] ? (n(), f("p", Rr, E(y.value[w.code]), 1)) : A("", !0),
              (n(!0), f(X, null, se(e.issues?.filter((N) => N.code === w.code) ?? [], (N) => (n(), f("p", {
                key: N.what,
                class: "work-error work-small",
                role: "alert"
              }, E(r(al)(N)), 1))), 128)),
              s("div", Pr, [
                s("label", Nr, [
                  S[7] || (S[7] = G("Title", -1)),
                  b(r(Ie), {
                    modelValue: w.title,
                    "onUpdate:modelValue": (N) => w.title = N,
                    "aria-label": "Field title",
                    maxlength: "255",
                    placeholder: r(Ke)(w)
                  }, null, 8, ["modelValue", "onUpdate:modelValue", "placeholder"])
                ]),
                s("label", Mr, [
                  S[8] || (S[8] = G("Kind", -1)),
                  b(r(ve), {
                    "aria-label": "Kind",
                    "model-value": re(w),
                    "onUpdate:modelValue": (N) => L(w, N),
                    appendTo: "self",
                    options: oe.value,
                    optionLabel: "label",
                    optionValue: "value"
                  }, null, 8, ["model-value", "onUpdate:modelValue", "options"])
                ]),
                s("label", Fr, [
                  S[9] || (S[9] = G("Values allowed", -1)),
                  b(r(ve), {
                    "aria-label": "Values allowed",
                    "model-value": w.cardinality ?? "one",
                    "onUpdate:modelValue": (N) => w.cardinality = N,
                    appendTo: "self",
                    options: [{ label: "One value", value: "one" }, { label: "Multiple unique values", value: "set" }, { label: "Ordered values", value: "list" }],
                    optionLabel: "label",
                    optionValue: "value"
                  }, null, 8, ["model-value", "onUpdate:modelValue"])
                ])
              ]),
              w.type === "item" ? (n(), f("label", Lr, [
                S[10] || (S[10] = G("Which items can be referenced? ", -1)),
                b(r(ve), {
                  "model-value": w.config?.item_type ?? "",
                  "aria-label": "Reference target",
                  appendTo: "self",
                  optionLabel: "label",
                  optionValue: "value",
                  options: [{ value: "", label: "Any item type" }, ...m.value],
                  "onUpdate:modelValue": (N) => he(w, N)
                }, null, 8, ["model-value", "options", "onUpdate:modelValue"]),
                S[11] || (S[11] = s("span", { class: "work-muted work-small" }, "A reference stores the selected item as a value. To show a named relationship on both items, use Links.", -1))
              ])) : A("", !0),
              ue(w) ? (n(), f(X, { key: 2 }, [
                r(ie).state.value === "ready" ? (n(), f("wc-schema-form", {
                  key: w.type,
                  class: "work-config-widget",
                  schema: JSON.stringify(ue(w)),
                  config: JSON.stringify(w.config ?? Z),
                  onConfigChanged: (N) => w.config = r(Ka)(N),
                  onValidityChanged: (N) => l("validity", "config-" + P, r(Ka)(N).valid),
                  onVnodeBeforeUnmount: (N) => l("validity", "config-" + P, !0)
                }, null, 40, Br)) : r(ie).state.value === "failed" ? (n(), f("p", zr, [
                  S[12] || (S[12] = G("The configuration form is unavailable. ", -1)),
                  b(r(Y), {
                    label: "Reload configuration form",
                    severity: "secondary",
                    outlined: "",
                    size: "small",
                    onClick: S[4] || (S[4] = (N) => r(ie).load())
                  })
                ])) : (n(), f("p", jr, "The configuration form is loading."))
              ], 64)) : A("", !0),
              w.type === "option" ? (n(), K(Ir, {
                key: 3,
                field: w,
                onValidity: S[5] || (S[5] = (N, U) => l("validity", U, N))
              }, null, 8, ["field"])) : A("", !0),
              w.type === "formula" || w.type === "rollup" ? (n(), f("label", qr, [
                S[13] || (S[13] = G("Result type", -1)),
                b(r(ve), {
                  "model-value": w.form,
                  "onUpdate:modelValue": (N) => ee(w, N),
                  "aria-label": "Result type",
                  options: r(V).slice(0, 8),
                  optionLabel: "label",
                  optionValue: "value",
                  appendTo: "self"
                }, null, 8, ["model-value", "onUpdate:modelValue", "options"])
              ])) : A("", !0),
              w.type === "formula" ? (n(), f("label", Wr, [
                S[14] || (S[14] = G("Expression", -1)),
                b(r(Ie), {
                  modelValue: w.expression,
                  "onUpdate:modelValue": (N) => w.expression = N,
                  "aria-label": "Expression"
                }, null, 8, ["modelValue", "onUpdate:modelValue"])
              ])) : A("", !0),
              w.type === "rollup" ? (n(), f(X, { key: 6 }, [
                s("label", Gr, [
                  S[15] || (S[15] = G("Of", -1)),
                  b(r(Ie), {
                    modelValue: w.of,
                    "onUpdate:modelValue": (N) => w.of = N,
                    "aria-label": "Related items"
                  }, null, 8, ["modelValue", "onUpdate:modelValue"])
                ]),
                s("label", Kr, [
                  S[16] || (S[16] = G("Function", -1)),
                  b(r(Ie), {
                    modelValue: w.fn,
                    "onUpdate:modelValue": (N) => w.fn = N,
                    "aria-label": "Calculation"
                  }, null, 8, ["modelValue", "onUpdate:modelValue"])
                ]),
                s("label", Hr, [
                  S[17] || (S[17] = G("Field", -1)),
                  b(r(Ie), {
                    modelValue: w.field,
                    "onUpdate:modelValue": (N) => w.field = N,
                    "aria-label": "Calculated field"
                  }, null, 8, ["modelValue", "onUpdate:modelValue"])
                ]),
                s("label", Jr, [
                  S[18] || (S[18] = G("Order by", -1)),
                  b(r(ve), {
                    "model-value": w.by,
                    "aria-label": "Rollup order",
                    options: ["rank", "time"],
                    showClear: "",
                    appendTo: "self",
                    "onUpdate:modelValue": (N) => w.by = N || void 0
                  }, null, 8, ["model-value", "onUpdate:modelValue"])
                ]),
                b(Xl, {
                  modelValue: w.where,
                  "onUpdate:modelValue": (N) => w.where = N,
                  draft: e.draft,
                  "board-id": e.boardId,
                  label: "Include related items when",
                  onValidity: (N) => l("validity", "rollup-" + P, N)
                }, null, 8, ["modelValue", "onUpdate:modelValue", "draft", "board-id", "onValidity"])
              ], 64)) : A("", !0),
              b(Me, {
                class: "work-disclosure",
                label: "Advanced field settings"
              }, {
                default: j(() => [
                  s("div", Yr, [
                    s("label", Xr, [
                      S[19] || (S[19] = G("Field identifier for integrations", -1)),
                      b(r(Ie), {
                        value: w.code,
                        "aria-label": "Field code",
                        required: "",
                        pattern: "[a-z][a-z0-9_]*",
                        onInput: (N) => Ae(w, N.target)
                      }, null, 8, ["value", "onInput"])
                    ]),
                    s("label", Zr, [
                      S[20] || (S[20] = G("Allow filters to use", -1)),
                      b(r(ve), {
                        "aria-label": "Allow filters to use",
                        "model-value": w.index ?? "none",
                        "onUpdate:modelValue": (N) => w.index = N,
                        appendTo: "self",
                        options: M(w),
                        optionLabel: "label",
                        optionValue: "value"
                      }, null, 8, ["model-value", "onUpdate:modelValue", "options"])
                    ]),
                    s("section", Qr, [
                      S[23] || (S[23] = s("h4", { class: "work-group-title" }, "History", -1)),
                      s("div", _r, [
                        s("div", ed, [
                          S[21] || (S[21] = s("div", { class: "work-row-main" }, [
                            s("strong", null, "Track changes"),
                            s("p", { class: "work-muted work-small" }, "Record each value change in the item history.")
                          ], -1)),
                          b(r(lt), {
                            modelValue: w.track,
                            "onUpdate:modelValue": (N) => w.track = N,
                            "aria-label": "Track changes"
                          }, null, 8, ["modelValue", "onUpdate:modelValue"])
                        ]),
                        s("div", td, [
                          S[22] || (S[22] = s("div", { class: "work-row-main" }, [
                            s("strong", null, "Track intervals"),
                            s("p", { class: "work-muted work-small" }, "Measure how long each value stays in effect.")
                          ], -1)),
                          b(r(lt), {
                            modelValue: w.intervals,
                            "onUpdate:modelValue": (N) => w.intervals = N,
                            "aria-label": "Track intervals"
                          }, null, 8, ["modelValue", "onUpdate:modelValue"])
                        ])
                      ])
                    ]),
                    !ue(w) && te(w) ? (n(), K(Mt, {
                      key: 0,
                      label: "Field configuration",
                      "model-value": w.config,
                      shape: "object",
                      "onUpdate:modelValue": (N) => w.config = N,
                      onValidity: (N) => l("validity", "config-" + P, N)
                    }, null, 8, ["model-value", "onUpdate:modelValue", "onValidity"])) : A("", !0),
                    s("section", ad, [
                      S[24] || (S[24] = s("h4", { class: "work-group-title" }, "Access", -1)),
                      (n(), f(X, null, se(["read", "write"], (N) => b(El, {
                        "board-id": e.boardId,
                        key: N,
                        label: N === "read" ? "Who can read" : "Who can edit",
                        "model-value": w.access?.[N],
                        "onUpdate:modelValue": (U) => w.access = { ...w.access, [N]: U },
                        onValidity: (U) => l("validity", "access-" + P + N, U)
                      }, null, 8, ["board-id", "label", "model-value", "onUpdate:modelValue", "onValidity"])), 64))
                    ]),
                    b(r(Y), {
                      label: "Remove field",
                      severity: "danger",
                      text: "",
                      disabled: !!h.value,
                      onClick: (N) => T(w)
                    }, null, 8, ["disabled", "onClick"])
                  ])
                ]),
                _: 2
              }, 1024)
            ]),
            _: 2
          }, 1032, ["route-id", "title", "initial-open", "kind"]))), 128))
        ]),
        _: 1
      }, 8, ["count"])), [
        [r(p)]
      ]),
      I.value.length ? (n(), K(Ya, {
        key: 1,
        columns: "fields",
        count: I.value.length
      }, {
        default: j(() => [
          (n(!0), f(X, null, se(I.value, (w) => (n(), K(Ja, {
            key: w.code,
            "route-section": "fields",
            "route-id": w.code,
            title: r(Ke)(w),
            kind: "Plugin field"
          }, {
            default: j(() => [
              s("section", ld, [
                S[25] || (S[25] = s("h4", { class: "work-group-title" }, "Board access", -1)),
                (n(), f(X, null, se(["read", "write"], (P) => b(El, {
                  key: P,
                  "board-id": e.boardId,
                  label: P === "read" ? "Who can read" : "Who can edit",
                  "model-value": o.value.find((N) => N.code === w.code)?.access?.[P],
                  "onUpdate:modelValue": (N) => Ue(w, P, N),
                  onValidity: (N) => l("validity", "plugin-access-" + w.code + P, N)
                }, null, 8, ["board-id", "label", "model-value", "onUpdate:modelValue", "onValidity"])), 64))
              ])
            ]),
            _: 2
          }, 1032, ["route-id", "title"]))), 128))
        ]),
        _: 1
      }, 8, ["count"])) : A("", !0)
    ]));
  }
}), id = {
  class: "work-stack",
  "aria-label": "Item types editor"
}, nd = {
  key: 0,
  class: "kx-err",
  role: "alert"
}, sd = { class: "work-definition-meta" }, rd = { class: "work-settings-grid" }, dd = { class: "work-stack work-tight" }, ud = { class: "work-stack work-tight" }, cd = {
  key: 0,
  class: "work-stack work-tight"
}, vd = { key: 1 }, fd = { class: "work-stack work-tight" }, md = { class: "work-stack" }, pd = { class: "work-stack work-tight" }, gd = {
  key: 0,
  class: "work-row work-wrap"
}, hd = { class: "work-stack work-tight" }, bd = {
  key: 1,
  class: "work-stack work-tight work-small"
}, yd = {
  key: 0,
  class: "kx-empty"
}, kd = /* @__PURE__ */ ge({
  __name: "TypesEditor",
  props: {
    draft: {},
    guardRemoval: { type: Function },
    issues: {}
  },
  emits: ["create-field", "create-workflow"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = F(() => t.draft.item_types ?? []), d = z(""), v = z(""), m = z("");
    function g(k) {
      const T = k.toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, ""), V = /^[a-z]/.test(T) ? T : "type_" + (T || "new");
      let O = V.slice(0, 40), R = 2;
      for (; o.value.some((W) => W.id === O); ) {
        const W = "_" + R++;
        O = V.slice(0, 40 - W.length) + W;
      }
      return O;
    }
    function i(k) {
      const T = g(k);
      (t.draft.item_types ??= []).push({ id: T, title: k, process: t.draft.processes?.[0]?.id ?? "", fields: [] }), d.value = T;
    }
    function c(k, T) {
      const V = k.id;
      k.id = T;
      for (const O of o.value) O.parent_types && (O.parent_types = O.parent_types.map((R) => R === V ? T : R));
    }
    function u(k, T) {
      k.fields = T, k.inherit && (k.inherit = k.inherit.filter((V) => T.includes(V)));
    }
    function I(k) {
      return (k.parent_types ?? []).filter((T) => typeof T == "string");
    }
    function h(k, T, V) {
      k.parent_types = V && T.length ? [...T, !1] : T;
    }
    function y(k) {
      return o.value.filter((T) => T.id !== k.id && T.parent_types?.includes(k.id)).map((T) => T.title || Oe(T.id));
    }
    async function p(k) {
      if (!m.value) {
        if (y(k).length) {
          v.value = `${k.title || Oe(k.id)} is a parent type for ${y(k).join(", ")}. Remove those parent selections first.`;
          return;
        }
        m.value = k.id, v.value = "";
        try {
          const T = await t.guardRemoval?.("item_types", k.id);
          T ? v.value = T : Ta(t.draft, "item_types", k.id);
        } finally {
          m.value = "";
        }
      }
    }
    return (k, T) => (n(), f("section", id, [
      v.value ? (n(), f("p", nd, E(v.value), 1)) : A("", !0),
      b(Ya, {
        columns: "types",
        count: o.value.length
      }, {
        default: j(() => [
          (n(!0), f(X, null, se(o.value, (V, O) => (n(), K(Ja, {
            "route-section": "items",
            "route-id": V.id,
            "initial-open": d.value === V.id,
            title: V.title || r(Oe)(V.id),
            "kind-label": "Workflow",
            kind: e.draft.processes?.find((R) => R.id === V.process)?.name || r(Oe)(V.process),
            key: O,
            class: "work-type-card"
          }, {
            usage: j(() => [
              s("span", sd, [
                b(r(Xe), {
                  class: "kx-tag-sm",
                  severity: "secondary"
                }, {
                  default: j(() => [
                    G(E(V.fields.length) + " " + E(V.fields.length === 1 ? "field" : "fields"), 1)
                  ]),
                  _: 2
                }, 1024),
                y(V).length ? (n(), K(r(Xe), {
                  key: 0,
                  class: "kx-tag-sm",
                  severity: "secondary"
                }, {
                  default: j(() => [
                    G("Parent of " + E(y(V).join(", ")), 1)
                  ]),
                  _: 2
                }, 1024)) : A("", !0)
              ])
            ]),
            default: j(() => [
              (n(!0), f(X, null, se(e.issues?.filter((R) => R.code === "item_type " + V.id) ?? [], (R) => (n(), f("p", {
                key: R.what,
                class: "work-error work-small",
                role: "alert"
              }, E(r(al)(R)), 1))), 128)),
              s("div", rd, [
                s("label", dd, [
                  T[0] || (T[0] = G("Title", -1)),
                  b(r(Ie), {
                    modelValue: V.title,
                    "onUpdate:modelValue": (R) => V.title = R,
                    placeholder: r(Oe)(V.id)
                  }, null, 8, ["modelValue", "onUpdate:modelValue", "placeholder"])
                ]),
                s("div", ud, [
                  e.draft.processes?.length ? (n(), f("label", cd, [
                    T[1] || (T[1] = G(" Workflow ", -1)),
                    b(r(ve), {
                      modelValue: V.process,
                      "onUpdate:modelValue": (R) => V.process = R,
                      "aria-label": "Workflow",
                      required: "",
                      appendTo: "self",
                      optionLabel: "label",
                      optionValue: "value",
                      options: e.draft.processes.map((R) => ({ label: R.name || r(Oe)(R.id), value: R.id }))
                    }, null, 8, ["modelValue", "onUpdate:modelValue", "options"])
                  ])) : (n(), f("span", vd, "Workflow")),
                  s("div", null, [
                    b(r(Y), {
                      label: "Create a workflow",
                      type: "button",
                      text: "",
                      size: "small",
                      onClick: (R) => l("create-workflow", V, R)
                    }, null, 8, ["onClick"])
                  ])
                ])
              ]),
              s("div", fd, [
                b(pt, {
                  label: "Fields",
                  options: (e.draft.fields ?? []).map((R) => ({ value: R.code, label: r(Ke)(R) })),
                  "model-value": V.fields,
                  "onUpdate:modelValue": (R) => u(V, R)
                }, null, 8, ["options", "model-value", "onUpdate:modelValue"]),
                s("div", null, [
                  b(r(Y), {
                    label: "Create a field",
                    type: "button",
                    text: "",
                    size: "small",
                    onClick: (R) => l("create-field", V, R)
                  }, null, 8, ["onClick"])
                ])
              ]),
              b(Me, {
                class: "work-disclosure",
                label: "Advanced item type settings"
              }, {
                default: j(() => [
                  s("div", md, [
                    s("label", pd, [
                      T[2] || (T[2] = G("Identifier", -1)),
                      b(r(Ie), {
                        value: V.id,
                        onChange: (R) => c(V, R.target.value),
                        required: "",
                        pattern: "[a-z][a-z0-9_]*"
                      }, null, 8, ["value", "onChange"])
                    ]),
                    T[6] || (T[6] = G()),
                    b(pt, {
                      label: "Parent types",
                      options: o.value.map((R) => ({ value: R.id, label: R.title || r(Oe)(R.id) })),
                      "model-value": I(V),
                      "onUpdate:modelValue": (R) => h(V, R, !!V.parent_types?.includes(!1))
                    }, null, 8, ["options", "model-value", "onUpdate:modelValue"]),
                    I(V).length ? (n(), f("label", gd, [
                      b(r(lt), {
                        "model-value": !!V.parent_types?.includes(!1),
                        "aria-label": "Allow top-level items",
                        "onUpdate:modelValue": (R) => h(V, I(V), R)
                      }, null, 8, ["model-value", "onUpdate:modelValue"]),
                      T[3] || (T[3] = G("Allow top-level items", -1))
                    ])) : A("", !0),
                    s("div", hd, [
                      b(pt, {
                        label: "Inherit from parent",
                        options: V.fields.map((R) => ({ value: R, label: r(Ke)(e.draft.fields?.find((W) => W.code === R) ?? { code: R }) })),
                        modelValue: V.inherit,
                        "onUpdate:modelValue": (R) => V.inherit = R
                      }, null, 8, ["options", "modelValue", "onUpdate:modelValue"]),
                      T[4] || (T[4] = s("p", { class: "work-muted work-small" }, "These fields resolve from the parent when this item has no own value.", -1))
                    ]),
                    I(V).length ? (n(), f("label", bd, [
                      T[5] || (T[5] = G("When the parent moves", -1)),
                      b(r(ve), {
                        modelValue: V.move_children,
                        "onUpdate:modelValue": (R) => V.move_children = R,
                        "aria-label": "When the parent moves",
                        appendTo: "self",
                        optionLabel: "label",
                        optionValue: "value",
                        optionDisabled: "disabled",
                        options: [{ label: "Default", value: void 0, disabled: !1 }, { label: "Move children", value: "move", disabled: !1 }, { label: "Refuse while children exist", value: "refuse", disabled: !1 }]
                      }, null, 8, ["modelValue", "onUpdate:modelValue"])
                    ])) : A("", !0),
                    b(r(Y), {
                      label: "Remove type",
                      severity: "danger",
                      text: "",
                      disabled: !!m.value,
                      onClick: (R) => p(V)
                    }, null, 8, ["disabled", "onClick"])
                  ])
                ]),
                _: 2
              }, 1024)
            ]),
            _: 2
          }, 1032, ["route-id", "initial-open", "title", "kind"]))), 128)),
          o.value.length ? A("", !0) : (n(), f("p", yd, "Add a type for the work people create, such as a delivery task or customer request.")),
          b(Ca, {
            action: "Add item type",
            label: "Item type name",
            onAdd: i
          })
        ]),
        _: 1
      }, 8, ["count"])
    ]));
  }
}), wd = ".work-process-canvas>svg{height:480px;width:100%}.work-process-canvas:focus-visible{outline:var(--p-focus-ring-width) var(--p-focus-ring-style) var(--p-focus-ring-color);outline-offset:var(--p-focus-ring-offset)}.work-state-card{fill:var(--p-content-background);stroke:var(--p-content-border-color);stroke-width:1.5}.work-graph-node.work-selected .work-state-card{stroke:var(--p-primary-color);stroke-width:2.5;fill:color-mix(in srgb,var(--p-primary-color) 6%,var(--p-content-background))}.work-graph-node:focus-visible .work-state-card{stroke:var(--p-focus-ring-color);stroke-width:var(--p-focus-ring-width)}.work-process-canvas .work-edge-label{font-size:12px;fill:var(--p-text-color)}.work-process-canvas .work-edge-label-bg{fill:var(--p-content-background);stroke:var(--p-content-border-color);stroke-width:1}.work-edge-line{stroke:var(--p-primary-color);stroke-width:1.5}.work-edge-return .work-edge-line{stroke:var(--p-text-muted-color);stroke-dasharray:5 4}.work-graph-arrow{fill:context-stroke}.work-lane-line{fill:none;stroke:var(--p-text-muted-color);stroke-width:1.5;stroke-dasharray:2 4}.work-node-connector{fill:var(--p-content-background);stroke:var(--p-primary-color);stroke-width:1.5}.work-node-connector:hover,.work-node-connector:focus-visible,.work-node-connector[aria-pressed=true]{fill:var(--p-primary-color)}.work-any-transition:focus-visible text,.work-any-transition[aria-pressed=true] text{fill:var(--p-primary-color);text-decoration:underline}.work-process-legend{position:static;flex-wrap:wrap;padding:10px 16px;border-top:1px solid var(--p-content-border-color);background:var(--p-content-background)}@media(max-width:700px){.work-process-canvas>svg{height:420px}}.work-process-more{display:flex;flex-wrap:wrap;align-items:center;justify-content:space-between;gap:8px;padding:8px 16px;border-top:1px solid var(--p-content-border-color);background:var(--p-content-background);color:var(--p-text-muted-color);font-size:12px}.work-process-canvas .work-graph-edge.work-selected .work-edge-label-bg{fill:var(--p-primary-color);stroke:var(--p-primary-color)}.work-process-canvas .work-graph-edge.work-selected .work-edge-label{fill:var(--p-primary-contrast-color)}", Co = /* @__PURE__ */ new WeakSet();
function $d(e) {
  const a = e.getRootNode();
  if (a instanceof ShadowRoot && !Co.has(a)) {
    const t = e.ownerDocument.createElement("style");
    t.textContent = wd, a.append(t), Co.add(a);
  }
}
const si = 0.8;
function Vd(e, a, t) {
  const l = Math.min(1, a.width / e.width, a.height / e.height);
  if (l >= si) return { zoom: l, pan: { x: (e.width - a.width / l) / 2, y: (e.height - a.height / l) / 2 } };
  const o = e.nodes.find((v) => v.state.id === t) ?? e.nodes[0], d = Math.min(1, a.width / ((o?.width ?? 190) + 64));
  return { zoom: d, pan: o ? { x: e.direction === "TB" ? o.x - a.width / d / 2 : o.x - o.width / 2 - 32, y: e.direction === "TB" ? o.y - o.height / 2 - 32 : o.y - a.height / d / 2 } : { x: 0, y: 0 } };
}
const xd = ["onKeydown"], Cd = {
  key: 0,
  class: "work-process-instruction",
  role: "status"
}, Sd = ["viewBox"], Td = ["id"], Id = ["d", "marker-end"], Dd = ["aria-label", "aria-pressed", "aria-keyshortcuts", "onKeydown", "onFocus", "onClick"], Ud = ["d"], Ad = ["d", "marker-end"], Ed = ["x", "y", "width", "height"], Od = ["x", "y"], Rd = ["x", "dy"], Pd = ["aria-label", "aria-pressed", "onClick", "onKeydown", "onFocus", "onPointerup"], Nd = ["x", "y", "width", "height"], Md = ["cx", "cy"], Fd = ["x", "y"], Ld = ["x", "dy"], Bd = ["x", "y"], zd = ["x", "dy"], jd = {
  key: 0,
  class: "work-limit-text"
}, qd = ["aria-label", "aria-pressed", "aria-keyshortcuts", "onFocus", "onKeydown", "onClick"], Wd = ["x", "y"], Gd = ["x", "dy"], Kd = ["cx", "cy", "aria-label", "aria-pressed", "onFocus", "onPointerdown", "onClick", "onKeydown"], Hd = ["d"], Jd = {
  key: 1,
  class: "work-process-more",
  role: "status"
}, Yd = { class: "work-process-legend" }, Xd = /* @__PURE__ */ ge({
  __name: "ProcessGraph",
  props: {
    process: {},
    draft: {},
    selectedState: {},
    selectedTransition: {},
    fitOnOpen: { type: Boolean }
  },
  emits: ["state", "transition", "connect", "removeTransition", "clear"],
  setup(e, { expose: a, emit: t }) {
    const l = e, o = t, d = gt().replace(/:/g, "_"), v = z(""), m = z(), g = z();
    let i;
    const c = z(900), u = z(!1), I = F(() => c.value < 700 ? 420 : 480), h = F(() => an(l.process, l.draft, {
      width: c.value,
      height: I.value,
      direction: l.fitOnOpen ? "TB" : void 0
    })), y = z(1), p = z({ x: 0, y: 0 }), k = z({ x: 0, y: 0 }), T = F(() => {
      const $ = Math.min(1, c.value / h.value.width);
      return l.fitOnOpen ? Math.max(si, $) : $;
    }), V = F(() => ({
      width: c.value,
      height: u.value ? Math.max(I.value, Math.ceil(h.value.height * T.value)) : I.value
    })), O = F(() => h.value.nodes.filter(($) => $.x - $.width / 2 >= p.value.x && $.x + $.width / 2 <= p.value.x + V.value.width / y.value && $.y - $.height / 2 >= p.value.y && $.y + $.height / 2 <= p.value.y + V.value.height / y.value).length);
    function R() {
      u.value = !1;
      const $ = Vd(h.value, V.value, l.process.initial);
      y.value = $.zoom, p.value = $.pan;
    }
    const W = F(() => `${p.value.x} ${p.value.y} ${V.value.width / y.value} ${V.value.height / y.value}`), oe = F(() => h.value.nodes.find(($) => $.state.id === v.value));
    function Z() {
      u.value = !0, y.value = T.value;
      const $ = V.value.width / y.value, q = h.value.nodes.find((D) => D.state.id === l.process.initial);
      p.value = {
        x: h.value.width > $ && q ? q.x - $ / 2 : (h.value.width - $) / 2,
        y: 0
      };
    }
    function ie($) {
      l.fitOnOpen && (u.value = !1);
      const q = Math.max(0.02, Math.min(3, y.value * $)), D = 1 / y.value - 1 / q;
      p.value = { x: p.value.x + V.value.width * D / 2, y: p.value.y + V.value.height * D / 2 }, y.value = q;
    }
    function re($) {
      const q = V.value.width / y.value, D = V.value.height / y.value;
      ($.x - $.width / 2 < p.value.x || $.x + $.width / 2 > p.value.x + q || $.y - $.height / 2 < p.value.y || $.y + $.height / 2 > p.value.y + D) && (p.value = { x: $.x - q / 2, y: $.y - D / 2 });
    }
    function de() {
      const $ = h.value.nodes.find((q) => q.state === l.selectedState) ?? h.value.edges.find((q) => q.transition === l.selectedTransition);
      if (!$) {
        l.fitOnOpen && u.value && Z();
        return;
      }
      re($);
    }
    ke([h, () => l.selectedState, () => l.selectedTransition], de, { flush: "post" });
    function ue() {
      l.fitOnOpen ? Z() : R();
    }
    ke(() => l.process.id, () => {
      Ue(), ue();
    }, { flush: "post" });
    function te($) {
      if ($.target !== m.value) return;
      ($.key === "+" || $.key === "=") && ($.preventDefault(), ie(1.2)), $.key === "-" && ($.preventDefault(), ie(1 / 1.2)), $.key === "0" && ($.preventDefault(), Z());
      const q = 60 / y.value;
      $.key.startsWith("Arrow") && ($.preventDefault(), p.value = { x: p.value.x + ($.key === "ArrowRight" ? q : $.key === "ArrowLeft" ? -q : 0), y: p.value.y + ($.key === "ArrowDown" ? q : $.key === "ArrowUp" ? -q : 0) });
    }
    function M($, q) {
      const D = q.currentTarget;
      if (!v.value) o("state", $, D);
      else if (v.value !== $.id) {
        const H = v.value;
        v.value = "", o("connect", H, $.id, D);
      }
    }
    function _($) {
      v.value = $.state.id, k.value = { x: h.value.direction === "TB" ? $.x : $.x + $.width / 2, y: h.value.direction === "TB" ? $.y + $.height / 2 : $.y };
    }
    function L($, q) {
      if ($.pointerType === "touch" || $.button !== 0) return;
      i = $.pointerId, _(q);
      const D = $.currentTarget;
      D.hasPointerCapture?.($.pointerId) && D.releasePointerCapture($.pointerId);
    }
    function ee($, q) {
      i === $.pointerId && (i = void 0, !(!v.value || v.value === q.id) && M(q, $));
    }
    function he($, q) {
      if (($.key === "Enter" || $.key === " ") && ($.preventDefault(), M(q, $)), ["ArrowRight", "ArrowDown", "ArrowLeft", "ArrowUp"].includes($.key)) {
        $.preventDefault();
        const D = Array.from(g.value?.querySelectorAll(".work-graph-node") ?? []), H = h.value.nodes.findIndex((ye) => ye.state === q), ne = ["ArrowRight", "ArrowDown"].includes($.key) ? 1 : -1;
        D[(H + ne + D.length) % D.length]?.focus();
      }
    }
    function xe($, q) {
      l.selectedTransition === q && o("removeTransition", $);
    }
    function Ue() {
      v.value = "", i = void 0, Se.clear(), we = 0;
    }
    function Ae() {
      Ue(), o("clear");
    }
    const Se = /* @__PURE__ */ new Map();
    let we = 0;
    function C($) {
      if (!$.target.closest('[role="button"]') && (Se.set($.pointerId, { x: $.clientX, y: $.clientY }), m.value?.setPointerCapture?.($.pointerId), Se.size === 2)) {
        const [q, D] = [...Se.values()];
        we = Math.hypot(q.x - D.x, q.y - D.y);
      }
    }
    function x($) {
      const q = g.value?.getBoundingClientRect();
      if (!q?.width) return;
      if (i === $.pointerId && v.value) {
        k.value = { x: p.value.x + ($.clientX - q.left) * V.value.width / y.value / q.width, y: p.value.y + ($.clientY - q.top) * V.value.height / y.value / q.height };
        return;
      }
      const D = Se.get($.pointerId);
      if (D)
        if (Se.set($.pointerId, { x: $.clientX, y: $.clientY }), Se.size === 2) {
          const [H, ne] = [...Se.values()], ye = Math.hypot(H.x - ne.x, H.y - ne.y);
          we && ie(ye / we), we = ye;
        } else p.value = { x: p.value.x - ($.clientX - D.x) * V.value.width / y.value / q.width, y: p.value.y - ($.clientY - D.y) * V.value.height / y.value / q.height };
    }
    function S($) {
      i === $.pointerId && (v.value = "", i = void 0);
    }
    function w($) {
      Se.delete($.pointerId), we = 0, S($);
    }
    function P($) {
      $.ctrlKey && ($.preventDefault(), ie(Math.exp(-$.deltaY * 0.01)));
    }
    let N;
    Sa(() => {
      if (m.value && $d(m.value), typeof ResizeObserver < "u" && g.value) {
        let $ = !0;
        N = new ResizeObserver(() => {
          const q = g.value?.getBoundingClientRect();
          if (!q?.width || !q.height) return;
          const D = V.value.width;
          c.value = q.width, ($ || Math.abs(q.width - D) > 1) && ($ ? ue() : u.value ? Z() : R(), $ = !1), de();
        }), N.observe(g.value);
      }
    }), wt(() => N?.disconnect()), a({ fit: Z, focus: () => m.value?.focus(), zoomIn: () => ie(1.2), zoomOut: () => ie(1 / 1.2) });
    function U($) {
      return $.category === "completed" ? "check" : $.category === "canceled" ? "x" : $.id === l.process.initial ? "arrow-bar-to-right" : { gate: "shield-check", automated: "bolt", parallel: "arrows-split" }[$.kind ?? ""] ?? "user";
    }
    return ($, q) => (n(), f("section", {
      ref_key: "canvas",
      ref: m,
      class: dt(["work-process-canvas", { "work-process-scrollable": e.fitOnOpen && u.value }]),
      "aria-label": "Process map",
      tabindex: "0",
      onKeydown: [
        te,
        je(Pe(Ae, ["stop"]), ["esc"])
      ],
      onPointerdown: C,
      onPointermove: x,
      onPointerup: w,
      onPointerleave: S,
      onPointercancel: Ue,
      onWheel: P
    }, [
      v.value ? (n(), f("p", Cd, "Choose the next stop. Escape cancels.")) : A("", !0),
      (n(), f("svg", {
        ref_key: "svg",
        ref: g,
        style: Ti({ height: V.value.height + "px" }),
        viewBox: W.value,
        role: "group",
        "aria-label": "States and transitions"
      }, [
        s("defs", null, [
          s("marker", {
            id: r(d) + "-arrow",
            viewBox: "0 0 8 8",
            refX: "7",
            refY: "4",
            markerWidth: "6",
            markerHeight: "6",
            orient: "auto"
          }, [...q[1] || (q[1] = [
            s("path", {
              d: "M0 0 L8 4 L0 8 z",
              class: "work-graph-arrow"
            }, null, -1)
          ])], 8, Td)
        ]),
        (n(!0), f(X, null, se(h.value.parallels, (D) => (n(), f("path", {
          key: D.key,
          d: D.path,
          class: "work-lane-line",
          "marker-end": `url(#${r(d)}-arrow)`
        }, [
          s("title", null, "Parallel lane from " + E(r(fe)(D.state)), 1)
        ], 8, Id))), 128)),
        (n(!0), f(X, null, se(h.value.edges, (D) => (n(), f("g", {
          key: D.key,
          class: dt(["work-graph-edge", ["work-edge-" + D.type, { "work-selected": e.selectedTransition === D.transition }]]),
          role: "button",
          tabindex: "0",
          "aria-label": "Edit transition " + r(Ge)(D.transition),
          "aria-pressed": e.selectedTransition === D.transition,
          "aria-keyshortcuts": e.selectedTransition === D.transition ? "Delete Backspace" : void 0,
          onKeydown: [
            je((H) => xe(H, D.transition), ["delete"]),
            je((H) => xe(H, D.transition), ["backspace"]),
            je(Pe((H) => o("transition", D.transition, H.currentTarget), ["prevent"]), ["enter"]),
            je(Pe((H) => o("transition", D.transition, H.currentTarget), ["prevent"]), ["space"])
          ],
          onFocus: (H) => re(D),
          onClick: (H) => o("transition", D.transition, H.currentTarget)
        }, [
          s("path", {
            d: D.path,
            class: "work-edge-hit"
          }, null, 8, Ud),
          s("path", {
            d: D.path,
            class: "work-edge-line",
            "marker-end": `url(#${r(d)}-arrow)`
          }, null, 8, Ad),
          s("rect", {
            x: D.x - D.width / 2,
            y: D.y - D.height / 2,
            width: D.width,
            height: D.height,
            rx: "6",
            class: "work-edge-label-bg"
          }, null, 8, Ed),
          s("text", {
            x: D.x,
            y: D.y - (D.lines.length - 1) * 8 + 4,
            class: "work-edge-label",
            "text-anchor": "middle"
          }, [
            (n(!0), f(X, null, se(D.lines, (H, ne) => (n(), f("tspan", {
              key: ne,
              x: D.x,
              dy: ne ? 16 : 0
            }, E(H), 9, Rd))), 128))
          ], 8, Od)
        ], 42, Dd))), 128)),
        (n(!0), f(X, null, se(h.value.nodes, (D) => (n(), f("g", {
          key: D.state.id,
          class: dt(["work-graph-node", ["work-stop-" + D.state.category, { "work-selected": e.selectedState === D.state }]]),
          role: "button",
          tabindex: "0",
          "aria-label": "Edit state " + r(fe)(D.state),
          "aria-pressed": e.selectedState === D.state,
          onClick: (H) => M(D.state, H),
          onKeydown: (H) => he(H, D.state),
          onFocus: (H) => re(D),
          onPointerup: (H) => ee(H, D.state)
        }, [
          s("rect", {
            x: D.x - D.width / 2,
            y: D.y - D.height / 2,
            width: D.width,
            height: D.height,
            rx: "10",
            class: "work-state-card"
          }, null, 8, Nd),
          s("circle", {
            cx: D.x - D.width / 2 + 22,
            cy: D.y - D.height / 2 + 25,
            r: "10",
            class: "work-stop-ring"
          }, null, 8, Md),
          b(r(ce), {
            icon: "tabler:" + U(D.state),
            x: D.x - D.width / 2 + 15,
            y: D.y - D.height / 2 + 18,
            width: "14",
            height: "14",
            class: "work-stop-icon",
            "aria-hidden": "true"
          }, null, 8, ["icon", "x", "y"]),
          s("text", {
            x: D.x - D.width / 2 + 42,
            y: D.y - D.height / 2 + 29,
            class: "work-node-name"
          }, [
            (n(!0), f(X, null, se(D.title, (H, ne) => (n(), f("tspan", {
              key: ne,
              x: D.x - D.width / 2 + 42,
              dy: ne ? 18 : 0
            }, E(H), 9, Ld))), 128))
          ], 8, Fd),
          s("text", {
            x: D.x - D.width / 2 + 16,
            y: D.y - D.height / 2 + 33 + D.title.length * 18,
            class: "work-node-meta"
          }, [
            (n(!0), f(X, null, se(D.caption, (H, ne) => (n(), f("tspan", {
              key: ne,
              x: D.x - D.width / 2 + 16,
              dy: ne ? 16 : 0
            }, E(H), 9, zd))), 128)),
            e.draft.policy?.wip?.[D.state.id] ? (n(), f("tspan", jd, " · limit " + E(e.draft.policy.wip[D.state.id].limit), 1)) : A("", !0)
          ], 8, Bd),
          (n(!0), f(X, null, se(D.badges, (H, ne) => (n(), f("g", {
            key: H.id,
            class: "work-any-transition",
            role: "button",
            tabindex: "0",
            "aria-label": "Edit transition " + r(Ge)(H),
            "aria-pressed": e.selectedTransition === H,
            "aria-keyshortcuts": e.selectedTransition === H ? "Delete Backspace" : void 0,
            onFocus: (ye) => re(D),
            onKeydown: [
              je((ye) => xe(ye, H), ["delete"]),
              je((ye) => xe(ye, H), ["backspace"]),
              je(Pe((ye) => o("transition", H, ye.currentTarget), ["stop", "prevent"]), ["enter"]),
              je(Pe((ye) => o("transition", H, ye.currentTarget), ["stop", "prevent"]), ["space"])
            ],
            onClick: Pe((ye) => o("transition", H, ye.currentTarget), ["stop"])
          }, [
            s("text", {
              x: D.x - D.width / 2 + 16,
              y: D.y - D.height / 2 + 33 + D.title.length * 18 + D.caption.length * 16 + D.badges.slice(0, ne).reduce((ye, Ve) => ye + r(la)(r(Ge)(Ve) + " works from any state").length * 18, 0),
              class: "work-node-meta"
            }, [
              (n(!0), f(X, null, se(r(la)(r(Ge)(H) + " works from any state"), (ye, Ve) => (n(), f("tspan", {
                key: Ve,
                x: D.x - D.width / 2 + 16,
                dy: Ve ? 18 : 0
              }, E(ye), 9, Gd))), 128))
            ], 8, Wd)
          ], 40, qd))), 128)),
          ["completed", "canceled"].includes(D.state.category) ? A("", !0) : (n(), f("circle", {
            key: 0,
            cx: h.value.direction === "TB" ? D.x : D.x + D.width / 2,
            cy: h.value.direction === "TB" ? D.y + D.height / 2 : D.y,
            r: "9",
            class: "work-node-connector",
            role: "button",
            tabindex: "0",
            "aria-label": "Connect from " + r(fe)(D.state),
            "aria-pressed": v.value === D.state.id,
            onFocus: (H) => re(D),
            onPointerdown: Pe((H) => L(H, D), ["stop"]),
            onClick: Pe((H) => _(D), ["stop"]),
            onKeydown: [
              je(Pe((H) => _(D), ["stop", "prevent"]), ["enter"]),
              je(Pe((H) => _(D), ["stop", "prevent"]), ["space"])
            ]
          }, null, 40, Kd))
        ], 42, Pd))), 128)),
        oe.value ? (n(), f("path", {
          key: 0,
          d: `M ${h.value.direction === "TB" ? oe.value.x : oe.value.x + oe.value.width / 2} ${h.value.direction === "TB" ? oe.value.y + oe.value.height / 2 : oe.value.y} L ${k.value.x} ${k.value.y}`,
          class: "work-connect-ghost"
        }, null, 8, Hd)) : A("", !0)
      ], 12, Sd)),
      O.value < e.process.states.length ? (n(), f("div", Jd, [
        s("span", null, E(O.value) + " of " + E(e.process.states.length) + " states in view · Pan to see more", 1),
        u.value ? A("", !0) : (n(), K(r(Y), {
          key: 0,
          label: "Fit map",
          size: "small",
          text: "",
          onClick: q[0] || (q[0] = (D) => Z())
        }))
      ])) : A("", !0),
      s("div", Yd, [
        s("span", null, E(e.process.states.length) + " states · " + E(Math.round(y.value * 100)) + "%", 1),
        q[2] || (q[2] = s("span", null, [
          s("i"),
          G("Transition")
        ], -1)),
        q[3] || (q[3] = s("span", null, [
          s("i", { class: "work-return-key" }),
          G("Return / loop")
        ], -1)),
        q[4] || (q[4] = s("span", null, "Drag to pan · Ctrl + scroll to zoom · Fit to reset the view", -1))
      ])
    ], 42, xd));
  }
}), Fl = new Intl.ListFormat("en", { type: "conjunction" }), Zd = new Intl.ListFormat("en", { type: "disjunction" }), Qd = {
  eq: "is",
  neq: "is different from",
  in: "is one of",
  nin: "is none of",
  lt: "is less than",
  lte: "is at most",
  gt: "is greater than",
  gte: "is at least",
  between: "is between",
  has: "includes",
  contains: "contains",
  starts_with: "starts with",
  member_of: "belongs to"
}, _d = { some: "At least one", every: "Every", none: "No" };
function Ll(e, a) {
  const t = a.fields?.find((l) => l.code === e);
  return t ? Ke(t) : Oe(e);
}
function Bl(e, a, t) {
  return Array.isArray(e) ? Fl.format(e.map((l) => Bl(l, a, t))) : a === "category" && typeof e == "string" ? Nt(e) : a === "state" && typeof e == "string" ? t.processes?.flatMap((l) => l.states).find((l) => l.id === e)?.name || Oe(e) : "$actor" in nt(e) ? "the person moving the item" : "$now" in nt(e) ? "the current time" : Gt(e, t.fields?.find((l) => l.code === a));
}
function eu(e) {
  const a = nt(e.where);
  if (!(e.rel !== "blocks" || e.dir !== "inward" || a.field !== "category" || a.op !== "nin" || !Array.isArray(a.value) || a.value.length !== 2 || !a.value.includes("completed") || !a.value.includes("canceled"))) {
    if (e.q === "none") return "Requires all blockers to be resolved.";
    if (e.q === "some") return "Requires an open blocker.";
  }
}
function Ga(e, a) {
  const t = nt(e), l = (d) => d.map((v) => Ga(v, a)), o = a.relation_types?.find((d) => d.id === t.rel);
  if (Array.isArray(t.and) && t.and.length) return `(${Fl.format(l(t.and))})`;
  if (Array.isArray(t.or) && t.or.length) return `(${Zd.format(l(t.or))})`;
  if (t.not) return `this condition is false (${Ga(t.not, a)})`;
  if (typeof t.match == "string" && t.match.trim()) return `the item matches “${t.match}”`;
  if (typeof t.rel == "string" || t.children) {
    const d = t.dir === "inward" && !o?.symmetric ? o?.inward : o?.outward, v = t.children ? "child item" : `item linked as “${d || Oe(String(t.rel))}”`;
    return `${_d[String(t.q)] ?? "At least one"} ${v} matches (${Ga(t.where, a)})`;
  }
  if (t.history) {
    const d = nt(t.history);
    if (typeof d.field != "string") return "a value history condition";
    const v = Ll(d.field, a), m = (i) => Bl(i, String(d.field), a), g = Array.isArray(d.during) ? ` during ${Fl.format(d.during.map((i) => String(i)))}` : "";
    if (d.changed === !0) {
      const i = d.from === void 0 ? "" : ` from ${m(d.from)}`, c = d.to === void 0 ? "" : ` to ${m(d.to)}`;
      return `${v} changed${i}${c}${g}`;
    }
    return d.was !== void 0 ? `${v} was ${m(d.was)}${g}` : `a change in the history of ${v}${g}`;
  }
  if (typeof t.field == "string") {
    const d = Ll(t.field, a);
    if (t.op === "is_null") return `${d} is ${t.value === !1 ? "filled" : "empty"}`;
    if (t.op === "is_state") {
      const m = { absent: "has never been filled", cleared: "was cleared", provided: "has a value" }[String(t.value)];
      if (m) return `${d} ${m}`;
    }
    const v = Qd[String(t.op)];
    return v && t.value !== void 0 ? `${d} ${v} ${Bl(t.value, t.field, a)}` : `a condition on ${d}`;
  }
  return "a custom condition";
}
function tu(e, a, t, l = []) {
  const o = [], d = a.states.find((m) => m.id === e.to), v = [.../* @__PURE__ */ new Set([...e.require ?? [], ...d?.require ?? []])];
  v.length && o.push(`Required: ${v.map((m) => Ll(m, t)).join(", ")}`), e.when != null && o.push(eu(nt(e.when)) ?? `Only when ${Ga(e.when, t)}`);
  for (const m of e.guards ?? []) {
    const g = l.find((i) => i.id === m);
    o.push(g ? `Requires the “${g.title}” check to pass` : "Requires an unavailable check to pass");
  }
  return o;
}
const au = {
  key: 0,
  class: "work-stack work-tight work-muted work-small"
}, ri = /* @__PURE__ */ ge({
  __name: "TransitionRules",
  props: {
    transition: {},
    process: {},
    draft: {},
    guards: {}
  },
  setup(e) {
    const a = e, t = F(() => tu(a.transition, a.process, a.draft, a.guards));
    return (l, o) => t.value.length ? (n(), f("div", au, [
      (n(!0), f(X, null, se(t.value, (d, v) => (n(), f("p", { key: v }, E(d), 1))), 128))
    ])) : A("", !0);
  }
}), lu = {
  class: "work-process-list work-stack",
  "aria-label": "Process list"
}, ou = { class: "work-table-scroll" }, iu = {
  class: "work-settings-table work-process-table",
  role: "table",
  "aria-label": "States"
}, nu = { role: "rowgroup" }, su = ["aria-selected"], ru = { role: "cell" }, du = {
  key: 0,
  class: "work-muted work-small"
}, uu = { role: "cell" }, cu = { role: "cell" }, vu = {
  role: "cell",
  class: "work-process-list-actions"
}, fu = { class: "work-table-scroll" }, mu = {
  class: "work-settings-table work-process-table",
  role: "table",
  "aria-label": "Transitions"
}, pu = { role: "rowgroup" }, gu = ["aria-selected"], hu = { role: "cell" }, bu = { role: "cell" }, yu = { role: "cell" }, ku = {
  role: "cell",
  class: "work-process-list-actions"
}, wu = /* @__PURE__ */ ge({
  __name: "ProcessList",
  props: {
    process: {},
    draft: {},
    guards: {},
    selectedState: {},
    selectedTransition: {},
    counts: {}
  },
  emits: ["state", "transition", "removeState", "removeTransition"],
  setup(e) {
    return (a, t) => (n(), f("section", lu, [
      t[6] || (t[6] = s("h3", null, "States", -1)),
      s("div", ou, [
        s("table", iu, [
          t[2] || (t[2] = s("thead", { role: "rowgroup" }, [
            s("tr", { role: "row" }, [
              s("th", {
                role: "columnheader",
                scope: "col"
              }, "Name"),
              s("th", {
                role: "columnheader",
                scope: "col"
              }, "Phase"),
              s("th", {
                role: "columnheader",
                scope: "col"
              }, "Kind"),
              s("th", {
                role: "columnheader",
                scope: "col"
              }, "Actions")
            ])
          ], -1)),
          s("tbody", nu, [
            (n(!0), f(X, null, se(e.process.states, (l) => (n(), f("tr", {
              key: l.id,
              "aria-selected": e.selectedState === l,
              role: "row"
            }, [
              s("td", ru, [
                b(r(Ie), {
                  modelValue: l.name,
                  "onUpdate:modelValue": (o) => l.name = o,
                  "aria-label": "Name of " + r(fe)(l)
                }, null, 8, ["modelValue", "onUpdate:modelValue", "aria-label"]),
                e.counts ? (n(), f("p", du, E(e.counts[l.id] ?? 0) + " here", 1)) : A("", !0)
              ]),
              s("td", uu, [
                t[0] || (t[0] = s("span", {
                  class: "work-process-cell-label",
                  "aria-hidden": "true"
                }, "Phase", -1)),
                G(E(r(Nt)(l.category)), 1)
              ]),
              s("td", cu, [
                t[1] || (t[1] = s("span", {
                  class: "work-process-cell-label",
                  "aria-hidden": "true"
                }, "Kind", -1)),
                b(r(Xe), { severity: "secondary" }, {
                  default: j(() => [
                    G(E(r(Ha)(l.kind)), 1)
                  ]),
                  _: 2
                }, 1024)
              ]),
              s("td", vu, [
                b(r(Y), {
                  size: "small",
                  text: "",
                  severity: "secondary",
                  "aria-label": "Edit state " + r(fe)(l),
                  onClick: (o) => a.$emit("state", l, o.currentTarget)
                }, {
                  default: j(() => [
                    b(r(ce), { icon: "tabler:pencil" })
                  ]),
                  _: 1
                }, 8, ["aria-label", "onClick"]),
                b(r(Y), {
                  size: "small",
                  text: "",
                  severity: "danger",
                  "aria-label": "Remove state " + r(fe)(l),
                  onClick: (o) => a.$emit("removeState", l)
                }, {
                  default: j(() => [
                    b(r(ce), { icon: "tabler:trash" })
                  ]),
                  _: 1
                }, 8, ["aria-label", "onClick"])
              ])
            ], 8, su))), 128))
          ])
        ])
      ]),
      t[7] || (t[7] = s("h3", null, "Transitions", -1)),
      s("div", fu, [
        s("table", mu, [
          t[5] || (t[5] = s("thead", { role: "rowgroup" }, [
            s("tr", { role: "row" }, [
              s("th", {
                role: "columnheader",
                scope: "col"
              }, "Name"),
              s("th", {
                role: "columnheader",
                scope: "col"
              }, "From"),
              s("th", {
                role: "columnheader",
                scope: "col"
              }, "To"),
              s("th", {
                role: "columnheader",
                scope: "col"
              }, "Actions")
            ])
          ], -1)),
          s("tbody", pu, [
            (n(!0), f(X, null, se(e.process.transitions ?? [], (l) => (n(), f("tr", {
              key: l.id,
              "aria-selected": e.selectedTransition === l,
              role: "row"
            }, [
              s("td", hu, [
                b(r(Ie), {
                  modelValue: l.name,
                  "onUpdate:modelValue": (o) => l.name = o,
                  placeholder: r(Ge)(l),
                  "aria-label": "Name of " + r(Ge)(l)
                }, null, 8, ["modelValue", "onUpdate:modelValue", "placeholder", "aria-label"]),
                b(ri, {
                  transition: l,
                  process: e.process,
                  draft: e.draft,
                  guards: e.guards
                }, null, 8, ["transition", "process", "draft", "guards"])
              ]),
              s("td", bu, [
                t[3] || (t[3] = s("span", {
                  class: "work-process-cell-label",
                  "aria-hidden": "true"
                }, "From", -1)),
                G(" " + E(l.from === "any" ? "Any state" : l.from.map((o) => r(fe)(e.process.states.find((d) => d.id === o))).join(", ")), 1)
              ]),
              s("td", yu, [
                t[4] || (t[4] = s("span", {
                  class: "work-process-cell-label",
                  "aria-hidden": "true"
                }, "To", -1)),
                G(E(r(fe)(e.process.states.find((o) => o.id === l.to))), 1)
              ]),
              s("td", ku, [
                b(r(Y), {
                  size: "small",
                  text: "",
                  severity: "secondary",
                  "aria-label": "Edit transition " + r(Ge)(l),
                  onClick: (o) => a.$emit("transition", l, o.currentTarget)
                }, {
                  default: j(() => [
                    b(r(ce), { icon: "tabler:pencil" })
                  ]),
                  _: 1
                }, 8, ["aria-label", "onClick"]),
                b(r(Y), {
                  size: "small",
                  text: "",
                  severity: "danger",
                  "aria-label": "Remove transition " + r(Ge)(l),
                  onClick: (o) => a.$emit("removeTransition", l)
                }, {
                  default: j(() => [
                    b(r(ce), { icon: "tabler:trash" })
                  ]),
                  _: 1
                }, 8, ["aria-label", "onClick"])
              ])
            ], 8, gu))), 128))
          ])
        ])
      ])
    ]));
  }
}), So = /* @__PURE__ */ ge({
  __name: "CapacityControl",
  props: {
    draft: {},
    state: {},
    label: {},
    hard: { type: Boolean }
  },
  setup(e) {
    const a = e, t = F(() => a.draft.policy?.wip?.[a.state]);
    function l(d) {
      if (d === null) {
        a.draft.policy?.wip && delete a.draft.policy.wip[a.state];
        return;
      }
      const v = a.draft.policy ??= {}, m = v.wip ??= {};
      m[a.state] = { ...m[a.state], limit: d };
    }
    function o(d) {
      t.value && (t.value.hard = d);
    }
    return (d, v) => e.hard ? (n(), K(r(lt), {
      key: 0,
      "aria-label": e.label,
      disabled: !t.value,
      "model-value": t.value?.hard ?? !1,
      "onUpdate:modelValue": o
    }, null, 8, ["aria-label", "disabled", "model-value"])) : (n(), K(r(Ct), {
      key: 1,
      "aria-label": e.label,
      min: 0,
      "max-fraction-digits": 0,
      "model-value": t.value?.limit ?? null,
      placeholder: "No limit",
      "use-grouping": !1,
      "onUpdate:modelValue": l
    }, null, 8, ["aria-label", "model-value"]));
  }
});
async function Cl(e, a) {
  try {
    const { data: t } = await Al.get(e, a ? { params: a } : void 0);
    if (!t?.success) {
      const l = t?.message || (typeof t?.error == "string" ? t.error : t?.error?.message) || "Could not read published Flow.";
      throw new Dl({ message: l, details: t?.details }, "Published Flow");
    }
    return t;
  } catch (t) {
    throw Mi(t, "Published Flow");
  }
}
const To = (e) => `/api/v1/workflows/${encodeURIComponent(e)}/versions`, zl = {
  title: async (e) => (await Cl("/api/v1/workflows/published", { id: e })).item?.title,
  versions: async (e) => (await Cl(To(e))).versions ?? [],
  check: async (e) => {
    if ((await Cl(`${To(e.id)}/${e.version}`)).version?.version !== e.version) throw new Error("The published version is unavailable.");
  }
}, $u = {
  class: "work-stack work-tight",
  "aria-label": "Stage Flow"
}, Vu = {
  key: 0,
  class: "work-muted work-small"
}, xu = {
  key: 1,
  class: "kx-err work-alert-actions"
}, Cu = { role: "alert" }, Su = ["schema", "config", "title"], Tu = {
  key: 3,
  class: "kx-err",
  role: "alert"
}, Iu = {
  key: 4,
  class: "work-stack work-tight"
}, Du = ["value", "aria-busy", "disabled"], Uu = {
  value: "",
  disabled: ""
}, Au = ["value"], Eu = {
  key: 5,
  class: "work-muted work-small",
  role: "status"
}, Ou = /* @__PURE__ */ ge({
  __name: "StageFlow",
  props: {
    modelValue: {}
  },
  emits: ["update:modelValue", "validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = z(!1), d = z(""), v = z([]), m = z(!1), g = z(""), i = z(!1), c = F(() => d.value || t.modelValue?.id), u = JSON.stringify({ properties: { flow_ref: { title: "Published Flow", picker: "wc-workflow-picker" } } }), I = F(() => JSON.stringify(t.modelValue ? { flow_ref: t.modelValue } : {}));
    let h = 0;
    async function y() {
      o.value = await Pt("wc-workflow-picker");
    }
    y();
    async function p() {
      const O = ++h, R = c.value, W = t.modelValue;
      if (m.value = !!R, g.value = "", v.value = [], !!R)
        try {
          const [oe] = await Promise.all([zl.versions(R), !i.value && W ? zl.check(W) : Promise.resolve()]);
          if (O !== h) return;
          if (v.value = oe.filter((Z) => Number.isInteger(Z.version) && Z.version > 0), !i.value && W && !v.value.some((Z) => Z.version === W.version)) throw new Error("The published version is unavailable.");
        } catch (oe) {
          O === h && (g.value = rt(oe, "Could not read published Flow."));
        } finally {
          O === h && (m.value = !1);
        }
    }
    ke([c, () => t.modelValue?.version, i], p, { immediate: !0 }), ke(i, (O) => l("validity", !O), { immediate: !0 });
    function k(O) {
      const R = O.detail?.flow_ref;
      R?.kind !== "flow" || !R.id || (i.value = !0, d.value = R.id);
    }
    function T(O) {
      !c.value || !v.value.some((R) => R.version === O) || (l("update:modelValue", { kind: "flow", id: c.value, version: O }), i.value = !1, d.value = "");
    }
    function V() {
      l("update:modelValue", void 0), i.value = !1, d.value = "";
    }
    return wt(() => {
      h++, l("validity", !0);
    }), (O, R) => (n(), f("section", $u, [
      R[4] || (R[4] = s("h4", { class: "work-field-label" }, "What runs", -1)),
      e.modelValue ? A("", !0) : (n(), f("p", Vu, "No Flow bound. This stage keeps its existing external execution contract.")),
      g.value ? (n(), f("div", xu, [
        s("p", Cu, [
          G(E(i.value ? "Flow versions unavailable" : "Flow binding unavailable"), 1),
          !i.value && e.modelValue ? (n(), f(X, { key: 0 }, [
            G(" (v" + E(e.modelValue.version) + ")", 1)
          ], 64)) : A("", !0),
          G(". " + E(g.value), 1)
        ]),
        b(r(Y), {
          label: "Reload Flow",
          severity: "secondary",
          text: "",
          onClick: p
        })
      ])) : A("", !0),
      o.value ? (n(), f("wc-workflow-picker", {
        key: 2,
        schema: r(u),
        config: I.value,
        title: e.modelValue?.id,
        onChange: k
      }, null, 40, Su)) : (n(), f("p", Tu, [
        R[2] || (R[2] = G("Published Flow picker unavailable.", -1)),
        b(r(Y), {
          label: "Reload Flow picker",
          text: "",
          severity: "secondary",
          onClick: y
        })
      ])),
      c.value ? (n(), f("label", Iu, [
        R[3] || (R[3] = G(" Published version ", -1)),
        s("select", {
          class: "p-inputtext work-flow-version",
          value: i.value ? "" : e.modelValue?.version,
          "aria-busy": m.value,
          disabled: m.value || !!g.value,
          onChange: R[0] || (R[0] = (W) => T(Number(W.target.value)))
        }, [
          s("option", Uu, E(m.value ? "Loading versions…" : "Choose a published version"), 1),
          (n(!0), f(X, null, se(v.value, (W) => (n(), f("option", {
            key: W.version,
            value: W.version
          }, "v" + E(W.version), 9, Au))), 128))
        ], 40, Du)
      ])) : A("", !0),
      i.value ? (n(), f("p", Eu, "Choose a published version to finish selecting the Flow.")) : A("", !0),
      e.modelValue || i.value ? (n(), K(r(Y), {
        key: 6,
        label: i.value ? "Cancel Flow selection" : "Remove Flow binding",
        "aria-label": i.value ? "Cancel Flow selection" : "Remove Flow binding",
        severity: "secondary",
        text: "",
        onClick: R[1] || (R[1] = (W) => i.value ? (i.value = !1, d.value = "") : V())
      }, null, 8, ["label", "aria-label"])) : A("", !0)
    ]));
  }
}), jl = { seconds: 1, minutes: 60, hours: 3600, days: 86400 };
function ga(e, a) {
  const t = /^P(\d+)W$/.exec(e), l = /^P(?:(\d+)D)?(?:T(?:(\d+)H)?(?:(\d+)M)?(?:(\d+\.?\d*)S)?)?$/.exec(e);
  if (!t && (!l || e === "P" || e.endsWith("T"))) return;
  const o = t ? Number(t[1]) * 604800 : Number(l[1] ?? 0) * 86400 + Number(l[2] ?? 0) * 3600 + Number(l[3] ?? 0) * 60 + Number(l[4] ?? 0);
  if (!Number.isFinite(o) || o <= 0) return;
  const d = a ?? (o % 86400 === 0 ? "days" : o % 3600 === 0 ? "hours" : o < 60 ? "seconds" : "minutes");
  return { amount: o / jl[d], unit: d };
}
function Ru(e, a) {
  if (e == null) return;
  if (!Number.isFinite(e * jl[a]) || e <= 0) throw new Error("Enter a positive duration.");
  const t = (o) => o.toLocaleString("en-US", { useGrouping: !1, maximumSignificantDigits: 21 });
  if (!Number.isInteger(e)) return `PT${t(e * jl[a])}S`;
  const l = { seconds: "S", minutes: "M", hours: "H", days: "D" }[a];
  return (a === "days" ? "P" : "PT") + t(e) + l;
}
const Pu = { class: "work-stack work-tight" }, Nu = {
  key: 0,
  class: "work-error",
  role: "alert"
}, Ht = /* @__PURE__ */ ge({
  __name: "DurationControl",
  props: {
    modelValue: {},
    label: {},
    disabled: { type: Boolean }
  },
  emits: ["update:modelValue", "validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = "duration:" + gt(), d = z(), v = z(""), m = F(() => t.modelValue ? ga(t.modelValue) : void 0), g = F(() => d.value ?? m.value?.unit ?? "days");
    ke(() => t.modelValue, (T) => {
      v.value = "", l("validity", !T || !!m.value, o);
    }, { immediate: !0 });
    const i = F(() => t.modelValue ? ga(t.modelValue, g.value)?.amount ?? null : null);
    function c(T) {
      try {
        const V = Ru(T, g.value);
        v.value = "", l("update:modelValue", V), l("validity", !0, o);
      } catch (V) {
        v.value = V.message, l("validity", !1, o);
      }
    }
    let u;
    function I(T) {
      T.target instanceof HTMLInputElement && (u = T.target.value);
    }
    function h(T) {
      if (u === void 0) return;
      const V = u;
      u = void 0, p(T, V);
    }
    function y(T) {
      u = void 0;
      const V = T.originalEvent?.target instanceof HTMLInputElement ? T.originalEvent.target.value : T.formattedValue;
      p(T.value, V);
    }
    function p(T, V) {
      if (V.trim() && (typeof T != "number" || !Number.isFinite(T))) {
        v.value = "Enter a positive duration.", l("validity", !1, o);
        return;
      }
      d.value = g.value, c(typeof T == "number" ? T : null);
    }
    function k(T) {
      const V = i.value;
      d.value = T, !(t.modelValue && !m.value) && c(V);
    }
    return wt(() => l("validity", !0, o)), (T, V) => (n(), f("label", Pu, [
      G(E(e.label), 1),
      s("span", {
        class: "work-duration-control",
        style: { "max-width": "360px" },
        onInputCapture: I
      }, [
        b(r(Ct), {
          "model-value": i.value,
          "aria-label": e.label,
          min: 0,
          "aria-invalid": !!v.value || !!e.modelValue && !r(ga)(e.modelValue),
          disabled: e.disabled,
          useGrouping: !1,
          "max-fraction-digits": g.value === "seconds" ? 20 : 3,
          onInput: y,
          "onUpdate:modelValue": h
        }, null, 8, ["model-value", "aria-label", "aria-invalid", "disabled", "max-fraction-digits"]),
        b(r(ve), {
          "model-value": g.value,
          "aria-label": e.label + " unit",
          disabled: e.disabled,
          options: [{ label: "Seconds", value: "seconds" }, { label: "Minutes", value: "minutes" }, { label: "Hours", value: "hours" }, { label: "Days", value: "days" }],
          optionLabel: "label",
          optionValue: "value",
          appendTo: "self",
          "onUpdate:modelValue": V[0] || (V[0] = (O) => k(O))
        }, null, 8, ["model-value", "aria-label", "disabled"])
      ], 32),
      v.value || e.modelValue && !r(ga)(e.modelValue) ? (n(), f("span", Nu, E(v.value || `Unsupported duration: ${e.modelValue}`), 1)) : A("", !0)
    ]));
  }
}), Mu = { class: "work-stack" }, Fu = { class: "work-settings-grid" }, Lu = { class: "work-stack work-tight" }, Bu = { class: "work-stack work-tight" }, zu = {
  key: 1,
  class: "work-stack work-tight"
}, ju = { class: "work-stack work-tight" }, qu = { class: "work-settings-grid" }, Wu = { class: "work-row" }, Gu = { class: "work-stack work-tight" }, Ku = {
  key: 0,
  class: "work-stack work-tight"
}, Hu = /* @__PURE__ */ ge({
  __name: "TimersEditor",
  props: {
    state: {},
    draft: {}
  },
  emits: ["validity"],
  setup(e, { emit: a }) {
    const t = e, l = a;
    function o() {
      return t.state.timers ?? [];
    }
    function d() {
      const i = t.state.timers ?? (t.state.timers = []);
      i.push({ id: ta("timer", i), after: "P1D", then: { emit: "reminder" } });
    }
    function v(i, c) {
      delete i.after, delete i.at_field, c === "after" ? i.after = "P1D" : i.at_field = "";
    }
    function m(i, c, u) {
      u ? i[c] = u : (delete i[c], delete i.table);
    }
    function g(i, c) {
      i.then = c === "emit" ? { emit: "" } : { transition: "" };
    }
    return (i, c) => (n(), f("section", Mu, [
      c[8] || (c[8] = s("h4", null, "Timers", -1)),
      (n(!0), f(X, null, se(o(), (u, I) => (n(), f("article", {
        key: u.id,
        class: "work-settings-card work-stack"
      }, [
        s("div", Fu, [
          s("label", Lu, [
            c[2] || (c[2] = G("Timer ID", -1)),
            b(r(Ie), {
              modelValue: u.id,
              "onUpdate:modelValue": (h) => u.id = h,
              required: "",
              pattern: "[a-z][a-z0-9_]*"
            }, null, 8, ["modelValue", "onUpdate:modelValue"])
          ]),
          s("label", Bu, [
            c[3] || (c[3] = G("Deadline", -1)),
            b(r(ve), {
              "model-value": u.at_field !== void 0 ? "at_field" : "after",
              "onUpdate:modelValue": (h) => v(u, h),
              appendTo: "self",
              optionLabel: "label",
              optionValue: "value",
              optionDisabled: "disabled",
              options: [
                { label: "After duration", value: "after", disabled: !1 },
                { label: "At field", value: "at_field", disabled: !1 }
              ]
            }, null, 8, ["model-value", "onUpdate:modelValue"])
          ]),
          u.after !== void 0 ? (n(), K(Ht, {
            key: 0,
            modelValue: u.after,
            "onUpdate:modelValue": (h) => u.after = h,
            label: "After",
            onValidity: c[0] || (c[0] = (h, y) => l("validity", y, h))
          }, null, 8, ["modelValue", "onUpdate:modelValue"])) : (n(), f("label", zu, [
            c[4] || (c[4] = G("At field", -1)),
            b(r(ve), {
              modelValue: u.at_field,
              "onUpdate:modelValue": (h) => u.at_field = h,
              appendTo: "self",
              optionLabel: "label",
              optionValue: "value",
              optionDisabled: "disabled",
              options: [
                ...(e.draft.fields?.filter((h) => h.form === "time") ?? []).map((h) => ({
                  label: h.code,
                  value: h.code,
                  disabled: !1
                }))
              ]
            }, null, 8, ["modelValue", "onUpdate:modelValue", "options"])
          ])),
          s("label", ju, [
            c[5] || (c[5] = G("Duration by field", -1)),
            b(r(ve), {
              "model-value": u.by ?? "",
              "onUpdate:modelValue": (h) => m(u, "by", h),
              appendTo: "self",
              optionLabel: "label",
              optionValue: "value",
              optionDisabled: "disabled",
              options: [
                { label: "Fixed duration", value: "", disabled: !1 },
                ...(e.draft.fields ?? []).map((h) => ({
                  label: h.code,
                  value: h.code,
                  disabled: !1
                }))
              ]
            }, null, 8, ["model-value", "onUpdate:modelValue", "options"])
          ])
        ]),
        u.by ? (n(), K(Mt, {
          key: 0,
          label: "Duration table",
          hint: "Map field values to ISO durations.",
          "model-value": u.table,
          shape: "object",
          "onUpdate:modelValue": (h) => u.table = h,
          onValidity: (h) => l("validity", "table-" + I, h)
        }, null, 8, ["model-value", "onUpdate:modelValue", "onValidity"])) : A("", !0),
        s("div", qu, [
          b(Ht, {
            modelValue: u.repeat,
            "onUpdate:modelValue": (h) => u.repeat = h,
            label: "Repeat every",
            onValidity: c[1] || (c[1] = (h, y) => l("validity", y, h)),
            disabled: u.interrupting
          }, null, 8, ["modelValue", "onUpdate:modelValue", "disabled"]),
          s("label", Wu, [
            b(r(Rt), {
              modelValue: u.interrupting,
              "onUpdate:modelValue": [(h) => u.interrupting = h, (h) => u.interrupting && delete u.repeat],
              binary: ""
            }, null, 8, ["modelValue", "onUpdate:modelValue"]),
            c[6] || (c[6] = G("Interrupting", -1))
          ]),
          s("label", Gu, [
            c[7] || (c[7] = G("Then", -1)),
            b(r(ve), {
              "model-value": u.then?.transition !== void 0 ? "transition" : "emit",
              "onUpdate:modelValue": (h) => g(u, h),
              appendTo: "self",
              optionLabel: "label",
              optionValue: "value",
              optionDisabled: "disabled",
              options: [
                { label: "Emit event", value: "emit", disabled: !1 },
                { label: "Transition", value: "transition", disabled: !1 }
              ]
            }, null, 8, ["model-value", "onUpdate:modelValue"])
          ]),
          u.then ? (n(), f("label", Ku, [
            G(E(u.then.transition !== void 0 ? "Transition ID" : "Event name"), 1),
            u.then.transition !== void 0 ? (n(), K(r(Ie), {
              key: 0,
              modelValue: u.then.transition,
              "onUpdate:modelValue": (h) => u.then.transition = h
            }, null, 8, ["modelValue", "onUpdate:modelValue"])) : (n(), K(r(Ie), {
              key: 1,
              modelValue: u.then.emit,
              "onUpdate:modelValue": (h) => u.then.emit = h
            }, null, 8, ["modelValue", "onUpdate:modelValue"]))
          ])) : A("", !0)
        ]),
        b(r(Y), {
          severity: "secondary",
          onClick: (h) => o().splice(I, 1),
          "aria-label": "Remove timer",
          text: "",
          size: "small"
        }, {
          default: j(() => [
            b(r(ce), {
              icon: "tabler:trash",
              "aria-hidden": "true"
            })
          ]),
          _: 1
        }, 8, ["onClick"])
      ]))), 128)),
      b(r(Y), {
        label: "Add timer",
        severity: "secondary",
        onClick: d,
        outlined: ""
      }, {
        icon: j(() => [
          b(r(ce), {
            icon: "tabler:plus",
            "aria-hidden": "true"
          })
        ]),
        _: 1
      })
    ]));
  }
}), Ju = ["aria-label"], Yu = { class: "work-stack work-tight" }, Xu = {
  key: 0,
  class: "work-stack work-tight"
}, Zu = /* @__PURE__ */ ge({
  __name: "PrincipalSourceEditor",
  props: {
    modelValue: {},
    draft: {},
    boardId: {},
    label: {}
  },
  emits: ["update:modelValue", "validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = F(() => Array.isArray(t.modelValue) ? "principals" : "field" in t.modelValue ? "field" : "group"), d = F(() => Array.isArray(t.modelValue) ? t.modelValue : "group" in t.modelValue && t.modelValue.group ? [{ kind: "group", id: t.modelValue.group }] : []);
    function v(g) {
      l("update:modelValue", g === "field" ? { field: "" } : g === "group" ? { group: "" } : []);
    }
    function m(g) {
      l("update:modelValue", o.value === "group" ? { group: g.at(-1)?.id ?? "" } : g);
    }
    return Ro(() => l("validity", Array.isArray(t.modelValue) ? t.modelValue.length > 0 : "field" in t.modelValue ? !!t.modelValue.field : !!t.modelValue.group)), wt(() => l("validity", !0)), (g, i) => (n(), f("section", {
      class: "work-stack work-tight",
      "aria-label": e.label
    }, [
      s("label", Yu, [
        G(E(e.label) + " source", 1),
        b(r(ve), {
          "model-value": o.value,
          "aria-label": e.label + " source",
          options: [{ label: "Group", value: "group" }, { label: "People and groups", value: "principals" }, { label: "Principal field", value: "field" }],
          optionLabel: "label",
          optionValue: "value",
          appendTo: "self",
          "onUpdate:modelValue": v
        }, null, 8, ["model-value", "aria-label"])
      ]),
      "field" in e.modelValue ? (n(), f("label", Xu, [
        i[1] || (i[1] = G("Principal field", -1)),
        b(r(ve), {
          "model-value": e.modelValue.field,
          "aria-label": e.label + " field",
          options: e.draft.fields?.filter((c) => c.type === "principal").map((c) => ({ label: c.title || c.code, value: c.code })) ?? [],
          optionLabel: "label",
          optionValue: "value",
          appendTo: "self",
          "onUpdate:modelValue": i[0] || (i[0] = (c) => l("update:modelValue", { field: c }))
        }, null, 8, ["model-value", "aria-label", "options"])
      ])) : (n(), K(Zl, {
        key: 1,
        "board-id": e.boardId,
        label: e.label,
        kinds: o.value === "group" ? "group" : "user,group,service",
        "model-value": d.value,
        "onUpdate:modelValue": m
      }, null, 8, ["board-id", "label", "kinds", "model-value"]))
    ], 8, Ju));
  }
}), Qu = {
  key: 0,
  class: "kx-err",
  role: "alert"
}, _u = {
  class: "work-stack work-tight",
  "aria-label": "Approval sources"
}, ec = { class: "work-stack work-tight" }, tc = {
  key: 0,
  class: "work-stack work-tight"
}, ac = ["kinds", "placeholder", "value"], lc = {
  key: 2,
  class: "work-muted work-small",
  role: "status"
}, oc = {
  key: 3,
  class: "work-chips"
}, ic = {
  key: 4,
  class: "work-error work-small",
  role: "alert"
}, nc = {
  key: 5,
  class: "work-muted work-small"
}, sc = { class: "work-row" }, rc = { class: "work-row work-small" }, dc = /* @__PURE__ */ ge({
  __name: "ApproversEditor",
  props: {
    approvals: {},
    boardId: {}
  },
  emits: ["validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, { principalLabel: o, rememberPrincipal: d, nameError: v } = No(() => t.boardId ?? "", () => {
      const p = t.approvals.from;
      return Array.isArray(p) ? Fi(p) : "group" in p && p.group ? [{ kind: "group", id: p.group }] : [];
    }), m = z(), g = F(() => Array.isArray(t.approvals.from) ? "principals" : "field" in t.approvals.from ? "field" : "group"), i = F(() => {
      const p = t.approvals.from;
      return "group" in p && p.group ? JSON.stringify({ type: "group", principal_id: p.group }) : "{}";
    }), c = [
      { label: "Group members", value: "group" },
      { label: "People and groups", value: "principals" },
      { label: "Principal field", value: "field" }
    ], u = F(() => Array.isArray(t.approvals.from) ? t.approvals.from.some((p) => p.kind === "group") || t.approvals.from.length >= t.approvals.min : "field" in t.approvals.from ? !!t.approvals.from.field : !!t.approvals.from.group);
    Ro(() => l("validity", Number.isSafeInteger(t.approvals.min) && t.approvals.min > 0 && u.value)), wt(() => l("validity", !0)), Sa(async () => {
      m.value = await Pt("wc-principal-picker");
    });
    function I(p) {
      t.approvals.from = p === "group" ? { group: "" } : p === "field" ? { field: "" } : [];
    }
    function h(p) {
      const k = p.detail, T = k?.principal_id ?? k?.id;
      if (g.value === "group") {
        t.approvals.from = { group: T ?? "" };
        return;
      }
      if (!T || !Array.isArray(t.approvals.from)) return;
      const V = { kind: k.type ?? k.kind ?? "user", id: T };
      k.label && d(V, k.label), t.approvals.from.some((O) => O.id === T && O.kind === V.kind) || t.approvals.from.push(V);
    }
    function y(p) {
      Array.isArray(t.approvals.from) && t.approvals.from.splice(p, 1);
    }
    return (p, k) => (n(), f(X, null, [
      r(v) ? (n(), f("p", Qu, E(r(v)), 1)) : A("", !0),
      s("section", _u, [
        s("label", ec, [
          k[4] || (k[4] = G("Approval source ", -1)),
          b(r(ve), {
            "model-value": g.value,
            "aria-label": "Approval source",
            "onUpdate:modelValue": k[0] || (k[0] = (T) => I(T)),
            appendTo: "self",
            optionLabel: "label",
            optionValue: "value",
            options: c
          }, null, 8, ["model-value"])
        ]),
        "field" in e.approvals.from ? (n(), f("label", tc, [
          k[5] || (k[5] = G("Principal field", -1)),
          b(r(Ie), {
            modelValue: e.approvals.from.field,
            "onUpdate:modelValue": k[1] || (k[1] = (T) => e.approvals.from.field = T),
            "aria-label": "Principal field"
          }, null, 8, ["modelValue"])
        ])) : m.value ? (n(), f("wc-principal-picker", {
          key: g.value,
          kinds: g.value === "group" ? "group" : "user,group",
          placeholder: g.value === "group" ? "Select a group…" : "Select a person or group…",
          value: i.value,
          onConfigChanged: h
        }, null, 40, ac)) : (n(), f("p", lc, E(m.value === !1 ? "The principal picker is unavailable." : "Loading approver picker…"), 1)),
        Array.isArray(e.approvals.from) ? (n(), f("div", oc, [
          (n(!0), f(X, null, se(e.approvals.from, (T, V) => (n(), K(r(Xe), {
            key: T.kind + ":" + T.id,
            class: "kx-tag-sm",
            severity: "secondary"
          }, {
            default: j(() => [
              G(E(r(o)(T)), 1),
              b(r(Y), {
                "aria-label": "Remove approver " + (V + 1),
                text: "",
                severity: "secondary",
                size: "small",
                onClick: (O) => y(V)
              }, {
                default: j(() => [
                  b(r(ce), {
                    icon: "tabler:x",
                    "aria-hidden": "true"
                  })
                ]),
                _: 1
              }, 8, ["aria-label", "onClick"])
            ]),
            _: 2
          }, 1024))), 128))
        ])) : A("", !0),
        Array.isArray(e.approvals.from) && !u.value ? (n(), f("p", ic, "Select at least " + E(e.approvals.min) + " distinct principals, or lower the minimum.", 1)) : "group" in e.approvals.from && !e.approvals.from.group ? (n(), f("p", nc, "Choose the group that can approve this state.")) : A("", !0),
        s("label", sc, [
          k[6] || (k[6] = s("span", { class: "work-spacer" }, "Approvals needed", -1)),
          b(r(Ct), {
            modelValue: e.approvals.min,
            "onUpdate:modelValue": k[2] || (k[2] = (T) => e.approvals.min = T),
            min: 1,
            required: "",
            useGrouping: !1
          }, null, 8, ["modelValue"])
        ]),
        s("label", rc, [
          k[7] || (k[7] = s("span", { class: "work-spacer" }, "The person who moves the item here cannot approve this visit", -1)),
          b(r(lt), {
            modelValue: e.approvals.prevent_self,
            "onUpdate:modelValue": k[3] || (k[3] = (T) => e.approvals.prevent_self = T),
            "aria-label": "The person who moves the item here cannot approve this visit"
          }, null, 8, ["modelValue"])
        ])
      ])
    ], 64));
  }
}), uc = {
  class: "work-state-settings work-stack",
  "aria-label": "State settings"
}, cc = { class: "work-process-kind" }, vc = { class: "work-stack" }, fc = { class: "work-row" }, mc = { class: "work-row" }, pc = { class: "work-row" }, gc = { class: "work-stack work-tight" }, hc = { class: "work-row" }, bc = { class: "work-stack work-tight" }, yc = { class: "work-row" }, kc = { class: "work-row" }, wc = { class: "work-stack work-tight" }, $c = { class: "work-stack" }, Vc = { class: "work-row" }, xc = { class: "work-row" }, Cc = { class: "work-stack work-tight" }, Sc = { class: "work-stack work-tight" }, Tc = {
  key: 0,
  class: "work-row"
}, Ic = { class: "work-stack" }, Dc = { class: "work-stack work-tight" }, Uc = { class: "work-row" }, Ac = /* @__PURE__ */ ge({
  __name: "StateSettings",
  props: {
    state: {},
    process: {},
    draft: {},
    boardId: {}
  },
  emits: ["validity", "kind"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = F(() => (t.process.transitions ?? []).filter((g) => g.from === "any" || g.from.includes(t.state.id))), d = [{ value: "human", icon: "user" }, { value: "gate", icon: "shield-check" }, { value: "automated", icon: "bolt" }, { value: "parallel", icon: "arrows-split" }];
    function v(g) {
      const i = t.state;
      i.kind = g, delete i.run, delete i.release_when, delete i.regions, delete i.join, delete i.due, (g === "automated" || g === "gate") && delete i.awaiting, g === "automated" && (i.run = { stage: i.id, retry: { max: 1, backoff: "PT1M" } }), g === "gate" && (i.release_when = { approvals: { min: 1, from: { group: "" }, prevent_self: !0 } }), g === "parallel" && (i.regions = [{ id: "region_1", initial: t.process.states.find((c) => c.id !== i.id)?.id ?? "" }], i.join = "all"), l("kind", g);
    }
    function m(g) {
      t.state.run && (g ? t.state.run.on_fail = g : delete t.state.run.on_fail);
    }
    return (g, i) => (n(), f("section", uc, [
      i[57] || (i[57] = s("h4", { class: "work-process-group" }, "Who moves the item on", -1)),
      b(r(Jl), {
        class: "work-process-kinds",
        "model-value": e.state.kind ?? "human",
        options: d.map((c) => ({
          ...c,
          label: r(Ha)(c.value)
        })),
        optionLabel: "label",
        optionValue: "value",
        optionDisabled: "disabled",
        "allow-empty": !1,
        "aria-label": "Who moves the item on",
        "onUpdate:modelValue": v
      }, {
        option: j(({ option: c }) => [
          s("span", cc, [
            b(r(ce), {
              icon: "tabler:" + c.icon
            }, null, 8, ["icon"]),
            s("span", null, E(c.label), 1)
          ])
        ]),
        _: 1
      }, 8, ["model-value", "options"]),
      e.state.kind === "gate" && e.state.release_when ? (n(), f(X, { key: 0 }, [
        i[35] || (i[35] = s("h4", { class: "work-process-group" }, "Approval", -1)),
        e.state.release_when.approvals ? (n(), K(dc, {
          key: 0,
          "board-id": e.boardId,
          approvals: e.state.release_when.approvals,
          onValidity: i[0] || (i[0] = (c) => l("validity", "approvers", c))
        }, null, 8, ["board-id", "approvals"])) : A("", !0),
        b(Me, {
          class: "work-process-options",
          label: "Release options"
        }, {
          default: j(() => [
            s("div", vc, [
              s("label", fc, [
                i[34] || (i[34] = s("span", { class: "work-spacer" }, "Require approvals", -1)),
                b(r(lt), {
                  "model-value": !!e.state.release_when.approvals,
                  "aria-label": "Require approvals",
                  "onUpdate:modelValue": i[1] || (i[1] = (c) => e.state.release_when.approvals = c ? { min: 1, from: { group: "" }, prevent_self: !0 } : void 0)
                }, null, 8, ["model-value"])
              ]),
              b(Ht, {
                modelValue: e.state.release_when.wait,
                "onUpdate:modelValue": i[2] || (i[2] = (c) => e.state.release_when.wait = c),
                label: "Wait before release",
                onValidity: i[3] || (i[3] = (c, u) => l("validity", u, c))
              }, null, 8, ["modelValue"]),
              b(Xl, {
                label: "Release when",
                draft: e.draft,
                "board-id": e.boardId,
                modelValue: e.state.release_when.when,
                "onUpdate:modelValue": i[4] || (i[4] = (c) => e.state.release_when.when = c),
                onValidity: i[5] || (i[5] = (c) => l("validity", "release", c))
              }, null, 8, ["draft", "board-id", "modelValue"])
            ])
          ]),
          _: 1
        })
      ], 64)) : A("", !0),
      i[58] || (i[58] = s("h4", { class: "work-process-group" }, "Limit", -1)),
      s("label", mc, [
        i[36] || (i[36] = s("span", { class: "work-spacer" }, "Items allowed here", -1)),
        b(So, {
          draft: e.draft,
          state: e.state.id,
          label: "Items allowed here"
        }, null, 8, ["draft", "state"])
      ]),
      s("label", pc, [
        i[37] || (i[37] = s("span", { class: "work-spacer" }, [
          G("Refuse moves over the limit"),
          s("small", { class: "work-muted work-block" }, "Off only warns")
        ], -1)),
        b(So, {
          draft: e.draft,
          state: e.state.id,
          label: "Refuse moves over the limit",
          hard: ""
        }, null, 8, ["draft", "state"])
      ]),
      i[59] || (i[59] = s("h4", { class: "work-process-group" }, "Required on entry", -1)),
      b(pt, {
        label: "Required fields",
        options: e.draft.fields?.map((c) => ({ value: c.code, label: c.title || c.code })) ?? [],
        modelValue: e.state.require,
        "onUpdate:modelValue": i[6] || (i[6] = (c) => e.state.require = c)
      }, null, 8, ["options", "modelValue"]),
      !e.state.kind || e.state.kind === "human" ? (n(), K(Ht, {
        key: 1,
        modelValue: e.state.due,
        "onUpdate:modelValue": i[7] || (i[7] = (c) => e.state.due = c),
        label: "Time allowed in this state",
        onValidity: i[8] || (i[8] = (c, u) => l("validity", u, c))
      }, null, 8, ["modelValue"])) : A("", !0),
      e.state.kind === "automated" && e.state.run ? (n(), f(X, { key: 2 }, [
        i[46] || (i[46] = s("h4", { class: "work-process-group" }, "Automation", -1)),
        s("label", gc, [
          i[38] || (i[38] = G("Run label", -1)),
          b(r(Ie), {
            modelValue: e.state.run.stage,
            "onUpdate:modelValue": i[9] || (i[9] = (c) => e.state.run.stage = c),
            "aria-label": "Run label",
            required: ""
          }, null, 8, ["modelValue"])
        ]),
        b(Ou, {
          modelValue: e.state.run.flow_ref,
          "onUpdate:modelValue": i[10] || (i[10] = (c) => e.state.run.flow_ref = c),
          onValidity: i[11] || (i[11] = (c) => l("validity", "flow", c))
        }, null, 8, ["modelValue"]),
        b(Ht, {
          modelValue: e.state.run.timeout,
          "onUpdate:modelValue": i[12] || (i[12] = (c) => e.state.run.timeout = c),
          label: "Attempt timeout",
          onValidity: i[13] || (i[13] = (c, u) => l("validity", u, c))
        }, null, 8, ["modelValue"]),
        i[47] || (i[47] = s("small", { class: "work-muted" }, "Blank uses the board timeout, or one hour.", -1)),
        s("label", hc, [
          i[39] || (i[39] = s("span", { class: "work-spacer" }, "Maximum visits", -1)),
          b(r(Ct), {
            "model-value": e.state.run.max_visits ?? null,
            "aria-label": "Maximum visits",
            min: 1,
            useGrouping: !1,
            placeholder: "Board default",
            "onUpdate:modelValue": i[14] || (i[14] = (c) => e.state.run.max_visits = c ?? void 0)
          }, null, 8, ["model-value"])
        ]),
        s("label", bc, [
          i[40] || (i[40] = G("When visits are exhausted", -1)),
          b(r(ve), {
            "model-value": e.state.run.on_exhausted,
            "aria-label": "When visits are exhausted",
            appendTo: "self",
            optionLabel: "label",
            optionValue: "value",
            showClear: "",
            options: (e.process.transitions ?? []).filter((c) => !c.auto).map((c) => ({ label: r(Ge)(c), value: c.id })),
            "onUpdate:modelValue": i[15] || (i[15] = (c) => e.state.run.on_exhausted = c || void 0)
          }, null, 8, ["model-value", "options"])
        ]),
        i[48] || (i[48] = s("small", { class: "work-muted" }, "Blank records a failed run and stops automation. A route must leave every incoming state or be global.", -1)),
        s("label", yc, [
          i[41] || (i[41] = s("span", { class: "work-spacer" }, "Retry if it fails", -1)),
          b(r(lt), {
            "model-value": !!e.state.run.retry,
            "aria-label": "Retry if it fails",
            "onUpdate:modelValue": i[16] || (i[16] = (c) => e.state.run.retry = c ? { max: 1, backoff: "PT1M" } : void 0)
          }, null, 8, ["model-value"])
        ]),
        e.state.run.retry ? (n(), f(X, { key: 0 }, [
          s("label", kc, [
            i[42] || (i[42] = s("span", { class: "work-spacer" }, "Maximum attempts", -1)),
            b(r(Ct), {
              modelValue: e.state.run.retry.max,
              "onUpdate:modelValue": i[17] || (i[17] = (c) => e.state.run.retry.max = c),
              min: 1,
              useGrouping: !1
            }, null, 8, ["modelValue"])
          ]),
          b(Ht, {
            modelValue: e.state.run.retry.backoff,
            "onUpdate:modelValue": i[18] || (i[18] = (c) => e.state.run.retry.backoff = c),
            label: "Wait between attempts",
            onValidity: i[19] || (i[19] = (c, u) => l("validity", u, c))
          }, null, 8, ["modelValue"])
        ], 64)) : A("", !0),
        (n(), f(X, null, se([{ key: "on_pass", label: "On success" }, { key: "on_cancel", label: "On cancellation" }], (c) => s("label", {
          key: c.key,
          class: "work-stack work-tight"
        }, [
          G(E(c.label), 1),
          b(r(ve), {
            "model-value": e.state.run[c.key],
            "aria-label": c.label,
            appendTo: "self",
            optionLabel: "label",
            optionValue: "value",
            showClear: "",
            options: o.value.map((u) => ({ label: r(Ge)(u), value: u.id })),
            "onUpdate:modelValue": (u) => e.state.run[c.key] = u || void 0
          }, null, 8, ["model-value", "aria-label", "options", "onUpdate:modelValue"])
        ])), 64)),
        s("label", wc, [
          i[43] || (i[43] = G("If it fails, go to", -1)),
          b(r(ve), {
            "aria-label": "If it fails, go to",
            "model-value": e.state.run.on_fail,
            "onUpdate:modelValue": m,
            appendTo: "self",
            optionLabel: "label",
            optionValue: "value",
            showClear: "",
            options: o.value.map((c) => ({
              label: r(Ge)(c) + " → " + r(fe)(e.process.states.find((u) => u.id === c.to)),
              value: c.id
            }))
          }, null, 8, ["model-value", "options"])
        ]),
        b(Me, {
          class: "work-disclosure",
          label: "Board automation defaults"
        }, {
          default: j(() => [
            s("div", $c, [
              i[45] || (i[45] = s("p", { class: "work-muted" }, "These values apply to automated states without their own limit.", -1)),
              b(Ht, {
                "model-value": e.draft.policy?.stage_timeout,
                label: "Default attempt timeout",
                "onUpdate:modelValue": i[20] || (i[20] = (c) => (e.draft.policy ??= {}).stage_timeout = c),
                onValidity: i[21] || (i[21] = (c, u) => l("validity", u, c))
              }, null, 8, ["model-value"]),
              s("label", Vc, [
                i[44] || (i[44] = s("span", { class: "work-spacer" }, "Default maximum visits", -1)),
                b(r(Ct), {
                  "model-value": e.draft.policy?.stage_max_visits ?? null,
                  "aria-label": "Default maximum visits",
                  min: 1,
                  useGrouping: !1,
                  placeholder: "5",
                  "onUpdate:modelValue": i[22] || (i[22] = (c) => (e.draft.policy ??= {}).stage_max_visits = c ?? void 0)
                }, null, 8, ["model-value"])
              ])
            ])
          ]),
          _: 1
        })
      ], 64)) : A("", !0),
      e.state.kind === "parallel" && e.state.regions ? (n(), f(X, { key: 3 }, [
        i[53] || (i[53] = s("h4", { class: "work-process-group" }, "Lanes", -1)),
        (n(!0), f(X, null, se(e.state.regions, (c, u) => (n(), f("div", {
          key: u,
          class: "work-process-value work-stack work-tight"
        }, [
          s("div", xc, [
            s("span", null, "Lane " + E(u + 1), 1),
            i[49] || (i[49] = s("span", { class: "work-spacer" }, null, -1)),
            b(r(Y), {
              severity: "danger",
              text: "",
              size: "small",
              "aria-label": "Remove lane",
              onClick: (I) => e.state.regions.splice(u, 1)
            }, {
              default: j(() => [
                b(r(ce), { icon: "tabler:trash" })
              ]),
              _: 1
            }, 8, ["onClick"])
          ]),
          s("label", Cc, [
            i[50] || (i[50] = G("Starts at", -1)),
            b(r(ve), {
              "aria-label": "Lane starts at",
              modelValue: c.initial,
              "onUpdate:modelValue": (I) => c.initial = I,
              appendTo: "self",
              optionLabel: "label",
              optionValue: "value",
              options: e.process.states.filter((I) => I.id !== e.state.id).map((I) => ({ label: r(fe)(I), value: I.id }))
            }, null, 8, ["modelValue", "onUpdate:modelValue", "options"])
          ])
        ]))), 128)),
        b(r(Y), {
          label: "Add lane",
          severity: "secondary",
          outlined: "",
          size: "small",
          onClick: i[23] || (i[23] = (c) => e.state.regions.push({
            id: r(ta)("region", e.state.regions),
            initial: e.process.states.find((u) => u.id !== e.state.id)?.id ?? ""
          }))
        }, {
          icon: j(() => [
            b(r(ce), { icon: "tabler:plus" })
          ]),
          _: 1
        }),
        s("label", Sc, [
          i[51] || (i[51] = G("Finish rule", -1)),
          b(r(ve), {
            "model-value": typeof e.state.join == "number" ? "count" : e.state.join ?? "all",
            appendTo: "self",
            options: [
              { label: "All must pass", value: "all" },
              { label: "Any may pass", value: "any" },
              { label: "A number must pass", value: "count" }
            ],
            optionLabel: "label",
            optionValue: "value",
            "onUpdate:modelValue": i[24] || (i[24] = (c) => e.state.join = c === "count" ? 1 : c)
          }, null, 8, ["model-value"])
        ]),
        typeof e.state.join == "number" ? (n(), f("label", Tc, [
          i[52] || (i[52] = s("span", { class: "work-spacer" }, "Lanes needed", -1)),
          b(r(Ct), {
            modelValue: e.state.join,
            "onUpdate:modelValue": i[25] || (i[25] = (c) => e.state.join = c),
            min: 1,
            max: e.state.regions.length,
            useGrouping: !1
          }, null, 8, ["modelValue", "max"])
        ])) : A("", !0)
      ], 64)) : A("", !0),
      b(Me, {
        class: "work-disclosure",
        label: "Advanced state settings"
      }, {
        default: j(() => [
          s("div", Ic, [
            i[56] || (i[56] = s("h4", { class: "work-process-group" }, "Assignment and conditions", -1)),
            s("label", Dc, [
              i[54] || (i[54] = G("Stage label", -1)),
              b(r(Ie), {
                "model-value": e.state.stage,
                "aria-label": "Stage label",
                "onUpdate:modelValue": i[26] || (i[26] = (c) => e.state.stage = c || void 0)
              }, null, 8, ["model-value"])
            ]),
            !e.state.kind || e.state.kind === "human" || e.state.kind === "parallel" ? (n(), f(X, { key: 0 }, [
              s("label", Uc, [
                b(r(lt), {
                  "model-value": !!e.state.awaiting,
                  "aria-label": "Awaiting people",
                  "onUpdate:modelValue": i[27] || (i[27] = (c) => e.state.awaiting = c ? { group: "" } : void 0)
                }, null, 8, ["model-value"]),
                i[55] || (i[55] = G("Awaiting people", -1))
              ]),
              e.state.awaiting ? (n(), K(Zu, {
                key: 0,
                modelValue: e.state.awaiting,
                "onUpdate:modelValue": i[28] || (i[28] = (c) => e.state.awaiting = c),
                draft: e.draft,
                "board-id": e.boardId,
                label: "Awaiting",
                onValidity: i[29] || (i[29] = (c) => l("validity", "awaiting", c))
              }, null, 8, ["modelValue", "draft", "board-id"])) : A("", !0)
            ], 64)) : A("", !0),
            b(Zl, {
              "board-id": e.boardId,
              modelValue: e.state.assign,
              "onUpdate:modelValue": i[30] || (i[30] = (c) => e.state.assign = c),
              label: "Assign to"
            }, null, 8, ["board-id", "modelValue"]),
            b(Mt, {
              label: "State checks",
              example: ["installed-check"],
              "model-value": e.state.invariants,
              shape: "array",
              "onUpdate:modelValue": i[31] || (i[31] = (c) => e.state.invariants = c),
              onValidity: i[32] || (i[32] = (c) => l("validity", "invariants", c))
            }, null, 8, ["model-value"]),
            b(Hu, {
              state: e.state,
              draft: e.draft,
              onValidity: i[33] || (i[33] = (c, u) => l("validity", "timer-" + c, u))
            }, null, 8, ["state", "draft"])
          ])
        ]),
        _: 1
      })
    ]));
  }
}), Ec = { class: "work-stack work-transition-settings" }, Oc = { class: "work-stack work-tight" }, Rc = { class: "work-row" }, Pc = { key: 0 }, Nc = { class: "work-stack" }, Mc = { class: "work-row" }, Fc = { class: "work-row" }, Lc = { class: "work-stack work-tight" }, Bc = { class: "work-row" }, zc = { class: "work-stack work-tight" }, jc = { class: "work-stack work-tight" }, qc = /* @__PURE__ */ ge({
  __name: "TransitionSettings",
  props: {
    transition: {},
    process: {},
    draft: {},
    boardId: {},
    guards: {}
  },
  emits: ["validity"],
  setup(e, { emit: a }) {
    const t = e, l = a;
    function o() {
      (t.transition.set ??= []).push({ field: t.draft.fields?.[0]?.code ?? "", value: "" });
    }
    function d(i, c) {
      const u = t.transition.set?.[i];
      !u || !t.transition.set || (t.transition.set[i] = { field: u.field, ...c === "clear" ? { clear: !0 } : c === "copy" ? { copy: "" } : { value: "" } });
    }
    function v(i) {
      return !i || typeof i != "object" || !("field" in i) || typeof i.field != "string" ? !1 : "clear" in i ? i.clear === !0 && !("copy" in i) && !("value" in i) : "copy" in i ? typeof i.copy == "string" && !("value" in i) : "value" in i;
    }
    function m(i) {
      if (i !== void 0 && (!Array.isArray(i) || !i.every(v)))
        return "Each effect needs a field and exactly one of value, clear (true), or copy (a source field).";
      t.transition.set = i;
    }
    function g(i) {
      if (i !== void 0 && (!Array.isArray(i) || !i.every((c) => typeof c == "string")))
        return "Enter guard IDs as strings.";
      t.transition.guards = i;
    }
    return (i, c) => (n(), f("div", Ec, [
      s("label", Oc, [
        c[13] || (c[13] = G("To state", -1)),
        b(r(ve), {
          modelValue: e.transition.to,
          "onUpdate:modelValue": c[0] || (c[0] = (u) => e.transition.to = u),
          "aria-label": "To state",
          appendTo: "self",
          optionLabel: "label",
          optionValue: "value",
          options: e.process.states.map((u) => ({ label: r(fe)(u), value: u.id }))
        }, null, 8, ["modelValue", "options"])
      ]),
      s("label", Rc, [
        c[14] || (c[14] = s("span", { class: "work-spacer" }, "Works from any state", -1)),
        b(r(lt), {
          "model-value": e.transition.from === "any",
          "aria-label": "Works from any state",
          "onUpdate:modelValue": c[1] || (c[1] = (u) => e.transition.from = u ? "any" : [])
        }, null, 8, ["model-value"])
      ]),
      e.transition.from !== "any" ? (n(), K(pt, {
        key: 0,
        label: "From states",
        options: e.process.states.map((u) => ({ value: u.id, label: r(fe)(u) })),
        modelValue: e.transition.from,
        "onUpdate:modelValue": c[2] || (c[2] = (u) => e.transition.from = u)
      }, null, 8, ["options", "modelValue"])) : A("", !0),
      c[22] || (c[22] = s("h4", { class: "work-process-group" }, "Must be filled", -1)),
      b(pt, {
        label: "Required fields",
        options: e.draft.fields?.map((u) => ({ value: u.code, label: u.title || u.code })) ?? [],
        modelValue: e.transition.require,
        "onUpdate:modelValue": c[3] || (c[3] = (u) => e.transition.require = u)
      }, null, 8, ["options", "modelValue"]),
      c[23] || (c[23] = s("h4", { class: "work-process-group" }, "Only when", -1)),
      b(Xl, {
        label: "Allow this transition when",
        draft: e.draft,
        "board-id": e.boardId,
        "model-value": e.transition.when,
        "onUpdate:modelValue": c[4] || (c[4] = (u) => e.transition.when = u),
        onValidity: c[5] || (c[5] = (u) => l("validity", "when", u))
      }, null, 8, ["draft", "board-id", "model-value"]),
      e.guards?.length || e.transition.guards?.length ? (n(), K(pt, {
        key: 1,
        label: "Installed checks",
        options: [...(e.guards ?? []).map((u) => ({ value: u.id, label: u.title })), ...(e.transition.guards ?? []).filter((u) => !e.guards?.some((I) => I.id === u)).map((u) => ({ value: u, label: e.guards ? "Unavailable check" : "Configured check" }))],
        modelValue: e.transition.guards,
        "onUpdate:modelValue": c[6] || (c[6] = (u) => e.transition.guards = u)
      }, null, 8, ["options", "modelValue"])) : A("", !0),
      (n(!0), f(X, null, se(e.guards?.filter((u) => e.transition.guards?.includes(u.id)) ?? [], (u) => (n(), f("p", {
        key: u.id,
        class: "work-muted work-small"
      }, [
        G(E(u.description || u.title + " can stop this transition.") + " ", 1),
        u.reads?.length ? (n(), f("span", Pc, " Checks " + E(u.reads.map((I) => e.draft.fields?.find((h) => h.code === I)?.title || "a configured field").join(", ")) + ".", 1)) : A("", !0)
      ]))), 128)),
      b(Me, {
        class: "work-disclosure",
        label: "Advanced transition settings"
      }, {
        default: j(() => [
          s("div", Nc, [
            s("label", Mc, [
              c[15] || (c[15] = s("span", { class: "work-spacer" }, "Happens automatically", -1)),
              b(r(lt), {
                "model-value": e.transition.auto,
                "onUpdate:modelValue": c[7] || (c[7] = (u) => {
                  e.transition.auto = u, u || delete e.transition.default;
                }),
                "aria-label": "Automatic transition"
              }, null, 8, ["model-value"])
            ]),
            s("label", Fc, [
              c[16] || (c[16] = s("span", { class: "work-spacer" }, "Default automatic transition", -1)),
              b(r(lt), {
                modelValue: e.transition.default,
                "onUpdate:modelValue": c[8] || (c[8] = (u) => e.transition.default = u),
                disabled: !e.transition.auto,
                "aria-label": "Default transition"
              }, null, 8, ["modelValue", "disabled"])
            ]),
            c[21] || (c[21] = s("h4", { class: "work-process-group" }, "Also sets", -1)),
            (n(!0), f(X, null, se(e.transition.set ?? [], (u, I) => (n(), f("div", {
              key: I,
              class: "work-process-value work-stack work-tight"
            }, [
              s("label", Lc, [
                c[17] || (c[17] = G("Field", -1)),
                b(r(ve), {
                  modelValue: u.field,
                  "onUpdate:modelValue": (h) => u.field = h,
                  appendTo: "self",
                  optionLabel: "label",
                  optionValue: "value",
                  options: e.draft.fields?.map((h) => ({ value: h.code, label: h.title || h.code })) ?? []
                }, null, 8, ["modelValue", "onUpdate:modelValue", "options"])
              ]),
              s("div", Bc, [
                b(r(ve), {
                  "model-value": u.clear ? "clear" : u.copy !== void 0 ? "copy" : "value",
                  "aria-label": "Value action",
                  appendTo: "self",
                  options: [
                    { label: "Set value", value: "value" },
                    { label: "Clear value", value: "clear" },
                    { label: "Copy field", value: "copy" }
                  ],
                  optionLabel: "label",
                  optionValue: "value",
                  "onUpdate:modelValue": (h) => d(I, h)
                }, null, 8, ["model-value", "onUpdate:modelValue"]),
                b(r(Y), {
                  text: "",
                  severity: "danger",
                  "aria-label": "Remove value " + (I + 1),
                  onClick: (h) => e.transition.set?.splice(I, 1)
                }, {
                  default: j(() => [
                    b(r(ce), { icon: "tabler:trash" })
                  ]),
                  _: 1
                }, 8, ["aria-label", "onClick"])
              ]),
              u.copy !== void 0 ? (n(), K(r(ve), {
                key: 0,
                modelValue: u.copy,
                "onUpdate:modelValue": (h) => u.copy = h,
                "aria-label": "Copy from field",
                appendTo: "self",
                optionLabel: "label",
                optionValue: "value",
                options: e.draft.fields?.map((h) => ({ value: h.code, label: h.title || h.code })) ?? []
              }, null, 8, ["modelValue", "onUpdate:modelValue", "options"])) : u.clear ? A("", !0) : (n(!0), f(X, { key: 1 }, se(e.draft.fields?.filter((h) => h.code === u.field) ?? [], (h) => (n(), K(Go, {
                key: h.code,
                "board-id": e.boardId ?? "",
                field: h,
                modelValue: u.value,
                "onUpdate:modelValue": (y) => u.value = y,
                onValidity: (y) => l("validity", "effect-" + I, y)
              }, null, 8, ["board-id", "field", "modelValue", "onUpdate:modelValue", "onValidity"]))), 128))
            ]))), 128)),
            b(r(Y), {
              label: "Add value",
              severity: "secondary",
              outlined: "",
              size: "small",
              onClick: o
            }, {
              icon: j(() => [
                b(r(ce), { icon: "tabler:plus" })
              ]),
              _: 1
            }),
            s("label", zc, [
              c[18] || (c[18] = G("Offer to people", -1)),
              b(r(ve), {
                "model-value": e.transition.people,
                "aria-label": "Offer to people",
                appendTo: "self",
                optionLabel: "label",
                optionValue: "value",
                options: [{ label: "Work default", value: void 0 }, { label: "Offer explicitly", value: !0 }, { label: "Process engine only", value: !1 }],
                "onUpdate:modelValue": c[9] || (c[9] = (u) => e.transition.people = u)
              }, null, 8, ["model-value"]),
              c[19] || (c[19] = s("span", { class: "work-muted work-small" }, "Work default can hide a stage route from the list while still allowing it by name. Process engine only reserves the route for the engine and board administrators using force.", -1))
            ]),
            s("label", jc, [
              c[20] || (c[20] = G("Evaluation order", -1)),
              b(r(Ct), {
                "model-value": e.transition.order ?? null,
                "aria-label": "Transition order",
                min: 0,
                useGrouping: !1,
                "onUpdate:modelValue": c[10] || (c[10] = (u) => e.transition.order = u ?? void 0)
              }, null, 8, ["model-value"])
            ]),
            b(Mt, {
              label: "Set values",
              "model-value": e.transition.set,
              shape: "array",
              commit: m,
              onValidity: c[11] || (c[11] = (u) => l("validity", "set", u))
            }, null, 8, ["model-value"]),
            b(Mt, {
              label: "Guards",
              "model-value": e.transition.guards,
              shape: "array",
              commit: g,
              onValidity: c[12] || (c[12] = (u) => l("validity", "guards", u))
            }, null, 8, ["model-value"])
          ])
        ]),
        _: 1
      })
    ]));
  }
}), Wc = ["aria-label", "aria-keyshortcuts", "onKeydown"], Gc = { class: "work-row" }, Kc = {
  key: 0,
  class: "work-stack work-tight"
}, Hc = { class: "work-process-meaning" }, Jc = {
  key: 1,
  class: "work-muted"
}, Yc = { class: "work-stack work-tight" }, Xc = { class: "work-next-transition work-stack work-tight" }, Zc = { class: "work-row work-wrap" }, Qc = { class: "work-process-inspector-foot" }, _c = { class: "work-row work-transition-actions" }, ev = { class: "work-process-meaning" }, tv = {
  key: 0,
  class: "kx-err",
  role: "alert"
}, av = { class: "work-stack work-tight" }, lv = /* @__PURE__ */ ge({
  __name: "ProcessInspector",
  props: {
    process: {},
    draft: {},
    boardId: {},
    guards: {},
    error: {},
    selectedState: {},
    selectedTransition: {},
    insertedRoute: {},
    processCounts: {}
  },
  emits: ["close", "focus-editor", "validity", "kind", "connect", "remove-state", "remove-transition"],
  setup(e, { expose: a, emit: t }) {
    const l = e, o = t, d = z(), v = z(!1), m = z(!1), g = z("");
    let i;
    function c() {
      i = void 0, v.value = !1, m.value = !1, g.value = "";
    }
    async function u(k) {
      c(), i = k, await mt(), d.value && (d.value.scrollTop = 0, d.value.focus({ preventScroll: !0 }), (d.value.closest(".work-settings-shell")?.clientWidth ?? 1 / 0) <= 700 && d.value.scrollIntoView?.({ block: "nearest" }));
    }
    async function I() {
      const k = i;
      o("close"), await mt(), k?.isConnected ? k.focus() : o("focus-editor");
    }
    async function h() {
      v.value = !0, await mt(), d.value?.querySelector('[aria-label="State name"]')?.focus();
    }
    async function y(k) {
      g.value = "", m.value = k, await mt();
      const T = k ? '[role="combobox"]' : "button";
      d.value?.querySelector(".work-next-transition " + T)?.focus();
    }
    function p(k) {
      !l.selectedTransition || k.defaultPrevented || k.repeat || (k.preventDefault(), o("remove-transition", l.selectedTransition));
    }
    return a({ open: u, close: I, reset: c, editName: h, removeByShortcut: p }), (k, T) => (n(), K(Gl, { name: "work-panel" }, {
      default: j(() => [
        e.selectedState || e.selectedTransition ? (n(), f("aside", {
          key: 0,
          ref_key: "panel",
          ref: d,
          class: "work-process-sideform",
          tabindex: "-1",
          "aria-label": e.selectedState ? "State inspector" : "Transition inspector",
          "aria-keyshortcuts": e.selectedTransition ? "Delete Backspace" : void 0,
          onKeydown: [
            je(Pe(p, ["self"]), ["delete"]),
            je(Pe(p, ["self"]), ["backspace"])
          ]
        }, [
          (n(!0), f(X, null, se(e.selectedState ? [e.selectedState] : [], (V) => (n(), f(X, {
            key: V.id
          }, [
            s("header", Gc, [
              v.value ? (n(), K(r(Ie), {
                key: 1,
                modelValue: V.name,
                "onUpdate:modelValue": (O) => V.name = O,
                class: "work-process-name",
                "aria-label": "State name",
                onBlur: T[0] || (T[0] = (O) => v.value = !1)
              }, null, 8, ["modelValue", "onUpdate:modelValue"])) : (n(), K(Yl, {
                key: 0,
                class: "work-process-state-title",
                "aria-label": "Rename state",
                onActivate: h
              }, {
                default: j(() => [
                  s("span", null, E(r(fe)(V)), 1)
                ]),
                _: 2
              }, 1024)),
              b(r(Y), {
                severity: "secondary",
                text: "",
                size: "small",
                "aria-label": "Close state editor",
                onClick: I
              }, {
                default: j(() => [
                  b(r(ce), { icon: "tabler:x" })
                ]),
                _: 1
              })
            ]),
            e.insertedRoute ? (n(), f("div", Kc, [
              T[4] || (T[4] = s("p", { class: "work-field-label" }, "New route", -1)),
              s("p", null, E(e.insertedRoute), 1)
            ])) : A("", !0),
            s("p", Hc, E(r(Li)(V, e.draft)), 1),
            e.processCounts ? (n(), f("p", Jc, E(e.processCounts[V.id] ?? 0) + " " + E(e.processCounts[V.id] === 1 ? "item" : "items") + " currently here", 1)) : A("", !0),
            b(Ac, {
              state: V,
              process: e.process,
              draft: e.draft,
              "board-id": e.boardId,
              onKind: (O) => o("kind", V, O),
              onValidity: (O, R) => o("validity", O.includes("duration:") ? O : e.process.id + ":" + V.id + ":" + O, R)
            }, null, 8, ["state", "process", "draft", "board-id", "onKind", "onValidity"]),
            s("label", Yc, [
              T[5] || (T[5] = G("Phase", -1)),
              b(r(ve), {
                "aria-label": "Phase",
                modelValue: V.category,
                "onUpdate:modelValue": (O) => V.category = O,
                appendTo: "self",
                optionLabel: "label",
                optionValue: "value",
                options: ["triage", "backlog", ...r(Mo)].map((O) => ({ label: r(Nt)(O), value: O }))
              }, null, 8, ["modelValue", "onUpdate:modelValue", "options"])
            ]),
            s("div", Xc, [
              m.value ? (n(), f(X, { key: 1 }, [
                b(r(ve), {
                  modelValue: g.value,
                  "onUpdate:modelValue": T[2] || (T[2] = (O) => g.value = O),
                  "aria-label": "Next state",
                  placeholder: "Choose the next state",
                  appendTo: "self",
                  optionLabel: "label",
                  optionValue: "value",
                  options: e.process.states.filter((O) => O !== V).map((O) => ({ label: r(fe)(O), value: O.id }))
                }, null, 8, ["modelValue", "options"]),
                s("div", Zc, [
                  b(r(Y), {
                    label: "Add transition",
                    size: "small",
                    disabled: !g.value,
                    onClick: (O) => o("connect", V.id, g.value, r(i))
                  }, null, 8, ["disabled", "onClick"]),
                  b(r(Y), {
                    label: "Cancel",
                    severity: "secondary",
                    text: "",
                    size: "small",
                    onClick: T[3] || (T[3] = (O) => y(!1))
                  })
                ])
              ], 64)) : (n(), K(r(Y), {
                key: 0,
                label: "Add transition",
                severity: "secondary",
                outlined: "",
                size: "small",
                "aria-expanded": "false",
                disabled: e.process.states.length < 2,
                onClick: T[1] || (T[1] = (O) => y(!0))
              }, {
                icon: j(() => [
                  b(r(ce), {
                    icon: "tabler:plus",
                    "aria-hidden": "true"
                  })
                ]),
                _: 1
              }, 8, ["disabled"]))
            ]),
            s("footer", Qc, [
              b(r(Y), {
                label: "Remove state",
                severity: "danger",
                text: "",
                size: "small",
                onClick: (O) => o("remove-state", V)
              }, {
                icon: j(() => [
                  b(r(ce), { icon: "tabler:trash" })
                ]),
                _: 1
              }, 8, ["onClick"])
            ])
          ], 64))), 128)),
          (n(!0), f(X, null, se(e.selectedTransition ? [e.selectedTransition] : [], (V) => (n(), f(X, {
            key: V.id
          }, [
            s("header", _c, [
              T[6] || (T[6] = s("h3", null, "Transition", -1)),
              b(r(Y), {
                type: "button",
                label: "Remove transition",
                severity: "danger",
                text: "",
                size: "small",
                onClick: (O) => o("remove-transition", V)
              }, {
                icon: j(() => [
                  b(r(ce), { icon: "tabler:trash" })
                ]),
                _: 1
              }, 8, ["onClick"]),
              b(r(Y), {
                severity: "secondary",
                text: "",
                size: "small",
                "aria-label": "Close transition editor",
                onClick: I
              }, {
                default: j(() => [
                  b(r(ce), { icon: "tabler:x" })
                ]),
                _: 1
              })
            ]),
            s("p", ev, E(V.from === "any" ? "Any state" : V.from.map((O) => r(fe)(e.process.states.find((R) => R.id === O))).join(", ")) + " → " + E(r(fe)(e.process.states.find((O) => O.id === V.to))), 1),
            b(ri, {
              transition: V,
              process: e.process,
              draft: e.draft,
              guards: e.guards
            }, null, 8, ["transition", "process", "draft", "guards"]),
            e.error ? (n(), f("p", tv, E(e.error), 1)) : A("", !0),
            s("label", av, [
              T[7] || (T[7] = G("Name", -1)),
              b(r(Ie), {
                modelValue: V.name,
                "onUpdate:modelValue": (O) => V.name = O,
                placeholder: r(Ge)(V),
                "aria-label": "Transition name"
              }, null, 8, ["modelValue", "onUpdate:modelValue", "placeholder"])
            ]),
            b(qc, {
              transition: V,
              process: e.process,
              draft: e.draft,
              "board-id": e.boardId,
              guards: e.guards,
              onValidity: (O, R) => o("validity", e.process.id + ":transition-" + V.id + ":" + O, R)
            }, null, 8, ["transition", "process", "draft", "board-id", "guards", "onValidity"])
          ], 64))), 128))
        ], 40, Wc)) : A("", !0)
      ]),
      _: 1
    }));
  }
}), ov = {
  key: 0,
  class: "kx-err",
  role: "alert"
}, iv = { key: 1 }, nv = { class: "work-muted" }, sv = {
  key: 2,
  class: "work-map-zoom",
  role: "group",
  "aria-label": "Map zoom"
}, rv = { class: "work-stack" }, dv = { class: "work-stack work-tight" }, uv = {
  key: 0,
  class: "work-muted"
}, cv = { class: "work-stack work-tight" }, vv = { class: "work-dialog-actions" }, fv = /* @__PURE__ */ ge({
  __name: "ProcessEditor",
  props: {
    draft: {},
    guardRemoval: { type: Function },
    issues: {},
    boardId: {},
    counts: {},
    countTypes: {},
    guards: {},
    createForItemType: { type: Boolean },
    creationOpener: {}
  },
  emits: ["validity", "created", "cancel-creation"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = tl(ll, void 0), d = F(() => t.draft.processes ?? []), v = z(!1), m = z(""), g = z(""), i = z(""), c = z("Map");
    ke(() => t.createForItemType, (S, w) => {
      !S && !w || (m.value = "", v.value = !!S);
    }, { immediate: !0 });
    const u = z(), I = z(), h = z(), y = z(), p = z(), k = z(), T = /* @__PURE__ */ new WeakMap(), V = F(() => d.value.find((S) => S.id === g.value) ?? d.value[0]), O = F(() => {
      const S = u.value, w = V.value, P = S && T.get(S);
      if (!S || !w || !P) return;
      const { entry: N, continuation: U } = P;
      if (!w.transitions?.includes(N) || N.to !== S.id) return;
      const $ = [
        N.from === "any" ? "Any state" : N.from.map((q) => fe(w.states.find((D) => D.id === q))).join(", "),
        fe(S)
      ];
      return U && w.transitions.includes(U) && (U.from === "any" || U.from.includes(S.id)) && $.push(fe(w.states.find((q) => q.id === U.to))), $.join(" → ");
    }), R = z(!1);
    function W(S) {
      R.value = !0, c.value = S;
    }
    function oe() {
      !R.value && y.value?.clientWidth && (c.value = y.value.clientWidth < 480 && (V.value?.states.length ?? 0) > 6 ? "List" : "Map");
    }
    let Z;
    Sa(() => {
      oe(), y.value && typeof ResizeObserver < "u" && (Z = new ResizeObserver(oe), Z.observe(y.value));
    }), wt(() => Z?.disconnect()), ke(V, () => {
      R.value = !1, oe();
    });
    function ie() {
      p.value?.reset(), u.value = void 0, I.value = void 0, i.value = "";
    }
    function re() {
      const S = o?.selected.value;
      S?.startsWith("workflow/") && o?.choose("workflow", S.slice(9), !1), ie();
    }
    function de() {
      c.value === "Map" ? h.value?.focus() : k.value?.focus();
    }
    function ue(S, w) {
      u.value = S, I.value = void 0, i.value = "", V.value && o?.choose("workflow", V.value.id + ".state." + S.id, !0), p.value?.open(w);
    }
    function te(S, w) {
      I.value = S, u.value = void 0, i.value = "", V.value && o?.choose("workflow", V.value.id + ".transition." + S.id, !0), p.value?.open(w);
    }
    ke([V, c], ie), ke([() => o?.selected.value, d], async ([S], w) => {
      if (!S?.startsWith("workflow/")) {
        w?.[0]?.startsWith("workflow/") && ie();
        return;
      }
      const [P, N, U] = S.slice(9).split("."), $ = d.value.find((H) => H.id === P);
      if (!$ || V.value !== $ && (g.value = $.id, await mt(), o?.selected.value !== S))
        return;
      const q = N === "state" ? $.states.find((H) => H.id === U) : void 0, D = N === "transition" ? $.transitions?.find((H) => H.id === U) : void 0;
      q === u.value && D === I.value || (ie(), u.value = q, I.value = D);
    }, { immediate: !0, flush: "post" });
    const M = F(() => {
      if (!t.counts || !V.value) return;
      const S = t.countTypes?.filter((w) => w.process === V.value?.id) ?? [];
      return Object.fromEntries(V.value.states.map((w) => [
        w.id,
        S.reduce((P, N) => P + (t.counts?.[N.id]?.[w.id] ?? 0), 0)
      ]));
    }), _ = F(() => (t.guards ?? []).filter((S) => t.draft.plugins?.some((w) => w.use === S.plugin))), L = F(() => Object.keys(t.draft.policy?.wip ?? {}).filter((S) => !d.value.some((w) => w.states.some((P) => P.id === S))));
    function ee() {
      const S = m.value.trim();
      if (!S) return;
      const w = S.toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, "") || "process", P = (/^[a-z]/.test(w) ? w : "process_" + w).slice(0, 40), N = d.value.some((U) => U.id === P) ? ta(P, d.value) : P;
      (t.draft.processes ??= []).push({ id: N, name: S, initial: "todo", states: [{ id: "todo", name: "To do", category: "unstarted" }], transitions: [] }), g.value = N, m.value = "", v.value = !1, l("created", N);
    }
    function he() {
      v.value = !1, l("cancel-creation");
    }
    async function xe(S, w) {
      const P = { id: ta("state", S.states), name: "New state", category: "started" }, N = Ba(S), U = N.at(-1), $ = u.value ?? (U?.category === "completed" ? N.at(-2) : U), q = $ ? S.states.indexOf($) : -1, D = $ ? q + 1 : S.states.length, H = $ && S.transitions?.filter((Ve) => Ve.from !== "any" && Ve.from.length === 1 && Ve.from[0] === $.id && !vo(S, Ve).length), ne = H?.find((Ve) => Ve.default) ?? H?.find((Ve) => S.states.findIndex((He) => He.id === Ve.to) > q);
      S.states.splice(D, 0, P);
      const ye = S.states[D];
      if ($ && $.category !== "completed" && $.category !== "canceled") {
        const Ve = S.transitions ??= [], He = ne?.auto === !0 && ne.default === !0, Ze = {
          id: ta("transition", Ve),
          name: "Continue",
          from: [ne ? ye.id : $.id],
          to: ne?.to ?? ye.id,
          ...He ? { auto: !0, default: !0 } : {}
        };
        ne && (ne.to = ye.id), Ve.push(Ze);
        const Dt = Ve[Ve.length - 1];
        T.set(ye, { entry: ne ?? Dt, continuation: ne ? Dt : void 0, automatic: He });
      }
      ue(ye, w), await p.value?.editName();
    }
    function Ue(S, w) {
      const P = T.get(S), N = P?.continuation;
      !N || P.automatic || N.from === "any" || N.from.length !== 1 || N.from[0] !== S.id || (w === "gate" ? (N.auto = !0, N.default = !0) : (delete N.auto, delete N.default));
    }
    function Ae(S, w, P) {
      const N = V.value;
      if (!N || !w || S === w) return;
      const U = N.transitions ??= [], $ = `to_${w}`;
      let q = $.slice(0, 40), D = 2;
      for (; U.some((ne) => ne.id === q); ) {
        const ne = `_${D++}`;
        q = $.slice(0, 40 - ne.length) + ne;
      }
      const H = { id: q, name: `To ${fe(N.states.find((ne) => ne.id === w)).toLowerCase()}`, from: [S], to: w };
      U.push(H), te(H, P);
    }
    function Se(S, w) {
      const P = u.value ?? S.states.find(($) => $.id === S.initial) ?? S.states[0], N = S.states.find(($) => $.id !== P?.id);
      if (!P || !N) return;
      const U = { id: ta("transition", S.transitions ?? []), name: "To " + fe(N), from: [P.id], to: N.id };
      (S.transitions ??= []).push(U), te(U, w);
    }
    async function we(S) {
      const w = V.value, P = w?.transitions?.indexOf(S) ?? -1;
      if (!w || P < 0) return;
      const N = vo(w, S);
      if (N.length) {
        i.value = `Used by ${N.join(", ")}. Update those references first.`;
        return;
      }
      w.transitions.splice(P, 1), ie(), await mt(), de();
    }
    function C(S, w) {
      const P = Bi(S, w);
      if (P.length) {
        i.value = `${fe(w)} is used by ${P.join(", ")}. Update these references first.`;
        return;
      }
      S.states.splice(S.states.indexOf(w), 1), p.value?.close();
    }
    async function x(S) {
      const w = t.draft.item_types?.filter((N) => N.process === S.id).map((N) => N.title || "Untitled item type") ?? [];
      if (w.length) {
        i.value = `Used by ${w.join(", ")}. Choose a different workflow for those item types first.`;
        return;
      }
      const P = await t.guardRemoval?.("processes", S.id);
      if (P) {
        i.value = P;
        return;
      }
      Ta(t.draft, "processes", S.id), g.value = "", ie();
    }
    return (S, w) => (n(), f("section", {
      ref_key: "editor",
      ref: y,
      class: "work-process-editor work-stack",
      "aria-label": "Workflow editor",
      onKeydown: w[17] || (w[17] = je((P) => (u.value || I.value) && p.value?.close(), ["esc"]))
    }, [
      i.value && !I.value ? (n(), f("p", ov, E(i.value), 1)) : A("", !0),
      (n(!0), f(X, null, se(e.issues?.filter((P) => P.code === "process " + V.value?.id) ?? [], (P) => (n(), f("p", {
        key: P.what + P.detail,
        class: "work-error work-small",
        role: "alert"
      }, E(r(al)(P)) + " · " + E(P.what), 1))), 128)),
      V.value ? (n(), f("div", {
        key: 1,
        class: dt(["work-process-builder", { "work-process-inspecting": u.value || I.value }])
      }, [
        s("div", {
          ref_key: "tools",
          ref: k,
          class: "work-process-controls",
          role: "toolbar",
          "aria-label": "Workflow tools",
          tabindex: "-1"
        }, [
          d.value.length > 1 ? (n(), K(r(ve), {
            key: 0,
            "model-value": V.value.id,
            "aria-label": "Workflow",
            appendTo: "self",
            optionLabel: "label",
            optionValue: "value",
            options: d.value.map((P) => ({ label: P.name || "Untitled workflow", value: P.id })),
            "onUpdate:modelValue": w[0] || (w[0] = (P) => g.value = P)
          }, null, 8, ["model-value", "options"])) : (n(), f("strong", iv, E(V.value.name || "Untitled workflow"), 1)),
          b(r(Y), {
            label: "Add state",
            severity: "secondary",
            outlined: "",
            onClick: w[1] || (w[1] = (P) => xe(V.value, P.currentTarget))
          }, {
            icon: j(() => [
              b(r(ce), { icon: "tabler:plus" })
            ]),
            _: 1
          }),
          b(r(Y), {
            label: "Add transition",
            severity: "secondary",
            outlined: "",
            disabled: V.value.states.length < 2,
            onClick: w[2] || (w[2] = (P) => Se(V.value, P.currentTarget))
          }, null, 8, ["disabled"]),
          b(r(ve), {
            modelValue: V.value.initial,
            "onUpdate:modelValue": w[3] || (w[3] = (P) => V.value.initial = P),
            "aria-label": "Starts in " + r(fe)(V.value.states.find((P) => P.id === V.value.initial)),
            appendTo: "self",
            optionLabel: "label",
            optionValue: "value",
            options: V.value.states.map((P) => ({ label: r(fe)(P), value: P.id }))
          }, {
            value: j(() => [
              s("span", nv, "Starts in " + E(r(fe)(V.value.states.find((P) => P.id === V.value.initial))), 1)
            ]),
            _: 1
          }, 8, ["modelValue", "aria-label", "options"]),
          w[18] || (w[18] = s("span", { class: "work-spacer" }, null, -1)),
          c.value === "Map" ? (n(), f("div", sv, [
            b(r(Y), {
              label: "Fit",
              title: "Fit the map to a readable width",
              text: "",
              severity: "secondary",
              size: "small",
              onClick: w[4] || (w[4] = (P) => h.value?.fit())
            }, {
              icon: j(() => [
                b(r(ce), { icon: "tabler:arrows-maximize" })
              ]),
              _: 1
            }),
            c.value === "Map" ? (n(), K(r(Y), {
              key: 0,
              "aria-label": "Zoom out",
              title: "Zoom out",
              text: "",
              severity: "secondary",
              size: "small",
              onClick: w[5] || (w[5] = (P) => h.value?.zoomOut())
            }, {
              default: j(() => [
                b(r(ce), { icon: "tabler:minus" })
              ]),
              _: 1
            })) : A("", !0),
            c.value === "Map" ? (n(), K(r(Y), {
              key: 1,
              "aria-label": "Zoom in",
              title: "Zoom in",
              text: "",
              severity: "secondary",
              size: "small",
              onClick: w[6] || (w[6] = (P) => h.value?.zoomIn())
            }, {
              default: j(() => [
                b(r(ce), { icon: "tabler:plus" })
              ]),
              _: 1
            })) : A("", !0)
          ])) : A("", !0),
          b(r(Jl), {
            "model-value": c.value,
            "onUpdate:modelValue": W,
            options: ["Map", "List"],
            "allow-empty": !1,
            "aria-label": "Workflow layout"
          }, null, 8, ["model-value"]),
          b(r(Y), {
            label: "New process",
            "aria-label": "New process",
            text: "",
            severity: "secondary",
            onClick: w[7] || (w[7] = (P) => v.value = !0)
          }, {
            icon: j(() => [
              b(r(ce), { icon: "tabler:plus" })
            ]),
            _: 1
          })
        ], 512),
        c.value === "Map" ? (n(), K(Xd, {
          key: 0,
          ref_key: "graph",
          ref: h,
          process: V.value,
          draft: e.draft,
          "fit-on-open": "",
          "selected-state": u.value,
          "selected-transition": I.value,
          onState: ue,
          onTransition: te,
          onRemoveTransition: w[8] || (w[8] = (P) => p.value?.removeByShortcut(P)),
          onConnect: Ae,
          onClear: w[9] || (w[9] = (P) => p.value?.close())
        }, null, 8, ["process", "draft", "selected-state", "selected-transition"])) : (n(), K(wu, {
          key: 1,
          process: V.value,
          draft: e.draft,
          guards: _.value,
          "selected-state": u.value,
          "selected-transition": I.value,
          counts: M.value,
          onState: ue,
          onTransition: te,
          onRemoveState: w[10] || (w[10] = (P) => C(V.value, P)),
          onRemoveTransition: we
        }, null, 8, ["process", "draft", "guards", "selected-state", "selected-transition", "counts"])),
        b(lv, {
          ref_key: "inspector",
          ref: p,
          process: V.value,
          draft: e.draft,
          "board-id": e.boardId,
          guards: _.value,
          error: i.value,
          "selected-state": u.value,
          "selected-transition": I.value,
          "inserted-route": O.value,
          "process-counts": M.value,
          onClose: re,
          onFocusEditor: de,
          onKind: Ue,
          onConnect: Ae,
          onRemoveState: w[11] || (w[11] = (P) => C(V.value, P)),
          onRemoveTransition: we,
          onValidity: w[12] || (w[12] = (P, N) => l("validity", P, N))
        }, null, 8, ["process", "draft", "board-id", "guards", "error", "selected-state", "selected-transition", "inserted-route", "process-counts"])
      ], 2)) : (n(), K(r(Y), {
        key: 2,
        label: "New process",
        severity: "secondary",
        outlined: "",
        onClick: w[13] || (w[13] = (P) => v.value = !0)
      }, {
        icon: j(() => [
          b(r(ce), { icon: "tabler:plus" })
        ]),
        _: 1
      })),
      V.value ? (n(), K(Me, {
        key: 3,
        class: "work-disclosure",
        label: "Advanced workflow settings"
      }, {
        default: j(() => [
          s("div", rv, [
            b(Me, {
              class: "work-small",
              label: "Technical details"
            }, {
              default: j(() => [...w[19] || (w[19] = [
                s("p", null, [
                  G("Workflow definitions are "),
                  s("code", null, "processes"),
                  G(" in "),
                  s("code", null, "WorkGetSchema"),
                  G(" and "),
                  s("code", null, "WorkApplySchema"),
                  G(".")
                ], -1)
              ])]),
              _: 1
            }),
            s("label", dv, [
              w[20] || (w[20] = G("Workflow name", -1)),
              b(r(Ie), {
                modelValue: V.value.name,
                "onUpdate:modelValue": w[14] || (w[14] = (P) => V.value.name = P),
                "aria-label": "Workflow name"
              }, null, 8, ["modelValue"])
            ]),
            L.value.length ? (n(), f("p", uv, "Some item limits belong to removed states.")) : A("", !0),
            (n(!0), f(X, null, se(L.value, (P, N) => (n(), K(r(Y), {
              key: P,
              label: "Clear limit for removed state " + (N + 1),
              severity: "secondary",
              text: "",
              onClick: (U) => delete e.draft.policy.wip[P]
            }, null, 8, ["label", "onClick"]))), 128)),
            b(r(Y), {
              label: "Remove workflow",
              severity: "danger",
              text: "",
              size: "small",
              onClick: w[15] || (w[15] = (P) => x(V.value))
            })
          ])
        ]),
        _: 1
      })) : A("", !0),
      b(Ul, {
        visible: v.value,
        "return-focus": e.creationOpener,
        label: "New process",
        onClose: he
      }, {
        default: j(() => [
          s("form", {
            class: "work-dialog-box",
            "aria-label": "New process",
            onSubmit: Pe(ee, ["stop", "prevent"])
          }, [
            w[22] || (w[22] = s("h2", null, "New process", -1)),
            s("label", cv, [
              w[21] || (w[21] = G("Name", -1)),
              b(r(Ie), {
                modelValue: m.value,
                "onUpdate:modelValue": w[16] || (w[16] = (P) => m.value = P),
                "aria-label": "New process name",
                autofocus: "",
                required: ""
              }, null, 8, ["modelValue"])
            ]),
            s("div", vv, [
              b(r(Y), {
                label: "Cancel",
                severity: "secondary",
                outlined: "",
                onClick: he
              }),
              b(r(Y), {
                label: "Create process",
                type: "submit",
                disabled: !m.value.trim()
              }, null, 8, ["disabled"])
            ])
          ], 32)
        ]),
        _: 1
      }, 8, ["visible", "return-focus"])
    ], 544));
  }
}), mv = {
  class: "work-settings-card work-stack",
  "aria-label": "Existing items"
}, pv = {
  key: 0,
  class: "work-stack work-tight"
}, gv = { class: "work-row" }, hv = /* @__PURE__ */ ge({
  __name: "ProcessMigration",
  props: {
    removed: {},
    renamed: {},
    disabled: { type: Boolean },
    confirmed: { type: Boolean }
  },
  emits: ["destination", "update:confirmed"],
  setup(e) {
    const a = (t) => t + (t === 1 ? " item" : " items");
    return (t, l) => (n(), f("section", mv, [
      l[2] || (l[2] = s("h3", { class: "work-row-title" }, "Items in changed states", -1)),
      (n(!0), f(X, null, se(e.removed, ({ process: o, state: d, count: v }) => (n(), f("label", {
        key: o.id + "/" + d.id,
        class: "work-stack work-tight"
      }, [
        G(" Move " + E(a(v)) + " from " + E(r(fe)(d)) + " to ", 1),
        b(r(ve), {
          disabled: e.disabled,
          "model-value": o.map?.[d.id],
          "aria-label": "Move items from " + r(fe)(d) + " to",
          placeholder: "Choose a state",
          appendTo: "self",
          optionLabel: "label",
          optionValue: "value",
          options: o.states.map((m) => ({ label: r(fe)(m), value: m.id })),
          "onUpdate:modelValue": (m) => t.$emit("destination", o, d.id, m)
        }, null, 8, ["disabled", "model-value", "aria-label", "options", "onUpdate:modelValue"])
      ]))), 128)),
      e.renamed.length ? (n(), f("div", pv, [
        (n(!0), f(X, null, se(e.renamed, ({ process: o, state: d, count: v, name: m }) => (n(), f("p", {
          key: o.id + "/" + d.id
        }, [
          G(E(r(fe)(d)) + " becomes ", 1),
          s("strong", null, E(m), 1),
          G(" for " + E(a(v)) + ". ", 1)
        ]))), 128)),
        s("label", gv, [
          b(r(Rt), {
            binary: "",
            "model-value": e.confirmed,
            disabled: e.disabled,
            "onUpdate:modelValue": l[0] || (l[0] = (o) => t.$emit("update:confirmed", o))
          }, null, 8, ["model-value", "disabled"]),
          l[1] || (l[1] = G(" Keep these items in their renamed states ", -1))
        ])
      ])) : A("", !0)
    ]));
  }
}), bv = {
  class: "work-stack",
  "aria-label": "Links editor"
}, yv = {
  key: 0,
  class: "kx-err",
  role: "alert"
}, kv = { class: "work-definition-meta work-muted work-small" }, wv = { class: "work-settings-grid" }, $v = { class: "work-stack work-tight" }, Vv = {
  key: 0,
  class: "work-stack work-tight"
}, xv = { class: "work-stack work-tight" }, Cv = { class: "work-row" }, Sv = {
  key: 0,
  class: "work-muted work-small"
}, Tv = {
  key: 1,
  class: "work-stack work-tight"
}, Iv = { class: "work-settings-grid" }, Dv = {
  key: 0,
  class: "work-chips"
}, Uv = { class: "work-stack work-tight" }, Av = { class: "work-relation-preview work-small" }, Ev = {
  key: 0,
  class: "work-muted"
}, Ov = {
  key: 0,
  class: "kx-empty"
}, Rv = /* @__PURE__ */ ge({
  __name: "RelationsEditor",
  props: {
    draft: {},
    guardRemoval: { type: Function }
  },
  setup(e) {
    const a = e, t = F(() => a.draft.relation_types ?? []), l = F(() => (a.draft.item_types ?? []).map((y) => ({ value: y.id, label: y.title || Oe(y.id) })));
    function o(y, p, k) {
      k.length ? y[p] = k : delete y[p];
    }
    function d(y, p) {
      if (!/^[a-z][a-z0-9_]{0,39}$/.test(p)) return "Start with a lowercase letter and use only lowercase letters, numbers or underscores.";
      if (y.to_types?.includes(p)) return "This ID is already in use.";
    }
    function v(y, p) {
      o(y, "to_types", [...y.to_types ?? [], p]);
    }
    function m(y) {
      return (y.to_types ?? []).filter((p) => l.value.some((k) => k.value === p));
    }
    function g(y) {
      return (y.to_types ?? []).filter((p) => !l.value.some((k) => k.value === p));
    }
    const i = z(""), c = z(!1);
    function u(y) {
      const p = y.toLowerCase().replace(/[^a-z0-9]+/g, "_").replace(/^_+|_+$/g, ""), k = (/^[a-z]/.test(p) ? p : "link_" + (p || "new")).slice(0, 40);
      let T = k, V = 2;
      for (; t.value.some((O) => O.id === T); ) {
        const O = "_" + V++;
        T = k.slice(0, 40 - O.length) + O;
      }
      return T;
    }
    function I(y) {
      (a.draft.relation_types ??= []).push({ id: u(y), outward: y, inward: y, cardinality: "many" });
    }
    async function h(y) {
      if (!c.value) {
        c.value = !0, i.value = "";
        try {
          const p = await a.guardRemoval?.("relation_types", y);
          p ? i.value = p : Ta(a.draft, "relation_types", y);
        } finally {
          c.value = !1;
        }
      }
    }
    return (y, p) => (n(), f("section", bv, [
      i.value ? (n(), f("p", yv, E(i.value), 1)) : A("", !0),
      b(Ya, {
        columns: "relations",
        count: t.value.length
      }, {
        default: j(() => [
          (n(!0), f(X, null, se(t.value, (k, T) => (n(), K(Ja, {
            "route-section": "links",
            "route-id": k.id,
            title: k.outward || r(Oe)(k.id),
            kind: k.symmetric ? "Same both ways" : "Different each way",
            key: T,
            class: "work-stack"
          }, xa({
            actions: j(() => [
              b(r(Y), {
                severity: "secondary",
                text: "",
                disabled: c.value,
                onClick: (V) => h(k.id),
                "aria-label": "Remove link type",
                size: "small"
              }, {
                default: j(() => [
                  b(r(ce), {
                    icon: "tabler:trash",
                    "aria-hidden": "true"
                  })
                ]),
                _: 1
              }, 8, ["disabled", "onClick"])
            ]),
            default: j(() => [
              s("div", wv, [
                s("label", $v, [
                  p[0] || (p[0] = G("Shown on this item ", -1)),
                  b(r(Ie), {
                    modelValue: k.outward,
                    "onUpdate:modelValue": (V) => k.outward = V,
                    "aria-label": "Shown on this item"
                  }, null, 8, ["modelValue", "onUpdate:modelValue"])
                ]),
                k.symmetric ? A("", !0) : (n(), f("label", Vv, [
                  p[1] || (p[1] = G("Shown on the other item ", -1)),
                  b(r(Ie), {
                    modelValue: k.inward,
                    "onUpdate:modelValue": (V) => k.inward = V,
                    "aria-label": "Shown on the other item"
                  }, null, 8, ["modelValue", "onUpdate:modelValue"])
                ])),
                s("label", xv, [
                  p[2] || (p[2] = G("Links allowed ", -1)),
                  b(r(ve), {
                    "model-value": k.cardinality ?? "many",
                    "onUpdate:modelValue": (V) => k.cardinality = V,
                    "aria-label": "Links allowed",
                    appendTo: "self",
                    optionLabel: "label",
                    optionValue: "value",
                    optionDisabled: "disabled",
                    options: [{ label: "One link", value: "one", disabled: !1 }, { label: "Many links", value: "many", disabled: !1 }]
                  }, null, 8, ["model-value", "onUpdate:modelValue"])
                ]),
                s("label", Cv, [
                  b(r(Rt), {
                    modelValue: k.symmetric,
                    "onUpdate:modelValue": (V) => k.symmetric = V,
                    disabled: !!(k.from_types?.length || k.to_types?.length),
                    "aria-label": "Same meaning in both directions",
                    binary: ""
                  }, null, 8, ["modelValue", "onUpdate:modelValue", "disabled"]),
                  p[3] || (p[3] = G("Same meaning in both directions ", -1))
                ])
              ]),
              k.from_types?.length || k.to_types?.length ? (n(), f("p", Sv, " Clear the source and target types to use the same meaning in both directions. ")) : A("", !0),
              k.symmetric ? A("", !0) : (n(), f("div", Tv, [
                p[5] || (p[5] = s("p", { class: "work-muted work-small" }, "Leave either end empty to allow any item type there.", -1)),
                s("div", Iv, [
                  b(pt, {
                    label: "Source item types",
                    options: l.value,
                    "model-value": k.from_types,
                    "onUpdate:modelValue": (V) => o(k, "from_types", V)
                  }, null, 8, ["options", "model-value", "onUpdate:modelValue"]),
                  b(pt, {
                    label: "Target item types",
                    options: l.value,
                    "model-value": m(k),
                    "onUpdate:modelValue": (V) => o(k, "to_types", [...V, ...g(k)])
                  }, null, 8, ["options", "model-value", "onUpdate:modelValue"])
                ]),
                b(Me, {
                  class: "work-disclosure",
                  label: "Peer board target types"
                }, {
                  default: j(() => [
                    p[4] || (p[4] = s("p", { class: "work-muted work-small" }, "Enter a type ID to allow that type from a peer board.", -1)),
                    g(k).length ? (n(), f("div", Dv, [
                      (n(!0), f(X, null, se(g(k), (V) => (n(), K(r(Y), {
                        key: V,
                        severity: "secondary",
                        text: "",
                        size: "small",
                        label: V + " ×",
                        "aria-label": "Remove target type " + V,
                        onClick: (O) => o(k, "to_types", k.to_types?.filter((R) => R !== V) ?? [])
                      }, null, 8, ["label", "aria-label", "onClick"]))), 128))
                    ])) : A("", !0),
                    b(Ca, {
                      action: "Add target type",
                      label: "Target type ID",
                      maxlength: 40,
                      validate: (V) => d(k, V),
                      onAdd: (V) => v(k, V)
                    }, null, 8, ["validate", "onAdd"])
                  ]),
                  _: 2
                }, 1024)
              ])),
              b(Me, {
                class: "work-disclosure",
                label: "Advanced link settings"
              }, {
                default: j(() => [
                  s("label", Uv, [
                    p[6] || (p[6] = G("Identifier ", -1)),
                    b(r(Ie), {
                      modelValue: k.id,
                      "onUpdate:modelValue": (V) => k.id = V,
                      required: "",
                      pattern: "[a-z][a-z0-9_]*",
                      "aria-label": "Relation ID"
                    }, null, 8, ["modelValue", "onUpdate:modelValue"])
                  ])
                ]),
                _: 2
              }, 1024),
              s("p", Av, [
                p[7] || (p[7] = s("strong", null, "This item", -1)),
                G(" " + E(k.outward || "relates to") + " ", 1),
                p[8] || (p[8] = s("strong", null, "another item", -1)),
                !k.symmetric && k.inward && k.inward !== k.outward ? (n(), f("span", Ev, " · reverse: " + E(k.inward), 1)) : A("", !0)
              ])
            ]),
            _: 2
          }, [
            !k.symmetric && k.inward && k.inward !== k.outward ? {
              name: "usage",
              fn: j(() => [
                s("span", kv, E(k.inward), 1)
              ]),
              key: "0"
            } : void 0
          ]), 1032, ["route-id", "title", "kind"]))), 128)),
          t.value.length ? A("", !0) : (n(), f("p", Ov, "No link types yet. Add one to connect related work.")),
          b(Ca, {
            action: "Add link type",
            label: "Link name",
            onAdd: I
          })
        ]),
        _: 1
      }, 8, ["count"])
    ]));
  }
}), Pv = ["aria-labelledby"], Nv = {
  key: 0,
  class: "kx-settings-group-head"
}, Mv = ["id"], Fv = {
  key: 0,
  class: "kx-settings-group-count"
}, Lv = { class: "kx-settings-group-list" }, Sl = /* @__PURE__ */ ge({
  __name: "SettingsGroup",
  props: {
    title: {},
    count: {}
  },
  setup(e) {
    const a = gt();
    return (t, l) => (n(), f("section", {
      class: "kx-settings-group",
      "aria-labelledby": e.title ? r(a) : void 0
    }, [
      e.title ? (n(), f("div", Nv, [
        s("h2", {
          id: r(a),
          class: "kx-settings-group-title"
        }, E(e.title), 9, Mv),
        e.count !== void 0 ? (n(), f("span", Fv, E(e.count), 1)) : A("", !0)
      ])) : A("", !0),
      s("div", Lv, [
        Be(t.$slots, "default")
      ])
    ], 8, Pv));
  }
}), Bv = { class: "kx-settings-item-head" }, zv = { class: "kx-settings-item-main" }, jv = { class: "kx-settings-item-line" }, qv = { class: "kx-settings-item-title" }, Wv = {
  key: 0,
  class: "kx-settings-item-desc"
}, Gv = {
  key: 1,
  class: "kx-settings-item-meta"
}, Kv = { class: "kx-settings-item-actions" }, Hv = ["aria-expanded", "aria-controls", "aria-label"], Jv = ["id", "inert"], Yv = { class: "kx-settings-item-clip" }, Xv = { class: "kx-settings-item-body" }, Tl = /* @__PURE__ */ ge({
  __name: "SettingsItem",
  props: /* @__PURE__ */ Wl({
    title: {},
    description: {},
    expandLabel: {},
    keepMounted: { type: Boolean }
  }, {
    open: { type: Boolean, default: !1 },
    openModifiers: {}
  }),
  emits: ["update:open"],
  setup(e) {
    const a = e, t = ql(e, "open"), l = Eo(), o = gt(), d = z(t.value);
    return ke(t, (v) => {
      v && (d.value = !0);
    }), (v, m) => (n(), f("article", {
      class: dt(["kx-settings-item", { "kx-settings-item-open": t.value && r(l).default }])
    }, [
      s("div", Bv, [
        s("div", zv, [
          s("div", jv, [
            s("h3", qv, E(e.title), 1),
            Be(v.$slots, "status")
          ]),
          e.description ? (n(), f("p", Wv, E(e.description), 1)) : A("", !0),
          r(l).meta ? (n(), f("p", Gv, [
            Be(v.$slots, "meta")
          ])) : A("", !0)
        ]),
        s("div", Kv, [
          r(l).default ? (n(), f("button", {
            key: 0,
            type: "button",
            class: "kx-settings-item-expand",
            "aria-expanded": t.value,
            "aria-controls": r(o),
            "aria-label": (e.expandLabel || "Details") + " " + e.title,
            onClick: m[0] || (m[0] = (g) => t.value = !t.value)
          }, [
            s("span", null, E(e.expandLabel || "Details"), 1),
            b(r(ce), {
              icon: "tabler:chevron-down",
              "aria-hidden": "true"
            })
          ], 8, Hv)) : A("", !0),
          Be(v.$slots, "actions")
        ])
      ]),
      r(l).default ? (n(), K(Gl, {
        key: 0,
        name: "kx-settings-item-motion"
      }, {
        default: j(() => [
          d.value || a.keepMounted ? vt((n(), f("div", {
            key: 0,
            id: r(o),
            inert: !t.value,
            class: "kx-settings-item-panel"
          }, [
            s("div", Yv, [
              s("div", Xv, [
                Be(v.$slots, "default")
              ])
            ])
          ], 8, Jv)), [
            [Vt, t.value]
          ]) : A("", !0)
        ]),
        _: 3
      })) : A("", !0)
    ], 2));
  }
});
function ao(e) {
  return typeof e.error == "string" ? e.error : e.error?.message;
}
function Zv(e, a) {
  const t = ao(e);
  return e.parked ? "Stopped: " + (t ?? "Projection is parked") : t ? "Degraded: " + t : e.bootstrapping ? "Initializing" : e.last_seq >= a ? "Up to date" : "Catching up";
}
function Qv(e, a) {
  const t = a?.lifecycle.error, l = a?.problem ?? e.problem;
  if (e.installed === !1)
    return { kind: "missing", status: "Not installed", cause: "This board still references a plugin that is no longer installed." };
  if (l?.code === "plugin_config_invalid" || t?.code === "plugin_config_invalid")
    return { kind: "configuration", status: "Needs configuration", cause: l?.message ?? t?.message };
  if (l) return { kind: "manifest", status: "Unavailable", cause: l.message };
  if (t?.source === "schema_provider")
    return { kind: "provider", status: "Setup failed", cause: "The plugin could not prepare its fields: " + t.message };
  if (t?.code === "plugin_projection_gap")
    return { kind: "history", status: "Needs attention", cause: t.message, floor: t.floor };
  if (a?.lifecycle.state === "failed")
    return { kind: "setup", status: "Setup failed", cause: t?.message ?? "Work could not prepare the plugin attachment." };
  const o = Object.values(a?.projections ?? {});
  if (o.some((d) => d.parked)) return { kind: "reset", status: "Stopped" };
  if (o.some(ao)) return { kind: "degraded", status: "Needs attention" };
}
function _v(e, a, t) {
  const l = /* @__PURE__ */ new Map();
  for (const d of e) {
    const v = a(d)?.trim() ?? "", m = l.get(v);
    m ? m.push(d) : l.set(v, [d]);
  }
  const o = [...l].map(([d, v]) => ({
    title: d,
    rows: [...v.filter(t), ...v.filter((m) => !t(m))]
  }));
  return o.length === 1 && o[0].title === "" ? o : o.map((d) => d.title ? d : { ...d, title: "Other" }).sort((d, v) => d.title === "Other" ? 1 : v.title === "Other" ? -1 : d.title.localeCompare(v.title));
}
function Il(e) {
  return e.length < 2 ? e[0] ?? "" : e.slice(0, -1).join(", ") + " and " + e[e.length - 1];
}
const ef = {
  class: "work-stack work-plugins",
  "aria-label": "Plugins editor"
}, tf = {
  key: 0,
  class: "kx-err",
  role: "alert"
}, af = {
  key: 1,
  class: "work-notice",
  role: "status"
}, lf = {
  key: 2,
  class: "work-muted work-small",
  role: "status"
}, of = {
  key: 3,
  class: "kx-loading"
}, nf = { class: "work-stack work-tight" }, sf = { key: 0 }, rf = { key: 0 }, df = { key: 1 }, uf = { key: 2 }, cf = {
  key: 3,
  class: "work-block work-error"
}, vf = { class: "work-stack work-tight" }, ff = { key: 0 }, mf = { key: 1 }, pf = { key: 2 }, gf = {
  key: 3,
  class: "work-small"
}, hf = {
  key: 4,
  class: "work-small"
}, bf = {
  key: 5,
  class: "work-small"
}, yf = { class: "work-row" }, kf = ["aria-label"], wf = ["disabled", "schema", "config", "choices", "onConfigChanged", "onValidityChanged", "onVnodeBeforeUnmount"], $f = {
  key: 1,
  role: "alert",
  class: "kx-err"
}, Vf = {
  key: 2,
  role: "status",
  class: "work-muted work-small"
}, xf = { class: "work-row" }, Cf = {
  key: 2,
  class: "work-stack work-tight"
}, Sf = {
  key: 3,
  class: "work-muted work-small"
}, Tf = { class: "work-stack work-tight" }, If = { key: 0 }, Df = { key: 1 }, Uf = { key: 2 }, Af = { key: 3 }, Io = /* @__PURE__ */ ge({
  __name: "PluginsEditor",
  props: {
    boardId: {},
    draft: {},
    schema: {},
    options: {},
    configs: {},
    disabled: { type: Boolean },
    activationLocked: { type: Boolean },
    filters: {},
    pack: {}
  },
  emits: ["configured", "refresh", "review", "upgrade", "validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = z(""), d = z(""), v = z(""), m = z({}), g = tl(ll, void 0), i = z(/* @__PURE__ */ new Set()), c = z({}), u = zo("wc-schema-form"), I = z({}), h = { Enabled: "success", Available: "secondary", "Setting up": "info", "Update pending": "info", "Catching up": "info", "Turns on when applied": "info", "Turns off when applied": "info" }, y = F(() => t.options.map((U) => {
      const $ = _(U.plugin), q = Qv(U, $), D = ee(U.plugin), H = $?.active === !0, ne = D && i.value.has(U.plugin) ? "Needs configuration" : D !== H ? D ? "Turns on when applied" : "Turns off when applied" : q?.status ?? (H ? $.lifecycle.state === "stale" ? "Update pending" : $.lifecycle.state !== "ready" ? "Setting up" : M($) ? "Catching up" : "Enabled" : "Available"), ye = h[ne] ?? (q?.kind === "missing" || q?.kind === "manifest" ? "danger" : "warn"), Ve = U.installed === !1 ? "Unavailable plugin" : U.title || "Unnamed plugin", He = D && te(U) && q?.kind !== "manifest" && q?.kind !== "missing", Ze = de(U.plugin).length > 0 && (D || H);
      return { plugin: U, current: $, issue: q, chosen: D, enabled: H, status: ne, severity: ye, title: Ve, configurable: He, filtered: Ze, needs: ie(U), usedBy: re(U.plugin) };
    })), p = F(() => _v(y.value, (U) => U.plugin.category, (U) => U.enabled)), k = F(() => !!o.value || t.disabled), T = F(() => k.value || t.activationLocked), V = {}, O = F(() => JSON.stringify({
      board_item_types: (t.draft.item_types ?? []).map((U) => ({ value: U.id, label: U.title || Oe(U.id) }))
    }));
    ke(() => y.value.some((U) => U.configurable), (U) => {
      U && u.load();
    }, { immediate: !0 });
    const R = F(() => {
      const U = t.filters;
      return U ? (t.draft.scopes ?? []).filter(($) => !U.some((q) => q.id === $ && t.options.some((D) => D.plugin === q.plugin))) : [];
    }), W = F(() => t.draft.plugins?.filter((U) => !t.options.some(($) => $.plugin === U.use)) ?? []), oe = F(() => !t.activationLocked && y.value.some((U) => U.chosen !== U.enabled));
    function Z(U) {
      return t.options.find(($) => $.plugin === U)?.title || "Another plugin";
    }
    function ie(U) {
      return U.requires.map(Z);
    }
    function re(U) {
      return [
        ...t.pack?.requires.includes(U) ? [t.pack.title] : [],
        ...t.options.filter(($) => $.requires.includes(U) && ee($.plugin)).map(($) => $.title || "Another plugin")
      ];
    }
    function de(U) {
      return (t.filters ?? []).filter(($) => $.plugin === U);
    }
    function ue(U, $) {
      const q = new Set(de(U).map((ne) => ne.id)), D = t.draft.scopes ?? [], H = [...D.filter((ne) => !q.has(ne)), ...$];
      (H.length !== D.length || H.some((ne) => !D.includes(ne))) && (t.draft.scopes = H);
    }
    function te(U) {
      return !!U.config_schema && Hl(U.config_schema).length > 0;
    }
    function M(U) {
      return Object.values(U.projections).some(($) => !$.parked && ($.bootstrapping || $.last_seq < t.schema.as_of));
    }
    function _(U) {
      return t.schema.plugins?.find(($) => $.plugin === U);
    }
    function L(U) {
      return _(U)?.active === !0;
    }
    function ee(U) {
      return t.draft.plugins?.some(($) => $.use === U) === !0;
    }
    function he(U, $) {
      return m.value[U] ?? !!$;
    }
    function xe(U, $) {
      m.value[U] = $, g?.choose("plugins", U, $);
    }
    ke(() => g?.selected.value, (U, $) => {
      for (const [q, D] of [[$, !1], [U, !0]])
        q?.startsWith("plugins/") && (m.value[q.slice(8)] = D);
    }, { immediate: !0 });
    function Ue(U, $) {
      const q = t.draft.plugins ?? [];
      $ && !ee(U) && (t.draft.plugins = [...q, { use: U }], t.options.some((D) => D.plugin === U && te(D)) && xe(U, !0)), $ || (t.draft.plugins = q.filter((D) => D.use !== U), delete t.configs[U], i.value.delete(U), l("validity", U, !0), ue(U, []));
    }
    function Ae(U, $) {
      Ue(U, !1), l("review", $.currentTarget);
    }
    function Se(U) {
      return t.configs[U] ?? _(U)?.config ?? V;
    }
    function we(U, $) {
      v.value = "", t.configs[U] = $;
    }
    function C(U) {
      delete t.configs[U], c.value[U] = (c.value[U] ?? 0) + 1;
    }
    function x(U, $) {
      I.value[U.plugin] = zi(U.config_schema ?? {}, $.errors), S(U.plugin, $.valid);
    }
    function S(U, $) {
      $ ? i.value.delete(U) : i.value.add(U), l("validity", U, $ || !ee(U) || L(U) && !t.configs[U]);
    }
    function w(U) {
      for (const $ of Object.values(_(U)?.projections ?? {})) {
        const q = ao($);
        if (q) return q;
      }
    }
    async function P(U) {
      await Bo.confirm({
        header: "Reset background updates?",
        message: "The plugin rebuilds its data from current items or replays retained events.",
        acceptLabel: "Reset background updates",
        rejectLabel: "Cancel"
      }) && await N(U);
    }
    async function N(U) {
      if (!k.value) {
        o.value = U, d.value = "", v.value = "";
        try {
          await Jt.configure(t.boardId, U), v.value = "Plugin recovery started.", l("configured");
        } catch ($) {
          d.value = rt($, "Could not recover the plugin.");
        } finally {
          o.value = "";
        }
      }
    }
    return (U, $) => (n(), f("section", ef, [
      d.value ? (n(), f("div", tf, E(d.value), 1)) : A("", !0),
      v.value ? (n(), f("p", af, E(v.value), 1)) : A("", !0),
      oe.value ? (n(), f("p", lf, "Plugin changes take effect after you review and apply them.")) : A("", !0),
      !e.options.length && !e.pack ? (n(), f("p", of, "No installed plugins are visible to you.")) : A("", !0),
      e.pack ? (n(), K(Sl, {
        key: 4,
        title: "Pack",
        count: 1
      }, {
        default: j(() => [
          b(Tl, {
            title: e.pack.title,
            description: e.pack.description,
            "expand-label": "Details",
            open: he("pack", !1),
            "onUpdate:open": $[1] || ($[1] = (q) => m.value.pack = q)
          }, xa({
            status: j(() => [
              b(r(Xe), {
                class: "kx-tag-sm work-plugin-state",
                severity: e.pack.outdated ? "info" : "success",
                value: e.pack.outdated ? "Update available" : "Installed"
              }, null, 8, ["severity", "value"])
            ]),
            default: j(() => [
              $[7] || ($[7] = s("p", { class: "work-muted work-small" }, "The pack set up this board’s item types, workflow and views. Turning off a plugin it needs can remove parts of that setup.", -1)),
              b(Me, {
                class: "work-disclosure work-small",
                label: "Technical details"
              }, {
                default: j(() => [
                  s("dl", nf, [
                    s("div", null, [
                      $[4] || ($[4] = s("dt", null, "Pack ID", -1)),
                      s("dd", null, [
                        s("code", null, E(e.pack.id), 1)
                      ])
                    ]),
                    e.pack.version ? (n(), f("div", sf, [
                      $[5] || ($[5] = s("dt", null, "Installed version", -1)),
                      s("dd", null, E(e.pack.version), 1)
                    ])) : A("", !0),
                    $[6] || ($[6] = s("div", null, [
                      s("dt", null, "Pack tools"),
                      s("dd", null, [
                        s("code", null, "WorkPackPlan"),
                        G(", "),
                        s("code", null, "WorkPackApply")
                      ])
                    ], -1))
                  ])
                ]),
                _: 1
              })
            ]),
            _: 2
          }, [
            e.pack.requires.length ? {
              name: "meta",
              fn: j(() => [
                G("Needs " + E(r(Il)(e.pack.requires.map(Z))), 1)
              ]),
              key: "0"
            } : void 0,
            e.pack.outdated ? {
              name: "actions",
              fn: j(() => [
                b(r(Y), {
                  label: "Review update",
                  severity: "secondary",
                  outlined: "",
                  size: "small",
                  disabled: !e.pack.canUpgrade,
                  title: e.pack.upgradeReason,
                  onClick: $[0] || ($[0] = (q) => l("upgrade"))
                }, null, 8, ["disabled", "title"])
              ]),
              key: "1"
            } : void 0
          ]), 1032, ["title", "description", "open"])
        ]),
        _: 1
      })) : A("", !0),
      (n(!0), f(X, null, se(p.value, (q) => (n(), K(Sl, {
        key: q.title,
        title: q.title || void 0,
        count: q.title ? q.rows.length : void 0
      }, {
        default: j(() => [
          (n(!0), f(X, null, se(q.rows, ({ plugin: D, current: H, issue: ne, chosen: ye, status: Ve, severity: He, title: Ze, configurable: Dt, filtered: Ft, needs: Qe, usedBy: Lt }) => (n(), K(Tl, {
            key: D.plugin,
            "data-plugin": D.plugin,
            title: Ze,
            description: D.description,
            "expand-label": Dt || Ft ? "Configure" : "Details",
            "keep-mounted": ye,
            open: he(D.plugin, ne),
            "onUpdate:open": ($e) => xe(D.plugin, $e)
          }, xa({
            status: j(() => [
              b(r(Xe), {
                class: "kx-tag-sm work-plugin-state",
                severity: He,
                value: Ve
              }, null, 8, ["severity", "value"])
            ]),
            default: j(() => [
              ne ? (n(), K(r(jo), {
                key: 0,
                class: "work-plugin-issue",
                severity: "warn",
                closable: !1
              }, {
                default: j(() => [
                  s("div", vf, [
                    ne.kind === "degraded" ? (n(), f("p", ff, E(w(D.plugin) ?? "A background update reported an error."), 1)) : ne.kind === "reset" ? (n(), f("p", mf, "Background updates stopped" + E(w(D.plugin) ? ": " + w(D.plugin) : "."), 1)) : "cause" in ne && ne.cause ? (n(), f("p", pf, E(ne.cause), 1)) : A("", !0),
                    ne.kind === "configuration" ? (n(), f("p", gf, "Update the settings below, then review and apply your changes.")) : A("", !0),
                    ne.kind === "history" && ne.floor !== void 0 ? (n(), f("p", hf, "Earliest retained event sequence is " + E(ne.floor) + ".", 1)) : A("", !0),
                    ne.kind === "history" ? (n(), f("p", bf, "Ask the plugin maintainer to review the event projection’s start sequence. The plugin needs a declaration that can run with the retained history.")) : A("", !0),
                    s("div", yf, [
                      ne.kind === "setup" && H?.active ? (n(), K(r(Y), {
                        key: 0,
                        label: "Retry setup",
                        severity: "secondary",
                        outlined: "",
                        size: "small",
                        disabled: k.value,
                        onClick: ($e) => N(D.plugin)
                      }, null, 8, ["disabled", "onClick"])) : ne.kind === "provider" || ne.kind === "degraded" ? (n(), K(r(Y), {
                        key: 1,
                        label: "Check again",
                        severity: "secondary",
                        outlined: "",
                        size: "small",
                        onClick: $[2] || ($[2] = ($e) => l("refresh"))
                      })) : ne.kind === "reset" ? (n(), K(r(Y), {
                        key: 2,
                        label: "Reset background updates",
                        severity: "secondary",
                        outlined: "",
                        size: "small",
                        disabled: k.value,
                        onClick: ($e) => P(D.plugin)
                      }, null, 8, ["disabled", "onClick"])) : ne.kind === "missing" && ye ? (n(), K(r(Y), {
                        key: 3,
                        label: "Review references",
                        severity: "secondary",
                        outlined: "",
                        size: "small",
                        disabled: T.value,
                        onClick: ($e) => Ae(D.plugin, $e)
                      }, null, 8, ["disabled", "onClick"])) : A("", !0)
                    ])
                  ])
                ]),
                _: 2
              }, 1024)) : A("", !0),
              Dt ? (n(), f("section", {
                key: 1,
                class: "work-stack work-plugin-config",
                "aria-label": Ze + " settings"
              }, [
                r(u).state.value === "ready" ? (n(), f("wc-schema-form", {
                  key: c.value[D.plugin],
                  class: "work-config-widget",
                  disabled: k.value || void 0,
                  schema: JSON.stringify(D.config_schema),
                  config: JSON.stringify(Se(D.plugin)),
                  choices: O.value,
                  onConfigChanged: ($e) => we(D.plugin, r(Ka)($e)),
                  onValidityChanged: ($e) => x(D, r(Ka)($e)),
                  onVnodeBeforeUnmount: ($e) => x(D, { valid: !0, errors: {} })
                }, null, 40, wf)) : r(u).state.value === "failed" ? (n(), f("p", $f, [
                  $[8] || ($[8] = G("The configuration form is unavailable. ", -1)),
                  b(r(Y), {
                    label: "Reload configuration form",
                    severity: "secondary",
                    outlined: "",
                    size: "small",
                    onClick: $[3] || ($[3] = ($e) => r(u).load())
                  })
                ])) : (n(), f("p", Vf, "The configuration form is loading.")),
                s("div", xf, [
                  b(r(Y), {
                    label: "Restore saved settings",
                    severity: "secondary",
                    outlined: "",
                    size: "small",
                    disabled: !!o.value || e.disabled,
                    onClick: ($e) => C(D.plugin)
                  }, null, 8, ["disabled", "onClick"])
                ])
              ], 8, kf)) : A("", !0),
              Ft ? (n(), f("section", Cf, [
                $[9] || ($[9] = s("h4", null, "Filters", -1)),
                $[10] || ($[10] = s("p", { class: "work-muted work-small" }, "Choose which filters people can use to narrow down work on this board.", -1)),
                b(pt, {
                  label: "Available filters",
                  disabled: !!o.value || e.disabled || !ye,
                  options: de(D.plugin).map(($e) => ({ value: $e.id, label: $e.title })),
                  "model-value": e.draft.scopes?.filter(($e) => de(D.plugin).some((Ut) => Ut.id === $e)),
                  "onUpdate:modelValue": ($e) => ue(D.plugin, $e)
                }, null, 8, ["disabled", "options", "model-value", "onUpdate:modelValue"])
              ])) : A("", !0),
              !Dt && !Ft && !ne ? (n(), f("p", Sf, E(ye ? "This plugin has no settings for this board." : "Turn the plugin on to use it on this board."), 1)) : A("", !0),
              b(Me, {
                class: "work-disclosure work-small",
                label: "Technical details"
              }, {
                default: j(() => [
                  s("dl", Tf, [
                    s("div", null, [
                      $[11] || ($[11] = s("dt", null, "Plugin ID", -1)),
                      s("dd", null, [
                        s("code", null, E(D.plugin), 1)
                      ])
                    ]),
                    (H?.interface_version ?? D.interface_version) != null ? (n(), f("div", If, [
                      $[12] || ($[12] = s("dt", null, "Interface version", -1)),
                      s("dd", null, E(H?.interface_version ?? D.interface_version), 1)
                    ])) : A("", !0),
                    H?.version ? (n(), f("div", Df, [
                      $[13] || ($[13] = s("dt", null, "Active schema version", -1)),
                      s("dd", null, E(H.version), 1)
                    ])) : A("", !0),
                    D.installed ? (n(), f("div", Uf, [...$[14] || ($[14] = [
                      s("dt", null, "Configuration tool", -1),
                      s("dd", null, [
                        s("code", null, "WorkConfigurePlugin")
                      ], -1)
                    ])])) : A("", !0),
                    D.tools.length ? (n(), f("div", Af, [
                      $[15] || ($[15] = s("dt", null, "Plugin tools", -1)),
                      s("dd", null, [
                        (n(!0), f(X, null, se(D.tools, ($e) => (n(), f("code", {
                          key: $e,
                          class: "work-block"
                        }, E($e), 1))), 128))
                      ])
                    ])) : A("", !0),
                    (n(!0), f(X, null, se(H?.projections, ($e, Ut) => (n(), f("div", { key: Ut }, [
                      s("dt", null, E(r(Oe)(Ut)), 1),
                      s("dd", null, E(r(Zv)($e, e.schema.as_of)) + " · Indexed through " + E($e.last_seq) + " of " + E(e.schema.as_of) + " events.", 1)
                    ]))), 128))
                  ])
                ]),
                _: 2
              }, 1024)
            ]),
            _: 2
          }, [
            Qe.length || Lt.length || ye && I.value[D.plugin] ? {
              name: "meta",
              fn: j(() => [
                Qe.length ? (n(), f("span", rf, "Needs " + E(r(Il)(Qe)), 1)) : A("", !0),
                Qe.length && Lt.length ? (n(), f("span", df, " · ")) : A("", !0),
                Lt.length ? (n(), f("span", uf, "Used by " + E(r(Il)(Lt)), 1)) : A("", !0),
                ye && I.value[D.plugin] ? (n(), f("span", cf, E(I.value[D.plugin]), 1)) : A("", !0)
              ]),
              key: "0"
            } : void 0,
            ne?.kind !== "missing" ? {
              name: "actions",
              fn: j(() => [
                b(r(lt), {
                  "model-value": ye,
                  "aria-label": "Enable " + Ze,
                  disabled: T.value || !!D.problem && !ye,
                  "onUpdate:modelValue": ($e) => Ue(D.plugin, $e)
                }, null, 8, ["model-value", "aria-label", "disabled", "onUpdate:modelValue"])
              ]),
              key: "1"
            } : void 0
          ]), 1032, ["data-plugin", "title", "description", "expand-label", "keep-mounted", "open", "onUpdate:open"]))), 128))
        ]),
        _: 2
      }, 1032, ["title", "count"]))), 128)),
      W.value.length ? (n(), K(Sl, {
        key: 5,
        title: "Unavailable",
        count: W.value.length
      }, {
        default: j(() => [
          (n(!0), f(X, null, se(W.value, (q) => (n(), K(Tl, {
            key: q.use,
            title: "Unavailable plugin",
            description: "This board still references a plugin that is no longer installed."
          }, {
            status: j(() => [
              b(r(Xe), {
                class: "kx-tag-sm work-plugin-state",
                severity: "danger",
                value: "Not installed"
              })
            ]),
            actions: j(() => [
              b(r(Y), {
                label: "Review references",
                severity: "secondary",
                outlined: "",
                size: "small",
                disabled: T.value,
                onClick: (D) => Ae(q.use, D)
              }, null, 8, ["disabled", "onClick"])
            ]),
            _: 2
          }, 1024))), 128))
        ]),
        _: 1
      }, 8, ["count"])) : A("", !0),
      R.value.length ? (n(), K(Me, {
        key: 6,
        class: "work-settings-card work-disclosure",
        label: "Unavailable query filters"
      }, {
        default: j(() => [
          $[16] || ($[16] = s("p", { class: "work-muted" }, "These filters came from a plugin that is unavailable. Remove one to stop using it on this board.", -1)),
          (n(!0), f(X, null, se(R.value, (q, D) => (n(), K(r(Y), {
            key: q,
            label: "Remove unavailable filter " + (D + 1),
            severity: "secondary",
            text: "",
            onClick: (H) => e.draft.scopes = e.draft.scopes?.filter((ne) => ne !== q)
          }, null, 8, ["label", "onClick"]))), 128))
        ]),
        _: 1
      })) : A("", !0)
    ]));
  }
}), Ef = { class: "system-section-head" }, Of = { class: "system-section-head-text" }, Rf = {
  key: 0,
  class: "kx-head-actions"
}, Pf = /* @__PURE__ */ ge({
  __name: "SettingsSectionHead",
  props: {
    title: {},
    description: {}
  },
  setup(e) {
    return (a, t) => (n(), f("header", Ef, [
      s("div", Of, [
        s("h1", null, E(e.title), 1),
        s("p", null, E(e.description), 1)
      ]),
      a.$slots.actions ? (n(), f("div", Rf, [
        Be(a.$slots, "actions")
      ])) : A("", !0)
    ]));
  }
}), Nf = /* @__PURE__ */ ge({
  __name: "SettingsDraftActions",
  props: {
    busy: { type: Boolean },
    discardDisabled: { type: Boolean },
    reviewDisabled: { type: Boolean }
  },
  emits: ["discard", "review"],
  setup(e) {
    return (a, t) => (n(), f(X, null, [
      b(r(Xe), {
        severity: "warn",
        value: "Unsaved changes"
      }),
      b(r(Y), {
        label: "Discard",
        type: "button",
        severity: "secondary",
        outlined: "",
        disabled: e.busy || e.discardDisabled,
        onClick: t[0] || (t[0] = (l) => a.$emit("discard"))
      }, {
        icon: j(() => [
          b(r(ce), {
            icon: "tabler:restore",
            "aria-hidden": "true"
          })
        ]),
        _: 1
      }, 8, ["disabled"]),
      b(r(Y), {
        label: "Review changes",
        type: "button",
        disabled: e.busy || e.reviewDisabled,
        loading: e.busy,
        onClick: t[1] || (t[1] = (l) => a.$emit("review", l.currentTarget))
      }, null, 8, ["disabled", "loading"])
    ], 64));
  }
}), Mf = {
  key: 0,
  class: "kx-err",
  role: "alert"
}, Ff = ["config"], Lf = /* @__PURE__ */ ge({
  __name: "BoardShare",
  props: {
    board: {},
    busy: { type: Boolean }
  },
  emits: ["shared"],
  setup(e) {
    const a = e, t = z(!1), l = z(!1), o = z("");
    async function d() {
      const m = a.board;
      if (!(a.busy || l.value)) {
        l.value = !0, o.value = "";
        try {
          const g = await Pt("kickside-share");
          if (a.board.board_id !== m.board_id) return;
          g ? t.value = !0 : o.value = "Sharing is unavailable. Try opening it again.";
        } finally {
          l.value = !1;
        }
      }
    }
    ke(() => a.board.board_id, () => {
      t.value = !1, o.value = "";
    });
    const v = F(() => {
      const m = encodeURIComponent(a.board.board_id);
      return JSON.stringify({
        resource_id: a.board.board_id,
        title: a.board.title,
        access_url: "/api/v1/component-access/grants/" + m,
        share_url: "/api/v1/component-access/share/" + m
      });
    });
    return (m, g) => (n(), f(X, null, [
      b(r(Y), {
        label: "Share board",
        severity: "secondary",
        outlined: "",
        loading: l.value,
        disabled: e.busy,
        onClick: d
      }, {
        icon: j(() => [
          b(r(ce), {
            icon: "tabler:share",
            "aria-hidden": "true"
          })
        ]),
        _: 1
      }, 8, ["loading", "disabled"]),
      o.value ? (n(), f("p", Mf, E(o.value), 1)) : A("", !0),
      t.value ? (n(), f("kickside-share", {
        key: 1,
        config: v.value,
        onClose: g[0] || (g[0] = (i) => t.value = !1),
        onChanged: g[1] || (g[1] = (i) => m.$emit("shared"))
      }, null, 40, Ff)) : A("", !0)
    ], 64));
  }
}), Bf = {
  class: "work-stack",
  "aria-label": "Board visibility"
}, zf = { class: "work-stack work-tight" }, jf = {
  key: 0,
  class: "work-settings-list"
}, qf = { class: "work-row-main" }, Wf = { class: "work-small work-muted" }, Gf = { class: "work-row-control" }, Kf = { class: "work-row" }, Hf = /* @__PURE__ */ ge({
  __name: "VisibilityEditor",
  props: {
    draft: {},
    boardId: {}
  },
  emits: ["validity"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = F(() => t.draft.visibility), d = F(() => (t.draft.fields ?? []).filter((y) => y.form === "text" && (!y.cardinality || y.cardinality === "one") && y.type !== "rollup" && y.index !== "number" && y.config?.case !== "insensitive")), v = F(() => d.value.find((y) => y.code === o.value?.field)?.type !== "option");
    function m(y) {
      if (o.value?.levels.some((p) => p.id === y)) return "This level is already in use.";
    }
    function g(y) {
      o.value?.levels.push({ id: y, holders: [] });
    }
    function i(y) {
      if (!y) {
        delete t.draft.visibility;
        return;
      }
      const p = d.value.find((k) => k.code === y);
      t.draft.visibility = { field: y, levels: (p?.options ?? []).map((k) => ({ id: k.id, holders: [] })) };
    }
    function c(y, p) {
      const k = o.value?.levels.find((T) => T.id === y);
      k && (k.holders = p ?? []);
    }
    function u(y) {
      if (!y || typeof y != "object" || Array.isArray(y)) return !1;
      const p = Object.entries(y);
      if (p.length !== 1) return !1;
      const [k, T] = p[0];
      return ["group", "user", "service", "field"].includes(k) && typeof T == "string" && T.length > 0;
    }
    function I(y) {
      return !!y && typeof y == "object" && "field" in y && typeof y.field == "string" && (!("bypass" in y) || y.bypass === "admin") && "levels" in y && Array.isArray(y.levels) && y.levels.every((p) => !!p && typeof p == "object" && "id" in p && typeof p.id == "string" && p.id.length > 0 && "holders" in p && Array.isArray(p.holders) && p.holders.every(u));
    }
    function h(y) {
      if (y !== void 0 && !I(y)) return "Enter a field and levels with valid holder rules. Omit bypass or set it to admin.";
      t.draft.visibility = y;
    }
    return (y, p) => (n(), f("section", Bf, [
      p[6] || (p[6] = s("h3", { class: "work-group-title" }, "Board visibility", -1)),
      p[7] || (p[7] = s("p", { class: "work-small work-muted" }, "Restrict items by their visibility level. People still need access to the board.", -1)),
      s("label", zf, [
        p[4] || (p[4] = G("Visibility field ", -1)),
        b(r(ve), {
          "aria-label": "Visibility field",
          "model-value": o.value?.field ?? "",
          placeholder: "No additional restriction",
          options: [{ label: "No additional restriction", value: "" }, ...d.value.map((k) => ({ label: r(Ke)(k), value: k.code }))],
          optionLabel: "label",
          optionValue: "value",
          appendTo: "self",
          "onUpdate:modelValue": i
        }, null, 8, ["model-value", "options"])
      ]),
      o.value ? (n(), f(X, { key: 0 }, [
        o.value.levels.length ? (n(), f("div", jf, [
          (n(!0), f(X, null, se(o.value.levels, (k, T) => (n(), f("div", {
            key: k.id,
            class: "work-settings-row"
          }, [
            s("div", qf, [
              s("strong", null, E(d.value.find((V) => V.code === o.value.field)?.options?.find((V) => V.id === k.id)?.label || k.id), 1),
              s("p", Wf, "Level " + E(T + 1), 1)
            ]),
            s("div", Gf, [
              b(El, {
                "board-id": e.boardId,
                label: "Who can see these items",
                "model-value": k.holders,
                "onUpdate:modelValue": (V) => c(k.id, V),
                onValidity: p[0] || (p[0] = (V) => l("validity", V))
              }, null, 8, ["board-id", "model-value", "onUpdate:modelValue"])
            ])
          ]))), 128))
        ])) : A("", !0),
        v.value ? (n(), K(Ca, {
          key: o.value.field,
          action: "Add level",
          label: "New visibility level",
          validate: m,
          onAdd: g
        })) : A("", !0),
        s("label", Kf, [
          b(r(lt), {
            "model-value": o.value.bypass === "admin",
            "onUpdate:modelValue": p[1] || (p[1] = (k) => k ? o.value.bypass = "admin" : delete o.value.bypass)
          }, null, 8, ["model-value"]),
          p[5] || (p[5] = G(" Board administrators can see every level ", -1))
        ]),
        b(r(Y), {
          label: "Remove visibility restriction",
          severity: "secondary",
          text: "",
          onClick: p[2] || (p[2] = (k) => delete e.draft.visibility)
        })
      ], 64)) : A("", !0),
      b(Mt, {
        label: "Visibility rules",
        "model-value": o.value,
        shape: "object",
        example: { field: "visibility", levels: [{ id: "internal", holders: [] }], bypass: "admin" },
        commit: h,
        onValidity: p[3] || (p[3] = (k) => l("validity", k))
      }, null, 8, ["model-value"])
    ]));
  }
}), Jf = { class: "work-ia-section" }, Yf = {
  class: "work-settings-list",
  "aria-labelledby": "work-sharing-title"
}, Xf = { class: "work-settings-row" }, Zf = { class: "work-row-main" }, Qf = {
  key: 0,
  class: "work-muted work-small"
}, _f = {
  key: 0,
  class: "work-member-preview",
  "aria-label": "People and groups with direct access"
}, em = { class: "work-spacer" }, tm = {
  key: 1,
  class: "work-settings-row kx-err",
  role: "alert"
}, am = {
  key: 2,
  class: "work-settings-row work-muted work-small"
}, lm = {
  key: 3,
  class: "work-settings-row work-muted"
}, om = {
  key: 4,
  class: "work-settings-row"
}, im = {
  key: 5,
  class: "work-settings-row work-muted",
  role: "status"
}, nm = /* @__PURE__ */ ge({
  __name: "BoardAccessSettings",
  props: {
    boardId: {},
    draft: {},
    active: { type: Boolean },
    board: {},
    busy: { type: Boolean }
  },
  emits: ["validity"],
  setup(e) {
    const a = e, t = z(), l = z([]), o = F(() => t.value?.filter((p) => p.subject_type === "group").length ?? 0), d = F(() => (t.value?.length ?? 0) - o.value), v = F(() => [...t.value ?? []].sort((p, k) => +!!k.owner - +!!p.owner || k.access_mask - p.access_mask).slice(0, 6).map((p) => ({ ...p, permissions: u(p) }))), m = F(() => v.value.map((p) => ({ id: p.subject_id, kind: p.subject_type }))), { error: g, label: i } = Lo(() => a.boardId, m);
    function c(p) {
      return p.full_name || i({ id: p.subject_id, kind: p.subject_type, email: p.email });
    }
    function u(p) {
      return p.owner ? "Owner" : l.value.filter((k) => (p.access_mask & k.bit) === k.bit).map((k) => k.label).join(", ");
    }
    const I = z(!1), h = ia();
    async function y() {
      const p = h();
      I.value = !1;
      try {
        const [{ data: k }, T] = await Promise.all([
          Al.get("/api/v1/component-access/grants/" + encodeURIComponent(a.boardId)),
          Al.get("/api/v1/components/access-model")
        ]);
        if (!p()) return;
        if (!k?.success || !Array.isArray(k.access)) throw new Error("Grants unavailable");
        const V = k.access;
        t.value = V.filter((O) => O.subject_type === "user" || O.subject_type === "group"), l.value = T.data?.success && Array.isArray(T.data.capabilities) ? T.data.capabilities : [];
      } catch {
        p() && (t.value = void 0, I.value = !0);
      }
    }
    return Kl(() => h()), ke(() => [a.active, a.boardId], () => {
      a.active && y();
    }, { immediate: !0 }), (p, k) => (n(), f("section", Jf, [
      s("section", Yf, [
        s("div", Xf, [
          s("div", Zf, [
            k[1] || (k[1] = s("h3", {
              id: "work-sharing-title",
              class: "work-row-title"
            }, "Members and sharing", -1)),
            t.value ? (n(), f("p", Qf, E(d.value) + " " + E(d.value === 1 ? "person" : "people") + " and " + E(o.value) + " " + E(o.value === 1 ? "group" : "groups") + " with direct access", 1)) : A("", !0)
          ]),
          e.board ? (n(), K(Lf, {
            key: 0,
            board: e.board,
            busy: e.busy,
            onShared: y
          }, null, 8, ["board", "busy"])) : A("", !0)
        ]),
        v.value.length ? (n(), f("ul", _f, [
          (n(!0), f(X, null, se(v.value, (T) => (n(), f("li", {
            key: T.subject_type + T.subject_id,
            class: "work-settings-row"
          }, [
            b(r(ce), {
              icon: T.subject_type === "group" ? "tabler:users" : "tabler:user",
              "aria-hidden": "true"
            }, null, 8, ["icon"]),
            s("strong", em, E(c(T)), 1),
            T.permissions ? (n(), K(r(Xe), {
              key: 0,
              class: "kx-tag-sm",
              severity: "secondary",
              value: T.permissions
            }, null, 8, ["value"])) : A("", !0)
          ]))), 128))
        ])) : A("", !0),
        r(g) ? (n(), f("p", tm, E(r(g)), 1)) : A("", !0),
        t.value && t.value.length > v.value.length ? (n(), f("p", am, " See all " + E(t.value.length) + " people and groups under Share board. ", 1)) : t.value && !t.value.length ? (n(), f("p", lm, "No direct grants yet.")) : I.value ? (n(), f("div", om, [
          k[2] || (k[2] = s("p", {
            class: "work-spacer work-muted",
            role: "alert"
          }, "Member summary is unavailable.", -1)),
          b(r(Y), {
            label: "Reload members",
            severity: "secondary",
            text: "",
            onClick: y
          })
        ])) : t.value ? A("", !0) : (n(), f("p", im, "Loading members…"))
      ]),
      b(Me, {
        class: "work-disclosure work-visibility-disclosure",
        label: e.draft.visibility ? "Advanced · Item visibility rules set" : "Advanced · Item visibility"
      }, {
        default: j(() => [
          b(Hf, {
            "board-id": e.boardId,
            draft: e.draft,
            onValidity: k[0] || (k[0] = (T) => p.$emit("validity", T))
          }, null, 8, ["board-id", "draft"])
        ]),
        _: 1
      }, 8, ["label"])
    ]));
  }
}), sm = { class: "work-settings-row" }, rm = ["for"], dm = { class: "work-settings-row" }, um = { class: "work-row-main" }, cm = ["id"], vm = { class: "work-settings-grid" }, fm = { class: "work-stack work-tight" }, mm = { class: "work-stack work-tight" }, pm = ["value", "inert"], gm = {
  key: 1,
  class: "work-muted work-small"
}, hm = {
  key: 0,
  class: "work-settings-row"
}, bm = {
  key: 0,
  class: "kx-err",
  role: "alert"
}, ym = {
  key: 1,
  class: "work-muted work-small",
  role: "status"
}, km = {
  key: 1,
  class: "work-board-identity work-stack work-tight"
}, wm = { class: "work-stack work-tight" }, $m = { class: "work-stack work-tight" }, Vm = { class: "work-stack work-tight" }, xm = ["value", "inert"], Cm = {
  key: 1,
  class: "work-muted work-small"
}, Sm = { class: "work-row" }, Tm = { class: "work-row" }, Im = { class: "work-row work-board-title" }, Dm = {
  key: 1,
  class: "work-identity-actions"
}, Um = ["title"], Am = {
  key: 2,
  class: "kx-err work-inline",
  role: "alert"
}, Em = {
  key: 3,
  class: "work-muted work-small",
  role: "status"
}, Om = /* @__PURE__ */ ge({
  __name: "BoardIdentity",
  props: {
    board: {},
    boardApps: {},
    compact: { type: Boolean },
    detail: { type: Boolean },
    subtitle: {}
  },
  emits: ["saved", "dirty-change"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = z(!1), d = z(!1), v = z(""), m = z(""), g = z(""), i = z(""), c = z(!1), u = z(!1), I = z(""), h = z(""), y = F(() => t.board?.access?.admin === !0), p = gt(), k = gt(), T = z({ title: "", description: "", icon: "", app: "" }), V = F(() => [
      { id: "", title: "Default app" },
      ...t.boardApps ?? [],
      ...t.board?.ui_app && !t.boardApps?.some((M) => M.id === t.board?.ui_app) ? [{ id: t.board.ui_app, title: t.boardApps ? "Unavailable app" : "Configured board app", disabled: !0 }] : []
    ]), O = F(() => V.value.find((M) => M.id === i.value)?.title), R = F(() => !!t.boardApps?.length || !!t.board?.ui_app), W = F(() => ({
      title: t.board?.title ?? "",
      icon: t.board?.icon ?? "",
      description: t.board?.description ?? "",
      app: t.board?.ui_app ?? ""
    }));
    function oe() {
      T.value = W.value, v.value = W.value.title, g.value = W.value.icon, m.value = W.value.description, i.value = W.value.app;
    }
    function Z() {
      Pt("wc-icon-picker").then((M) => c.value = M);
    }
    function ie() {
      oe(), I.value = "", h.value = "", o.value = !0, Z();
    }
    const re = F(() => {
      const M = {};
      return v.value.trim() !== T.value.title && (M.title = v.value.trim()), m.value !== T.value.description && (M.description = m.value), g.value !== T.value.icon && (M.icon = g.value), i.value !== T.value.app && (M.ui_app = i.value), M;
    }), de = F(() => (t.detail || o.value) && Object.keys(re.value).length > 0);
    ke(W, () => {
      t.detail && !de.value && oe();
    }, { immediate: !0 }), ke(d, (M) => {
      M && Z();
    }), ke(y, (M) => {
      M || ue();
    }), ke(de, (M) => l("dirty-change", M));
    function ue() {
      o.value = !1, I.value = "", h.value = "", oe();
    }
    async function te() {
      if (!y.value || !t.board || u.value || !v.value.trim()) return;
      const M = re.value;
      if (!Object.keys(M).length) {
        o.value = !1, h.value = "Nothing changed.";
        return;
      }
      u.value = !0, I.value = "";
      try {
        const _ = await xt.updateBoard(t.board.board_id, M);
        v.value = v.value.trim(), T.value = { title: v.value, description: m.value, icon: g.value, app: i.value }, o.value = !1, h.value = _.status === "unchanged" ? "Nothing changed." : "Board saved.", l("saved");
      } catch (_) {
        I.value = rt(_, "Could not save the board.");
      } finally {
        u.value = !1;
      }
    }
    return (M, _) => e.detail ? (n(), f("form", {
      key: 0,
      class: "work-board-identity",
      "aria-label": "Edit board details",
      onSubmit: Pe(te, ["prevent"])
    }, [
      s("div", sm, [
        s("label", {
          for: r(p),
          class: "work-row-main work-row-title"
        }, "Board name", 8, rm),
        b(r(Ie), {
          id: r(p),
          modelValue: v.value,
          "onUpdate:modelValue": _[0] || (_[0] = (L) => v.value = L),
          required: "",
          disabled: u.value || !y.value
        }, null, 8, ["id", "modelValue", "disabled"])
      ]),
      s("div", dm, [
        s("div", um, [
          s("h3", {
            class: "work-row-title",
            id: r(k)
          }, "Board app", 8, cm),
          _[9] || (_[9] = s("p", { class: "work-muted work-small" }, "Opens the board from Work navigation.", -1))
        ]),
        b(r(ve), {
          modelValue: i.value,
          "onUpdate:modelValue": _[1] || (_[1] = (L) => i.value = L),
          "aria-labelledby": r(k),
          options: V.value,
          placeholder: O.value,
          optionLabel: "title",
          optionValue: "id",
          optionDisabled: "disabled",
          appendTo: "self",
          disabled: u.value || !y.value || !R.value
        }, null, 8, ["modelValue", "aria-labelledby", "options", "placeholder", "disabled"])
      ]),
      Be(M.$slots, "default"),
      b(Me, {
        open: d.value,
        "onUpdate:open": _[4] || (_[4] = (L) => d.value = L),
        class: "work-board-appearance",
        label: "Board description and icon"
      }, {
        default: j(() => [
          s("div", vm, [
            s("label", fm, [
              _[10] || (_[10] = G("Description", -1)),
              b(r(sa), {
                modelValue: m.value,
                "onUpdate:modelValue": _[2] || (_[2] = (L) => m.value = L),
                rows: "1",
                disabled: u.value || !y.value
              }, null, 8, ["modelValue", "disabled"])
            ]),
            s("div", mm, [
              _[11] || (_[11] = s("span", null, "Board icon", -1)),
              c.value ? (n(), f("wc-icon-picker", {
                key: 0,
                value: g.value,
                fallback: "tabler:layout-kanban",
                inert: u.value || !y.value || void 0,
                onSelect: _[3] || (_[3] = (L) => g.value = L.detail)
              }, null, 40, pm)) : (n(), f("p", gm, "The icon picker is unavailable."))
            ])
          ])
        ]),
        _: 1
      }, 8, ["open"]),
      de.value || I.value || h.value ? (n(), f("div", hm, [
        I.value ? (n(), f("p", bm, E(I.value), 1)) : h.value && !de.value ? (n(), f("p", ym, E(h.value), 1)) : A("", !0),
        de.value ? (n(), f(X, { key: 2 }, [
          b(r(Y), {
            label: "Save board details",
            type: "submit",
            size: "small",
            disabled: !v.value.trim() || u.value || !y.value,
            loading: u.value
          }, null, 8, ["disabled", "loading"]),
          b(r(Y), {
            label: "Cancel",
            type: "button",
            severity: "secondary",
            text: "",
            size: "small",
            disabled: u.value,
            onClick: ue
          }, null, 8, ["disabled"])
        ], 64)) : A("", !0)
      ])) : A("", !0)
    ], 32)) : (n(), f("div", km, [
      o.value ? (n(), f("form", {
        key: 0,
        class: "work-identity-edit",
        "aria-label": "Edit board",
        onClick: _[8] || (_[8] = Pe(() => {
        }, ["stop"])),
        onSubmit: Pe(te, ["prevent"])
      }, [
        s("label", wm, [
          _[12] || (_[12] = G("Title", -1)),
          b(r(Ie), {
            modelValue: v.value,
            "onUpdate:modelValue": _[5] || (_[5] = (L) => v.value = L),
            required: "",
            autofocus: "",
            disabled: u.value
          }, null, 8, ["modelValue", "disabled"])
        ]),
        s("label", $m, [
          _[13] || (_[13] = G("Description", -1)),
          b(r(sa), {
            modelValue: m.value,
            "onUpdate:modelValue": _[6] || (_[6] = (L) => m.value = L),
            rows: "1",
            disabled: u.value
          }, null, 8, ["modelValue", "disabled"])
        ]),
        s("div", Vm, [
          _[14] || (_[14] = s("span", null, "Board icon", -1)),
          c.value ? (n(), f("wc-icon-picker", {
            key: 0,
            value: g.value,
            fallback: "tabler:layout-kanban",
            inert: u.value || void 0,
            onSelect: _[7] || (_[7] = (L) => g.value = L.detail)
          }, null, 40, xm)) : (n(), f("p", Cm, "The icon picker is unavailable."))
        ]),
        s("div", Sm, [
          b(r(Y), {
            label: "Save",
            severity: "secondary",
            type: "submit",
            disabled: !v.value.trim() || u.value,
            loading: u.value,
            outlined: ""
          }, {
            icon: j(() => [
              b(r(ce), {
                icon: "tabler:device-floppy",
                "aria-hidden": "true"
              })
            ]),
            _: 1
          }, 8, ["disabled", "loading"]),
          b(r(Y), {
            label: "Cancel",
            severity: "secondary",
            disabled: u.value,
            onClick: ue,
            outlined: ""
          }, {
            icon: j(() => [
              b(r(ce), {
                icon: "tabler:x",
                "aria-hidden": "true"
              })
            ]),
            _: 1
          }, 8, ["disabled"])
        ])
      ], 32)) : (n(), f(X, { key: 1 }, [
        s("div", Tm, [
          s("div", Im, [
            e.board?.icon ? (n(), K(r(ce), {
              key: 0,
              icon: e.board.icon,
              "aria-hidden": "true"
            }, null, 8, ["icon"])) : A("", !0),
            (n(), K(Va(e.compact ? "h2" : "h1"), {
              class: dt(e.compact ? "kx-card-name" : "kx-title")
            }, {
              default: j(() => [
                G(E(e.board?.title || "Untitled board"), 1)
              ]),
              _: 1
            }, 8, ["class"]))
          ]),
          e.compact ? Be(M.$slots, "title-end", {}, void 0, void 0, 0) : A("", !0),
          e.compact ? (n(), f("span", Dm, [
            y.value ? (n(), K(r(Y), {
              key: 0,
              severity: "secondary",
              text: "",
              size: "small",
              onClick: Pe(ie, ["stop"]),
              "aria-label": "Edit board"
            }, {
              default: j(() => [
                b(r(ce), {
                  icon: "tabler:pencil",
                  "aria-hidden": "true"
                })
              ]),
              _: 1
            })) : A("", !0),
            Be(M.$slots, "actions")
          ])) : y.value ? (n(), K(r(Y), {
            key: 2,
            severity: "secondary",
            text: "",
            size: "small",
            onClick: Pe(ie, ["stop"]),
            "aria-label": "Edit board"
          }, {
            default: j(() => [
              b(r(ce), {
                icon: "tabler:pencil",
                "aria-hidden": "true"
              })
            ]),
            _: 1
          })) : A("", !0),
          e.compact ? A("", !0) : Be(M.$slots, "title-end", {}, void 0, void 0, 3)
        ]),
        !e.compact && (e.subtitle || e.board?.description) ? (n(), f("p", {
          key: 0,
          class: "kx-head-sub",
          title: e.subtitle || e.board?.description
        }, E(e.subtitle || e.board?.description), 9, Um)) : A("", !0)
      ], 64)),
      I.value ? (n(), f("p", Am, E(I.value), 1)) : A("", !0),
      h.value ? (n(), f("p", Em, E(h.value), 1)) : A("", !0)
    ]));
  }
}), Rm = { class: "work-ia-section work-ia-general" }, Pm = {
  class: "work-settings-list work-board-details",
  "aria-label": "Board details"
}, Nm = {
  key: 0,
  class: "work-settings-row"
}, Mm = { class: "work-settings-row" }, Fm = { class: "work-row-main" }, Lm = ["for"], Bm = { class: "work-muted work-small" }, zm = {
  class: "work-board-summary work-row work-wrap work-small",
  "aria-label": "Board summary"
}, jm = { class: "work-muted" }, qm = { key: 0 }, Wm = { key: 1 }, Gm = {
  key: 0,
  class: "kx-err",
  role: "alert"
}, Km = {
  key: 0,
  class: "work-stack work-tight"
}, Hm = {
  key: 0,
  class: "work-stack work-tight"
}, Jm = {
  key: 1,
  class: "work-muted"
}, Ym = { class: "work-stack work-tight" }, Xm = { class: "work-spacer" }, Zm = /* @__PURE__ */ ge({
  __name: "GeneralSettings",
  props: {
    draft: {},
    schema: {},
    board: {},
    boardApps: {},
    active: { type: Boolean },
    draftForm: {},
    disabled: { type: Boolean },
    packTitle: {},
    outdated: { type: Boolean },
    upgradeReason: {},
    canUpgrade: { type: Boolean },
    canInstall: { type: Boolean },
    packError: {}
  },
  emits: ["upgrade", "install", "retry", "saved", "share", "dirty-change"],
  setup(e) {
    const a = e, t = gt(), l = {
      comments_per_item: "Comments per item",
      audit: "Change history",
      audit_days: "Change history retention",
      interval_days: "Time-in-state history retention",
      trash_days: "Trash retention",
      tombstone_days: "Deletion record retention"
    }, o = F(() => Object.keys(l).filter((h) => a.draft.policy?.[h] !== void 0));
    function d(h) {
      const y = a.draft.policy?.[h];
      return h === "audit" ? y === "off" ? "Off" : "Track field changes" : h === "comments_per_item" ? y : y === 0 ? h === "audit_days" || h === "interval_days" ? "365 days" : "Clean up immediately" : y === 1 ? "1 day" : y + " days";
    }
    const v = z(), m = z(!1);
    let g = "";
    ke([() => a.active, () => a.board?.board_id, () => a.schema.generation], async ([h, y, p], k, T) => {
      if (!h || !y || g === y + "/" + p) return;
      v.value = void 0, m.value = !1;
      let V = !0;
      T(() => V = !1);
      try {
        const O = await Promise.all(Array.from(
          { length: Math.min(3, Math.max(0, p - 1)) },
          (R, W) => xt.schema(y, p - W - 1)
        ));
        V && (v.value = O, g = y + "/" + p);
      } catch {
        V && (m.value = !0);
      }
    }, { immediate: !0 });
    function i(h) {
      return JSON.stringify(h, (y, p) => p && typeof p == "object" && !Array.isArray(p) ? Object.fromEntries(Object.entries(p).sort(([k], [T]) => k.localeCompare(T))) : p);
    }
    function c(h, y) {
      if (!y) return ["Initial board setup"];
      const p = h.declaration, k = y.declaration, T = [], V = [
        ["Fields", p.fields, k.fields],
        ["Item types", p.item_types, k.item_types],
        ["Workflow", p.processes, k.processes],
        ["Links", p.relation_types, k.relation_types],
        ["Plugins and filters", [p.plugins, p.scopes], [k.plugins, k.scopes]],
        ["Item visibility", p.visibility, k.visibility],
        ["Board rules", p.policy, k.policy],
        ["Starting pack", h.pack, y.pack],
        ["Item key prefix", h.key_prefix, y.key_prefix]
      ];
      if (i(p.fields) !== i(k.fields)) {
        const R = p.fields?.filter((W) => !k.fields?.some((oe) => oe.code === W.code)) ?? [];
        R.length === 1 && T.push("Added " + Ke(R[0]));
      }
      const O = V.filter(([, R, W]) => i(R) !== i(W)).map(([R]) => R).filter((R) => R !== "Fields" || !T.length);
      return O.length && T.push(O.join(", ") + " updated"), T.length ? T : ["Board setup updated"];
    }
    const u = z(!1), I = F(() => {
      if (!v.value || a.schema.generation < 1) return [];
      const h = [a.schema, ...v.value];
      return h.slice(0, 3).map((y, p) => c(y, h[p + 1]));
    });
    return (h, y) => (n(), f("section", Rm, [
      s("section", Pm, [
        e.board ? (n(), f("div", Nm, [
          y[8] || (y[8] = s("div", { class: "work-row-main" }, [
            s("h3", { class: "work-row-title" }, "Board access"),
            s("p", { class: "work-muted work-small" }, "Give people and groups access to this board.")
          ], -1)),
          s("div", null, [
            b(r(Y), {
              label: "Share board",
              type: "button",
              severity: "secondary",
              outlined: "",
              onClick: y[0] || (y[0] = (p) => h.$emit("share"))
            }, {
              icon: j(() => [
                b(r(ce), {
                  icon: "tabler:share",
                  "aria-hidden": "true"
                })
              ]),
              _: 1
            })
          ])
        ])) : A("", !0),
        (n(), K(Om, {
          key: e.board?.board_id,
          board: e.board,
          "board-apps": e.boardApps,
          detail: "",
          onDirtyChange: y[2] || (y[2] = (p) => h.$emit("dirty-change", p)),
          onSaved: y[3] || (y[3] = (p) => h.$emit("saved"))
        }, {
          default: j(() => [
            s("div", Mm, [
              s("div", Fm, [
                s("label", {
                  class: "work-row-title",
                  for: r(t)
                }, "Item key prefix", 8, Lm),
                s("p", Bm, "Shown on items, for example " + E(e.draft.key_prefix || "WORK") + "-1.", 1)
              ]),
              b(r(Ie), {
                id: r(t),
                modelValue: e.draft.key_prefix,
                "onUpdate:modelValue": y[1] || (y[1] = (p) => e.draft.key_prefix = p),
                form: e.draftForm,
                disabled: e.disabled,
                "aria-label": "Item key prefix",
                required: "",
                pattern: "[A-Z][A-Z0-9]{1,9}",
                maxlength: "10"
              }, null, 8, ["id", "modelValue", "form", "disabled"])
            ])
          ]),
          _: 1
        }, 8, ["board", "board-apps"]))
      ]),
      s("section", zm, [
        s("p", jm, [
          e.board?.open_count !== void 0 && e.board.item_count !== void 0 ? (n(), f("span", qm, E(e.board.open_count) + " open · " + E(e.board.item_count) + " total · ", 1)) : A("", !0),
          G(" " + E(e.packTitle || "No pack installed"), 1),
          e.outdated ? (n(), f("span", Wm, " · Update available")) : A("", !0)
        ]),
        e.packError ? (n(), f("p", Gm, E(e.packError), 1)) : A("", !0),
        e.packError ? (n(), K(r(Y), {
          key: 1,
          label: "Reload packs",
          severity: "secondary",
          outlined: "",
          size: "small",
          onClick: y[4] || (y[4] = (p) => h.$emit("retry"))
        })) : A("", !0),
        e.packTitle ? e.outdated ? (n(), K(r(Y), {
          key: 3,
          label: "Update pack",
          severity: "secondary",
          outlined: "",
          size: "small",
          disabled: !e.canUpgrade,
          title: e.upgradeReason,
          onClick: y[6] || (y[6] = (p) => h.$emit("upgrade"))
        }, null, 8, ["disabled", "title"])) : A("", !0) : (n(), K(r(Y), {
          key: 2,
          label: "Install pack",
          severity: "secondary",
          outlined: "",
          size: "small",
          disabled: !e.canInstall,
          onClick: y[5] || (y[5] = (p) => h.$emit("install"))
        }, null, 8, ["disabled"]))
      ]),
      e.schema.pack ? (n(), K(Me, {
        key: 0,
        open: u.value,
        "onUpdate:open": y[7] || (y[7] = (p) => u.value = p),
        class: "work-disclosure work-small",
        label: "Technical details"
      }, {
        default: j(() => [
          u.value ? (n(), f("dl", Km, [
            s("div", null, [
              y[9] || (y[9] = s("dt", null, "Pack ID", -1)),
              s("dd", null, [
                s("code", null, E(e.schema.pack.id), 1)
              ])
            ]),
            s("div", null, [
              y[10] || (y[10] = s("dt", null, "Pack version", -1)),
              s("dd", null, E(e.schema.pack.version), 1)
            ]),
            y[11] || (y[11] = s("div", null, [
              s("dt", null, "Pack tools"),
              s("dd", null, [
                s("code", null, "WorkPackPlan"),
                G(", "),
                s("code", null, "WorkPackApply")
              ])
            ], -1))
          ])) : A("", !0)
        ]),
        _: 1
      }, 8, ["open"])) : A("", !0),
      b(Me, {
        class: "work-disclosure",
        label: "Recent setup changes"
      }, {
        default: j(() => [
          I.value.length ? (n(), f("ul", Hm, [
            (n(!0), f(X, null, se(I.value, (p, k) => (n(), f("li", { key: k }, E(p.join(" · ")), 1))), 128))
          ])) : (n(), f("p", Jm, E(m.value ? "Recent changes are unavailable." : v.value ? "No setup changes yet." : "Loading recent changes…"), 1))
        ]),
        _: 1
      }),
      o.value.length ? (n(), K(Me, {
        key: 1,
        class: "work-settings-card work-disclosure",
        label: "Advanced · Existing board overrides"
      }, {
        default: j(() => [
          y[12] || (y[12] = s("p", { class: "work-muted" }, "Clear an override to use the Work application default.", -1)),
          s("ul", Ym, [
            (n(!0), f(X, null, se(o.value, (p) => (n(), f("li", {
              key: p,
              class: "work-row work-wrap"
            }, [
              s("span", Xm, E(l[p]) + " · " + E(d(p)), 1),
              b(r(Y), {
                label: "Use default for " + l[p].toLowerCase(),
                disabled: e.disabled,
                size: "small",
                text: "",
                onClick: (k) => delete e.draft.policy[p]
              }, null, 8, ["label", "disabled", "onClick"])
            ]))), 128))
          ])
        ]),
        _: 1
      })) : A("", !0)
    ]));
  }
}), We = (e, a) => `${e} → ${a}`, Do = (e, a) => {
  const t = e.fields?.find((l) => l.code === a);
  return t ? Ke(t) : "Untitled field";
}, Uo = {
  comments_per_item: "Comments per item",
  stage_timeout: "Default attempt timeout",
  stage_max_visits: "Default maximum visits",
  audit: "Audit trail",
  audit_days: "Audit history",
  trash_days: "Keep trashed items",
  tombstone_days: "Keep deletion records",
  interval_days: "Keep state history"
};
function Ao(e, a) {
  if (a === void 0) return "Application default";
  if (e === "audit") return Oe(String(a));
  if (e === "stage_timeout") {
    const t = ga(String(a));
    if (t) return `${t.amount.toLocaleString()} ${t.amount === 1 ? t.unit.slice(0, -1) : t.unit}`;
  }
  if (e.endsWith("_days")) {
    const t = a === 0 && (e === "audit_days" || e === "interval_days") ? 365 : a;
    return `${t} ${t === 1 ? "day" : "days"}`;
  }
  return String(a);
}
function Qm(e, a) {
  const t = e.policy ?? {}, l = a.policy ?? {}, o = Object.keys(Uo).flatMap((m) => t[m] === l[m] ? [] : [`${Uo[m]} · ${We(Ao(m, t[m]), Ao(m, l[m]))}`]), d = (m) => m ? `${m.limit}${m.hard ? " (hard limit)" : ""}` : "No limit", v = /* @__PURE__ */ new Set([...Object.keys(t.wip ?? {}), ...Object.keys(l.wip ?? {})]);
  for (const m of v) {
    const g = d(t.wip?.[m]), i = d(l.wip?.[m]);
    if (g === i) continue;
    const c = (a.processes ?? []).flatMap((u) => u.states).find((u) => u.id === m) ?? (e.processes ?? []).flatMap((u) => u.states).find((u) => u.id === m);
    o.push(`${fe(c)} limit · ${We(g, i)}`);
  }
  return o;
}
function _m(e, a, t) {
  const l = e.visibility, o = a.visibility, d = [];
  l?.field !== o?.field && d.push(We(
    l ? Do(e, l.field) : "No additional restriction",
    o ? Do(a, o.field) : "No additional restriction"
  ));
  const v = l?.levels ?? [], m = o?.levels ?? [], g = new Set([...v, ...m].map((i) => i.id));
  for (const i of g) {
    const c = v.find((p) => p.id === i), u = m.find((p) => p.id === i);
    if (c && u && JSON.stringify(c.holders) === JSON.stringify(u.holders)) continue;
    const I = (p) => p.fields?.find((k) => k.code === p.visibility?.field)?.options?.find((k) => k.id === i)?.label, h = I(a) || I(e) || Oe(i), y = (p) => p ? p.holders.map(t).join(", ") || "No extra access" : "No level";
    d.push(`${h} · ${We(y(c), y(u))}`);
  }
  return l?.bypass !== o?.bypass && d.push(o?.bypass === "admin" ? "Board administrators can see every level." : "Visibility levels now apply to board administrators."), d;
}
const ha = {
  add: "Added",
  added: "Added",
  remove: "Removed",
  removed: "Removed",
  title: "Title",
  name: "Name",
  type: "Kind",
  form: "Stored value type",
  cardinality: "Values allowed",
  label: "Labels",
  index: "Search support",
  shape: "Settings changed",
  process: "Process",
  initial: "Starting state",
  migration: "Existing items",
  "options.add": "Choice added",
  "options.remove": "Choice removed",
  "options.change": "Choice updated",
  "state.add": "State added",
  "state.remove": "State removed",
  "state.map": "Move existing items",
  "state.kind": "State kind",
  "state.category": "State category",
  "state.change": "State settings updated",
  "state.name": "State name",
  "transition.add": "Transition added",
  "transition.remove": "Transition removed",
  "transition.change": "Transition settings updated",
  "transition.name": "Transition name",
  "views.remove": "Saved view removed",
  "automations.remove": "Automation removed",
  "automation.type": "Automation kind",
  invalid: "Invalid settings"
};
function ep(e, a, t) {
  const { what: l, detail: o, to: d } = e, m = `${t?.name || a?.name || "Untitled workflow"} · ${ha[l] ?? "Workflow changed"}`, g = l.startsWith("state.") ? a?.states.find((h) => h.id === o) : void 0, i = l.startsWith("state.") ? t?.states.find((h) => h.id === o) : void 0, c = l.startsWith("transition.") ? a?.transitions?.find((h) => h.id === o) : void 0, u = l.startsWith("transition.") ? t?.transitions?.find((h) => h.id === o) : void 0;
  let I = "";
  if (l === "state.map") I = We(fe(g), fe(t?.states.find((h) => h.id === d)));
  else if (l === "state.name") I = We(fe(g), fe(i));
  else if (l === "state.kind") I = `${fe(i)} · ${We(Ha(g?.kind), Ha(i?.kind))}`;
  else if (l === "state.category" && g && i) I = `${fe(i)} · ${We(Nt(g.category), Nt(i.category))}`;
  else if (i || g) I = fe(i ?? g);
  else if (l === "transition.name" && c && u) I = We(Ge(c), Ge(u));
  else if (u && c && u.to !== c.to) {
    const h = fe(a?.states.find((p) => p.id === c.to)), y = fe(t?.states.find((p) => p.id === u.to));
    return { title: m, details: [Ge(u), `Destination changes from ${h} to ${y}.`] };
  } else if (l === "transition.add" && u && t) {
    const h = u.from === "any" ? "Any state" : u.from.map((p) => fe(t.states.find((k) => k.id === p))).join(", "), y = fe(t.states.find((p) => p.id === u.to));
    return { title: m, details: [Ge(u), We(h, y), ...u.auto ? ["Runs automatically."] : []] };
  } else u ? I = Ge(u) : c ? I = Ge(c) : l === "initial" ? I = We(fe(a?.states.find((h) => h.id === a.initial)), fe(t?.states.find((h) => h.id === t.initial))) : l === "name" && (I = We(a?.name || "Untitled workflow", t?.name || "Untitled workflow"));
  return { title: m, details: I ? [I] : [] };
}
function tp(e, a, t, l) {
  const { code: o, what: d, detail: v } = e;
  if (o === "schema" || d === "visibility.remove")
    return d === "policy" ? { title: "Board limits and defaults", details: Qm(a, t) } : d.startsWith("visibility") ? { title: "Who can see items", details: _m(a, t, l) } : d === "key_prefix" ? { title: "Item key prefix", details: [We(a.key_prefix ?? "Default", t.key_prefix ?? "Default")] } : { title: { plugins: "Board plugins changed", scopes: "Saved query filters changed", "rollup.recompute": "Calculated totals will update" }[d] ?? "Board settings changed", details: [] };
  if (o.startsWith("process ")) {
    const u = o.slice(8);
    return ep(e, a.processes?.find((I) => I.id === u), t.processes?.find((I) => I.id === u));
  }
  if (o.startsWith("item_type ")) {
    const u = o.slice(10), I = a.item_types?.find((p) => p.id === u), h = t.item_types?.find((p) => p.id === u);
    return { title: `${h?.title || I?.title || "Item type"} · ${ha[d] ?? "Item type changed"}`, details: d === "title" ? [We(I?.title || "Untitled item type", h?.title || "Untitled item type")] : [] };
  }
  if (o.startsWith("relation ")) {
    const u = o.slice(9), I = a.relation_types?.find((p) => p.id === u), h = t.relation_types?.find((p) => p.id === u), y = d === "label" ? [We([I?.outward, I?.inward].filter(Boolean).join(" / "), [h?.outward, h?.inward].filter(Boolean).join(" / "))] : [];
    return { title: `${h?.outward || I?.outward || "Link type"} · ${ha[d] ?? "Link type changed"}`, details: y };
  }
  const m = t.fields?.find((u) => u.code === o), g = a.fields?.find((u) => m?.id !== void 0 ? u.id === m.id : u.code === (d.startsWith("renamed from ") ? d.slice(13) : o)), i = m ?? g;
  if (!i) return { title: ha[d] ?? "Board settings changed", details: [] };
  const c = `${Ke(i)} · ${d.startsWith("renamed from ") ? "Field key" : ha[d] ?? "Field settings changed"}`;
  if (d.startsWith("options.")) {
    const u = g?.options ?? [], I = m?.options ?? [], h = u.findIndex((O) => O.id === v), y = I.findIndex((O) => O.id === v), p = u[h], k = I[y], T = k?.label || p?.label || "Untitled choice", V = p && k && p.label !== k.label ? [] : [T];
    if (p && k) {
      p.label !== k.label && V.push(We(p.label || "Untitled choice", k.label || "Untitled choice")), p.category !== k.category && V.push(`Category · ${We(p.category ? Nt(p.category) : "None", k.category ? Nt(k.category) : "None")}`);
      const O = p.order ?? h + 1, R = k.order ?? y + 1;
      O !== R && V.push(`Order · ${We(O, R)}`), p.color !== k.color && V.push(`Color · ${We(p.color ?? "Default", k.color ?? "Default")}`);
    }
    return { title: c, details: V };
  }
  return d === "title" && g && m ? { title: c, details: [We(Ke(g), Ke(m))] } : { title: c, details: [] };
}
const ap = {
  key: 0,
  class: "work-settings-card work-schema-plan work-stack",
  "aria-label": "Schema review"
}, lp = { key: 0 }, op = { class: "work-row work-wrap" }, ip = { class: "work-muted" }, np = {
  key: 0,
  class: "work-stack work-tight",
  "aria-label": "Plugin configuration"
}, sp = {
  key: 1,
  class: "work-notice"
}, rp = {
  key: 2,
  class: "work-notice"
}, dp = {
  key: 3,
  class: "work-stack work-tight",
  "aria-label": "Reviewed Flow bindings"
}, up = { key: 4 }, cp = {
  key: 5,
  class: "work-settings-table"
}, vp = { key: 0 }, fp = /* @__PURE__ */ ge({
  __name: "SchemaReview",
  props: {
    boardId: {},
    original: {},
    declaration: {},
    plan: {},
    generation: {},
    follows: {},
    configCount: {},
    packReview: { type: Boolean },
    plugins: {},
    pluginConfigs: {}
  },
  setup(e) {
    const a = e, t = {}, l = F(() => a.original ?? t), o = F(() => a.declaration ?? t), d = F(() => (a.plugins ?? []).flatMap((O) => {
      if (!O.config_schema) return [];
      const R = a.pluginConfigs?.[O.plugin], W = !l.value.plugins?.some((Z) => Z.use === O.plugin) && o.value.plugins?.some((Z) => Z.use === O.plugin);
      if (!R && !W) return [];
      const oe = Hl(O.config_schema).map((Z) => {
        const ie = R?.[Z.key], re = Z.schema.items;
        if (Array.isArray(ie) && re && typeof re == "object" && re["x-choices"] === "board_item_types") {
          const de = ie.map((ue) => o.value.item_types?.find((te) => te.id === ue)?.title || Oe(String(ue)));
          return { title: Z.title, value: de.join(", ") || "Uses default" };
        }
        return ie === void 0 ? { title: Z.title, value: "Uses default" } : Z.schema.writeOnly || Z.schema.format === "password" || typeof ie == "object" ? { title: Z.title, value: "Set" } : { title: Z.title, value: typeof ie == "boolean" ? ie ? "On" : "Off" : String(ie) };
      });
      return oe.length ? [{ id: O.plugin, title: O.title || O.plugin, fields: oe }] : [];
    })), v = F(() => (o.value.processes ?? []).flatMap((O) => O.states.flatMap((R) => {
      const W = R.run?.flow_ref;
      return W ? [{ key: O.id + ":" + R.id, process: O.name || "Untitled process", state: fe(R), reference: W }] : [];
    }))), m = z(/* @__PURE__ */ new Map());
    ke(v, async (O, R, W) => {
      const oe = /* @__PURE__ */ new Map();
      m.value = oe;
      let Z = !0;
      W(() => Z = !1), await Promise.all([...new Set(O.map((ie) => ie.reference.id))].map(async (ie) => {
        try {
          const re = (await zl.title(ie))?.trim();
          Z && re && !ji(re) && m.value.set(ie, re);
        } catch {
          Z && m.value.set(ie, "Flow title unavailable");
        }
      }));
    }, { immediate: !0 });
    const g = F(() => [l.value, o.value].flatMap((O) => (O.visibility?.levels ?? []).flatMap((R) => R.holders.flatMap((W) => "group" in W ? [{ kind: "group", id: W.group }] : "user" in W ? [{ kind: "user", id: W.user }] : [])))), i = Lo(() => a.boardId ?? "", g);
    function c(O) {
      if ("user" in O) return i.label({ kind: "user", id: O.user });
      if ("group" in O) return i.label({ kind: "group", id: O.group });
      if ("field" in O) {
        const R = o.value.fields?.find((W) => W.code === O.field) ?? l.value.fields?.find((W) => W.code === O.field);
        return R ? Ke(R) : "People from a field";
      }
      return "Service";
    }
    const u = (O) => O.map((R) => {
      const W = tp(R, l.value, o.value, c);
      if (R.what === "plugins") {
        const oe = new Set(l.value.plugins?.map((ie) => ie.use)), Z = new Set(o.value.plugins?.map((ie) => ie.use));
        for (const ie of a.plugins ?? [])
          oe.has(ie.plugin) !== Z.has(ie.plugin) && W.details.push((Z.has(ie.plugin) ? "Enable " : "Turn off ") + (ie.title || "an available plugin"));
      }
      if (R.what === "plugin.config") {
        const oe = a.plugins?.find((Z) => Z.plugin === R.code);
        return { change: R, title: (oe?.title || "Plugin") + " settings changed", details: [] };
      }
      return { change: R, ...W };
    }), I = F(() => u(a.plan?.changes.filter((O) => O.class !== "refused" && O.what !== "field.remove") ?? [])), h = F(() => u(a.plan?.refused.filter((O) => O.what !== "field.remove") ?? [])), y = F(() => {
      const O = a.plan?.migration;
      return !O || !h.value.length ? O : h.value.every((R) => R.change.what === "options.remove") ? "Add a new field with the choices you want to keep. Copy existing values into it before removing the old field." : h.value.every((R) => R.change.what === "state.remove") ? "Choose where existing items should move before removing their state." : O;
    }), p = {
      unchanged: ["No changes", "secondary"],
      cosmetic: ["Labels or settings", "secondary"],
      additive: ["New definitions", "success"],
      semantic: ["Affects existing items", "warn"],
      refused: ["Blocked", "danger"],
      initial: ["First setup", "secondary"]
    }, k = (O) => p[O]?.[0] ?? "Review needed", T = (O) => p[O]?.[1] ?? "secondary";
    function V(O) {
      const { detail: R, ...W } = O;
      return al(O.what === "invalid" || O.what.startsWith("views.") || O.what.startsWith("automation") ? O : W);
    }
    return (O, R) => e.plan ? (n(), f("section", ap, [
      !e.plan.changes.length && !e.plan.refused.length && !e.configCount && !e.packReview ? (n(), f("p", lp, "No changes to apply.")) : (n(), f(X, { key: 1 }, [
        s("header", op, [
          R[0] || (R[0] = s("h3", null, "Impact on this board", -1)),
          b(r(Xe), {
            class: "kx-tag-sm",
            severity: T(e.plan.class)
          }, {
            default: j(() => [
              G(E(k(e.plan.class)), 1)
            ]),
            _: 1
          }, 8, ["severity"])
        ]),
        s("p", ip, E(r(qi)[e.plan.class] || "Review the changes below."), 1),
        d.value.length ? (n(), f("section", np, [
          R[1] || (R[1] = s("h3", null, "Plugin configuration", -1)),
          (n(!0), f(X, null, se(d.value, (W) => (n(), f("div", {
            key: W.id
          }, [
            s("strong", null, E(W.title), 1),
            (n(!0), f(X, null, se(W.fields, (oe) => (n(), f("p", {
              key: oe.title
            }, E(oe.title) + " · " + E(oe.value), 1))), 128))
          ]))), 128))
        ])) : A("", !0),
        y.value ? (n(), f("p", sp, E(y.value), 1)) : e.follows.length ? (n(), f("p", rp, "Existing items in " + E(e.follows.join(", ")) + " will follow the updated workflow.", 1)) : A("", !0),
        v.value.length ? (n(), f("section", dp, [
          R[2] || (R[2] = s("h3", null, "Flow bindings", -1)),
          (n(!0), f(X, null, se(v.value, (W) => (n(), f("p", {
            key: W.key
          }, [
            G(E(W.process) + " / " + E(W.state) + " · ", 1),
            s("strong", null, E(m.value.get(W.reference.id) ?? "Published Flow") + " · v" + E(W.reference.version), 1)
          ]))), 128)),
          R[3] || (R[3] = s("p", { class: "work-muted work-small" }, "New entries use these exact published versions. Before replacing a binding, stop new entries, let existing runs and deliveries finish, pause the old launcher, save, then resume entries.", -1))
        ])) : A("", !0),
        Be(O.$slots, "default"),
        h.value.length ? (n(), f("h3", up, "Blocked changes")) : A("", !0),
        (n(!0), f(X, null, se(h.value, (W, oe) => (n(), K(r(jo), {
          key: oe,
          severity: "error",
          role: "alert"
        }, {
          default: j(() => [
            s("strong", null, E(W.title), 1),
            (n(!0), f(X, null, se(W.details, (Z, ie) => (n(), f("p", { key: ie }, E(Z), 1))), 128)),
            s("p", null, E(V(W.change)), 1),
            b(Me, {
              class: "work-small",
              label: "Technical details"
            }, {
              default: j(() => [
                s("code", null, E(W.change.what), 1)
              ]),
              _: 2
            }, 1024)
          ]),
          _: 2
        }, 1024))), 128)),
        I.value.length ? (n(), f("table", cp, [
          R[4] || (R[4] = s("thead", null, [
            s("tr", null, [
              s("th", { scope: "col" }, "Change"),
              s("th", { scope: "col" }, "Impact")
            ])
          ], -1)),
          s("tbody", null, [
            (n(!0), f(X, null, se(I.value, (W, oe) => (n(), f("tr", { key: oe }, [
              s("td", null, [
                s("strong", null, E(W.title), 1),
                (n(!0), f(X, null, se(W.details, (Z, ie) => (n(), f("p", { key: ie }, E(Z), 1))), 128)),
                W.change.count ? (n(), f("p", vp, E(W.change.count) + " " + E(W.change.count === 1 ? "item" : "items"), 1)) : A("", !0)
              ]),
              s("td", null, [
                b(r(Xe), {
                  class: "kx-tag-sm",
                  severity: T(W.change.class)
                }, {
                  default: j(() => [
                    G(E(k(W.change.class)), 1)
                  ]),
                  _: 2
                }, 1032, ["severity"])
              ])
            ]))), 128))
          ])
        ])) : A("", !0)
      ], 64))
    ])) : A("", !0);
  }
}), mp = {
  class: "work-stack work-tight",
  "aria-label": "Pack resources"
}, pp = {
  key: 0,
  class: "work-muted work-small"
}, gp = {
  key: 0,
  class: "work-stack",
  "aria-label": "Pack conflicts"
}, hp = { class: "work-stack work-tight work-pack-review-field" }, bp = { class: "work-config-fields" }, yp = { class: "work-json-example" }, kp = { class: "work-json-example" }, wp = {
  key: 1,
  class: "work-stack",
  "aria-label": "Pack state maps"
}, $p = /* @__PURE__ */ ge({
  __name: "PackReview",
  props: {
    plan: {},
    request: {},
    original: {},
    plugins: {},
    disabled: { type: Boolean }
  },
  emits: ["change"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = F(() => [
      { label: "Saved views", entries: t.plan.views?.map((c) => ({ id: c.id, name: c.title || c.id })) },
      { label: "Automations", entries: t.plan.automations?.map((c) => ({ id: c.id, name: c.id })) },
      { label: "Traits", entries: t.plan.traits?.map((c) => ({ id: c, name: c })) },
      { label: "Required plugins", entries: t.plan.plugins?.map((c) => ({ id: c, name: t.plugins?.find((u) => u.plugin === c)?.title || c })) }
    ].filter((c) => c.entries?.length));
    function d(c) {
      return t.original.processes?.find((u) => u.id === c)?.name || Oe(c);
    }
    function v(c) {
      const [u, ...I] = c.split("."), h = I.join(".");
      return u === "processes" ? d(h) : u === "fields" ? t.original.fields?.find((y) => y.code === h)?.title || Oe(h) : u === "item_types" ? t.original.item_types?.find((y) => y.id === h)?.title || Oe(h) : Oe(u);
    }
    function m(c) {
      return JSON.stringify(c ?? null, null, 2);
    }
    function g(c, u) {
      (t.request.resolutions ??= {})[c] = u, l("change");
    }
    function i(c, u, I) {
      ((t.request.maps ??= {})[c] ??= {})[u] = I, l("change");
    }
    return (c, u) => (n(), f(X, null, [
      s("section", mp, [
        u[1] || (u[1] = s("h3", null, "Pack resources", -1)),
        s("p", null, [
          u[0] || (u[0] = G("Target version ", -1)),
          s("strong", null, E(e.plan.version), 1)
        ]),
        o.value.length ? (n(), f("p", pp, "Resources included in this plan.")) : A("", !0),
        (n(!0), f(X, null, se(o.value, (I) => (n(), f("div", {
          key: I.label
        }, [
          s("h4", null, E(I.label), 1),
          s("ul", null, [
            (n(!0), f(X, null, se(I.entries, (h) => (n(), f("li", {
              key: h.id
            }, E(h.name), 1))), 128))
          ])
        ]))), 128))
      ]),
      e.plan.conflicts.length ? (n(), f("section", gp, [
        u[4] || (u[4] = s("h3", null, "Local edits conflict", -1)),
        u[5] || (u[5] = s("p", { class: "work-muted work-small" }, "Choose which declaration to keep for each conflict, then review again.", -1)),
        (n(!0), f(X, null, se(e.plan.conflicts, (I) => (n(), f("div", {
          key: I.path,
          class: "work-stack work-tight"
        }, [
          s("label", hp, [
            G(E(v(I.path)), 1),
            b(r(ve), {
              "model-value": e.request.resolutions?.[I.path],
              "aria-label": "Resolution for " + v(I.path),
              disabled: e.disabled,
              appendTo: "self",
              placeholder: "Choose a resolution",
              optionLabel: "label",
              optionValue: "value",
              options: [{ label: "Keep local edits", value: "local" }, { label: "Use pack changes", value: "incoming" }],
              "onUpdate:modelValue": (h) => g(I.path, h)
            }, null, 8, ["model-value", "aria-label", "disabled", "onUpdate:modelValue"])
          ]),
          b(Me, {
            class: "work-json-disclosure",
            label: "Compare declarations"
          }, {
            default: j(() => [
              s("div", bp, [
                s("section", null, [
                  u[2] || (u[2] = s("h4", null, "Local edits", -1)),
                  s("pre", yp, E(m(I.local_value)), 1)
                ]),
                s("section", null, [
                  u[3] || (u[3] = s("h4", null, "Pack changes", -1)),
                  s("pre", kp, E(m(I.incoming)), 1)
                ])
              ])
            ]),
            _: 2
          }, 1024)
        ]))), 128))
      ])) : A("", !0),
      Object.keys(e.plan.maps).length ? (n(), f("section", wp, [
        u[6] || (u[6] = s("h3", null, "Required state maps", -1)),
        u[7] || (u[7] = s("p", { class: "work-muted work-small" }, "Review the proposed destinations for existing items. Each destination is editable.", -1)),
        (n(!0), f(X, null, se(e.plan.maps, (I, h) => (n(), f("div", {
          key: h,
          class: "work-stack"
        }, [
          s("h4", null, E(d(h)), 1),
          (n(!0), f(X, null, se(I, (y, p) => (n(), f("label", {
            key: p,
            class: "work-stack work-tight work-pack-review-field"
          }, [
            G("Move items from " + E(r(fe)(e.original.processes?.find((k) => k.id === h)?.states.find((k) => k.id === p))), 1),
            b(r(ve), {
              "model-value": e.request.maps?.[h]?.[p],
              "aria-label": "Move items from " + r(fe)(e.original.processes?.find((k) => k.id === h)?.states.find((k) => k.id === p)),
              disabled: e.disabled,
              appendTo: "self",
              optionLabel: "label",
              optionValue: "value",
              options: e.plan.declaration.processes?.find((k) => k.id === h)?.states.map((k) => ({ label: r(fe)(k), value: k.id })) ?? [],
              "onUpdate:modelValue": (k) => i(h, p, k)
            }, null, 8, ["model-value", "aria-label", "disabled", "options", "onUpdate:modelValue"])
          ]))), 128))
        ]))), 128))
      ])) : A("", !0)
    ], 64));
  }
});
function Vp(e) {
  const { schema: a, configs: t, busy: l } = e, { packs: o, loading: d, error: v, load: m, reset: g } = Wi(), i = F(() => o.value.filter(Gi)), c = F(() => o.value.map(Ki)), u = z(!1), I = z(""), h = F(() => c.value.find((U) => U.id === I.value && !U.disabled)), y = z(), p = z(), k = z(), T = z(!1), V = z(""), O = z(), R = z(""), W = F(() => O.value?.result), oe = F(() => W.value?.status === "pending" || W.value?.status === "running"), Z = F(() => !!y.value || e.schemaDirty()), ie = F(() => !l.value && !Z.value && !e.migrationPending() && !oe.value), re = F(() => T.value ? p.value : void 0), de = F(() => !!re.value && !!k.value && JSON.stringify(k.value.request) === JSON.stringify(y.value)), ue = F(() => e.canReview() && !e.migrationPending() && !l.value && de.value && re.value?.class !== "refused" && !re.value?.refused.length && p.value?.conflicts.every((U) => !!y.value?.resolutions?.[U.path])), te = F(() => i.value.find((U) => U.id === y.value?.pack)?.plugins.filter((U) => !a.value?.plugins?.some(($) => $.plugin === U.plugin && $.active)).map((U) => ({ use: U.plugin })) ?? []), M = F(() => i.value.find((U) => U.id === a.value?.pack?.id)?.title || "Installed pack"), _ = F(() => i.value.find((U) => U.id === a.value?.pack?.id)), L = F(() => !v.value && !!a.value?.outdated && c.value.some((U) => U.id === a.value?.pack?.id && !U.disabled)), ee = F(() => v.value ? "Reload packs to check available upgrades." : oe.value ? "Finish the current pack installation before upgrading." : L.value ? Z.value ? "Discard the current draft before upgrading." : e.migrationPending() ? "Finish the current migration before upgrading." : l.value ? "Wait for the current request to finish." : void 0 : "Install an available version of this pack to upgrade."), he = ia();
  function xe() {
    k.value = void 0;
  }
  function Ue() {
    he(), xe(), T.value = !1;
  }
  function Ae() {
    y.value = void 0, p.value = void 0, Ue();
  }
  function Se() {
    Ae(), g(), O.value = void 0, R.value = "";
  }
  function we() {
    V.value = "";
  }
  ke(t, (U) => {
    y.value && (Object.keys(U).length ? y.value.plugin_configs = aa(U) : delete y.value.plugin_configs);
  }, { deep: !0, flush: "sync" });
  async function C() {
    if (!y.value || l.value || !e.canReview()) return;
    const U = he(), $ = aa(y.value), q = JSON.stringify(y.value);
    l.value = !0, we(), e.clearSaved();
    try {
      const D = await Hi($, (H) => Jt.packPlan(e.boardId(), H));
      if (!U() || q !== JSON.stringify(y.value)) return;
      p.value = D.plan, T.value = !0, y.value = D.request, k.value = { request: aa(D.request), key: crypto.randomUUID() };
    } catch (D) {
      U() && (xe(), V.value = rt(D, "Could not review the pack."));
    } finally {
      l.value = !1;
    }
  }
  async function x() {
    if (!a.value?.pack || !ie.value || !L.value) return;
    const U = i.value.find(($) => $.id === a.value?.pack?.id);
    U && (y.value = fo(U, a.value.generation), e.openReview(), await C());
  }
  async function S() {
    const U = i.value.find(($) => $.id === I.value);
    !a.value || !U || !h.value || !ie.value || d.value || (y.value = fo(U, a.value.generation), u.value = !1, e.openReview(), await C());
  }
  async function w(U, $, q) {
    const D = e.boardId(), H = await Jt.packApply(D, U, $);
    e.boardId() === D && (O.value = { request: U, key: $, result: H, draft: q }, H.status === "done" && await e.applied(H.generation, q));
  }
  async function P() {
    if (!ue.value || !k.value) return !1;
    l.value = !0, we();
    try {
      return await w(aa(k.value.request), k.value.key, e.draftSnapshot()), !0;
    } catch (U) {
      return V.value = rt(U, "Could not apply the pack upgrade."), !1;
    } finally {
      l.value = !1;
    }
  }
  async function N() {
    const U = O.value;
    if (!U || l.value || !e.authorized()) return;
    const $ = e.boardId();
    l.value = !0, R.value = "";
    try {
      if (U.result.status === "failed") {
        await w(U.request, U.key, U.draft);
        return;
      }
      const q = await xt.packStatus($, U.result.operation_id);
      if (O.value !== U || e.boardId() !== $) return;
      U.result = { ...U.result, ...q }, q.status === "done" && await e.applied(U.result.generation, U.draft);
    } catch (q) {
      e.boardId() === $ && (R.value = rt(q, "Could not read the pack installation status."));
    } finally {
      l.value = !1;
    }
  }
  return {
    choices: c,
    loading: d,
    error: v,
    load: m,
    installing: u,
    installPack: I,
    installChoice: h,
    canManage: ie,
    title: M,
    installed: _,
    upgradeAvailable: L,
    upgradeReason: ee,
    request: y,
    preview: p,
    plan: re,
    reviewError: V,
    isReviewed: de,
    canApply: ue,
    plugins: te,
    result: W,
    inProgress: oe,
    operationError: R,
    install: S,
    upgrade: x,
    review: C,
    apply: P,
    checkInstallation: N,
    changed: xe,
    invalidate: Ue,
    clearReviewError: we,
    clear: Ae,
    reset: Se
  };
}
const xp = { class: "work-section-layout" }, Cp = { class: "kx-main" }, Sp = ["aria-label"], Tp = {
  key: 1,
  class: "kx-err work-alert-actions"
}, Ip = { role: "alert" }, Dp = {
  key: 2,
  class: "work-notice",
  role: "status"
}, Up = {
  key: 3,
  class: "kx-loading",
  role: "status"
}, Ap = {
  key: 4,
  class: "work-notice",
  role: "alert"
}, Ep = {
  key: 5,
  class: "work-settings-body"
}, Op = {
  key: 0,
  class: "work-notice work-stack work-tight",
  "aria-label": "Pack installation"
}, Rp = {
  key: 0,
  role: "status"
}, Pp = {
  key: 1,
  role: "status"
}, Np = { class: "work-small" }, Mp = {
  key: 2,
  class: "work-small"
}, Fp = {
  key: 3,
  class: "kx-err",
  role: "alert"
}, Lp = { key: 4 }, Bp = {
  key: 1,
  class: "work-notice",
  role: "alert"
}, zp = {
  key: 2,
  class: "work-notice"
}, jp = ["id"], qp = ["disabled", "inert"], Wp = {
  key: 3,
  class: "work-ia-section"
}, Gp = {
  key: 0,
  class: "work-muted"
}, Kp = {
  key: 5,
  class: "work-ia-section"
}, Hp = { class: "work-review-layout" }, Jp = { class: "work-muted" }, Yp = ["aria-busy"], Xp = {
  key: 0,
  role: "status"
}, Zp = {
  key: 1,
  role: "alert",
  class: "kx-err"
}, Qp = {
  key: 2,
  role: "alert"
}, _p = { key: 7 }, eg = { class: "work-dialog-actions" }, tg = {
  key: 3,
  class: "work-muted",
  role: "status"
}, ag = {
  key: 0,
  class: "work-muted",
  role: "status"
}, lg = {
  key: 1,
  class: "kx-err work-alert-actions"
}, og = { role: "alert" }, ig = {
  key: 0,
  class: "work-pack-unavailable work-block"
}, ng = {
  key: 3,
  class: "work-muted"
}, sg = { class: "work-dialog-actions" }, rg = /* @__PURE__ */ ge({
  __name: "BoardSettings",
  props: {
    boardId: {},
    embedded: { type: Boolean },
    focusBack: { type: Boolean },
    route: {}
  },
  emits: ["dirty-change", "navigate"],
  setup(e, { emit: a }) {
    const t = e, l = a, o = dn(), d = gt(), v = z();
    let m, g = "";
    const i = () => JSON.stringify([ht.value, Ae.value, ae.request, [...$e.value]]), c = F(() => ({
      value: "all-boards",
      label: t.embedded ? "All boards" : "Back to board",
      icon: t.embedded ? "tabler:table" : "tabler:layout-kanban"
    })), u = z();
    ke(u, (J) => {
      t.focusBack && J?.$el.querySelector(".kx-settings-rail-item")?.focus();
    }, { flush: "post", once: !0 });
    const I = [
      { heading: "Board setup", items: [
        { value: "Item types", label: "Item types", icon: "tabler:list-details" },
        { value: "Fields", label: "Fields", icon: "tabler:forms" },
        { value: "Links", label: "Links", icon: "tabler:link" },
        { value: "Workflow", label: "Workflow", icon: "tabler:route" }
      ] },
      { heading: "Management", items: [
        { value: "Access", label: "Access", icon: "tabler:users" },
        { value: "Plugins", label: "Plugins", icon: "tabler:puzzle" }
      ] }
    ], h = z("General"), y = {
      General: "general",
      "Item types": "items",
      Fields: "fields",
      Links: "links",
      Workflow: "workflow",
      Access: "access",
      Plugins: "plugins"
    }, p = z("");
    function k(J, B = "") {
      h.value = J, p.value = B ? y[J] + "/" + B : "";
    }
    function T(J, B = "") {
      k(J, B), t.route !== void 0 && l("navigate", [y[J], ...B ? [encodeURIComponent(B)] : []].join("/"));
    }
    function V(J, B, Q) {
      if (t.route === void 0 || y[h.value] !== J || !Q && p.value !== J + "/" + B) return;
      const Ce = ee.value?.declaration;
      (J === "items" ? Ce?.item_types?.some((Ee) => Ee.id === B) : J === "fields" ? Ce?.fields?.some((Ee) => Ee.code === B) : J === "links" ? Ce?.relation_types?.some((Ee) => Ee.id === B) : J === "plugins" ? Se.value?.schema_options.plugins.some((Ee) => Ee.plugin === B) : J === "workflow" && Ce?.processes?.some((Ee) => Ee.states.some((Re) => Ee.id + ".state." + Re.id === B) || Ee.transitions?.some((Re) => Ee.id + ".transition." + Re.id === B))) && T(h.value, Q ? B : "");
    }
    Po(ll, { selected: p, choose: V });
    function O(J) {
      if (J === c.value.value) {
        bi();
        return;
      }
      (J === "General" || I.some((B) => B.items.some((Q) => Q.value === J))) && T(J);
    }
    async function R() {
      T("Access"), await mt(), v.value?.focus();
    }
    const W = {
      General: "Manage the board name, item key prefix and app.",
      "Item types": "Choose the fields, parent relationships and workflow for each kind of work.",
      Fields: "Choose what information people can capture on items.",
      Links: "Configure link types and how they appear on related items.",
      Workflow: "Select a state or transition to edit how work moves.",
      Access: "Who can use this board?",
      Plugins: "Choose which plugins this board uses."
    }, oe = z(""), Z = z();
    function ie(J, B, Q) {
      Q.currentTarget instanceof HTMLElement && (Z.value = { section: J, type: B, opener: Q.currentTarget }, J === "Fields" && (oe.value = B.id), T(J));
    }
    function re(J) {
      const B = Z.value;
      if (!B) return;
      J !== void 0 && (B.type.process = J);
      const Q = B.type.id, Ce = ee.value?.declaration.item_types?.some((Je) => Je.id === Q);
      T("Item types", Ce ? Q : ""), Z.value = void 0, B.section === "Fields" && mt(() => B.opener.focus());
    }
    const de = z(!1), ue = z(""), te = z();
    ke(h, (J) => {
      v.value?.scrollTo({ top: 0 }), Z.value && J !== Z.value.section && (Z.value = void 0);
    });
    function M() {
      de.value = !1, ue.value = "", ae.clearReviewError(), Ea.value = !1, He.value = !1;
    }
    async function _(J) {
      dl.value && (!mi() || $e.value.size || (te.value = J, de.value = !0, Oa()));
    }
    const L = z(/* @__PURE__ */ new Set(["General"]));
    ke(h, (J) => L.value.add(J));
    const ee = z(), he = z(), xe = z(), Ue = z({}), Ae = z({}), Se = z(), we = z(!1), C = z(!0), x = z(!1), S = z(""), w = z(""), P = F(() => Ue.value.processes ?? []), N = F(() => we.value && ee.value ? [
      { heading: xe.value?.title || "Board settings", items: [{ value: "General", label: "General", icon: "tabler:settings" }] },
      ...I
    ] : []), U = z(), $ = z(!1), q = ia();
    async function D(J) {
      const B = q();
      $.value = !1;
      try {
        const Q = await xt.stateCounts(J);
        B() && (U.value = Q);
      } catch {
        B() && ($.value = !0, U.value = void 0);
      }
    }
    ke(h, (J) => {
      we.value && J === "Workflow" && D(t.boardId);
    });
    const H = z(), ne = z(), ye = z(""), Ve = z({}), He = z(!1), Ze = F(() => ae.request ? [] : Ji(H.value)), Dt = F(() => Ze.value.every((J) => J.resolution !== "keep") && (!Ze.value.some((J) => J.resolution === "drop") || He.value)), Ft = z([]), Qe = z(!1), Lt = z(0), $e = z(/* @__PURE__ */ new Set()), Ut = z(), lo = ia(), il = ia(), ht = F(() => ml(Ue.value, ee.value?.declaration ?? {})), oo = F(() => $e.value.size > 0 || !!ee.value && (JSON.stringify(ht.value) !== JSON.stringify(ml(ee.value.declaration, ee.value.declaration)) || Object.keys(Ae.value).length > 0)), Ua = F(() => !!he.value?.migration_error || xe.value?.status === "migrating"), $t = F(() => !!ee.value && !!he.value && ee.value.generation !== he.value.generation), nl = () => we.value && !$t.value && !$e.value.size, ae = Ii(Vp({
      boardId: () => t.boardId,
      schema: ee,
      configs: Ae,
      busy: x,
      schemaDirty: () => oo.value,
      migrationPending: () => Ua.value,
      canReview: nl,
      authorized: () => we.value,
      draftSnapshot: i,
      openReview: () => {
        te.value = void 0, de.value = !0;
      },
      clearSaved: () => {
        w.value = "";
      },
      applied: gi
    })), di = F(() => {
      const J = ee.value?.pack;
      if (J)
        return {
          id: J.id,
          version: J.version,
          title: ae.title,
          description: ae.installed?.description,
          requires: ae.installed?.requires ?? [],
          outdated: ee.value?.outdated,
          canUpgrade: ae.upgradeAvailable && ae.canManage,
          upgradeReason: ae.upgradeReason
        };
    }), Bt = F(() => ae.request ? ae.plan : H.value), sl = F(() => ae.request ? ae.reviewError : ue.value), rl = F(() => [...Ft.value, ...Bt.value?.refused ?? []]), Aa = F(() => !!ae.request || oo.value), dl = F(() => Aa.value && !(ae.inProgress && ae.request)), ul = z(!1), io = F(() => Aa.value || ul.value);
    ke(io, (J) => l("dirty-change", J), { immediate: !0, flush: "sync" });
    const ui = F(() => (!da.value.renamed.length || Ea.value) && nl() && !x.value && !Qe.value && !Ua.value && H.value && (H.value.changes.length > 0 || Object.keys(Ae.value).length > 0) && H.value.class !== "refused" && !H.value.refused.length && Dt.value && ne.value?.matches(ht.value, ee.value?.generation ?? -1, Ae.value, Ve.value)), no = F(() => ae.request ? ae.canApply : ui.value), so = F(() => ae.request ? ae.isReviewed : !!H.value), Ea = z(!1), da = F(() => {
      const J = ee.value?.declaration, B = [], Q = [];
      for (const Ce of P.value) {
        const Je = J?.item_types?.filter((Re) => Re.process === Ce.id) ?? [], Ee = J?.processes?.find((Re) => Re.id === Ce.id);
        for (const Re of Ee?.states ?? []) {
          const Yt = Ce.states.find((zt) => zt.id === Re.id);
          if (Yt && Yt.name === Re.name) continue;
          const fl = [...Bt.value?.refused ?? [], ...Bt.value?.changes ?? []].find((zt) => zt.code === "process " + Ce.id && zt.detail === Re.id && ["state.remove", "state.map"].includes(zt.what))?.count ?? Je.reduce((zt, ki) => zt + (U.value?.[ki.id]?.[Re.id] ?? 0), 0);
          fl && (Yt ? Q.push({ process: Ce, state: Re, name: fe(Yt), count: fl }) : B.push({ process: Ce, state: Re, count: fl }));
        }
      }
      return { removed: B, renamed: Q };
    });
    function ci(J, B, Q) {
      J.map = { ...J.map, [B]: Q }, Oa();
    }
    const ro = F(() => ae.preview?.declaration ?? ne.value?.declaration), vi = F(() => {
      const J = ro.value;
      return !Bt.value || !J ? [] : Yi(Bt.value, J).map((B) => J.processes?.find((Q) => Q.id === B)?.name || "Untitled process");
    });
    function bt() {
      Ft.value = [], il(), H.value = void 0, ne.value = void 0, ye.value = "", ae.invalidate();
    }
    ke([ht, Ae], () => {
      Ve.value = {}, He.value = !1, bt();
    }, { deep: !0, flush: "sync" });
    function fi(J, B) {
      Ve.value = { ...Ve.value, [J]: B }, He.value = !1, bt(), Oa();
    }
    ke(Aa, (J) => {
      J && (w.value = "");
    });
    function ua(J, B) {
      B ? $e.value.delete(J) : $e.value.add(J), bt();
    }
    function cl(J) {
      ae.clear(), Z.value = void 0, Lt.value++, ee.value = J, Ue.value = aa(J.declaration), Ae.value = {}, $e.value.clear(), bt();
    }
    async function ut(J = !1) {
      const B = lo();
      try {
        const [Q, Ce, Je] = await Promise.all([xt.schema(t.boardId, void 0, !0).catch((Re) => {
          if (Re instanceof Dl && Re.details?.code === "board_schema_missing") return { generation: 0, declaration: {}, compiled: {}, key_prefix: "", as_of: 0 };
          throw Re;
        }), xt.options(t.boardId), xt.boards()]);
        if (!B()) return;
        if (we.value = Ce.access.admin, Se.value = Ce, xe.value = Je.find((Re) => Re.board_id === t.boardId), !we.value) {
          ee.value = void 0, Ue.value = {}, bt();
          return;
        }
        S.value = "";
        const Ee = Xi(Q);
        he.value = Ee, m !== void 0 && Ee.generation >= m ? (m = void 0, g === i() && cl(Ee), g = "") : (J || !ee.value || !Aa.value && Ee.generation !== ee.value.generation) && cl(Ee), $t.value && bt(), await ae.load(B), B() && h.value === "Workflow" && D(t.boardId);
      } catch (Q) {
        if (!B()) return;
        Q instanceof Dl && (Q.status === 403 || Q.kind?.toLowerCase() === "permission_denied") && (we.value = !1), bt(), S.value = rt(Q, "Could not load board settings.");
      } finally {
        B() && (C.value = !1);
      }
    }
    function mi() {
      for (const J of Array.from(Ut.value?.elements ?? []))
        if ((J instanceof HTMLInputElement || J instanceof HTMLSelectElement || J instanceof HTMLTextAreaElement) && !(J.form !== Ut.value || J.closest('[style*="display: none"]:not(.p-accordioncontent)')) && !J.reportValidity()) {
          const Q = J.closest('.p-accordioncontent[style*="display: none"]')?.closest(".kx-disclosure")?.querySelector('.kx-disclosure-toggle[aria-expanded="false"]');
          return Q && (Q.click(), mt(() => J.reportValidity())), !1;
        }
      return !0;
    }
    async function Oa() {
      if (ae.request) return ae.review();
      if (!ee.value || x.value || !nl()) return;
      const J = il(), B = mo(ht.value, ee.value.generation, Ae.value, Ve.value);
      x.value = !0, ue.value = "", w.value = "";
      try {
        const Q = (B.declaration.processes ?? []).some((Je) => ee.value?.declaration.processes?.find((Ee) => Ee.id === Je.id)?.states.some((Ee) => Je.states.some((Re) => Re.id === Ee.id && Re.name !== Ee.name))), [Ce] = await Promise.all([
          Jt.plan(t.boardId, B),
          Q ? D(t.boardId) : void 0
        ]);
        if (Q && $.value) {
          bt(), ue.value = "Could not check which items use the renamed states. Check the impact again.";
          return;
        }
        if (!J() || $e.value.size || !B.matches(ht.value, ee.value.generation, Ae.value, Ve.value)) return;
        H.value = Ce, ne.value = B, ye.value = crypto.randomUUID(), de.value = !0;
      } catch (Q) {
        J() && (bt(), ue.value = rt(Q, "Could not review changes."), Ft.value = Zi(Q, ht.value));
      } finally {
        x.value = !1;
      }
    }
    async function pi() {
      if (!no.value) return;
      if (ae.request) {
        await ae.apply() && M();
        return;
      }
      if (!ne.value) return;
      x.value = !0, ue.value = "", w.value = "";
      const J = i();
      try {
        m = (await Jt.apply(t.boardId, ne.value, ye.value)).generation, g = J, await ut(), w.value = "Board changes applied.", M();
      } catch (B) {
        ue.value = rt(B, "Could not apply the board changes.");
      } finally {
        x.value = !1;
      }
    }
    async function gi(J, B) {
      B === i() && (m = J, g = B), await ut();
    }
    async function hi() {
      if (!x.value) {
        x.value = !0, S.value = "";
        try {
          const J = await Jt.resume(t.boardId);
          w.value = J.resumed ? "Migration resumes." : "Migration is already running.", await ut();
        } catch (J) {
          S.value = rt(J, "Could not resume migration.");
        } finally {
          x.value = !1;
        }
      }
    }
    async function Ra(J, B) {
      if (!ee.value || !we.value || x.value || Qe.value) return "Wait for the current change to finish.";
      if ($t.value) return "Discard the stale draft before removing a definition.";
      const Q = ee.value.generation, Ce = JSON.stringify(ht.value), Je = aa(Ue.value);
      Ta(Je, J, B), Qe.value = !0;
      try {
        const Ee = await Jt.plan(t.boardId, mo(ml(Je, ee.value.declaration), Q, Ae.value));
        if (!we.value || $t.value || ee.value.generation !== Q || JSON.stringify(ht.value) !== Ce) return "The draft changes during the check. Try the removal again.";
        const Re = Qi(Ee, J, B);
        if (Re) return Re;
        if (Ee.refused.some((Yt) => Yt.what !== "field.remove")) return "Resolve the blocked changes in your draft before removing this definition.";
      } catch (Ee) {
        return rt(Ee, "Could not check this removal.");
      } finally {
        Qe.value = !1;
      }
    }
    async function bi() {
      if (t.embedded) {
        o({ name: "boards" });
        return;
      }
      io.value && !await Bo.confirm({ header: "Discard changes?", message: "Your unsaved board settings will be discarded.", acceptLabel: "Discard", rejectLabel: "Keep editing" }) || o({ name: "board", board: t.boardId });
    }
    function yi() {
      m = void 0, he.value && cl(he.value), w.value = "", S.value = "", M();
    }
    ke(() => t.boardId, () => {
      ul.value = !1, m = void 0, ae.reset(), ee.value = void 0, he.value = void 0, xe.value = void 0, Ae.value = {}, $e.value.clear(), q(), U.value = void 0, oe.value = "", Z.value = void 0, L.value = /* @__PURE__ */ new Set(["General"]), k("General"), M(), we.value = !1, C.value = !0, ut(!0);
    }), ke([() => t.route, () => t.boardId], ([J]) => {
      if (J === void 0) return;
      const [B, Q] = J.split("/"), Ce = Object.keys(y).find((Ee) => y[Ee] === B) ?? "General";
      let Je = "";
      try {
        Q && (Je = decodeURIComponent(Q));
      } catch {
      }
      Ce === "Fields" && Je && p.value !== "fields/" + Je && (oe.value = ""), k(Ce, Je), L.value.add(Ce);
    }, { immediate: !0 });
    let vl = () => {
    };
    return ke(() => t.boardId, (J) => {
      vl(), vl = _i(`component.${J}`, () => {
        ut();
      });
    }, { immediate: !0 }), wi(ut), Kl(() => {
      vl(), lo(), il(), q(), ae.invalidate();
    }), (J, B) => (n(), f("section", {
      class: dt(["work-settings-shell work-ia", { "work-embedded": e.embedded }])
    }, [
      s("div", xp, [
        b(rn, {
          ref_key: "rail",
          ref: u,
          label: "Board settings sections",
          value: h.value,
          groups: N.value,
          "leading-item": c.value,
          "onUpdate:value": O
        }, null, 8, ["value", "groups", "leading-item"]),
        s("div", Cp, [
          s("div", {
            ref_key: "pane",
            ref: v,
            class: "kx-main-scroll work-settings-content",
            role: "region",
            "aria-label": h.value,
            tabindex: "-1"
          }, [
            we.value && ee.value ? (n(), K(Pf, {
              key: 0,
              title: h.value,
              description: W[h.value]
            }, xa({ _: 2 }, [
              dl.value || h.value === "Plugins" ? {
                name: "actions",
                fn: j(() => [
                  h.value === "Plugins" ? (n(), K(r(Y), {
                    key: 0,
                    label: "Refresh status",
                    severity: "secondary",
                    outlined: "",
                    disabled: x.value || C.value,
                    onClick: B[0] || (B[0] = (Q) => ut())
                  }, {
                    icon: j(() => [
                      b(r(ce), {
                        icon: "tabler:refresh",
                        "aria-hidden": "true"
                      })
                    ]),
                    _: 1
                  }, 8, ["disabled"])) : A("", !0),
                  dl.value ? (n(), K(Nf, {
                    key: 1,
                    busy: x.value,
                    "discard-disabled": Qe.value,
                    "review-disabled": Qe.value || Ua.value || $t.value || $e.value.size > 0,
                    onDiscard: yi,
                    onReview: _
                  }, null, 8, ["busy", "discard-disabled", "review-disabled"])) : A("", !0)
                ]),
                key: "0"
              } : void 0
            ]), 1032, ["title", "description"])) : A("", !0),
            S.value ? (n(), f("div", Tp, [
              s("p", Ip, E(S.value), 1),
              b(r(Y), {
                label: "Retry",
                severity: "secondary",
                outlined: "",
                onClick: B[1] || (B[1] = (Q) => ut())
              })
            ])) : A("", !0),
            w.value ? (n(), f("p", Dp, E(w.value), 1)) : A("", !0),
            C.value ? (n(), f("p", Up, "Loading board settings…")) : !we.value && !S.value ? (n(), f("p", Ap, "Ask a board administrator to grant you access to these settings.")) : A("", !0),
            we.value && ee.value ? (n(), f("div", Ep, [
              ae.result ? (n(), f("section", Op, [
                ae.result.status === "done" ? (n(), f("p", Rp, "Pack applied.")) : (n(), f("p", Pp, [
                  B[28] || (B[28] = G("Pack installation status ", -1)),
                  s("strong", null, E(r(Oe)(ae.result.status)), 1)
                ])),
                s("p", Np, [
                  B[29] || (B[29] = G("Operation ", -1)),
                  s("code", null, E(ae.result.operation_id), 1),
                  B[30] || (B[30] = G(" · Job ", -1)),
                  s("code", null, E(ae.result.job_id), 1)
                ]),
                ae.result.error_code ? (n(), f("p", Mp, [
                  B[31] || (B[31] = G("Error code ", -1)),
                  s("code", null, E(ae.result.error_code), 1)
                ])) : A("", !0),
                ae.operationError ? (n(), f("p", Fp, E(ae.operationError), 1)) : A("", !0),
                ae.inProgress || ae.result.status === "failed" ? (n(), f("div", Lp, [
                  b(r(Y), {
                    label: ae.inProgress ? "Check pack status" : "Retry pack installation",
                    severity: "secondary",
                    outlined: "",
                    loading: x.value,
                    disabled: x.value,
                    onClick: ae.checkInstallation
                  }, null, 8, ["label", "loading", "disabled", "onClick"])
                ])) : A("", !0)
              ])) : A("", !0),
              $t.value ? (n(), f("p", Bp, "Someone saved new settings while you were editing. Discard this draft to load their changes.")) : A("", !0),
              Ua.value ? (n(), f("div", zp, [
                s("p", null, E(he.value?.migration_error ? "Updating existing items paused." : "Updating existing items…"), 1),
                he.value?.migration_error ? (n(), K(Me, {
                  key: 0,
                  label: "Technical details"
                }, {
                  default: j(() => [
                    G(E(he.value.migration_error), 1)
                  ]),
                  _: 1
                })) : A("", !0),
                he.value?.migration_error ? (n(), K(r(Y), {
                  key: 1,
                  label: "Resume updating items",
                  severity: "secondary",
                  disabled: x.value,
                  outlined: "",
                  onClick: hi
                }, null, 8, ["disabled"])) : A("", !0)
              ])) : A("", !0),
              vt(b(Zm, {
                draft: Ue.value,
                schema: he.value ?? ee.value,
                board: xe.value,
                active: h.value === "General",
                "board-apps": Se.value?.schema_options.ui_apps,
                "draft-form": r(d),
                disabled: x.value || Qe.value,
                "pack-title": ee.value.pack ? ae.title : void 0,
                outdated: ee.value.outdated,
                "upgrade-reason": ae.upgradeReason,
                "can-upgrade": ae.upgradeAvailable && ae.canManage,
                "can-install": ae.canManage,
                "pack-error": ae.error,
                onUpgrade: ae.upgrade,
                onInstall: B[2] || (B[2] = (Q) => ae.installing = !0),
                onRetry: B[3] || (B[3] = (Q) => ae.load()),
                onDirtyChange: B[4] || (B[4] = (Q) => ul.value = Q),
                onSaved: B[5] || (B[5] = (Q) => ut()),
                onShare: R
              }, null, 8, ["draft", "schema", "board", "active", "board-apps", "draft-form", "disabled", "pack-title", "outdated", "upgrade-reason", "can-upgrade", "can-install", "pack-error", "onUpgrade"]), [
                [Vt, h.value === "General"]
              ]),
              s("form", {
                id: r(d),
                ref_key: "editor",
                ref: Ut,
                onSubmit: B[19] || (B[19] = Pe((Q) => _(), ["prevent"]))
              }, [
                (n(), f("fieldset", {
                  key: Lt.value,
                  class: "work-settings-fieldset",
                  disabled: x.value || Qe.value,
                  inert: x.value || Qe.value || void 0
                }, [
                  L.value.has("Item types") ? vt((n(), K(kd, {
                    key: 0,
                    class: "work-ia-section",
                    draft: Ue.value,
                    "guard-removal": Ra,
                    issues: rl.value,
                    onCreateField: B[6] || (B[6] = (Q, Ce) => ie("Fields", Q, Ce)),
                    onCreateWorkflow: B[7] || (B[7] = (Q, Ce) => ie("Workflow", Q, Ce))
                  }, null, 8, ["draft", "issues"])), [
                    [Vt, h.value === "Item types"]
                  ]) : A("", !0),
                  L.value.has("Fields") ? vt((n(), K(od, {
                    key: 1,
                    class: "work-ia-section",
                    "board-id": e.boardId,
                    "installed-types": Se.value?.schema_options.field_types,
                    draft: Ue.value,
                    compiled: ee.value.compiled,
                    "guard-removal": Ra,
                    issues: rl.value,
                    "item-type": oe.value,
                    "onUpdate:itemType": B[8] || (B[8] = (Q) => oe.value = Q),
                    "create-for-item-type": Z.value?.section === "Fields",
                    onCreated: B[9] || (B[9] = (Q) => re()),
                    onCancelCreation: B[10] || (B[10] = (Q) => re()),
                    onValidity: B[11] || (B[11] = (Q, Ce) => ua("fields:" + Q, Ce))
                  }, null, 8, ["board-id", "installed-types", "draft", "compiled", "issues", "item-type", "create-for-item-type"])), [
                    [Vt, h.value === "Fields"]
                  ]) : A("", !0),
                  L.value.has("Links") ? vt((n(), K(Rv, {
                    key: 2,
                    class: "work-ia-section",
                    draft: Ue.value,
                    "guard-removal": Ra
                  }, null, 8, ["draft"])), [
                    [Vt, h.value === "Links"]
                  ]) : A("", !0),
                  L.value.has("Workflow") ? vt((n(), f("section", Wp, [
                    $.value ? (n(), f("p", Gp, [
                      B[32] || (B[32] = G("Item counts are unavailable. ", -1)),
                      b(r(Y), {
                        label: "Reload counts",
                        text: "",
                        onClick: B[12] || (B[12] = (Q) => D(e.boardId))
                      })
                    ])) : A("", !0),
                    b(fv, {
                      "board-id": e.boardId,
                      draft: Ue.value,
                      "guard-removal": Ra,
                      issues: rl.value,
                      counts: U.value,
                      "count-types": ee.value.declaration.item_types,
                      guards: Se.value?.schema_options.guards,
                      "create-for-item-type": Z.value?.section === "Workflow",
                      "creation-opener": Z.value?.opener,
                      onCreated: re,
                      onCancelCreation: B[13] || (B[13] = (Q) => re()),
                      onValidity: B[14] || (B[14] = (Q, Ce) => ua("process:" + Q, Ce))
                    }, null, 8, ["board-id", "draft", "issues", "counts", "count-types", "guards", "create-for-item-type", "creation-opener"])
                  ], 512)), [
                    [Vt, h.value === "Workflow"]
                  ]) : A("", !0),
                  L.value.has("Access") ? vt((n(), K(nm, {
                    key: 4,
                    active: h.value === "Access",
                    "board-id": e.boardId,
                    draft: Ue.value,
                    board: xe.value,
                    busy: x.value,
                    onValidity: B[15] || (B[15] = (Q) => ua("visibility", Q))
                  }, null, 8, ["active", "board-id", "draft", "board", "busy"])), [
                    [Vt, h.value === "Access"]
                  ]) : A("", !0),
                  L.value.has("Plugins") ? vt((n(), f("section", Kp, [
                    b(Io, {
                      "board-id": e.boardId,
                      draft: Ue.value,
                      schema: he.value ?? ee.value,
                      options: Se.value?.schema_options.plugins ?? [],
                      filters: Se.value?.schema_options.scopes,
                      configs: Ae.value,
                      disabled: x.value,
                      pack: di.value,
                      onConfigured: B[16] || (B[16] = (Q) => {
                        bt(), ut();
                      }),
                      onRefresh: B[17] || (B[17] = (Q) => ut()),
                      onReview: _,
                      onUpgrade: ae.upgrade,
                      onValidity: B[18] || (B[18] = (Q, Ce) => ua("plugin:" + Q, Ce))
                    }, null, 8, ["board-id", "draft", "schema", "options", "filters", "configs", "disabled", "pack", "onUpgrade"])
                  ], 512)), [
                    [Vt, h.value === "Plugins"]
                  ]) : A("", !0)
                ], 8, qp))
              ], 40, jp),
              b(Ul, {
                visible: de.value,
                label: "Review changes",
                busy: x.value,
                "return-focus": te.value,
                class: "work-review-sheet",
                onClose: M
              }, {
                default: j(() => [
                  s("div", Hp, [
                    s("header", null, [
                      B[33] || (B[33] = s("h2", null, "Review changes", -1)),
                      s("p", Jp, E(xe.value?.title), 1)
                    ]),
                    s("div", {
                      class: "work-review-content work-stack",
                      "aria-busy": x.value
                    }, [
                      x.value ? (n(), f("p", Xp, E(Bt.value ? "Applying or checking changes…" : "Checking the impact on your board…"), 1)) : A("", !0),
                      sl.value ? (n(), f("p", Zp, E(sl.value), 1)) : A("", !0),
                      $t.value ? (n(), f("p", Qp, "The board changed while you were editing. Close this review and discard the draft to load the latest settings.")) : A("", !0),
                      de.value && !ae.request && (da.value.removed.length || da.value.renamed.length) ? (n(), K(hv, {
                        key: 3,
                        removed: da.value.removed,
                        renamed: da.value.renamed,
                        disabled: x.value || Qe.value,
                        confirmed: Ea.value,
                        "onUpdate:confirmed": B[20] || (B[20] = (Q) => Ea.value = Q),
                        onDestination: ci
                      }, null, 8, ["removed", "renamed", "disabled", "confirmed"])) : A("", !0),
                      de.value && Ze.value.length ? (n(), K(kn, {
                        key: 4,
                        removals: Ze.value,
                        original: ee.value.declaration,
                        draft: ht.value,
                        choices: Ve.value,
                        disabled: x.value,
                        "drop-confirmed": He.value,
                        "onUpdate:dropConfirmed": B[21] || (B[21] = (Q) => He.value = Q),
                        onChoose: fi
                      }, null, 8, ["removals", "original", "draft", "choices", "disabled", "drop-confirmed"])) : A("", !0),
                      de.value && ae.request && ae.plugins.length ? (n(), K(Io, {
                        key: 5,
                        "board-id": e.boardId,
                        draft: { plugins: ae.plugins },
                        schema: he.value ?? ee.value,
                        options: Se.value?.schema_options.plugins.filter((Q) => ae.plugins.some((Ce) => Ce.use === Q.plugin)) ?? [],
                        configs: Ae.value,
                        disabled: x.value,
                        "activation-locked": "",
                        onValidity: B[22] || (B[22] = (Q, Ce) => ua("pack-plugin:" + Q, Ce))
                      }, null, 8, ["board-id", "draft", "schema", "options", "configs", "disabled"])) : A("", !0),
                      de.value ? (n(), K(fp, {
                        key: 6,
                        "board-id": e.boardId,
                        original: ee.value.declaration,
                        declaration: ro.value,
                        plan: Bt.value,
                        follows: vi.value,
                        "config-count": Object.keys(Ae.value).length,
                        "plugin-configs": ne.value?.plugin_configs,
                        "pack-review": !!ae.preview,
                        plugins: Se.value?.schema_options.plugins
                      }, {
                        default: j(() => [
                          ae.preview && ae.request ? (n(), K($p, {
                            key: 0,
                            plan: ae.preview,
                            request: ae.request,
                            original: ee.value.declaration,
                            plugins: Se.value?.schema_options.plugins,
                            disabled: x.value,
                            onChange: ae.changed
                          }, null, 8, ["plan", "request", "original", "plugins", "disabled", "onChange"])) : A("", !0)
                        ]),
                        _: 1
                      }, 8, ["board-id", "original", "declaration", "plan", "follows", "config-count", "plugin-configs", "pack-review", "plugins"])) : A("", !0),
                      !x.value && !so.value && !$t.value && !sl.value ? (n(), f("p", _p, "Check the impact again before applying.")) : A("", !0)
                    ], 8, Yp),
                    s("footer", eg, [
                      b(r(Y), {
                        label: "Keep editing",
                        severity: "secondary",
                        outlined: "",
                        disabled: x.value,
                        onClick: M
                      }, null, 8, ["disabled"]),
                      so.value ? (n(), K(r(Y), {
                        key: 1,
                        label: "Apply changes",
                        disabled: !no.value,
                        loading: x.value,
                        onClick: pi
                      }, null, 8, ["disabled", "loading"])) : (n(), K(r(Y), {
                        key: 0,
                        label: "Check impact",
                        disabled: x.value || $t.value || !!$e.value.size,
                        onClick: Oa
                      }, null, 8, ["disabled"]))
                    ])
                  ])
                ]),
                _: 1
              }, 8, ["visible", "busy", "return-focus"]),
              Qe.value ? (n(), f("p", tg, "Checking what uses this setting…")) : A("", !0)
            ])) : A("", !0)
          ], 8, Sp)
        ])
      ]),
      we.value ? (n(), K(Ul, {
        key: 0,
        visible: ae.installing,
        label: "Install pack",
        busy: x.value,
        onClose: B[27] || (B[27] = (Q) => ae.installing = !1)
      }, {
        default: j(() => [
          ae.installing ? (n(), f("form", {
            key: 0,
            class: "work-dialog-box work-stack",
            onSubmit: B[26] || (B[26] = Pe(
              //@ts-ignore
              (...Q) => ae.install && ae.install(...Q),
              ["prevent"]
            ))
          }, [
            B[34] || (B[34] = s("h2", null, "Install a pack", -1)),
            B[35] || (B[35] = s("p", { class: "work-muted work-small" }, "Packs give an empty board a starting setup. Review checks whether this board is eligible.", -1)),
            ae.loading ? (n(), f("p", ag, "Loading packs…")) : ae.error ? (n(), f("div", lg, [
              s("p", og, E(ae.error), 1),
              b(r(Y), {
                label: "Reload packs",
                severity: "secondary",
                outlined: "",
                onClick: B[23] || (B[23] = (Q) => ae.load())
              })
            ])) : ae.choices.length ? (n(), K(r(Oi), {
              key: 2,
              modelValue: ae.installPack,
              "onUpdate:modelValue": B[24] || (B[24] = (Q) => ae.installPack = Q),
              "aria-label": "Pack to install",
              dataKey: "id",
              optionLabel: (Q) => [Q.title, Q.unavailable].filter(Boolean).join(". "),
              optionValue: "id",
              optionDisabled: "disabled",
              options: ae.choices
            }, {
              option: j(({ option: Q }) => [
                s("span", null, [
                  G(E(Q.title), 1),
                  Q.unavailable ? (n(), f("small", ig, E(Q.unavailable), 1)) : A("", !0)
                ])
              ]),
              _: 1
            }, 8, ["modelValue", "optionLabel", "options"])) : (n(), f("p", ng, "No available packs were found.")),
            s("footer", sg, [
              b(r(Y), {
                label: "Cancel",
                severity: "secondary",
                outlined: "",
                onClick: B[25] || (B[25] = (Q) => ae.installing = !1)
              }),
              b(r(Y), {
                type: "submit",
                label: "Review pack",
                disabled: !ae.installChoice || !ae.canManage || ae.loading || !!ae.error
              }, null, 8, ["disabled"])
            ])
          ], 32)) : A("", !0)
        ]),
        _: 1
      }, 8, ["visible", "busy"])) : A("", !0)
    ], 2));
  }
}), dg = /* @__PURE__ */ ge({
  __name: "SettingsRoot",
  setup(e) {
    const a = $i(), t = Vi();
    return Po(Wo, (l) => {
      a.value.embedded && l.name === "boards" ? t("back-to-boards", {}) : t("navigate", { route: un(l) });
    }), (l, o) => (n(), K(rg, {
      "board-id": r(a).boardId ?? "",
      embedded: r(a).embedded,
      "focus-back": r(a).focusBack,
      route: r(a).route,
      onNavigate: o[0] || (o[0] = (d) => r(t)("navigate", { route: d })),
      onDirtyChange: o[1] || (o[1] = (d) => r(t)("dirty-change", { dirty: d }))
    }, null, 8, ["board-id", "embedded", "focus-back", "route"]));
  }
}), Og = { rootComponent: dg, plugins: [xi] };
export {
  Og as config
};
