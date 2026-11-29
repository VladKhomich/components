import za from "primevue/config";
import Ia from "primevue/contextmenu";
import Dn from "primevue/menu";
import Ra from "primevue/portal";
import { renderSlot as yt, createCommentVNode as U, h as Nt, Teleport as Tt, ref as j, inject as Et, onMounted as Hn, onUnmounted as Aa, watch as se, createApp as Oa, defineComponent as Be, openBlock as b, createElementBlock as E, createElementVNode as Q, createVNode as J, unref as c, toDisplayString as he, createTextVNode as at, createBlock as G, createSlots as Un, withCtx as Ie, normalizeClass as Qe, Fragment as $e, renderList as Fe, computed as Y, onErrorCaptured as La, resolveDynamicComponent as Kn, mergeProps as Jn, shallowRef as be, onScopeDispose as ot, nextTick as Je, useId as Qt, normalizeStyle as ut, isMemoSame as Va, withDirectives as mt, vShow as Ct, withModifiers as vt, defineAsyncComponent as Ze, onDeactivated as qa, onActivated as Na, KeepAlive as Bt, shallowReactive as Ba, provide as Fa } from "vue";
import Le from "primevue/button";
import zt from "primevue/select";
import { addCollection as ja, Icon as qe } from "@iconify/vue";
import rt from "primevue/skeleton";
import { config as ln, addIcons as Wa, on as Ft, applyThemeMode as wt, host as Da, hostCss as Ha, loadCss as Ua, loadByTagName as Yn, api as Gn } from "@wippy-fe/proxy";
import Ka from "primevue/popover";
import { getActivePinia as Ja, createPinia as Ya, setActivePinia as Ga } from "pinia";
import Xa from "primevue/tab";
import Za from "primevue/tablist";
import Qa from "primevue/tabs";
const ei = "data-wippy-overlay-layer";
function Xn() {
  return typeof window < "u" && typeof window.document < "u";
}
function Zn() {
  return Xn() && typeof HTMLElement < "u" && "popover" in HTMLElement.prototype;
}
function ti() {
  return Zn() && typeof CSS < "u" && typeof CSS.supports == "function" && CSS.supports("anchor-name: --a") && CSS.supports("position-area", "bottom span-right") && CSS.supports("position-try-fallbacks", "flip-block") && CSS.supports("min-width", "min(anchor-size(width), 100vw)") && CSS.supports("max-width", "stretch");
}
const ni = /\bp-(?:select|multiselect|treeselect|cascadeselect)-overlay\b/;
let ai = 0;
const Pt = /* @__PURE__ */ new WeakMap();
function cn(e, t) {
  const n = e.style;
  n.setProperty("position", "fixed", "important"), n.setProperty("inset", "auto", "important"), n.setProperty("margin", "0", "important"), n.setProperty("position-anchor", t), n.setProperty("position-area", "bottom span-right"), n.setProperty("position-try-fallbacks", "flip-block, flip-inline, flip-block flip-inline"), n.setProperty("min-width", "min(anchor-size(width), 100vw)", "important"), n.setProperty("max-width", "stretch", "important");
}
function ii(e, t) {
  if (!ni.test(e.className))
    return;
  const n = e.style.cssText;
  cn(e, t), e.getAttribute("popover") !== "manual" && e.setAttribute("popover", "manual");
  try {
    e.matches(":popover-open") || e.showPopover();
  } catch {
  }
  if (!e.matches(":popover-open")) {
    e.removeAttribute("popover"), e.style.cssText = n;
    return;
  }
  if (!Pt.has(e)) {
    const a = new MutationObserver(() => {
      const o = e.style;
      (o.top !== "auto" || o.left !== "auto" || o.margin !== "0px" || o.getPropertyPriority("top") !== "important" || o.getPropertyPriority("left") !== "important" || o.getPropertyPriority("margin") !== "important" || o.getPropertyPriority("min-width") !== "important" || o.maxWidth !== "stretch" || o.getPropertyPriority("max-width") !== "important") && cn(e, t);
    });
    a.observe(e, { attributes: !0, attributeFilter: ["style"] }), Pt.set(e, a);
  }
}
function en(e) {
  const t = Pt.get(e);
  t && (t.disconnect(), Pt.delete(e));
}
function oi(e) {
  const t = e && typeof e.getRootNode == "function" ? e.getRootNode() : null;
  return t instanceof ShadowRoot ? t : null;
}
function jt(e) {
  e.style.top = "0px", e.style.left = "0px";
  const t = e.getBoundingClientRect();
  e.style.top = `${-window.scrollY - t.top}px`, e.style.left = `${-window.scrollX - t.left}px`;
}
const Mt = /* @__PURE__ */ new Set(), tn = /* @__PURE__ */ new WeakMap();
let un = !1, Wt = !1;
const dn = ["w-theme-dark", "w-theme-light"], xt = "data-wippy-theme-root", Dt = /* @__PURE__ */ new WeakMap();
function ri(e) {
  const t = [];
  let n = e ? e.parentNode : null;
  for (; n && n.nodeType === 1; )
    t.push(n), n = n.parentNode;
  return t;
}
function si(e, t, n) {
  const a = [...ri(t), n.host], o = () => {
    let s;
    for (const r of a) {
      if (dn.some((u) => r.classList.contains(u))) {
        s = r;
        break;
      }
      if (r.hasAttribute(xt))
        break;
    }
    for (const r of dn)
      e.classList.toggle(r, !!(s && s.classList.contains(r)));
    s ? e.setAttribute(xt, "") : e.removeAttribute(xt);
  };
  o();
  const i = new MutationObserver(o);
  for (const s of a)
    i.observe(s, { attributes: !0, attributeFilter: ["class", xt] });
  Dt.set(e, i);
}
function Qn(e) {
  Dt.get(e)?.disconnect(), Dt.delete(e);
}
function li() {
  Wt = !1;
  for (const e of Mt) {
    if (!e.isConnected) {
      for (const t of Array.from(e.children))
        t instanceof HTMLElement && en(t);
      Mt.delete(e), tn.get(e)?.disconnect(), Qn(e);
      continue;
    }
    e.childElementCount > 0 && jt(e);
  }
}
function fn() {
  Wt || (Wt = !0, requestAnimationFrame(li));
}
function ci(e) {
  const t = document.createElement("div");
  t.setAttribute(ei, "");
  const n = Zn();
  if (t.style.cssText = n ? "position:fixed;width:0 !important;height:0 !important;margin:0 !important;border:0 !important;padding:0 !important;background:transparent !important;color:inherit !important;overflow:visible !important;" : "position:fixed;top:0;left:0;width:0;height:0;", n && t.setAttribute("popover", "manual"), e.appendChild(t), n) {
    try {
      t.showPopover();
    } catch {
    }
    t.matches(":popover-open") || (t.removeAttribute("popover"), t.style.cssText = "position:fixed;top:0;left:0;width:0;height:0;");
  }
  jt(t);
  const a = new MutationObserver((o) => {
    const i = t.__wippyAnchorName;
    for (const s of o) {
      if (i)
        for (const r of Array.from(s.addedNodes))
          r instanceof HTMLElement && ii(r, i);
      for (const r of Array.from(s.removedNodes))
        r instanceof HTMLElement && en(r);
    }
    t.isConnected && t.childElementCount > 0 && jt(t);
  });
  return a.observe(t, { childList: !0 }), tn.set(t, a), Mt.add(t), un || (un = !0, window.addEventListener("scroll", fn, { capture: !0, passive: !0 }), window.addEventListener("resize", fn, { passive: !0 })), t;
}
function pn(e) {
  if (!(!e.hostRoot || e.layer) && (e.layer = ci(e.hostRoot), si(e.layer, e.$el, e.hostRoot), ti())) {
    const t = e.$el ? e.$el.parentElement : null;
    t && (e.anchorName = `--wippy-a-${++ai}`, e.anchorTrigger = t, t.style.setProperty("anchor-name", e.anchorName), e.layer.__wippyAnchorName = e.anchorName);
  }
}
function vn(e) {
  if (e.anchorTrigger && (e.anchorTrigger.style.removeProperty("anchor-name"), e.anchorTrigger = null), e.anchorName = null, e.layer) {
    for (const t of Array.from(e.layer.children))
      t instanceof HTMLElement && en(t);
    Mt.delete(e.layer), tn.get(e.layer)?.disconnect(), Qn(e.layer), e.layer.remove(), e.layer = null;
  }
}
let bn = !1;
function ui() {
  if (bn)
    return;
  const e = Dn;
  !e.methods || typeof e.methods.bindOutsideClickListener != "function" || (e.methods.bindOutsideClickListener = function() {
    this.outsideClickListener || (this.outsideClickListener = (t) => {
      const n = t.composedPath(), a = this.container && !n.includes(this.container), o = !(this.target && n.includes(this.target));
      this.overlayVisible && a && o ? this.hide() : !this.popup && a && o && (this.focusedOptionIndex = -1);
    }, document.addEventListener("click", this.outsideClickListener, !0));
  }, bn = !0);
}
let mn = !1;
function di() {
  if (mn)
    return;
  const e = Ia;
  !e.methods || typeof e.methods.bindOutsideClickListener != "function" || (e.methods.bindOutsideClickListener = function() {
    this.outsideClickListener || (this.outsideClickListener = (t) => {
      const n = t.composedPath(), a = this.container && !n.includes(this.container), o = this.visible ? !(this.target && n.includes(this.target)) : !0;
      a && o && this.hide();
    }, document.addEventListener("click", this.outsideClickListener, !0));
  }, mn = !0);
}
let hn = !1;
function fi() {
  if (hn)
    return;
  hn = !0;
  const e = Ra;
  e.computed = e.computed || {}, e.computed.inline = function() {
    return !!this.disabled || this.appendTo === "self";
  }, e.computed.resolvedTarget = function() {
    return this.appendTo == null || this.appendTo === "body" ? this.hostRoot ? this.layer : document.body : this.appendTo;
  }, e.data = function() {
    return { mounted: !1, hostRoot: null, layer: null, anchorName: null, anchorTrigger: null };
  }, e.mounted = function() {
    Xn() && (this.hostRoot = oi(this.$el), this.mounted = !0, this.hostRoot && (this.inline || pn(this), this.$watch("inline", (t) => {
      t ? vn(this) : pn(this);
    })));
  }, e.render = function() {
    return this.inline ? yt(this.$slots, "default", { key: 0 }) : this.mounted ? Nt(Tt, { key: 1, to: this.resolvedTarget || document.body }, [
      yt(this.$slots, "default")
    ]) : U("", !0);
  }, e.unmounted = function() {
    vn(this);
  };
}
const Ss = {
  install: (e) => {
    ui(), di(), fi(), e.use(za, { theme: "none" });
  }
};
var Ht = "data-wippy-visible";
function gn(e) {
  const t = e.getAttribute(Ht);
  return t === "true" ? !0 : t === "false" ? !1 : null;
}
var pi = Object.defineProperty, ea = (e) => {
  throw TypeError(e);
}, vi = (e, t, n) => t in e ? pi(e, t, { enumerable: !0, configurable: !0, writable: !0, value: n }) : e[t] = n, Ce = (e, t, n) => vi(e, typeof t != "symbol" ? t + "" : t, n), ta = (e, t, n) => t.has(e) || ea("Cannot " + n), bi = (e, t, n) => (ta(e, t, "read from private field"), n ? n.call(e) : t.get(e)), mi = (e, t, n) => t.has(e) ? ea("Cannot add the same private member more than once") : t instanceof WeakSet ? t.add(e) : t.set(e, n), hi = (e, t, n, a) => (ta(e, t, "write to private field"), t.set(e, n), n), gi = [
  "themeConfigUrl",
  "primeVueCssUrl",
  "markdownCssUrl",
  "iframeCssUrl"
], yi = [
  ":where([data-wippy-theme-root]).w-theme-light",
  ":where([data-wippy-theme-root]).w-theme-dark"
].join(`,
`);
function yn(e) {
  const t = e.startsWith("--") ? e : `--${e}`;
  return /^--[-\w\u0080-\uFFFF]+$/.test(t) ? t : null;
}
function ki(...e) {
  const t = /* @__PURE__ */ new Set();
  for (const n of e)
    if (n)
      for (const [a, o] of Object.entries(n)) {
        if ((a === "@light" || a === "@dark") && o && typeof o == "object") {
          for (const [s, r] of Object.entries(o)) {
            const u = typeof r == "string" ? yn(s) : null;
            u && t.add(u);
          }
          continue;
        }
        const i = typeof o == "string" ? yn(a) : null;
        i && t.add(i);
      }
  return [...t].sort();
}
function wi(e) {
  if (e.length === 0)
    return "";
  const t = e.map((n) => `  ${n}: inherit;`).join(`
`);
  return `${yi} {
${t}
}`;
}
function xi(e, t) {
  const n = wi(t);
  n && na(e, n, "@wippy-fe/css-variables-bridge");
}
function _i(e, t) {
  const a = (t ?? gi).map(async (o) => {
    const i = Ha[o];
    if (!i)
      return console.warn(`[wippy-fe/webcomponent-core] hostCss key "${o}" is undefined — skipping. Remove it from hostCssKeys if the CSS was removed.`), null;
    try {
      return await Ua(i);
    } catch (s) {
      return console.warn(`[wippy-fe/webcomponent-core] Failed to load hostCss "${o}" (${i}):`, s), null;
    }
  });
  return Promise.all(a).then((o) => {
    for (const i of o) {
      if (!i)
        continue;
      const s = document.createElement("style");
      s.textContent = i, s.setAttribute("role", "@wippy-fe/host-css"), e.appendChild(s);
    }
  });
}
function Ci(e, t) {
  const n = document.createElement("style");
  n.textContent = t, e.appendChild(n);
}
function na(e, t, n) {
  if (typeof CSSStyleSheet < "u" && "replaceSync" in CSSStyleSheet.prototype) {
    const o = new CSSStyleSheet();
    o.replaceSync(t), e.adoptedStyleSheets = [...e.adoptedStyleSheets, o];
    return;
  }
  const a = document.createElement("style");
  a.setAttribute("role", n), a.textContent = t, e.appendChild(a);
}
function Si(e, t) {
  na(e, t, "@wippy-fe/custom-css");
}
function aa(e) {
  return e.__wippyHost ?? null;
}
function Pi(e) {
  return e.replace(/-([a-z])/g, (t, n) => n.toUpperCase());
}
function Mi(e, t, n) {
  switch (n.type) {
    case "string":
      return { value: t };
    case "number": {
      const a = Number.parseFloat(t);
      return Number.isNaN(a) ? { value: void 0, error: `Invalid ${e}: expected a number` } : { value: a };
    }
    case "integer": {
      const a = Number.parseInt(t, 10);
      return Number.isNaN(a) ? { value: void 0, error: `Invalid ${e}: expected an integer` } : { value: a };
    }
    case "boolean":
      return { value: t !== "false" };
    case "array":
    case "object":
      try {
        const a = JSON.parse(t);
        return n.type === "array" && !Array.isArray(a) ? { value: void 0, error: `Invalid ${e}: expected a JSON array` } : { value: a };
      } catch {
        return { value: void 0, error: `Invalid ${e}: must be valid JSON` };
      }
    default:
      return { value: t };
  }
}
function It(e, t) {
  const n = {}, a = [];
  for (const [o, i] of Object.entries(t.properties)) {
    const s = e.getAttribute(o), r = Pi(o);
    if (s === null) {
      i.default !== void 0 && (n[r] = i.default);
      continue;
    }
    const u = Mi(o, s, i);
    u.error ? a.push(u.error) : n[r] = u.value;
  }
  return { props: n, errors: a };
}
var $i = class {
  constructor(e, t) {
    Ce(this, "_props"), Ce(this, "_errors"), Ce(this, "_content"), Ce(this, "_hostVisibility"), Ce(this, "_propsListeners", /* @__PURE__ */ new Set()), Ce(this, "_contentListeners", /* @__PURE__ */ new Set()), Ce(this, "_hostVisibilityListeners", /* @__PURE__ */ new Set()), Ce(this, "_disposed", !1), Ce(this, "_emitToDom"), Ce(this, "props"), Ce(this, "events"), Ce(this, "content"), Ce(this, "hostVisibility"), this._props = e.props, this._errors = e.errors, this._content = e.content, this._hostVisibility = e.hostVisibility, this._emitToDom = t;
    const n = this;
    this.props = {
      get value() {
        return n._props;
      },
      get errors() {
        return n._errors;
      },
      subscribe(a, o) {
        return n._subscribeProps(a, o);
      }
    }, this.events = {
      emit(a, o) {
        n._disposed || n._emitToDom(a, o);
      }
    }, this.content = e.hasContent ? {
      get value() {
        return n._content;
      },
      subscribe(a, o) {
        return n._subscribeContent(a, o);
      }
    } : null, this.hostVisibility = {
      get value() {
        return n._hostVisibility;
      },
      subscribe(a, o) {
        return n._subscribeHostVisibility(a, o);
      }
    };
  }
  /** @internal */
  notifyProps(e, t) {
    if (!this._disposed) {
      this._props = e, this._errors = t;
      for (const n of this._propsListeners)
        n(e, t);
    }
  }
  /** @internal */
  notifyContent(e) {
    if (!this._disposed) {
      this._content = e;
      for (const t of this._contentListeners)
        t(e);
    }
  }
  /** @internal */
  notifyHostVisibility(e, t) {
    if (!(this._disposed || e === t)) {
      this._hostVisibility = e;
      for (const n of this._hostVisibilityListeners)
        n(e, t);
    }
  }
  /** @internal */
  dispose() {
    this._disposed || (this._disposed = !0, this._propsListeners.clear(), this._contentListeners.clear(), this._hostVisibilityListeners.clear());
  }
  _subscribeProps(e, t) {
    if (this._disposed || t?.signal?.aborted)
      return () => {
      };
    this._propsListeners.add(e), t?.immediate && e(this._props, this._errors);
    const n = () => {
      this._propsListeners.delete(e), t?.signal?.removeEventListener("abort", n);
    };
    return t?.signal?.addEventListener("abort", n, { once: !0 }), n;
  }
  _subscribeContent(e, t) {
    if (this._disposed || t?.signal?.aborted)
      return () => {
      };
    this._contentListeners.add(e), t?.immediate && e(this._content);
    const n = () => {
      this._contentListeners.delete(e), t?.signal?.removeEventListener("abort", n);
    };
    return t?.signal?.addEventListener("abort", n, { once: !0 }), n;
  }
  _subscribeHostVisibility(e, t) {
    if (this._disposed || t?.signal?.aborted)
      return () => {
      };
    this._hostVisibilityListeners.add(e), t?.immediate && e(this._hostVisibility, this._hostVisibility);
    const n = () => {
      this._hostVisibilityListeners.delete(e), t?.signal?.removeEventListener("abort", n);
    };
    return t?.signal?.addEventListener("abort", n, { once: !0 }), n;
  }
}, St, Ti = class extends HTMLElement {
  constructor() {
    super(), Ce(this, "_internals"), Ce(this, "_contentObserver", null), Ce(this, "_initialized", !1), Ce(this, "_container", null), mi(this, St, null), Ce(this, "_attachment", 0), Ce(this, "_reactive", null), Ce(this, "_lastProps", null), Ce(this, "_lastErrors", []), Ce(this, "_lastContent", null), Ce(this, "_themeUnsub", null), Ce(this, "_hostVisible", null), this._internals = this.attachInternals(), this._hostVisible = gn(this);
  }
  /**
   * Override to provide the component's configuration.
   * Must be static because `observedAttributes` reads it before construction.
   *
   * Specify the generic to get typed `validateProps`:
   * ```ts
   * static get wippyConfig(): WippyElementConfig<MyProps> { ... }
   * ```
   */
  static get wippyConfig() {
    return { propsSchema: { properties: {} } };
  }
  /**
   * Derived from the props schema + any `extraObservedAttributes`.
   */
  static get observedAttributes() {
    const e = this.wippyConfig, t = Object.keys(e.propsSchema.properties), n = e.extraObservedAttributes ?? [];
    return [.../* @__PURE__ */ new Set([...t, ...n, Ht])];
  }
  /**
   * Host-owned logical activity. `null` means no host manages this element.
   * It is not CSS visibility or viewport intersection.
   */
  get hostVisible() {
    return this._hostVisible;
  }
  /**
   * Panel-scoped `host` wrapper attached by the managed-layout shell's
   * content resolvers (`ComponentResolver` / `WebComponentPackageLoader`).
   *
   * Inside a managed-layout panel, this is a wrapper around the universal
   * `host` API where context-aware calls (`layout.broadcast / send / on`)
   * are routed through the panel-bound bus — so `sourcePanelId` is
   * attributed correctly without postMessage indirection. Layout
   * mutations and other host methods pass through unchanged.
   *
   * `null` outside a managed-layout context (compat shell, chat sidebar,
   * standalone playground). Subclass code that needs a host in those
   * cases can fall back to `import { host } from '@wippy-fe/proxy'`.
   */
  get host() {
    return aa(this);
  }
  /**
   * Emit a CustomEvent that bubbles and crosses shadow DOM boundaries.
   */
  emitEvent(e, t) {
    this.dispatchEvent(new CustomEvent(e, {
      bubbles: !0,
      composed: !0,
      detail: t
    }));
  }
  /**
   * Opt-in reactive adapter — framework-agnostic. Subscribe to prop
   * changes, content changes, or emit typed events from a non-Vue
   * consumer without re-rolling reactivity.
   *
   * ```ts
   * class MyEl extends WippyElement<{ count: number }, { tick: { n: number } }> {
   *   protected onMount() {
   *     const ctrl = new AbortController()
   *     this.reactive.props.subscribe(({ count }) => {
   *       this.shadowRoot!.querySelector('.n')!.textContent = String(count)
   *     }, { signal: ctrl.signal, immediate: true })
   *   }
   *   tick(n: number) { this.reactive.events.emit('tick', { n }) }
   * }
   * ```
   *
   * Allocation cost is zero unless this getter is touched. Disposed on
   * `disconnectedCallback`; a fresh adapter is allocated on the next
   * access after reconnect.
   */
  get reactive() {
    if (!this._reactive) {
      const e = this.constructor.wippyConfig, t = !!e.contentTemplate;
      let n, a;
      if (this._lastProps !== null)
        n = this._lastProps, a = this._lastErrors;
      else {
        const i = It(this, e.propsSchema);
        e.validateProps && i.errors.push(...e.validateProps(i.props)), n = i.props, a = i.errors, this._lastProps = n, this._lastErrors = a;
      }
      const o = t ? this._lastContent ?? this._extractContent(e.contentTemplate) : null;
      t && this._lastContent === null && (this._lastContent = o), this._reactive = new $i(
        { props: n, errors: a, content: o, hasContent: t, hostVisibility: this._hostVisible },
        this.emitEvent.bind(this)
      );
    }
    return this._reactive;
  }
  // ── Lifecycle ──────────────────────────────────────────────
  connectedCallback() {
    const e = ++this._attachment;
    this._internals.states.add("loading");
    try {
      const t = this.constructor.wippyConfig, n = this._initialized, a = bi(this, St) ?? hi(this, St, this.shadowRoot ?? this.attachShadow({ mode: t.shadowMode ?? "open" }));
      let o;
      if (this._container)
        o = this._container;
      else {
        if (this.onInit(a), e !== this._attachment)
          return;
        t.inlineCss && Ci(a, t.inlineCss);
        try {
          const l = ln?.theming, g = ki(
            l?.global?.cssVariables,
            l?.children?.cssVariables
          );
          xi(a, g);
        } catch {
        }
        if (t.customCss !== !1)
          try {
            const l = ln?.theming, g = [l?.global?.customCSS, l?.children?.customCSS].filter(Boolean).join(`
`);
            g && Si(a, g);
          } catch {
          }
        (t.hostCssKeys === void 0 || t.hostCssKeys.length > 0) && _i(a, t.hostCssKeys), o = document.createElement("div"), o.setAttribute("data-wippy-theme-root", "");
        const f = t.containerClasses ?? [];
        f.length > 0 && o.classList.add(...f), a.appendChild(o), this._container = o, Wa(ja);
      }
      this._applyTheme(), this._themeUnsub || (this._themeUnsub = Ft("@theme", (f) => this._applyTheme(f)));
      const { props: i, errors: s } = It(this, t.propsSchema);
      t.validateProps && s.push(...t.validateProps(i));
      const r = i;
      this._lastProps = r, this._lastErrors = s;
      let u = null;
      if (t.contentTemplate && (u = this._extractContent(t.contentTemplate), this._lastContent = u, this._contentObserver = new MutationObserver(() => {
        const f = this._extractContent(t.contentTemplate);
        this._lastContent = f, this._reactive?.notifyContent(f), this.onContentChanged(f);
      }), this._contentObserver.observe(this, {
        childList: !0,
        characterData: !0,
        subtree: !0
      })), this.onMount(a, o, r, s, u, n), e !== this._attachment)
        return;
      this._internals.states.delete("loading"), this._internals.states.add("ready"), n || (this._initialized = !0), this.onReady(), e === this._attachment && this.emitEvent("load");
    } catch (t) {
      if (e !== this._attachment || (this.onError(t), e !== this._attachment))
        return;
      this._internals.states.delete("loading"), this._internals.states.add("error"), this.emitEvent("error", {
        message: t instanceof Error ? t.message : String(t),
        error: t
      });
    }
  }
  /**
   * Applies a forced theme mode to this host element AND the shadow container.
   * The container class drives in-shadow selectors (Tailwind `dark:` utilities,
   * `.w-theme-dark &`); the host-element class drives `:host(.w-theme-*)`
   * selectors. On `@theme` broadcasts the resolved `mode` is passed in directly
   * (don't re-read `getThemeMode()` — the proxy's config-vs-emit order isn't a
   * contract); on the initial connect it defaults to the host's current mode.
   * No-op for an older proxy without `getThemeMode` — `applyThemeMode` clamps
   * `undefined` to 'auto'.
   */
  _applyTheme(e = Da.getThemeMode?.()) {
    wt(e, this), this._container && wt(e, this._container);
  }
  disconnectedCallback() {
    const e = ++this._attachment;
    this._themeUnsub && (this._themeUnsub(), this._themeUnsub = null), wt("auto", this), this._container && wt("auto", this._container), this._contentObserver && (this._contentObserver.disconnect(), this._contentObserver = null), this.onUnmount(), e === this._attachment && (this.emitEvent("unload"), e === this._attachment && (this._internals.states.clear(), this._reactive?.dispose(), this._reactive = null, this._lastProps = null, this._lastErrors = [], this._lastContent = null, delete this.__wippyHost, delete this.__wippyHostBus));
  }
  attributeChangedCallback(e, t, n) {
    if (t === n)
      return;
    if (e === Ht) {
      const r = this._hostVisible, u = gn(this);
      if (u === r)
        return;
      this._hostVisible = u, this.isConnected && this._initialized && (this._reactive?.notifyHostVisibility(u, r), this.onHostVisibilityChanged(u, r));
      return;
    }
    const a = this.constructor.wippyConfig, { props: o, errors: i } = It(this, a.propsSchema);
    a.validateProps && i.push(...a.validateProps(o));
    const s = o;
    this._lastProps = s, this._lastErrors = i, this._reactive?.notifyProps(s, i), this.onPropsChanged(s, i);
  }
  // ── Hooks ──────────────────────────────────────────────────
  /** Called right after shadow DOM is attached, before CSS or container. */
  onInit(e) {
  }
  /** Called after internals state is set to ready, before the `load` event. */
  onReady() {
  }
  /** Called when connectedCallback throws. Default logs to console. */
  onError(e) {
    console.error(`${this.constructor.name} initialization failed:`, e);
  }
  /** Called when observed attributes change. Override to update framework state. */
  onPropsChanged(e, t) {
  }
  /**
   * Called when the host changes logical activity. `null` means unmanaged.
   * This does not imply a DOM remount or a CSS/viewport visibility change.
   */
  onHostVisibilityChanged(e, t) {
  }
  /**
   * Extract text from a child `<template data-type="...">` element.
   *
   * A template keeps its children in one of two places. Parsed HTML (page
   * markup, `innerHTML`) puts them in `template.content`, a DocumentFragment.
   * DOM APIs add them as the template element's own child nodes and leave
   * `template.content` empty: that is how a Vue SFC sets
   * `<template data-type="...">{{ text }}</template>`. The content fragment is
   * read first, then the element's own children. Only text is returned, never
   * markup, in both cases.
   */
  _extractContent(e) {
    const t = this.querySelector(`template[data-type="${e}"]`);
    return t ? t.content.textContent?.trim() || t.textContent?.trim() || "" : null;
  }
  /** Called when child `<template>` content changes. Override to update framework state. */
  onContentChanged(e) {
  }
};
St = /* @__PURE__ */ new WeakMap();
function Ei(e) {
  return e.__wippyHostBus ?? null;
}
function zi(e) {
  return e.dataset.wippyPanelId ?? null;
}
var Ii = Object.defineProperty, Ri = (e, t, n) => t in e ? Ii(e, t, { enumerable: !0, configurable: !0, writable: !0, value: n }) : e[t] = n, Ye = (e, t, n) => Ri(e, typeof t != "symbol" ? t + "" : t, n);
function kn(e, t, n) {
  const a = e.createElement("div"), o = n ? t.failed : t.loading;
  a.dataset.lazyState = n ? "failed" : "loading", a.setAttribute("role", n ? "alert" : "status"), a.setAttribute("aria-label", o), a.style.cssText = "display:grid;place-items:center;text-align:center;";
  const i = t.surface === "page";
  if (a.style.cssText += i ? "block-size:100%;min-block-size:0;" : "min-block-size:2rem;font-size:.875rem;", n)
    a.style.color = "var(--p-danger-500, currentColor)", a.textContent = !i && t.iconOnly ? "⚠" : o, !i && t.iconOnly && (a.title = o);
  else {
    const s = e.createElement("style");
    s.textContent = '@media (prefers-reduced-motion: no-preference) { [data-lazy-state="loading"] > [data-wippy-spinner] { animation: wippy-lazy-spin 1s linear infinite; } } @keyframes wippy-lazy-spin { to { transform: rotate(1turn); } }';
    const r = e.createElement("span");
    r.dataset.wippySpinner = "", r.setAttribute("aria-hidden", "true"), r.style.cssText = "display:block;box-sizing:border-box;inline-size:1em;block-size:1em;border:2px solid var(--p-surface-300, currentColor);border-top-color:var(--p-primary-color, currentColor);border-radius:50%;", r.style.fontSize = i ? "2rem" : "1em", a.append(s, r);
  }
  return a;
}
var ia = /* @__PURE__ */ Symbol("wippy:emit"), oa = /* @__PURE__ */ Symbol("wippy:props"), Ai = /* @__PURE__ */ Symbol("wippy:props_error"), Oi = /* @__PURE__ */ Symbol("wippy:content"), Li = /* @__PURE__ */ Symbol("wippy:panel-id"), Vi = /* @__PURE__ */ Symbol("wippy:layout-bus"), qi = /* @__PURE__ */ Symbol("wippy:host"), ra = /* @__PURE__ */ Symbol("wippy:host-visibility");
function Ni() {
  const e = Et(oa);
  if (!e)
    throw new Error("useProps() must be called inside a WippyVueElement");
  return e;
}
function Bi() {
  const e = Et(ia);
  if (!e)
    throw new Error("useEvents() must be called inside a WippyVueElement");
  return e;
}
function Fi() {
  const e = Et(ra);
  if (!e)
    throw new Error("useHostVisibility() must be called inside a WippyVueElement");
  return e;
}
function sa(e) {
  const t = Fi();
  let n = !1, a = null, o = !1;
  function i() {
    if (a)
      return o = !0, a;
    let s;
    try {
      s = Promise.resolve(e());
    } catch (u) {
      s = Promise.reject(u);
    }
    const r = s.finally(() => {
      if (a === r && (a = null, n && o))
        return o = !1, i();
    });
    return a = r, r;
  }
  return Hn(() => (n = !0, i())), Aa(() => {
    n = !1, o = !1;
  }), se(t, (s, r) => {
    if (n && r === !1 && s === !0)
      return i();
  }), t;
}
var _t = /* @__PURE__ */ new WeakMap();
function wn(e, t) {
  const n = _t.get(e);
  if (n)
    return n;
  const a = Promise.resolve().then(t);
  return _t.set(e, a), a.catch(() => {
    _t.get(e) === a && _t.delete(e);
  }), a;
}
var Ps = class extends Ti {
  constructor() {
    super(...arguments), Ye(this, "_vueApp", null), Ye(this, "_mountingApp", !1), Ye(this, "_mountState", "idle"), Ye(this, "_feedback", null), Ye(this, "_propsRef", j({})), Ye(this, "_errorsRef", j([])), Ye(this, "_contentRef", j(null)), Ye(this, "_hostVisibilityRef", j(null)), Ye(this, "_bridgeAbort", null);
  }
  /**
   * Override to provide Vue-specific configuration.
   */
  static get vueConfig() {
    throw new Error("WippyVueElement subclass must override static get vueConfig()");
  }
  /** Prepare the implementation without creating a Vue or Pinia instance. */
  static async preloadImplementation() {
    const e = this.vueConfig;
    e.mountLifecycle && !e.rootComponent && e.lazyConfig && await wn(this, e.lazyConfig);
  }
  /** Undefined on configurations that use only the legacy load event. */
  get wippyMountState() {
    return this.constructor.vueConfig.mountLifecycle ? this._mountState : void 0;
  }
  onMount(e, t, n, a, o, i) {
    const s = this.constructor, r = s.vueConfig, u = new AbortController();
    this._bridgeAbort = u;
    const f = () => !u.signal.aborted && this._bridgeAbort === u;
    this._mountState = "mounting", this._propsRef.value = n, this._errorsRef.value = a, this._contentRef.value = o ?? null, this._hostVisibilityRef.value = this.hostVisible;
    for (const g of a)
      if (this.emitEvent("invalid", { message: g }), !f())
        return;
    this.reactive.props.subscribe((g, $) => {
      this._propsRef.value = g, this._errorsRef.value = [...$];
      for (const x of $)
        this.emitEvent("invalid", { message: x });
    }, { signal: u.signal }), this.reactive.content && this.reactive.content.subscribe((g) => {
      this._contentRef.value = g;
    }, { signal: u.signal }), this.reactive.hostVisibility.subscribe((g) => {
      this._hostVisibilityRef.value = g;
    }, { signal: u.signal });
    const l = (g) => {
      if (!f())
        return;
      const $ = Ja(), x = Oa(g.rootComponent);
      let L = !1, M = !1, k, p;
      this._mountingApp = !0;
      try {
        const z = Ya();
        if (g.piniaPlugins)
          for (const F of g.piniaPlugins)
            z.use(F);
        x.use(z);
        for (const F of g.plugins ?? [])
          x.use(F);
        if (x.provide(oa, this._propsRef), x.provide(Ai, this._errorsRef), x.provide(ia, this.emitEvent.bind(this)), x.provide(Oi, this._contentRef), x.provide(ra, this._hostVisibilityRef), x.provide(Li, zi(this)), x.provide(Vi, Ei(this)), x.provide(qi, aa(this)), g.providers?.(x, this), !f())
          return;
        if (p = x.config.errorHandler, r.mountLifecycle && (x.config.errorHandler = (F, fe, X) => {
          M || (k = F), M = !0, p?.(F, fe, X);
        }), x.mount(t), L = !0, M)
          throw k;
        f() && (this._vueApp = x);
      } finally {
        r.mountLifecycle && L && (x.config.errorHandler = p);
        try {
          L && (M || !f()) && x.unmount();
        } finally {
          Ga($), this._mountingApp = !1;
        }
      }
      r.mountLifecycle && queueMicrotask(() => {
        f() && this.isConnected && (this._mountState = "mounted", this.dispatchEvent(new Event("wippy-mounted")));
      });
    };
    if (r.rootComponent) {
      if (this._mountingApp && r.mountLifecycle) {
        queueMicrotask(() => {
          try {
            l(r);
          } catch (g) {
            f() && (this._mountState = "failed", this.emitEvent("error", { message: g instanceof Error ? g.message : String(g), error: g }));
          }
        });
        return;
      }
      try {
        l(r);
      } catch (g) {
        if (f())
          throw this._mountState = "failed", g;
      }
    } else if (r.lazyConfig) {
      const g = t.ownerDocument, $ = r.lazyUi;
      $?.surface === "page" && (t.style.blockSize = "100%", t.style.minBlockSize = "0");
      let x = !1, L, M;
      const k = () => {
        clearTimeout(L), clearTimeout(M), this._feedback?.remove(), this._feedback = null;
      };
      u.signal.addEventListener("abort", k, { once: !0 });
      const p = () => {
        if (!f() || x)
          return;
        const X = $ ? kn(g, $, !1) : g.createElement("wippy-loading");
        X.setAttribute("no-bg", ""), this._feedback = X, t.appendChild(X);
      }, z = (X) => {
        if (!f())
          return;
        x = !0, k(), this._mountState = "failed";
        const ee = $?.failed ?? (X instanceof Error ? X.message : String(X)), te = $ ? kn(g, $, !0) : g.createElement("wippy-error");
        $ || (te.setAttribute("title", "Failed to load"), te.setAttribute("message", ee)), this._feedback = te, t.appendChild(te), this.emitEvent("error", $ ? { message: ee, error: X } : { message: ee });
      }, F = $?.delay ?? ($?.surface === "compact" ? 200 : 0);
      F > 0 ? L = setTimeout(p, F) : p(), $ && (M = setTimeout(() => z(new Error("The component did not load in time.")), $.timeout ?? 3e4)), (r.mountLifecycle ? wn(s, r.lazyConfig) : r.lazyConfig()).then((X) => {
        !f() || x || (x = !0, k(), l(X));
      }, (X) => {
        x || z(X);
      }).catch(z);
    } else
      throw this._mountState = "failed", new Error("WippyVueElement vueConfig must provide rootComponent or lazyConfig");
  }
  onUnmount() {
    this._bridgeAbort?.abort(), this._bridgeAbort = null, this._mountState = "idle", this._feedback?.remove(), this._feedback = null;
    const e = this._vueApp;
    this._vueApp = null, e?.unmount();
  }
};
const ji = { class: "kx-empty" }, Wi = { class: "kx-empty-ico" }, Di = { class: "kx-empty-title" }, Hi = {
  key: 0,
  class: "kx-empty-sub"
}, Ut = /* @__PURE__ */ Be({
  __name: "EmptyState",
  props: {
    icon: {},
    title: {},
    hint: {},
    cta: {},
    ctaIcon: {}
  },
  emits: ["cta"],
  setup(e) {
    return (t, n) => (b(), E("div", ji, [
      Q("div", Wi, [
        J(c(qe), {
          icon: e.icon,
          "aria-hidden": "true"
        }, null, 8, ["icon"])
      ]),
      Q("div", Di, he(e.title), 1),
      e.hint || t.$slots.hint ? (b(), E("p", Hi, [
        yt(t.$slots, "hint", {}, () => [
          at(he(e.hint), 1)
        ])
      ])) : U("", !0),
      e.cta ? (b(), G(c(Le), {
        key: 1,
        label: e.cta,
        onClick: n[0] || (n[0] = (a) => t.$emit("cta"))
      }, Un({ _: 2 }, [
        e.ctaIcon ? {
          name: "icon",
          fn: Ie(({ class: a }) => [
            J(c(qe), {
              icon: e.ctaIcon,
              class: Qe(a),
              "aria-hidden": "true"
            }, null, 8, ["icon", "class"])
          ]),
          key: "0"
        } : void 0
      ]), 1032, ["label"])) : U("", !0)
    ]));
  }
}), Ui = ["data-variant"], Ki = { class: "kanban-visually-hidden" }, Ji = {
  key: 0,
  class: "kanban-skeleton-board",
  "aria-hidden": "true"
}, Yi = { class: "kanban-column-head" }, Gi = { class: "kanban-skeleton-cards" }, Xi = {
  key: 1,
  class: "kanban-skeleton-issue",
  "aria-hidden": "true"
}, Zi = {
  key: 2,
  class: "kanban-skeleton-rows",
  "aria-hidden": "true"
}, la = /* @__PURE__ */ Be({
  __name: "KanbanSkeleton",
  props: {
    variant: {},
    label: {},
    compact: { type: Boolean },
    rows: { default: 5 }
  },
  setup(e) {
    return (t, n) => (b(), E("div", {
      class: "kanban-skeleton",
      "data-variant": e.variant,
      role: "status"
    }, [
      Q("span", Ki, he(e.label), 1),
      e.variant === "board" ? (b(), E("div", Ji, [
        (b(), E($e, null, Fe(5, (a) => Q("div", {
          key: a,
          class: "kanban-skeleton-lane"
        }, [
          Q("div", Yi, [
            J(c(rt), {
              animation: "none",
              width: "34%",
              height: "12px"
            })
          ]),
          Q("div", Gi, [
            (b(), E($e, null, Fe(4, (o) => J(c(rt), {
              key: o,
              class: "kanban-skeleton-card",
              animation: "none",
              height: e.compact ? "60px" : "80px"
            }, null, 8, ["height"])), 64))
          ])
        ])), 64))
      ])) : e.variant === "issue" ? (b(), E("div", Xi, [
        J(c(rt), {
          animation: "none",
          width: "88%",
          height: "48px"
        }),
        (b(), E($e, null, Fe(6, (a) => J(c(rt), {
          key: a,
          animation: "none",
          width: "65%",
          height: "28px"
        })), 64)),
        J(c(rt), {
          animation: "none",
          width: "100%",
          height: "58px"
        })
      ])) : (b(), E("div", Zi, [
        (b(!0), E($e, null, Fe(e.rows, (a) => (b(), G(c(rt), {
          key: a,
          animation: "none",
          height: "28px"
        }))), 128))
      ]))
    ], 8, Ui));
  }
}), Qi = [{ field: "rank" }], ht = 20, ca = 10, ua = 25;
function nn(...e) {
  const t = e.flatMap((n) => n ? "and" in n ? n.and : [n] : []);
  return t.length > 1 ? { and: t } : t[0];
}
function xn(e, t) {
  const { where: n, scopes: a, order: o } = e.view, i = nn(n, ...t.map((r) => r.where)), s = [...a ?? [], ...t.flatMap((r) => r.scope ? [r.scope] : [])];
  return {
    ...i ? { where: i } : {},
    ...s.length ? { scopes: s } : {},
    order: o ?? Qi
  };
}
function _n(e, t, n, a) {
  return JSON.stringify([e, t, n.view_id, n.view, a]);
}
function Cn(e, t, n, a = ht) {
  return {
    ...e,
    where: nn(e.where, { field: "state", op: "eq", value: t.state }, t.lane),
    after: t.after,
    min_seq: n,
    limit: a
  };
}
function Kt(e, t) {
  const n = /* @__PURE__ */ new Map();
  let a, o = !1, i;
  async function s() {
    const r = await e.boardRead(t, "list_views", { limit: 50, after: a });
    for (const u of Array.isArray(r.views) ? r.views : []) {
      if (!("view" in u)) continue;
      const f = u.view?.type;
      (f === "kanban_board" || f === "kanban_backlog") && !n.has(f) && n.set(f, u);
    }
    a = r.after, o = !a;
  }
  return async (r) => {
    for (; !n.has(r) && !o; )
      i ??= s().finally(() => {
        i = void 0;
      }), await i;
    const u = n.get(r);
    if (u) {
      if (u.view.boards || r === "kanban_board" && u.view.group_by !== "state")
        throw new Error("This saved view no longer selects a single Kanban board.");
      return u;
    }
    throw new Error(r === "kanban_board" ? "This board needs a shared Board view." : "This board needs a shared Backlog view.");
  };
}
function da(e) {
  return e === "board" ? "kanban_board" : "kanban_backlog";
}
function eo(e, t, n) {
  if (!(t === "backlog" && n.view.group_by))
    return e.runView(n.view_id, { limit: t === "board" ? ca : ua });
}
function bt(e) {
  if (e.reindexing) throw new Error("Work is indexing this view. Try again shortly.");
  if (e.incomplete || e.group_limited) throw new Error("Work could only read part of this view. Try narrowing the filters.");
  return e;
}
function fa(e, t, n, a) {
  return e.boardRead(t, "get", { item: { id: n }, include: a });
}
function Jt(e) {
  return typeof e.values.title == "string" ? e.values.title : e.key;
}
function Sn(e, t, n) {
  const a = {}, o = [];
  for (const i of n) {
    if (e.field_edit?.[i] !== "editable" || !Object.hasOwn(t, i)) continue;
    const s = e.item.values[i], r = t[i];
    JSON.stringify(s) !== JSON.stringify(r) && (r === null || r === "" ? s != null && o.push(i) : a[i] = r);
  }
  if (!(!Object.keys(a).length && !o.length))
    return {
      op: "set",
      item: e.item.id,
      expect_version: e.item.version,
      ...Object.keys(a).length ? { values: a } : {},
      ...o.length ? { clear: o } : {}
    };
}
async function to(e, t, n, a) {
  const o = await fa(e, t, n);
  if (!o.access.write || o.field_edit?.planning_sprint !== "editable") return { choices: [] };
  const i = bt(await e.boardRead(t, "query", {
    where: { and: [
      { field: "type", op: "eq", value: "sprint" },
      { field: "state", op: "in", value: ["planned", "active"] }
    ] },
    limit: 20,
    after: a
  })), s = (i.items ?? []).map((r) => ({
    id: r.id,
    label: typeof r.values.planning_name == "string" ? r.values.planning_name : r.key,
    operation: Sn(o, { planning_sprint: { board: t, item: r.id } }, ["planning_sprint"])
  }));
  return !a && o.item.values.planning_sprint != null && s.unshift({
    id: "",
    label: "Backlog",
    operation: Sn(o, { planning_sprint: null }, ["planning_sprint"])
  }), { choices: s, after: i.after };
}
const dt = "/api/v1/work", no = "kickside.work.kanban:pack", pa = "kickside.work.kanban:board_app", an = "kickside.work.planning:plugin", va = "kickside.work.search:plugin";
class Ke extends Error {
  constructor(t, n) {
    super(n === 403 ? "You do not have access to do that." : n === 404 ? "That board or issue is no longer available." : n ? "Work could not complete the request. Try again." : "Could not reach Work. Check your connection and try again."), this.status = n, this.name = "WorkError", this.code = t?.code ?? t?.details?.code ?? t?.kind, this.retryable = t?.retryable ?? t?.details?.retryable ?? (n === void 0 || n >= 500);
  }
  code;
  retryable;
}
function lt(e) {
  return e instanceof Ke && [401, 403, 404].includes(e.status ?? 0);
}
function Ms(e, t, n, a) {
  const o = t.trim();
  return {
    title: e.trim(),
    pack: no,
    version: n,
    starter: !1,
    idempotency_key: a,
    ...o ? { declaration: { key_prefix: o } } : {}
  };
}
function ao(e) {
  async function t(a, o, i) {
    let s;
    try {
      s = await e(i === void 0 ? { method: a, url: o } : { method: a, url: o, data: i });
    } catch (u) {
      const f = u?.response;
      throw new Ke(f?.data, f?.status);
    }
    const r = s.data;
    if (r?.success !== !0 || r.data === void 0) throw new Ke(r, 200);
    return r.data;
  }
  function n(a, o, i = {}) {
    return t("post", `${dt}/boards/${encodeURIComponent(a)}/${o}`, i);
  }
  return {
    boards(a) {
      const o = `ui_app=${encodeURIComponent(pa)}&include_counts=false&limit=50`, i = a === void 0 ? "" : "&after=" + encodeURIComponent(a);
      return t("get", `${dt}/boards?${o}${i}`);
    },
    packs: () => t("get", `${dt}/packs`),
    createBoard: (a) => t("post", `${dt}/boards`, a),
    schema: (a) => n(a, "get_schema", { include_extensions: !0 }),
    boardRead: n,
    runView: (a, o) => t("post", `${dt}/views/${encodeURIComponent(a)}/run`, o)
  };
}
const Pn = {
  board_creation_denied: "Creating a board requires Work administration.",
  key_prefix_taken: "That key prefix is in use. Choose another prefix.",
  gate_release_required: "This issue stays in review until the required approvals and conditions are met.",
  conflict: "This issue changed while you were working. Review the latest version and try again.",
  version_conflict: "This issue changed while you were working. Review the latest version and try again.",
  when_failed: "This issue does not meet the conditions for that move.",
  permission_denied: "You do not have permission to make this change.",
  not_found: "That work item is no longer available.",
  plugin_projection_gap: "Work is updating this view. Try refreshing in a moment."
};
function ct(e) {
  const t = e instanceof Ke ? e.code : void 0, n = t && /^[a-zA-Z0-9_]+$/.test(t) ? t : void 0;
  return {
    message: (n && Object.hasOwn(Pn, n) ? Pn[n] : void 0) || e instanceof Error && e.message || "Could not complete this action. Try again.",
    code: n
  };
}
function Rt(e) {
  return Array.isArray(e) ? e : [];
}
function io(e) {
  const n = (e?.view.where && "and" in e.view.where ? e.view.where.and : [e?.view.where]).find((a) => a && "field" in a && a.field === "type");
  if (n && "value" in n) {
    if (n.op === "in" && Array.isArray(n.value)) return new Set(n.value);
    if (n.op === "eq") return /* @__PURE__ */ new Set([n.value]);
  }
}
function Mn(e, t) {
  const n = io(t), a = Rt(e.compiled.item_types).filter((l) => n ? n.has(l.id) : !["sprint", "milestone"].includes(l.id)), o = new Set(a.map((l) => l.process)), i = Rt(e.compiled.processes), s = /* @__PURE__ */ new Set(), r = i.filter((l) => o.has(l.id)).flatMap((l) => l.states).filter((l) => !s.has(l.id) && !!s.add(l.id)), u = Rt(e.compiled.fields), f = u.find((l) => l.code === "priority");
  return {
    itemTypes: a,
    statuses: r,
    fields: u,
    definitions: i,
    typeLabels: Object.fromEntries(a.map((l) => [l.id, l.title])),
    statusLabels: Object.fromEntries(r.map((l) => [l.id, l.name || l.id])),
    priorityLabels: Object.fromEntries((f?.options ?? []).map((l) => [l.id, l.label ?? l.id]))
  };
}
function oo(e) {
  return ["key", "number"].includes(e.index) && e.access?.read === void 0;
}
function ba(e) {
  return e?.id === "blocked" ? "danger" : e?.category === "completed" || e?.category === "done" || e?.id === "done" ? "success" : e?.category === "started" ? "info" : "secondary";
}
function Yt(e) {
  if (!e || typeof e != "object" || Array.isArray(e)) return;
  const { kind: t, id: n } = e;
  if ((t === "user" || t === "group") && typeof n == "string") return { kind: t, id: n };
}
const At = /* @__PURE__ */ new Map();
function ro(e) {
  let t = At.get(e);
  return t || (t = Yn(e).catch((n) => {
    throw At.delete(e), n;
  }), At.set(e, t)), t;
}
const $t = /* @__PURE__ */ Be({
  __name: "ExtensionElement",
  props: {
    placement: {},
    input: {}
  },
  emits: ["filter"],
  setup(e, { emit: t }) {
    const n = e, a = t, o = j(), i = j(!1), s = Y(() => Object.fromEntries(Object.entries(n.input).map(([r, u]) => [
      "^" + r,
      u != null && typeof u == "object" ? JSON.stringify(u) : u
    ])));
    return se(() => n.placement.tag, async (r, u, f) => {
      let l = !0;
      if (f(() => {
        l = !1;
      }), o.value = void 0, i.value = !1, !!r)
        try {
          await ro(r), l && (o.value = r);
        } catch {
          l && (i.value = !0);
        }
    }, { immediate: !0 }), La(() => (i.value = !0, !1)), (r, u) => o.value && !i.value ? (b(), G(Kn(o.value), Jn({ key: 0 }, s.value, {
      onWorkFilter: u[0] || (u[0] = (f) => a("filter", f.detail))
    }), null, 16)) : U("", !0);
  }
}), so = /^[a-z][a-z0-9._]*-[a-z0-9._-]*$/, ma = /^[a-zA-Z0-9_.-]+(?::[a-zA-Z0-9_.-]+)*$/, lo = ["card_badge", "drawer_panel", "board_panel", "filter"], co = ["read", "write", "delete", "admin"], uo = /* @__PURE__ */ new Set(["eq", "neq", "in", "nin", "lt", "lte", "gt", "gte", "has", "is_null", "starts_with", "contains"]);
function tt(e) {
  return !!e && typeof e == "object" && !Array.isArray(e);
}
function Ge(e) {
  return typeof e == "string" && e.length <= 255 && !!e.trim() && !e.includes("\0");
}
function fo(e) {
  return !tt(e) || !Ge(e.id) || !ma.test(e.id) || !Ge(e.title) || !Ge(e.plugin) || !Ge(e.slot) || !lo.includes(e.slot) || !Ge(e.access) || !co.includes(e.access) || !Number.isSafeInteger(e.order) || !Ge(e.target) || (e.slot !== "filter" || e.tag !== void 0) && (!Ge(e.tag) || !so.test(e.tag)) ? !1 : e.slot === "filter" ? /^(field|scope|operand):[\w.:-]+$/.test(e.target) : e.slot === "board_panel" ? /^board:[a-z][a-z0-9_-]*$/.test(e.target) : /^item(?::[\w.-]+)?$/.test(e.target);
}
function on(e, t) {
  if (!t.read || !Array.isArray(e)) return [];
  const n = e.filter(fo).sort((i, s) => i.order - s.order || (i.id < s.id ? -1 : i.id === s.id ? 0 : 1)), a = /* @__PURE__ */ new Map(), o = /* @__PURE__ */ new Set();
  return n.filter((i) => {
    const s = i.slot === "board_panel" ? i.target : i.id, r = a.get(i.slot) ?? 0;
    return !t[i.access] || o.has(s) || r >= 16 ? !1 : (o.add(s), a.set(i.slot, r + 1), !0);
  });
}
function ha(e, t) {
  const n = e.filter((a) => a.slot === "card_badge" && ga(a, t));
  return { visible: n.slice(0, 2), overflow: n.slice(2) };
}
function ga(e, t) {
  return e.target === "item" || e.target === "item:" + t;
}
function po(e, t) {
  return {
    panels: e.filter((n) => n.slot === "drawer_panel" && ga(n, t)),
    badges: ha(e, t).overflow
  };
}
function ya(e) {
  return { id: e.id, key: e.key, type: e.type, state: e.state, title: Jt(e) };
}
function gt(e, t = 0) {
  return e === null || typeof e == "boolean" || typeof e == "string" ? !0 : typeof e == "number" ? Number.isFinite(e) : t >= 3 ? !1 : Array.isArray(e) ? e.length <= 100 && e.every((n) => gt(n, t + 1)) : tt(e) && Object.entries(e).length <= 16 && Object.entries(e).every(([n, a]) => /^[a-zA-Z][\w]*$/.test(n) && gt(a, t + 1));
}
function vo(e, t) {
  if (e.slot !== "filter" || !tt(t)) return;
  const n = e.target.indexOf(":"), a = e.target.slice(0, n), o = e.target.slice(n + 1);
  if (a === "scope")
    return t.id !== o || !tt(t.where) || !gt(t.where) || Object.keys(t).length !== 2 || !Object.values(t.where).every(tt) ? void 0 : { scope: { id: o, where: t.where } };
  if (!(Object.keys(t).length !== 3 || !Ge(t.field) || !ma.test(t.field) || !Ge(t.op) || !uo.has(t.op))) {
    if (a === "field" && t.field === o && gt(t.value))
      return { where: { field: o, op: t.op, value: t.value } };
    if (a === "operand" && tt(t.value) && Object.keys(t.value).length === 1) {
      const i = t.value.$operand;
      return !tt(i) || i.id !== o || !gt(i) ? void 0 : { where: { field: t.field, op: t.op, value: { $operand: i } } };
    }
  }
}
const ka = {
  epic: "tabler:bolt",
  story: "tabler:bookmark",
  task: "tabler:square-check",
  bug: "tabler:bug",
  sub_task: "tabler:subtask"
}, Gt = {
  highest: "tabler:chevrons-up",
  high: "tabler:chevron-up",
  medium: "tabler:equal",
  low: "tabler:chevron-down",
  lowest: "tabler:chevrons-down"
};
function bo(e) {
  return ka[e] ?? "tabler:point";
}
const $n = ["blue", "violet", "amber", "success", "info"];
function Tn(e) {
  let t = 0;
  for (const n of e) t = Math.imul(t, 31) + n.charCodeAt(0) | 0;
  return $n[Math.abs(t) % $n.length];
}
function mo(e) {
  return e?.trim().split(/\s+/).slice(0, 2).map((t) => Array.from(t)[0]).join("").toUpperCase();
}
const ho = [
  .../* @__PURE__ */ new Set([
    ...Object.values(ka),
    ...Object.values(Gt),
    "tabler:point",
    "tabler:flag",
    "tabler:user",
    "tabler:grip-vertical"
  ])
];
function wa(e) {
  return "kanban-glyph-" + e.replace(/[^a-z0-9]+/gi, "-");
}
const it = ({ name: e }) => Nt(
  "svg",
  { class: "kanban-glyph", viewBox: "0 0 24 24", "aria-hidden": "true", focusable: "false" },
  [Nt("use", { href: "#" + wa(e) })]
);
it.props = ["name"];
const go = {
  key: 0,
  class: "kanban-person"
}, yo = ["title", "aria-label"], ko = /* @__PURE__ */ Be({
  __name: "IssueAssignee",
  props: {
    id: {},
    name: {},
    text: { type: Boolean }
  },
  setup(e) {
    const t = e, n = Y(() => t.name || "Assigned"), a = Y(() => mo(t.name));
    return (o, i) => e.text ? (b(), E("span", go, [
      Q("span", {
        class: Qe(["kanban-assignee", "kanban-tone-" + c(Tn)(e.id)]),
        "aria-hidden": "true"
      }, [
        a.value ? (b(), E($e, { key: 0 }, [
          at(he(a.value), 1)
        ], 64)) : (b(), G(c(it), {
          key: 1,
          name: "tabler:user"
        }))
      ], 2),
      Q("span", null, he(n.value), 1)
    ])) : (b(), E("span", {
      key: 1,
      class: Qe(["kanban-assignee", "kanban-tone-" + c(Tn)(e.id)]),
      title: n.value,
      role: "img",
      "aria-label": n.value
    }, [
      a.value ? (b(), E($e, { key: 0 }, [
        at(he(a.value), 1)
      ], 64)) : (b(), G(c(it), {
        key: 1,
        name: "tabler:user"
      }))
    ], 10, yo));
  }
}), wo = {
  key: 0,
  class: "kanban-priority-label"
}, xo = ["data-priority"], _o = ["data-priority", "aria-label", "title"], Co = /* @__PURE__ */ Be({
  __name: "IssuePriority",
  props: {
    priority: {},
    label: {},
    text: { type: Boolean }
  },
  setup(e) {
    return (t, n) => e.text ? (b(), E("span", wo, [
      Q("span", {
        class: "kanban-card-priority",
        "data-priority": e.priority,
        "aria-hidden": "true"
      }, [
        J(c(it), {
          name: c(Gt)[e.priority] ?? "tabler:flag"
        }, null, 8, ["name"])
      ], 8, xo),
      at(" " + he(e.label ?? e.priority), 1)
    ])) : (b(), E("span", {
      key: 1,
      class: "kanban-card-priority",
      role: "img",
      "data-priority": e.priority,
      "aria-label": "Priority: " + (e.label ?? e.priority),
      title: "Priority: " + (e.label ?? e.priority)
    }, [
      J(c(it), {
        name: c(Gt)[e.priority] ?? "tabler:flag"
      }, null, 8, ["name"])
    ], 8, _o));
  }
}), So = ["data-type", "aria-label", "title"], Po = /* @__PURE__ */ Be({
  __name: "IssueType",
  props: {
    type: {},
    label: {}
  },
  setup(e) {
    return (t, n) => (b(), E("span", {
      class: "kanban-card-type",
      role: "img",
      "data-type": e.type,
      "aria-label": e.label ?? e.type,
      title: e.label ?? e.type
    }, [
      J(c(it), {
        name: c(bo)(e.type)
      }, null, 8, ["name"])
    ], 8, So));
  }
}), Mo = ["data-key", "data-card-id", "data-compact", "aria-busy"], $o = ["tabindex", "aria-label", "title"], To = { dir: "auto" }, Eo = { class: "kanban-card-meta" }, zo = { class: "kanban-card-key" }, Io = {
  key: 1,
  class: "kanban-card-badges"
}, Ro = ["title"], Ao = ["title"], Oo = { key: 0 }, Lo = ["title", "aria-label"], Vo = ["tabindex", "aria-label", "aria-describedby", "disabled"], En = /* @__PURE__ */ Be({
  __name: "IssueCard",
  props: {
    item: {},
    context: {},
    placements: {},
    tabIndex: {},
    writable: { type: Boolean },
    pending: { type: Boolean },
    compact: { type: Boolean },
    person: {},
    parent: {},
    moveHelp: {}
  },
  emits: ["open", "menu", "focus", "prefetch", "cancelPrefetch", "pointer", "pickup"],
  setup(e, { emit: t }) {
    const n = e, a = t, o = Y(() => Jt(n.item)), i = Y(() => ha(n.placements, n.item.type).visible), s = Y(() => typeof n.item.values.priority == "string" ? n.item.values.priority : void 0), r = Y(() => Yt(n.item.values.assignee)), u = Y(() => {
      const f = n.item.values.labels;
      return Array.isArray(f) ? f.filter((l) => typeof l == "string") : [];
    });
    return (f, l) => (b(), E("article", {
      class: "kanban-card kx-card",
      "data-key": e.item.key,
      "data-card-id": e.item.id,
      "data-compact": e.compact || void 0,
      "aria-busy": e.pending || void 0,
      onPointerenter: l[6] || (l[6] = (g) => a("prefetch")),
      onPointerleave: l[7] || (l[7] = (g) => a("cancelPrefetch"))
    }, [
      Q("button", {
        type: "button",
        class: "kanban-card-title kx-focus-outline",
        tabindex: e.tabIndex,
        "aria-label": e.item.key + " " + o.value,
        title: o.value,
        onFocus: l[0] || (l[0] = (g) => {
          a("focus"), a("prefetch");
        }),
        onBlur: l[1] || (l[1] = (g) => a("cancelPrefetch")),
        onClick: l[2] || (l[2] = (g) => a("open"))
      }, [
        Q("span", To, he(o.value), 1)
      ], 40, $o),
      Q("div", Eo, [
        J(Po, {
          type: e.item.type,
          label: e.context.typeLabels[e.item.type]
        }, null, 8, ["type", "label"]),
        Q("span", zo, he(e.item.key), 1),
        s.value ? (b(), G(Co, {
          key: 0,
          priority: s.value,
          label: e.context.priorityLabels[s.value]
        }, null, 8, ["priority", "label"])) : U("", !0),
        i.value.length || u.value.length || e.parent ? (b(), E("div", Io, [
          e.parent ? (b(), E("span", {
            key: 0,
            class: "kanban-card-chip kx-tag-sm kx-tone-violet",
            "data-parent": "",
            title: "Parent: " + e.parent.key + " " + c(Jt)(e.parent)
          }, [
            Q("span", null, he(e.parent.key), 1)
          ], 8, Ro)) : u.value.length ? (b(), E("span", {
            key: 1,
            class: "kanban-card-chip kx-tag-sm kx-tone-neutral",
            title: "Labels: " + u.value.join(", ")
          }, [
            Q("span", null, he(u.value[0]), 1),
            u.value.length > 1 ? (b(), E("b", Oo, "+" + he(u.value.length - 1), 1)) : U("", !0)
          ], 8, Ao)) : U("", !0),
          (b(!0), E($e, null, Fe(i.value, (g) => (b(), G($t, {
            key: g.id,
            placement: g,
            input: { item: c(ya)(e.item) }
          }, null, 8, ["placement", "input"]))), 128))
        ])) : U("", !0),
        typeof e.item.values.story_points == "number" ? (b(), E("span", {
          key: 2,
          class: "kanban-points",
          title: e.item.values.story_points + " story points",
          "aria-label": e.item.values.story_points + " story points"
        }, he(e.item.values.story_points), 9, Lo)) : U("", !0),
        r.value ? (b(), G(ko, {
          key: 3,
          id: r.value.id,
          name: e.person
        }, null, 8, ["id", "name"])) : U("", !0)
      ]),
      e.writable ? (b(), E("button", {
        key: 0,
        type: "button",
        class: "kx-iconbtn kx-focus-outline kanban-card-menu",
        tabindex: e.tabIndex,
        "aria-label": "Move " + e.item.key,
        "aria-describedby": e.moveHelp,
        "aria-haspopup": "menu",
        disabled: e.pending,
        title: "Drag to move, or click for move options",
        onPointerdown: l[3] || (l[3] = (g) => a("pointer", g)),
        onKeydown: l[4] || (l[4] = (g) => a("pickup", g)),
        onClick: l[5] || (l[5] = (g) => a("menu", g))
      }, [
        J(c(it), { name: "tabler:grip-vertical" })
      ], 40, Vo)) : U("", !0)
    ], 40, Mo));
  }
}), xa = 8, qo = 18;
function _a(e, t, n, a, o, i) {
  const s = Math.max(0, Math.floor(e / n) - 1), r = Math.min(a, s + o, Math.ceil((e + t) / n) + 1);
  return Array.from({ length: Math.max(0, r - s) }, (f, l) => l + s);
}
function No(e, t, n, a, o) {
  return _a(e, t, n, a, xa);
}
function Bo(e, t, n, a, o) {
  return _a(e, t, n, a, qo);
}
function Fo(e, t, n, a, o, i = "after") {
  if (e === o) return;
  const s = a.filter((g) => g !== e), r = o === void 0 ? -1 : s.indexOf(o);
  if (o !== void 0 && r < 0) return;
  const u = r < 0 ? s.length : r + (i === "after" ? 1 : 0), f = s[u], l = s[u - 1];
  if (!(t === n && (a.indexOf(e) === u || !f && !l)))
    return { item: e, source: t, target: n, ...l ? { after: l } : {}, ...f ? { before: f } : {} };
}
const Xe = (e, t, n) => Math.max(t, Math.min(n, e)), ft = ({ x: e, y: t }) => "translate3d(" + e + "px," + t + "px,0)", Ot = (e) => ({ x: e.clientX, y: e.clientY });
function zn(e, t, n) {
  const a = Math.min(48, (n - t) / 3);
  return e < t + a ? -Math.round(18 * Xe((t + a - e) / a, 0, 1)) : e > n - a ? Math.round(18 * Xe((e - n + a) / a, 0, 1)) : 0;
}
function jo(e) {
  const t = be(), n = j(), a = be(), o = be(), i = j(!1), s = j(""), r = j(!1);
  let u, f = 0, l, g, $, x, L = !1;
  const M = (d) => e.columns().find((h) => h.id === d), k = (d) => e.columns().findIndex((h) => h.id === d), p = (d) => e.columnElement(k(d))?.querySelector(".kanban-column-body");
  function z(d) {
    $ = d, n.value ? n.value.style.transform = ft(d) : o.value && (o.value = { ...o.value, transform: ft(d) });
  }
  function F(d) {
    $ = { x: d.left, y: d.top }, o.value = { width: d.width + "px", height: d.height + "px", transform: ft($) };
  }
  function fe(d) {
    const h = t.value;
    !h || h.target.column === d.column && h.target.row === d.row || (t.value = { ...h, target: d }, h.target.column !== d.column && e.hold([.../* @__PURE__ */ new Set([h.source.column, d.column])]), s.value = M(d.column)?.title + ", position " + (d.row + 1) + ".");
  }
  function X(d, h, _, H) {
    t.value = { item: d, source: h, target: h, keyboard: H }, a.value = d, F(_), e.hold([h.column]), s.value = "Picked up " + d.key + ". " + M(h.column)?.title + ", position " + (h.row + 1) + ".", H && e.viewport.value?.focus({ preventScroll: !0 });
  }
  function ee(d, h, _) {
    if (d.button !== 0 || !d.isPrimary || u || t.value || r.value || !e.canMove(_.id)) return;
    const H = d.currentTarget.closest("[data-card-id]");
    if (!H) return;
    const O = Ot(d);
    u = {
      id: d.pointerId,
      source: h,
      item: _,
      rect: H.getBoundingClientRect(),
      start: O,
      point: O,
      overBoard: !0,
      rtl: getComputedStyle(H).direction === "rtl"
    };
  }
  function te(d) {
    const h = u;
    if (!(!h || d.pointerId !== h.id)) {
      if (h.point = Ot(d), !t.value) {
        if (Math.hypot(h.point.x - h.start.x, h.point.y - h.start.y) < 5) return;
        e.viewport.value?.setPointerCapture(h.id), X(h.item, h.source, h.rect, !1);
      }
      f || (f = requestAnimationFrame(Se));
    }
  }
  function Te(d, h) {
    const _ = e.viewport.value;
    if (!_) return;
    const { x: H, y: O } = d.point, D = _.getBoundingClientRect();
    if (d.overBoard = H >= D.left && H <= D.right && O >= D.top && O <= D.bottom, !d.overBoard) return;
    const me = _.scrollLeft, ae = d.rtl ? D.right - H - me : H - D.left + me, ye = Xe(Math.floor(ae / e.columnStride()), 0, e.columns().length - 1), ie = e.columns()[ye], we = e.columnElement(ye)?.querySelector(".kanban-column-body");
    if (!ie || !we) return;
    const xe = we.getBoundingClientRect(), Ae = we.scrollTop, _e = e.rowStride(), Ne = ie.items.length - +(ie.id === h.source.column);
    let w = O - xe.top - e.rowGap() + Ae;
    const P = h.target.column === ie.id ? h.target.row : void 0;
    P !== void 0 && w >= P * _e && (w = Math.max(P * _e, w - _e)), fe({ column: ie.id, row: Xe(Math.floor(w / _e + 0.5), 0, Ne) });
    const A = zn(H, D.left, D.right), K = zn(O, xe.top, D.bottom), pe = A ? _.scrollWidth - _.clientWidth : 0, Me = A ? Xe(me + A, d.rtl ? -pe : 0, d.rtl ? 0 : pe) : me, De = K ? Xe(Ae + K, 0, we.scrollHeight - we.clientHeight) : Ae;
    return { viewport: _, scroll: we, oldX: me, oldY: Ae, nextX: Me, nextY: De };
  }
  function Se() {
    f = 0;
    const d = u, h = t.value;
    if (!d || !h) return;
    const _ = Te(d, h);
    if (Re(d), !_) return;
    const { oldX: H, oldY: O, nextX: D, nextY: me } = _;
    H !== D && (_.viewport.scrollLeft = D), O !== me && (_.scroll.scrollTop = me), (H !== D || O !== me) && (f = requestAnimationFrame(Se));
  }
  function Re(d) {
    z({
      x: d.rect.left + d.point.x - d.start.x,
      y: d.rect.top + d.point.y - d.start.y
    });
  }
  function Oe() {
    u && e.viewport.value?.hasPointerCapture(u.id) && e.viewport.value.releasePointerCapture(u.id), u = void 0, cancelAnimationFrame(f), f = 0;
  }
  function ke(d) {
    const h = u;
    if (!h || d.pointerId !== h.id) return;
    const _ = t.value;
    _ && d.type === "pointerup" && (h.point = Ot(d), Te(h, _), Re(h)), Oe(), _ && (d.type === "pointerup" && h.overBoard ? ue() : ce());
  }
  function Pe(d) {
    const h = p(d.column);
    if (!h) return;
    const _ = h.querySelector(".kanban-row-track")?.getBoundingClientRect();
    if (!_) return;
    const H = _.top + d.row * e.rowStride(), O = h.getBoundingClientRect(), D = e.viewport.value?.getBoundingClientRect();
    if (!(!D || H + e.rowStride() < O.top || H > O.bottom || _.right < D.left || _.left > D.right))
      return { x: _.left, y: H };
  }
  async function Ee(d) {
    const h = n.value;
    if (!h || l?.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const _ = d ? { transform: ft(d) } : { opacity: 0 };
    g?.cancel(), g = h.animate([{ transform: ft($) }, _], {
      duration: 150,
      easing: "cubic-bezier(.2,.75,.25,1)",
      fill: "forwards"
    }), await g.finished.catch(() => {
    }), d && z(d), g?.cancel();
  }
  function le(d, h, _) {
    const O = _.items.filter((D) => D.id !== d.item.id)[d.target.row];
    return Fo(
      d.item.id,
      h.state,
      _.state,
      _.items.map((D) => D.id),
      O?.id,
      O ? "before" : "after"
    );
  }
  function q() {
    o.value = void 0, a.value = void 0, i.value = !1;
  }
  async function ce(d = !0) {
    const h = t.value;
    if (!h || r.value) return;
    Oe(), r.value = !0, t.value = void 0, e.hold([]), await Je(), await Ee(Pe(h.source)), q(), s.value = "Move cancelled.", r.value = !1;
    const _ = M(h.source.column);
    d && h.keyboard && _ && await e.focus(h.item.id, _.state);
  }
  function B() {
    const d = t.value;
    if (!x || !d) return;
    const h = M(d.source.column), _ = M(d.target.column);
    (!h || !_ || (x.sequence === void 0 ? h !== x.source && _ !== x.target : (h.asOf ?? -1) >= x.sequence && (_.asOf ?? -1) >= x.sequence)) && (t.value = void 0, x = void 0, r.value = !1);
  }
  se(e.columns, B);
  async function ue() {
    const d = t.value;
    if (!d || r.value) return;
    const h = M(d.source.column), _ = M(d.target.column), H = h && _ && le(d, h, _);
    if (!h || !_ || !H || !e.canMove(d.item.id)) {
      await ce();
      return;
    }
    r.value = !0;
    const O = Pe(d.target);
    t.value = { ...d, placed: !0 }, e.hold([]);
    const D = e.move(H);
    await Je(), await Ee(O), i.value = !0;
    const me = await D;
    if (!L) {
      if (me.status === "applied") {
        q(), s.value = "Moved " + d.item.key + " to " + _.title + ".", x = { sequence: me.sequence, source: h, target: _ }, B(), d.keyboard && await e.focus(d.item.id, _.state);
        return;
      }
      i.value = !1, t.value = void 0, await Je(), await Ee(Pe(d.source)), q(), s.value = me.status === "fields" ? "Complete the required fields to move " + d.item.key + "." : "Move refused. " + d.item.key + " returned to " + h.title + ".", r.value = !1, d.keyboard && me.status !== "fields" && await e.focus(d.item.id, h.state);
    }
  }
  function I(d, h, _) {
    if (d.key !== " " || t.value || r.value || !e.canMove(_.id)) return;
    const H = d.currentTarget.closest("[data-card-id]");
    H && (d.preventDefault(), d.stopPropagation(), X(_, h, H.getBoundingClientRect(), !0));
  }
  async function W(d) {
    const h = t.value;
    if (!h?.keyboard || h.placed || r.value) return;
    const { key: _ } = d;
    if (_ === "Tab") {
      ce(!1);
      return;
    }
    if (![" ", "Enter", "ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"].includes(_)) return;
    if (d.preventDefault(), _ === " " || _ === "Enter") {
      await ue();
      return;
    }
    const H = _ === "ArrowLeft" || _ === "ArrowRight", O = _ === "ArrowLeft" || _ === "ArrowUp" ? -1 : 1, D = e.viewport.value && getComputedStyle(e.viewport.value).direction === "rtl", me = k(h.target.column), ae = e.columns()[Xe(me + (H ? O * (D ? -1 : 1) : 0), 0, e.columns().length - 1)];
    if (!ae) return;
    const ye = Xe(h.target.row + (H ? 0 : O), 0, ae.items.length - +(ae.id === h.source.column));
    fe({ column: ae.id, row: ye }), await e.reveal(ae.id, ye);
    const ie = Pe({ column: ae.id, row: ye });
    ie && t.value?.target.column === ae.id && t.value.target.row === ye && z(ie);
  }
  function Z(d) {
    d.key !== "Escape" || !t.value || r.value || (d.preventDefault(), d.stopPropagation(), ce());
  }
  function ge() {
    t.value && !r.value ? ce(!1) : u && Oe();
  }
  return se([e.viewport, e.active], ([d, h], _, H) => {
    const O = d?.ownerDocument.defaultView;
    !h || !O || (l = O, O.addEventListener("pointermove", te, { passive: !0 }), O.addEventListener("pointerup", ke), O.addEventListener("pointercancel", ke), O.addEventListener("keydown", Z, !0), O.addEventListener("blur", ge), H(() => {
      O.removeEventListener("pointermove", te), O.removeEventListener("pointerup", ke), O.removeEventListener("pointercancel", ke), O.removeEventListener("keydown", Z, !0), O.removeEventListener("blur", ge), Oe(), t.value && !r.value && ce(!1);
    }));
  }, { flush: "post" }), ot(() => {
    L = !0, Oe(), g?.cancel(), e.hold([]);
  }), { pick: t, moving: r, lift: n, liftItem: a, liftBox: o, landing: i, announcement: s, begin: ee, pickup: I, keyboard: W, finish: ue, start: X, setTarget: fe };
}
const Wo = {
  key: 0,
  class: "kanban-window-tools"
}, Do = {
  key: 1,
  class: "kanban-status-nav",
  "aria-label": "Jump to status"
}, Ho = ["data-moving", "data-compact"], Uo = { class: "kanban-column-head" }, Ko = ["data-status-tone"], Jo = ["title"], Yo = ["aria-label"], Go = ["onScrollPassive"], Xo = ["onKeydown"], Zo = {
  key: 1,
  class: "kanban-drop-slot",
  "aria-hidden": "true"
}, Qo = {
  key: 0,
  class: "kanban-column-footer"
}, er = {
  key: 0,
  role: "alert"
}, tr = {
  key: 1,
  class: "kanban-column-empty"
}, nr = ["id"], ar = {
  class: "kanban-visually-hidden",
  role: "status"
}, In = 2, ir = /* @__PURE__ */ Be({
  __name: "BoardViewport",
  props: {
    columns: {},
    context: {},
    placements: {},
    writable: { type: Boolean },
    active: { type: Boolean },
    compact: { type: Boolean },
    frozen: { type: Boolean },
    openIssueState: {},
    statusHost: {},
    move: { type: Function },
    pendingIds: {},
    paging: {},
    person: { type: Function },
    destinations: { type: Function }
  },
  emits: ["open", "more", "prefetch", "cancelPrefetch", "visible", "hold", "window"],
  setup(e, { expose: t, emit: n }) {
    const a = e, o = n, i = j(), s = j(), r = be([]), u = j(0), f = j(0), l = j(0), g = j(), $ = be(/* @__PURE__ */ new Map()), x = Qt(), L = j(0), M = j(0), k = Y(() => (a.compact ? 60 : 80) + M.value), p = Y(() => u.value <= 520), z = j(0);
    se(u, (v) => {
      (!a.frozen || !z.value) && (z.value = v);
    }, { immediate: !0 });
    const F = Y(() => Math.max(
      (p.value ? 260 : 216) + L.value,
      (z.value + L.value) / Math.min(5, a.columns.length || 1)
    )), fe = Y(() => Math.max(u.value, F.value * a.columns.length - L.value)), X = Y(() => {
      const v = a.openIssueState;
      if (!v) return -1;
      const y = typeof v == "string" ? [v] : Object.values(v);
      return a.columns.findIndex((m) => y.includes(m.state));
    });
    se([X, u, F], ([v]) => {
      v >= 0 && u.value && K(v);
    }, { flush: "post" });
    const ee = jo({
      viewport: i,
      active: () => a.active,
      columns: () => a.columns,
      columnElement: A,
      columnStride: () => F.value,
      rowStride: () => k.value,
      rowGap: () => M.value,
      canMove: ie,
      hold: (v) => o("hold", v),
      move: (v) => a.move(v),
      reveal: pe,
      focus: (v, y) => Me(v, y, !0)
    }), { pick: te, moving: Te, lift: Se, liftItem: Re, liftBox: Oe, landing: ke, announcement: Pe } = ee, Ee = Y((v) => {
      if (!u.value || !f.value) return [];
      const y = No(l.value, u.value, F.value, a.columns.length), m = te.value ? [te.value.source.column, te.value.target.column].map((T) => a.columns.findIndex((V) => V.id === T)) : [];
      for (const T of new Set(m))
        if (!(T < 0 || y.includes(T))) {
          if (y.length === xa) {
            const V = y.find((N) => N * F.value < l.value - F.value && !m.includes(N)) ?? [...y].reverse().find((N) => !m.includes(N));
            V !== void 0 && y.splice(y.indexOf(V), 1);
          }
          y.push(T);
        }
      return m.length && y.sort((T, V) => T - V), v?.length === y.length && y.every((T, V) => T === v[V]) ? v : y;
    }), le = be([]);
    let q = 0;
    function ce() {
      q = 0;
      const v = Ee.value, y = le.value.filter((N) => v.includes(N)), m = v.filter((N) => !y.includes(N)), T = (N) => N * F.value < l.value + u.value && (N + 1) * F.value > l.value, V = [...m.filter(T), ...m.filter((N) => !T(N))].slice(0, In);
      le.value = [...y, ...V].sort((N, de) => N - de), m.length > V.length && (q = requestAnimationFrame(ce));
    }
    se(Ee, (v) => {
      cancelAnimationFrame(q), q = 0, v.filter((m) => !le.value.includes(m)).length <= In || !le.value.length || te.value ? le.value = v : ce();
    }, { immediate: !0 });
    const B = Y(() => l.value === 0 ? a.columns[0]?.id : l.value >= fe.value - u.value - 1 ? a.columns.at(-1)?.id : a.columns[Math.round(l.value / F.value)]?.id), ue = Y(() => a.columns.map((v) => ({ id: v.id, title: v.title + " (" + v.count + ")" }))), I = Y(() => new Map(a.columns.flatMap((v) => v.items.map((y) => [y.id, y]))));
    function W(v) {
      return v.parent ? I.value.get(v.parent) : void 0;
    }
    const Z = Y(() => Object.fromEntries(a.context.statuses.map((v) => [v.id, ba(v)]))), ge = Y(() => le.value.find((v) => a.columns[v].items.length > 0));
    let d, h = 0, _ = 0, H;
    const O = /* @__PURE__ */ new Map();
    se(() => le.value.map((v) => a.columns[v].id).join("\0"), () => {
      o("visible", le.value.map((v) => a.columns[v].id));
    }, { immediate: !0 }), se(() => a.columns, async (v, y) => {
      const m = new Map($.value), T = k.value;
      for (const V of le.value) {
        const N = v[V], de = y.find((ne) => ne.id === N.id), oe = A(V)?.querySelector(".kanban-column-body");
        if (!de || !oe || de === N || !oe.scrollTop || te.value?.source.column === N.id || te.value?.target.column === N.id) continue;
        const C = Math.floor(oe.scrollTop / T), S = de.items[C], R = S && N.items.findIndex((ne) => ne.id === S.id);
        R !== void 0 && R >= 0 && C !== R && m.set(N.id, oe.scrollTop + (R - C) * T);
      }
      [...m].every(([V, N]) => $.value.get(V) === N) || await D(m);
    }), se(k, (v, y) => {
      const m = new Map([...$.value, ...O]);
      O.clear();
      for (const [T, V] of m) m.set(T, V * v / y);
      D(m);
    }), Hn(() => {
      const v = i.value;
      if (!v) return;
      const y = () => {
        const m = getComputedStyle(v);
        M.value = parseFloat(m.rowGap) || 0, L.value = parseFloat(m.columnGap) || 0, u.value = v.clientWidth, f.value = v.clientHeight;
      };
      y(), d = new ResizeObserver(([m]) => {
        !m || m.contentRect.width <= 0 || y();
      }), d.observe(v);
    }), se(() => a.active, (v) => {
      v || (cancelAnimationFrame(_), _ = 0, O.clear(), H = void 0, h++, s.value?.hide());
    }), ot(() => {
      d?.disconnect(), cancelAnimationFrame(_), cancelAnimationFrame(q), h++;
    });
    async function D(v) {
      $.value = v, await Je();
      for (const y of le.value) {
        const m = A(y)?.querySelector(".kanban-column-body");
        m && (m.scrollTop = v.get(a.columns[y].id) ?? 0);
      }
    }
    const me = Y((v) => {
      const y = le.value.map(m);
      return v?.length === y.length && y.every((T, V) => T === v[V]) ? v : y;
      function m(T) {
        const V = a.columns[T], N = te.value, de = N?.source.column === V.id, oe = N?.target.column === V.id;
        let C = -1;
        if (N && (de || oe && N.placed)) {
          const Ue = N.source.row;
          C = V.items[Ue]?.id === N.item.id ? Ue : V.items.findIndex((kt) => kt.id === N.item.id);
        }
        const S = V.items.length - +(C >= 0), R = N && oe ? Math.min(N.target.row, S) : -1, ne = S + +(R >= 0), re = Bo($.value.get(V.id) ?? 0, Math.max(0, f.value - 40), k.value, ne), ve = de || oe ? N : void 0, et = N?.placed ? Number(oe && C < 0) - Number(de && !oe && C >= 0) : 0, Ve = V.count + et, ze = v?.find((Ue) => Ue.index === T);
        if (ze?.column.items === V.items && ze.preview === ve && re.length === ze.window.length && re[0] === ze.window[0] && ze.slots === ne)
          return ze.column === V ? ze : { ...ze, column: V, count: Ve };
        const Ea = re.map((Ue) => {
          if (Ue === R) return { row: Ue, base: Ue, item: N?.placed ? N.item : void 0 };
          const kt = Ue - +(R >= 0 && Ue > R), sn = kt + +(C >= 0 && kt >= C);
          return { row: Ue, base: sn, item: V.items[sn] };
        });
        return { column: V, index: T, rows: Ea, window: re, slots: ne, count: Ve, target: oe && !N?.placed, preview: ve };
      }
    });
    function ae(v, y) {
      return g.value ? y.some(({ item: m }) => m?.id === g.value) ? g.value : "" : v === ge.value ? "first" : "";
    }
    function ye(v, y, m) {
      return g.value === v.id || !g.value && y === ge.value && m === 0 ? 0 : -1;
    }
    function ie(v) {
      return a.writable && !a.pendingIds.has(v);
    }
    function we() {
      return i.value && getComputedStyle(i.value).direction === "rtl";
    }
    function xe(v, y) {
      O.set(v, y.currentTarget.scrollTop), _e();
    }
    function Ae(v) {
      H = Math.abs(v.currentTarget.scrollLeft), _e();
    }
    function _e() {
      _ || (_ = requestAnimationFrame(() => {
        if (_ = 0, H !== void 0 && (l.value = H, H = void 0), O.size) {
          $.value = new Map([...$.value, ...O]);
          for (const [v, y] of O) o("window", v, Math.floor(y / k.value));
          O.clear();
        }
      }));
    }
    const Ne = {
      mounted(v, { value: y }) {
        const m = $.value.get(y);
        m && (v.scrollTop = m);
      }
    };
    async function w(v) {
      const y = i.value;
      v < 0 || !y || (l.value = Math.min(v * F.value, y.scrollWidth - y.clientWidth), await Je(), y.scrollLeft = we() ? -l.value : l.value);
    }
    function P(v) {
      return w(a.columns.findIndex((y) => y.id === v));
    }
    function A(v) {
      return i.value?.querySelector('[data-column-index="' + v + '"]');
    }
    function K(v) {
      const y = v * F.value, m = Math.abs(i.value?.scrollLeft ?? 0);
      if (y < m || y + F.value - L.value > m + u.value) return w(v);
    }
    async function pe(v, y) {
      const m = a.columns.findIndex((N) => N.id === v);
      await K(m), await Je();
      const T = A(m)?.querySelector(".kanban-column-body");
      if (!T || y < 0) return;
      const V = y * k.value;
      V < T.scrollTop ? T.scrollTop = V : V + k.value > T.scrollTop + T.clientHeight && (T.scrollTop = V + k.value - T.clientHeight), $.value = new Map($.value).set(v, T.scrollTop), await Je();
    }
    async function Me(v, y, m = !1) {
      const T = te.value, V = T?.placed && T.item.id === v ? a.columns.find((S) => S.id === T.target.column) : a.columns.find((S) => S.items.some((R) => R.id === v)) ?? a.columns.find((S) => S.state === y);
      if (!V) {
        i.value?.focus();
        return;
      }
      const N = T?.placed && T.item.id === v ? T.target.row : V.items.findIndex((S) => S.id === v);
      await pe(V.id, N);
      const de = A(a.columns.indexOf(V)), oe = '[data-card-id="' + CSS.escape(v) + '"] ' + (m ? ".kanban-card-menu" : ".kanban-card-title"), C = de?.querySelector(oe);
      if (!C) {
        de?.focus({ preventScroll: !0 });
        return;
      }
      g.value = v, C.focus({ preventScroll: !0 });
    }
    t({ restore: Me });
    function De(v, y, m) {
      if (!(v.target instanceof HTMLElement) || !v.target.classList.contains("kanban-card-title")) return;
      let T = y, V = m;
      if (v.key === "ArrowDown") V++;
      else if (v.key === "ArrowUp") V--;
      else if (v.key === "ArrowRight") T += we() ? -1 : 1;
      else if (v.key === "ArrowLeft") T += we() ? 1 : -1;
      else return;
      const N = a.columns[T], de = N?.items[Math.min(V, N.items.length - 1)];
      !N || !de || (v.preventDefault(), Me(de.id, N.state));
    }
    async function We(v, y, m, T, V) {
      if (te.value || Te.value || !ie(m)) return;
      const N = a.columns.findIndex((re) => re.id === y), de = a.columns[N], oe = a.columns.find((re) => re.id === T);
      if (!de || !oe) return;
      const C = de.items.findIndex((re) => re.id === m), S = de.items[C], R = A(N)?.querySelector('[data-card-id="' + CSS.escape(m) + '"]');
      if (!R || !S) return;
      const ne = V ? Math.max(0, Math.min(C + V, de.items.length - 1)) : oe.items.length;
      ee.start(S, { column: de.id, row: C }, R.getBoundingClientRect(), v.detail === 0), ee.setTarget({ column: oe.id, row: ne }), await pe(oe.id, ne), await ee.finish();
    }
    async function He(v, y, m, T) {
      const V = ++h, N = y.items.length, de = [
        { label: "Move up", disabled: T === 0, command: () => We(v, y.id, m.id, y.id, -1) },
        { label: "Move down", disabled: T === N - 1, command: () => We(v, y.id, m.id, y.id, 1) }
      ];
      r.value = [...de, { label: "Checking eligible statuses…", disabled: !0 }], s.value?.toggle(v);
      try {
        const oe = await a.destinations(m);
        if (V !== h) return;
        r.value = [...de, ...oe.map((C) => ({
          label: a.context.statusLabels[C] ?? C,
          command: () => {
            const S = a.columns.find((R) => R.state === C);
            S && We(v, y.id, m.id, S.id);
          }
        }))];
      } catch (oe) {
        V === h && (r.value = [...de, { label: ct(oe).message, disabled: !0 }]);
      }
    }
    function je(v) {
      const y = a.paging.get(v.id);
      return y === void 0 || y === !0 ? void 0 : ct(y).message;
    }
    return (v, y) => (b(), E($e, null, [
      (b(), G(Tt, {
        to: e.statusHost,
        disabled: !e.statusHost,
        defer: !0
      }, [
        e.active && e.columns.length > 5 ? (b(), E("div", Wo, [
          J(c(zt), {
            "model-value": B.value,
            options: ue.value,
            "option-value": "id",
            "option-label": "title",
            "aria-label": "Jump to status",
            size: "small",
            "onUpdate:modelValue": P
          }, null, 8, ["model-value", "options"])
        ])) : e.active && p.value && e.columns.length > 1 ? (b(), E("nav", Do, [
          (b(!0), E($e, null, Fe(e.columns, (m) => (b(), G(c(Le), {
            key: m.id,
            label: m.title,
            "aria-current": B.value === m.id ? "true" : void 0,
            size: "small",
            outlined: "",
            severity: "secondary",
            onClick: (T) => P(m.id)
          }, null, 8, ["label", "aria-current", "onClick"]))), 128))
        ])) : U("", !0)
      ], 8, ["to", "disabled"])),
      Q("section", {
        ref_key: "viewport",
        ref: i,
        class: "kanban-board-viewport kx-focus-outline",
        "data-moving": !!c(te) || c(Te) || void 0,
        "data-compact": e.compact || void 0,
        "aria-label": "Workflow board",
        tabindex: "0",
        onScrollPassive: Ae,
        onKeydown: y[3] || (y[3] = //@ts-ignore
        (...m) => c(ee).keyboard && c(ee).keyboard(...m))
      }, [
        Q("div", {
          class: "kanban-board-track",
          style: ut({ width: fe.value + "px" })
        }, [
          (b(!0), E($e, null, Fe(me.value, ({ column: m, index: T, rows: V, slots: N, count: de, target: oe }, C, S, R) => {
            const ne = [
              m,
              T,
              V,
              N,
              de,
              oe,
              F.value,
              k.value,
              e.context,
              e.placements,
              e.compact,
              e.writable,
              e.pendingIds,
              e.paging,
              ae(T, V),
              ...V.map(({ item: ve }) => ve && e.person(ve)),
              ...V.map(({ item: ve }) => ve && W(ve))
            ];
            if (R && R.el && R.key === m.id && Va(R, ne)) return R;
            const re = (b(), E("section", {
              key: m.id,
              class: "kanban-column kx-focus-outline",
              style: ut({ width: F.value - L.value + "px", insetInlineStart: T * F.value + "px" }),
              "data-state": m.state,
              "data-column-index": T,
              "data-drop-target": oe || void 0,
              "aria-label": m.title,
              tabindex: "-1"
            }, [
              Q("header", Uo, [
                Q("span", {
                  class: "kanban-column-signal",
                  "data-status-tone": Z.value[m.state] ?? "secondary",
                  "aria-hidden": "true"
                }, null, 8, Ko),
                Q("h2", {
                  title: m.title
                }, he(m.title), 9, Jo),
                Q("span", {
                  class: "kanban-column-count",
                  "aria-label": de + " issues"
                }, he(de), 9, Yo)
              ]),
              mt((b(), E("div", {
                class: "kanban-column-body",
                onScrollPassive: (ve) => xe(m.id, ve)
              }, [
                Q("div", {
                  class: "kanban-row-track",
                  style: ut({ height: N * k.value + "px" })
                }, [
                  (b(!0), E($e, null, Fe(V, ({ row: ve, base: et, item: Ve }) => (b(), E("div", {
                    key: Ve?.id ?? "drop-slot",
                    class: "kanban-row",
                    style: ut({
                      insetBlockStart: et * k.value + "px",
                      height: k.value - M.value + "px",
                      transform: ve === et ? void 0 : "translateY(" + (ve - et) * k.value + "px)"
                    }),
                    onKeydown: (ze) => Ve && De(ze, T, ve)
                  }, [
                    Ve ? (b(), G(En, {
                      key: 0,
                      item: Ve,
                      context: e.context,
                      placements: e.placements,
                      compact: e.compact,
                      writable: e.writable,
                      pending: e.pendingIds.has(Ve.id),
                      person: e.person(Ve),
                      parent: W(Ve),
                      "move-help": c(x),
                      "tab-index": ye(Ve, T, ve),
                      onOpen: (ze) => o("open", Ve),
                      onFocus: (ze) => g.value = Ve.id,
                      onPrefetch: (ze) => o("prefetch", Ve.id),
                      onCancelPrefetch: y[0] || (y[0] = (ze) => o("cancelPrefetch")),
                      onMenu: (ze) => He(ze, m, Ve, ve),
                      onPickup: (ze) => c(ee).pickup(ze, { column: m.id, row: ve }, Ve),
                      onPointer: (ze) => c(ee).begin(ze, { column: m.id, row: ve }, Ve)
                    }, null, 8, ["item", "context", "placements", "compact", "writable", "pending", "person", "parent", "move-help", "tab-index", "onOpen", "onFocus", "onPrefetch", "onMenu", "onPickup", "onPointer"])) : (b(), E("div", Zo))
                  ], 44, Xo))), 128))
                ], 4),
                m.after ? (b(), E("div", Qo, [
                  je(m) ? (b(), E("p", er, he(je(m)), 1)) : U("", !0),
                  J(c(Le), {
                    label: je(m) ? "Retry" : "Load more issues",
                    text: "",
                    size: "small",
                    severity: "secondary",
                    loading: e.paging.get(m.id) === !0,
                    onClick: (ve) => o("more", m)
                  }, null, 8, ["label", "loading", "onClick"])
                ])) : N ? U("", !0) : (b(), E("p", tr, [
                  J(c(qe), {
                    icon: "tabler:inbox",
                    "aria-hidden": "true"
                  }),
                  y[4] || (y[4] = at(" No issues", -1))
                ]))
              ], 40, Go)), [
                [Ne, m.id]
              ])
            ], 12, ["data-state", "data-column-index", "data-drop-target", "aria-label"]));
            return re.memo = ne, re;
          }, y, 1), 128))
        ], 4)
      ], 40, Ho),
      c(Oe) && c(Re) ? mt((b(), E("div", {
        key: 0,
        ref_key: "lift",
        ref: Se,
        class: "kanban-drag-lift",
        style: ut(c(Oe)),
        inert: "",
        "aria-hidden": "true"
      }, [
        J(En, {
          item: c(Re),
          context: e.context,
          placements: [],
          compact: e.compact,
          writable: e.writable,
          pending: !1,
          person: e.person(c(Re)),
          parent: W(c(Re)),
          "tab-index": -1
        }, null, 8, ["item", "context", "compact", "writable", "person", "parent"])
      ], 4)), [
        [Ct, !c(ke)]
      ]) : U("", !0),
      Q("span", {
        id: c(x),
        class: "kanban-visually-hidden"
      }, "Press Space to pick up, use arrow keys to move, and press Space to drop or Escape to cancel.", 8, nr),
      Q("span", ar, he(c(Pe)), 1),
      J(c(Dn), {
        ref_key: "menu",
        ref: s,
        model: r.value,
        popup: ""
      }, null, 8, ["model"])
    ], 64));
  }
});
function Rn(e, t, n = []) {
  const { item: a, access: o, transitions: i, field_edit: s } = e;
  if (!o.write || a.id !== t.item || a.state !== t.source) return;
  const r = t.before || t.after ? [{
    op: "rank",
    item: a.id,
    ...t.before ? { before: t.before } : {},
    ...t.after ? { after: t.after } : {}
  }] : [];
  if (t.source === t.target)
    return r.length ? (r[0].expect_version = a.version, { operations: r, required: [] }) : void 0;
  const u = i?.find((l) => !l.region && l.to === t.target);
  if (!u) return;
  const f = [.../* @__PURE__ */ new Set([...u.require ?? [], ...n])].filter((l) => a.values[l] == null);
  if (!f.some((l) => s?.[l] !== "editable"))
    return {
      operations: [{ op: "transition", item: a.id, transition: u.id, expect_version: a.version }, ...r],
      required: f
    };
}
function Ca(e) {
  let t, n = !1, a = !1, o = !1, i = !1, s = -1 / 0, r;
  function u() {
    i || o || !a || r !== void 0 || (r = setTimeout(async () => {
      r = void 0, a = !1, o = !0, s = Date.now();
      const g = { minSeq: t, revalidate: n };
      n = !1;
      try {
        await e(g);
      } finally {
        o = !1, u();
      }
    }, Math.max(0, 1e3 - (Date.now() - s))));
  }
  function f(g, $ = !1) {
    g !== void 0 && (!Number.isSafeInteger(g) || g < 0) || !$ && g !== void 0 && t !== void 0 && g <= t || (n ||= $, g !== void 0 && (t = Math.max(t ?? 0, g)), a = !0, u());
  }
  function l() {
    i = !0, clearTimeout(r);
  }
  return { invalidate: f, stop: l };
}
function pt(e) {
  return !!e && typeof e == "object" && !Array.isArray(e);
}
function or(e, t) {
  if (t == null) return t;
  switch (e) {
    case "boolean":
    case "checkbox":
      return typeof t == "boolean" ? t : t === "true" ? !0 : t === "false" ? !1 : t;
    case "number":
    case "integer": {
      if (typeof t == "number") return t;
      if (typeof t == "string" && t.trim() !== "") {
        const n = Number(t);
        if (!Number.isNaN(n)) return n;
      }
      return t;
    }
    case "object":
    case "array":
      if (typeof t == "string")
        try {
          const n = JSON.parse(t);
          if (n && typeof n == "object") return n;
        } catch {
        }
      return t;
    default:
      return t;
  }
}
function rr(e, t) {
  if (!t) return e;
  const n = {};
  for (const [a, o] of Object.entries(e))
    n[a] = or(t[a], o);
  return n;
}
function sr(e, t, n) {
  if (t !== void 0 && !t) return null;
  const a = pt(e) ? e : {}, o = [
    a,
    pt(a.data) ? a.data : null,
    pt(a.payload) ? a.payload : null,
    pt(a.detail) ? a.detail : null
  ].filter(Boolean);
  for (const i of o) {
    if (i.event !== "component.meta.changed" && i.event !== "component.deleting" && i.event !== "component.deleted") continue;
    const s = String(i.component_id || ""), r = String(a.topic || i.topic || "");
    if (t === void 0) {
      if (!s && (!r.startsWith("component.") || r === "component.")) continue;
    } else if (s && s !== t || !s && r !== `component.${t}`) continue;
    const u = s || t || r.slice(10);
    return i.event === "component.deleting" && typeof i.deletion_job_id == "string" && i.deletion_job_id ? { event: i.event, component_id: u, deletion_job_id: i.deletion_job_id } : i.event !== "component.meta.changed" ? { event: i.event, component_id: u } : {
      event: "component.meta.changed",
      component_id: u,
      meta: rr(pt(i.meta) ? i.meta : {}, n),
      deleted: Array.isArray(i.deleted) ? i.deleted.map(String) : []
    };
  }
  return null;
}
function Sa(e, t, n) {
  const a = Ft("component." + e, (i) => {
    const s = sr(i, e, { last_event_seq: "integer", generation: "integer" });
    if (s?.event !== "component.meta.changed") {
      t.invalidate(void 0, !0);
      return;
    }
    const { last_event_seq: r, generation: u, ui_app: f, title: l, status: g } = s.meta, $ = n(), x = typeof r != "number" || !!$ && typeof u == "number" && u !== $.generation || typeof f == "string" && f !== pa || !!$ && typeof l == "string" && l !== $.title || typeof g == "string" && g !== "ready" || s.deleted.includes("ui_app");
    t.invalidate(typeof r == "number" ? r : void 0, x);
  }), o = Ft("@reconnect", () => t.invalidate(void 0, !0));
  return () => {
    a(), o();
  };
}
const lr = { class: "kanban-filter-fields" }, cr = ["for"], ur = {
  key: 0,
  class: "kanban-filter-chips",
  role: "group",
  "aria-label": "Active filters"
}, dr = /* @__PURE__ */ Be({
  __name: "FilterBar",
  props: {
    board: {},
    context: {},
    placements: {},
    selection: {},
    control: {}
  },
  emits: ["apply"],
  setup(e, { emit: t }) {
    const n = e, a = t, o = j(), i = j(), s = j(!1), r = Qt(), u = Y(() => {
      const M = n.context.fields.filter(oo), k = [
        { id: "type", title: "Type", options: n.context.itemTypes.map((p) => ({ id: p.id, label: p.title })) },
        { id: "state", title: "Status", options: n.context.statuses.map((p) => ({ id: p.id, label: p.name })) },
        ...M.filter((p) => p.code === "priority" && p.options?.length).map((p) => ({ id: p.code, title: p.title ?? p.code, options: p.options ?? [] }))
      ];
      for (const p of n.placements) {
        if (p.slot !== "filter" || p.tag || !p.target.startsWith("field:")) continue;
        const z = p.target.slice(6);
        if (k.some((fe) => fe.id === z)) continue;
        const F = n.context.fields.find((fe) => fe.code === z)?.options;
        F?.length && k.push({ id: z, title: p.title, options: F });
      }
      return k;
    }), f = Y(() => n.placements.filter((M) => M.slot === "filter" && M.tag));
    function l(M, k) {
      const p = n.selection.filter((z) => z.id !== M);
      k && p.push(k), a("apply", p);
    }
    function g(M) {
      const k = n.selection.find((p) => p.id === M)?.selection.where;
      return k && "value" in k ? k.value : void 0;
    }
    function $(M, k) {
      const p = M.options.find((z) => z.id === k);
      l(M.id, p ? {
        id: M.id,
        label: M.title + ": " + (p.label ?? p.id),
        selection: { where: { field: M.id, op: "eq", value: p.id } }
      } : void 0);
    }
    function x(M, k) {
      if (k === null) return l(M.id);
      const p = vo(M, k);
      p && l(M.id, { id: M.id, label: M.title, selection: p });
    }
    function L() {
      s.value = !0, i.value?.querySelector('[role="combobox"]')?.focus({ preventScroll: !0 });
    }
    return (M, k) => (b(), E($e, null, [
      (b(), G(Tt, {
        to: e.control,
        disabled: !e.control
      }, [
        Q("div", {
          ref_key: "anchor",
          ref: i,
          class: "kanban-filter-anchor"
        }, [
          J(c(Le), {
            class: "kanban-filter-trigger",
            label: "Filter",
            badge: e.selection.length ? String(e.selection.length) : void 0,
            "aria-label": "Filter" + (e.selection.length ? ", " + e.selection.length + " active" : ""),
            "aria-haspopup": "dialog",
            "aria-expanded": s.value,
            title: "Filter issues",
            type: "button",
            severity: "secondary",
            outlined: "",
            onClick: k[0] || (k[0] = vt((p) => o.value?.toggle(p), ["stop"]))
          }, {
            icon: Ie(({ class: p }) => [
              J(c(qe), {
                icon: "tabler:filter",
                class: Qe(p),
                "aria-hidden": "true"
              }, null, 8, ["class"])
            ]),
            _: 1
          }, 8, ["badge", "aria-label", "aria-expanded"]),
          J(c(Ka), {
            ref_key: "popover",
            ref: o,
            "append-to": "self",
            pt: { root: { class: "kanban-filter-popover" } },
            "aria-label": "Issue filters",
            onShow: L,
            onHide: k[1] || (k[1] = (p) => s.value = !1)
          }, {
            default: Ie(() => [
              Q("div", lr, [
                (b(!0), E($e, null, Fe(u.value, (p) => (b(), E("div", {
                  key: p.id,
                  class: "kanban-filter-field"
                }, [
                  Q("label", {
                    for: c(r) + "-" + p.id
                  }, he(p.title), 9, cr),
                  J(c(zt), {
                    "input-id": c(r) + "-" + p.id,
                    "model-value": g(p.id),
                    options: p.options,
                    "option-label": "label",
                    "option-value": "id",
                    "aria-label": p.title,
                    placeholder: "Any",
                    size: "small",
                    fluid: "",
                    "show-clear": "",
                    "append-to": "self",
                    "onUpdate:modelValue": (z) => $(p, z)
                  }, null, 8, ["input-id", "model-value", "options", "aria-label", "onUpdate:modelValue"])
                ]))), 128)),
                (b(!0), E($e, null, Fe(f.value, (p) => (b(), G($t, {
                  key: p.id,
                  placement: p,
                  input: { board: e.board, target: p.target, selection: e.selection.find((z) => z.id === p.id)?.selection },
                  onFilter: (z) => x(p, z)
                }, null, 8, ["placement", "input", "onFilter"]))), 128))
              ])
            ]),
            _: 1
          }, 512)
        ], 512)
      ], 8, ["to", "disabled"])),
      e.selection.length ? (b(), E("div", ur, [
        (b(!0), E($e, null, Fe(e.selection, (p) => (b(), G(c(Le), {
          key: p.id,
          label: p.label,
          "icon-pos": "right",
          "aria-label": "Remove " + p.label,
          size: "small",
          severity: "secondary",
          outlined: "",
          rounded: "",
          onClick: (z) => l(p.id)
        }, {
          icon: Ie(() => [
            J(c(qe), {
              icon: "tabler:x",
              "aria-hidden": "true"
            })
          ]),
          _: 1
        }, 8, ["label", "aria-label", "onClick"]))), 128)),
        e.selection.length ? (b(), G(c(Le), {
          key: 0,
          label: "Clear filters",
          size: "small",
          text: "",
          severity: "secondary",
          onClick: k[2] || (k[2] = (p) => a("apply", []))
        })) : U("", !0)
      ])) : U("", !0)
    ], 64));
  }
});
function An(e) {
  return { key: crypto.randomUUID(), mode: "atomic", ops: e };
}
async function fr(e, t, n) {
  const a = await e.boardRead(t, "apply", n), o = (a.outcomes ?? []).find((i) => i.status !== "applied" && i.status !== "unchanged");
  if (o) {
    const i = o.findings?.[0]?.code ?? o.error?.code ?? o.status, s = new Ke({ code: i, retryable: !1 }, o.status === "denied" ? 403 : 409), r = i === "version_mismatch" ? "This issue changed. Open it again to review the latest version before saving." : o.findings?.[0]?.message;
    throw r && (s.message = r), s;
  }
  if (!a.outcomes?.length) throw new Ke({ retryable: !0 });
  return a;
}
function rn() {
  let e = 0;
  return () => {
    const t = ++e;
    return () => t === e;
  };
}
const Xt = 200, On = Xt - ht;
function pr(e, t, n) {
  if (e)
    for (let a = e.length - 1; a >= 0; a--) {
      const o = e[a];
      if (o.row <= t && o.row < n) return o;
    }
}
function Ln(e, t, n) {
  const a = /* @__PURE__ */ new Set();
  return [...e, ...t].filter((o) => !a.has(o.id) && !!a.add(o.id)).slice(0, n);
}
function vr(e, t) {
  let n = e.items.length === t.items.length;
  const a = e.items.map((o, i) => {
    const s = t.items[i];
    return s?.id === o.id && s.version === o.version ? s : (n = !1, o);
  });
  return n ? t.items : a;
}
function br(e, t) {
  return t == null ? { field: e, op: "is_null", value: !0 } : { field: e, op: "eq", value: t };
}
function Lt(e, t, n, a) {
  const o = new Map(t.filter((s) => typeof s.value == "string").map((s) => [s.value, s]));
  return [.../* @__PURE__ */ new Set([...e.statuses.map((s) => s.id), ...o.keys()])].map((s) => {
    const r = o.get(s);
    return {
      id: a ? JSON.stringify([a, s]) : s,
      state: s,
      title: e.statusLabels[s] ?? s,
      count: r?.count ?? 0,
      items: r?.items ?? [],
      after: r?.after,
      lane: a,
      asOf: n
    };
  });
}
function mr(e, t, n) {
  if (!n) return [{ id: "", columns: Lt(e, t.groups ?? [], t.as_of) }];
  const a = /* @__PURE__ */ new Map();
  for (const i of t.groups ?? [])
    for (const s of i.groups ?? []) {
      const r = JSON.stringify(s.value ?? null), u = a.get(r) ?? { value: s.value, buckets: [] };
      u.buckets.push({ ...s, value: i.value, field: "state" }), a.set(r, u);
    }
  const o = e.fields.find((i) => i.code === n);
  return a.size ? Array.from(a, ([i, s]) => {
    const r = s.value, u = r == null ? "No " + (o?.title ?? n) : o?.options?.find((f) => f.id === r)?.label ?? String(r);
    return { id: i, title: u, columns: Lt(e, s.buckets, t.as_of, br(n, r)) };
  }) : [{ id: "", columns: Lt(e, [], t.as_of) }];
}
function hr(e) {
  const t = /* @__PURE__ */ new Map(), n = be([]), a = be(), o = be([]), i = be(), s = be([void 0]), r = j(0), u = be(), f = j(!1), l = j(!1), g = be(/* @__PURE__ */ new Map()), $ = Y(() => Mn(e.schema(), a.value)), x = rn(), L = be([]), M = be(/* @__PURE__ */ new Set());
  let k = /* @__PURE__ */ new Map(), p = /* @__PURE__ */ new Map(), z = 0, F = 0, fe = 0;
  const X = () => ({
    filters: n.value,
    saved: a.value,
    lanes: o.value,
    backlog: i.value,
    anchors: s.value,
    backlogIndex: r.value,
    visible: L.value,
    subgroupLimited: l.value,
    columnEdges: k,
    rowOffsets: p,
    sequence: F
  }), ee = /* @__PURE__ */ new Map();
  let te = e.firstView;
  function Te(I, W = !1) {
    lt(I) && (ee.clear(), t.clear(), Se(), W || e.accessLost()), u.value = I;
  }
  function Se() {
    z++, x(), F = 0, a.value = void 0, L.value = [], M.value = /* @__PURE__ */ new Set(), k = /* @__PURE__ */ new Map(), p = /* @__PURE__ */ new Map(), o.value = [], i.value = void 0, s.value = [void 0], r.value = 0, u.value = void 0, l.value = !1, f.value = !1, g.value = /* @__PURE__ */ new Map();
  }
  const Re = () => JSON.stringify([e.board().board_id, e.schema().generation, e.tab()]);
  se([() => e.board().board_id, () => e.schema().generation, e.tab], ([I, W, Z], [ge, d, h]) => {
    I !== ge && (fe = 0), I !== ge || W !== d ? (ee.clear(), t.clear()) : ee.set(h, X()), n.value = [], Se();
    const _ = ee.get(Z);
    _ && (n.value = _.filters, a.value = _.saved, o.value = _.lanes, i.value = _.backlog, s.value = _.anchors, r.value = _.backlogIndex, L.value = _.visible, l.value = _.subgroupLimited, k = _.columnEdges, p = _.rowOffsets, F = _.sequence);
  }, { flush: "sync" }), se(() => e.board().access.read, (I) => {
    I || (ee.clear(), Se());
  }, { flush: "sync" }), ot(() => {
    z++, x();
  });
  function Oe(I) {
    n.value = I, Se();
  }
  function ke(I) {
    return Math.max(F, fe, I ?? 0) || void 0;
  }
  function Pe(I) {
    const W = e.tab();
    if (W !== "board" && W !== "backlog" || f.value) return;
    const Z = Math.max(fe, I ?? 0), ge = W === "backlog" ? !!i.value && i.value.as_of >= Z : !!o.value.length && o.value.every((d) => d.columns.every((h) => !L.value.length || L.value.includes(h.id) ? (h.asOf ?? 0) >= Z : !0));
    !u.value && ge || Ee({ minSeq: I, revalidate: !1 });
  }
  async function Ee({ minSeq: I, revalidate: W } = { revalidate: !1 }, Z) {
    fe = Math.max(fe, I ?? 0), W && (ee.clear(), t.clear());
    const ge = e.tab();
    if (ge !== "board" && ge !== "backlog") return;
    const d = e.board();
    if (!d.access.read) {
      Se();
      return;
    }
    const h = Re(), _ = x(), H = a.value, O = n.value, D = !W && te?.board === d.board_id && te.tab === ge ? te : void 0;
    te = void 0, f.value = !0, u.value = void 0;
    try {
      const me = e.readView?.() ?? Kt(e.work, d.board_id), ae = !W && t.get(h) || await (D?.view ?? me(da(ge)));
      if (!_()) return;
      H && _n(d.board_id, e.schema().generation, H, O) !== _n(d.board_id, e.schema().generation, ae, O) && (o.value = [], i.value = void 0, s.value = [void 0], r.value = 0, k.clear(), p.clear()), t.set(h, ae);
      const ye = xn(ae, O), ie = ke(I), we = D && !O.length ? await D.page : void 0;
      if (!_()) return;
      const xe = we && we.as_of >= (ie ?? 0) ? we : void 0;
      if (ge === "backlog") {
        const Ae = Z ?? r.value, _e = s.value[Ae], Ne = ua, w = bt(xe ?? (O.length || ae.view.group_by ? await e.work.boardRead(d.board_id, "query", { ...ye, limit: Ne, after: _e, min_seq: ie }) : await e.work.runView(ae.view_id, { limit: Ne, after: _e, min_seq: ie })));
        if (!_()) return;
        i.value = w, r.value = Ae, F = Math.max(F, w.as_of);
      } else {
        const Ae = o.value.flatMap((y) => y.columns), _e = Ae.filter((y) => L.value.includes(y.id) && !M.value.has(y.id)), Ne = ae.view.sub_group_by, w = !!Ae.length && !W && !Ne;
        if (w && !_e.length) return;
        const P = w ? nn(ye.where, { field: "state", op: "in", value: _e.map((y) => y.state) }) : ye.where, A = Math.min(Xt, Math.max(ca, ..._e.map((y) => y.items.length))), K = { ...ye, where: P, group_by: "state", sub_group_by: Ne, limit: A, min_seq: ie };
        let pe = xe ?? (w || O.length ? await e.work.boardRead(d.board_id, "query", K) : await e.work.runView(ae.view_id, { limit: A, min_seq: ie }));
        if (!_()) return;
        const Me = !!Ne && (pe.group_limited === !0 || !!pe.group_after);
        if (Me && (pe = await e.work.boardRead(d.board_id, "query", { ...K, sub_group_by: void 0 }), !_()))
          return;
        bt(pe);
        const De = mr(Mn(e.schema(), ae), pe, Me ? void 0 : Ne), We = new Map(Ae.map((y) => [y.id, y])), He = new Set(_e.map((y) => y.id)), je = await Promise.all(De.map(async (y) => ({
          ...y,
          columns: await Promise.all(y.columns.map(async (m) => {
            const T = We.get(m.id);
            if (!T) return m;
            if (M.value.has(m.id) || w && !He.has(m.id)) return T;
            if (W || (m.items = vr(m, T)), T.items.length <= Xt || m.count <= m.items.length) return m;
            const V = p.get(m.id) ?? 0, N = He.has(m.id) && V >= On ? pr(k.get(m.id), V, T.items.length) : void 0, de = T.items.findIndex((ve) => ve.id === m.items.at(-1)?.id) + 1, oe = Ln(m.items, T.items.slice(de || m.items.length), m.count);
            if (!N) return { ...m, items: oe, after: oe.length < m.count ? T.after : void 0 };
            const C = oe.findIndex((ve) => ve.id === N.cursor.id) + 1 || N.row, S = Math.min(2 * ht, T.items.length - N.row), R = bt(await e.work.boardRead(
              d.board_id,
              "query",
              Cn(ye, { ...m, after: N.cursor }, ie, S)
            )), ne = Ln([...oe.slice(0, C), ...R.items ?? []], oe.slice(C + S), m.count), re = C + S >= oe.length ? R.after : T.after;
            return { ...m, items: ne, after: ne.length < m.count ? re : void 0 };
          }))
        })));
        if (!_()) return;
        const v = new Map(o.value.flatMap((y) => y.columns.map((m) => [m.id, m])));
        o.value = je.map((y) => ({
          ...y,
          columns: y.columns.map((m) => {
            const T = v.get(m.id), V = T !== We.get(m.id) || g.value.get(m.id) === !0;
            return T && (V || M.value.has(m.id)) ? T : m;
          })
        })), l.value = Me, F = Math.max(F, pe.as_of);
      }
      a.value = ae;
    } catch (me) {
      _() && Te(me, W);
    } finally {
      _() && (f.value = !1);
    }
  }
  function le(I, W) {
    const Z = new Map(g.value);
    W === void 0 ? Z.delete(I) : Z.set(I, W), g.value = Z;
  }
  async function q(I) {
    if (g.value.get(I.id) === !0 || !I.after || !a.value) return;
    const W = z, Z = e.board().board_id, ge = I.after, d = Cn(xn(a.value, n.value), I, ke());
    le(I.id, !0);
    try {
      const h = bt(await e.work.boardRead(Z, "query", d));
      if (W !== z) return;
      const _ = new Set(I.items.map((O) => O.id)), H = (h.items ?? []).filter((O) => !_.has(O.id));
      H.length && o.value.some((O) => O.columns.includes(I)) && k.set(I.id, [...k.get(I.id) ?? [], { row: I.items.length, cursor: ge }]), o.value = o.value.map((O) => ({
        ...O,
        columns: O.columns.map((D) => D === I ? {
          ...D,
          after: h.after,
          items: [...D.items, ...H]
        } : D)
      })), F = Math.max(F, h.as_of), le(I.id);
    } catch (h) {
      if (W !== z) return;
      le(I.id, h), lt(h) && Te(h);
    }
  }
  function ce(I, W) {
    const Z = p.get(I) ?? 0;
    return p.set(I, W), W >= On && Math.floor(W / ht) !== Math.floor(Z / ht);
  }
  function B(I) {
    return I.length ? f.value ? !0 : o.value.some((W) => W.columns.some((Z) => I.includes(Z.id) && (Z.asOf ?? 0) < fe)) : !1;
  }
  async function ue(I) {
    const W = i.value;
    if (!(f.value || !W)) {
      if (I === 1) {
        if (!W.after) return;
        s.value = [...s.value.slice(0, r.value + 1), W.after];
      } else if (!r.value) return;
      await Ee(void 0, r.value + I);
    }
  }
  return {
    context: $,
    lanes: o,
    backlog: i,
    backlogIndex: r,
    error: u,
    fetching: f,
    paging: g,
    subgroupLimited: l,
    visible: L,
    held: M,
    select: Oe,
    activate: Pe,
    refresh: Ee,
    more: q,
    pageBacklog: ue,
    visibleRow: ce,
    visibleNeedsRefresh: B
  };
}
const gr = ["aria-label"], yr = {
  key: 0,
  class: "kanban-view-notice",
  role: "status"
}, kr = {
  key: 4,
  class: "kanban-board-pane"
}, wr = /* @__PURE__ */ Be({
  __name: "KanbanViews",
  props: {
    board: {},
    schema: {},
    route: {},
    work: {},
    compact: { type: Boolean },
    filterHost: {},
    openIssueState: {},
    revalidate: { type: Function },
    invalidate: {},
    firstView: {},
    readView: { type: Function },
    sequence: {},
    fieldControl: {},
    usePrincipalNames: { type: Function }
  },
  emits: ["openIssue", "prefetchIssue", "cancelPrefetch", "moveForm", "accessLost"],
  setup(e, { expose: t, emit: n }) {
    const a = Ze(() => import("./BacklogEditor-CiW1WF4j.js")), o = Ze(() => import("./BacklogTable-BgPFr7zr.js")), i = e, s = n, r = be([]), u = /* @__PURE__ */ new Map(), f = j(""), l = j(), g = j(), $ = j(), x = be(), L = be(/* @__PURE__ */ new Set()), M = be(), k = be(), p = be(), z = Y(() => i.board.access.read && i.board.access.write), F = Y(() => on(i.schema.extensions, i.board.access)), fe = Y(() => i.schema.plugins?.some((w) => w.plugin === an && w.active) === !0), X = hr({
      board: () => i.board,
      schema: () => i.schema,
      tab: () => i.route.tab,
      work: i.work,
      firstView: i.firstView,
      readView: () => i.readView,
      accessLost: () => {
        p.value = void 0, k.value = void 0, s("accessLost"), W(void 0, !0);
      }
    }), { context: ee, lanes: te, backlog: Te, backlogIndex: Se, error: Re, fetching: Oe, paging: ke, subgroupLimited: Pe } = X, Ee = Y(() => te.value.find((w) => w.id === f.value) ?? te.value[0]), le = Y((w) => {
      if (!i.board.access.read) return;
      const P = i.schema.generation;
      if (i.route.tab !== "board") return w?.generation === P ? w : void 0;
      if (Ee.value) return { generation: P, lane: Ee.value, context: ee.value, paging: ke.value };
    }), q = Y(() => te.value.some((w) => w.columns.some((P) => P.count > 0))), ce = Y((w) => {
      if (i.route.tab !== "board" || !te.value.length || r.value.length) return w;
      const P = new Map(ee.value.statuses.map((Me) => [Me.id, ba(Me)]));
      let A = 0, K = 0, pe = 0;
      for (const { columns: Me } of te.value)
        for (const { count: De, state: We } of Me) {
          const He = P.get(We);
          He !== "success" && (A += De), He === "info" && (K += De), He === "danger" && (pe += De);
        }
      return `${A.toLocaleString()} open · ${K.toLocaleString()} in progress · ${pe.toLocaleString()} blocked`;
    }), B = i.usePrincipalNames?.(() => ((i.route.tab === "backlog" ? Te.value?.items : Ee.value?.columns.filter((P) => X.visible.value.includes(P.id)).flatMap((P) => P.items)) ?? []).map((P) => Yt(P.values.assignee)));
    let ue = !0;
    ot(() => {
      ue = !1;
    });
    let I;
    function W(w, P = !1) {
      (i.invalidate ?? I?.invalidate)?.(w, P);
    }
    t({ refresh: X.refresh, boardSummary: ce }), se(() => i.board.board_id, (w, P, A) => {
      if (i.invalidate) return;
      const K = Ca(async (Me) => {
        Me.revalidate && await i.revalidate?.(), ue && i.board.board_id === w && await X.refresh(Me);
      });
      I = K;
      const pe = Sa(w, K, () => ({ generation: i.schema.generation, title: i.board.title }));
      K.invalidate(), A(() => {
        pe(), K.stop(), I === K && (I = void 0);
      });
    }, { immediate: !0, flush: "sync" });
    let Z = !1;
    qa(() => {
      Z = !0;
    }), Na(() => {
      Z && (Z = !1, W());
    });
    let ge = !1;
    sa(() => {
      ge && !i.invalidate && W(void 0, !0), ge = !0;
    }), se([() => i.board.board_id, () => i.schema.generation], () => {
      u.clear(), r.value = [], f.value = "";
    }), se(() => i.route.tab, (w) => {
      r.value = u.get(w) ?? [], p.value = void 0, M.value = void 0, k.value = void 0, X.activate(i.sequence);
    }, { immediate: !0 }), se(() => i.schema.generation, () => W()), se(() => i.board.access.write, (w) => {
      w || (p.value = void 0, k.value = void 0);
    }), se(F, (w) => {
      const P = new Set(w.map((K) => K.id)), A = r.value.filter((K) => !K.id.includes(":") || P.has(K.id));
      A.length !== r.value.length && d(A);
    });
    function d(w) {
      u.set(i.route.tab, w), r.value = w, X.select(w.map((P) => P.selection)), X.activate(i.sequence);
    }
    function h(w) {
      const P = typeof w.state == "string" ? w.state : void 0;
      x.value = { item: w.id, status: P }, s("openIssue", w, D(w));
    }
    function _(w) {
      if (i.route.tab !== "board") return;
      const P = X.visible.value;
      X.visible.value = w, P.length && X.visibleNeedsRefresh(w.filter((A) => !P.includes(A))) && W();
    }
    function H(w) {
      const P = X.held.value;
      P.size === w.length && w.every((A) => P.has(A)) || (X.held.value = new Set(w), P.size && !w.length && W());
    }
    function O(w, P) {
      i.route.tab === "board" && X.visibleRow(w, P) && W();
    }
    se(() => i.route.issue, async (w, P) => {
      if (w || !P) return;
      const A = x.value ?? { item: P };
      await Je(), i.route.tab === "board" && g.value?.restore(A.item, A.status), i.route.tab === "backlog" && $.value?.restore(A.item);
    });
    function D(w) {
      return B?.(Yt(w.values.assignee));
    }
    async function me(w) {
      const P = await fa(i.work, i.board.board_id, w, ["transitions"]), A = ee.value.itemTypes.find((pe) => pe.id === P.item.type)?.process, K = ee.value.definitions.find((pe) => pe.id === A)?.transitions;
      return { ...P, transitions: P.transitions?.filter((pe) => !K?.some((Me) => Me.id === pe.id && Me.preparer)) };
    }
    function ae(w, P) {
      const A = ee.value.itemTypes.find((K) => K.id === w.type)?.process;
      return ee.value.definitions.find((K) => K.id === A)?.states.find((K) => K.id === P)?.require;
    }
    async function ye(w) {
      if (!z.value) return [];
      const P = await me(w.id);
      return !P.access.write || P.item.state !== w.state ? [] : [...new Set((P.transitions ?? []).filter((A) => Rn(
        P,
        { item: w.id, source: String(P.item.state), target: A.to },
        ae(w, A.to)
      )).map((A) => A.to))];
    }
    function ie(w, P) {
      const A = new Set(L.value);
      P ? A.add(w) : A.delete(w), L.value = A;
    }
    async function we(w) {
      if (!z.value || L.value.has(w.item) || k.value) return { status: "rejected" };
      const P = i.board.board_id;
      ie(w.item, !0), M.value = void 0;
      try {
        const A = await me(w.item);
        if (!ue || i.board.board_id !== P || !z.value) return { status: "rejected" };
        const K = Rn(A, w, ae(A.item, w.target));
        if (!K) throw new Error("Work does not currently allow this move. Check the issue’s status and required fields.");
        if (K.required.length)
          return x.value = { item: w.item, status: w.source }, s("moveForm", { detail: A, plan: K }), { status: "fields" };
        const pe = await xe(An(K.operations));
        if (pe) return { status: "applied", sequence: pe.seq ?? pe.as_of };
      } catch (A) {
        i.board.board_id === P && (M.value = A);
      } finally {
        ie(w.item, !1);
      }
      return { status: "rejected" };
    }
    async function xe(w) {
      if (!z.value || k.value && k.value !== w) return;
      const P = w.ops[0].item, A = i.board.board_id;
      M.value = void 0, ie(P, !0);
      try {
        const K = await fr(i.work, A, w);
        return !ue || i.board.board_id !== A ? void 0 : (k.value = void 0, p.value = void 0, W(K.seq ?? K.as_of), K);
      } catch (K) {
        if (!ue || i.board.board_id !== A) return;
        K instanceof Ke && K.retryable ? (k.value = w, await X.refresh()) : (k.value = void 0, lt(K) && W(void 0, !0)), M.value = K;
      } finally {
        ie(P, !1);
      }
    }
    function Ae(w) {
      !z.value || k.value || (M.value = void 0, p.value = w);
    }
    function _e(w, P) {
      return to(i.work, i.board.board_id, w, P);
    }
    function Ne(w) {
      w.length && xe(An(w));
    }
    return (w, P) => e.board.access.read ? mt((b(), E("section", {
      key: 0,
      class: "kanban-views",
      "aria-label": e.route.tab === "board" ? "Board" : "Backlog view"
    }, [
      mt(Q("div", {
        ref_key: "statusHost",
        ref: l,
        class: "kanban-status-host"
      }, null, 512), [
        [Ct, e.route.tab === "board"]
      ]),
      e.route.tab === "board" || e.route.tab === "backlog" ? (b(), G(dr, {
        key: 0,
        board: e.board.board_id,
        context: c(ee),
        placements: F.value,
        selection: r.value,
        control: e.filterHost,
        onApply: d
      }, null, 8, ["board", "context", "placements", "selection", "control"])) : U("", !0),
      c(Re) || M.value && !p.value ? (b(), E("div", {
        key: 1,
        class: Qe(["kx-notice error kanban-view-notice", { "kanban-move-notice": e.route.tab === "board" && !c(Re) }]),
        role: "alert"
      }, [
        J(c(qe), {
          icon: "tabler:alert-circle",
          "aria-hidden": "true"
        }),
        Q("span", null, he(c(ct)(c(Re) || M.value).message), 1),
        c(Re) ? (b(), G(c(Le), {
          key: 0,
          label: "Retry",
          text: "",
          size: "small",
          onClick: P[0] || (P[0] = (A) => W(void 0, !0))
        })) : U("", !0),
        k.value ? (b(), G(c(Le), {
          key: 1,
          label: "Retry write",
          text: "",
          size: "small",
          disabled: L.value.size > 0,
          onClick: P[1] || (P[1] = (A) => xe(k.value))
        }, null, 8, ["disabled"])) : U("", !0),
        !c(Re) && !k.value ? (b(), G(c(Le), {
          key: 2,
          text: "",
          rounded: "",
          size: "small",
          severity: "secondary",
          "aria-label": "Dismiss move message",
          onClick: P[2] || (P[2] = (A) => M.value = void 0)
        }, {
          icon: Ie(() => [
            J(c(qe), {
              icon: "tabler:x",
              "aria-hidden": "true"
            })
          ]),
          _: 1
        })) : U("", !0)
      ], 2)) : U("", !0),
      c(Oe) && !Ee.value && !c(Te) ? (b(), G(la, {
        key: 2,
        variant: e.route.tab === "board" ? "board" : "rows",
        label: "Loading issues…",
        compact: e.compact
      }, null, 8, ["variant", "compact"])) : U("", !0),
      e.route.tab === "board" && Ee.value ? (b(), E($e, { key: 3 }, [
        c(Pe) ? (b(), E("p", yr, "Work could not load the swimlanes. Showing status columns.")) : U("", !0),
        q.value ? U("", !0) : (b(), G(Ut, {
          key: 1,
          icon: "tabler:layout-kanban",
          role: "status",
          title: r.value.length ? "No issues match these filters." : "No issues on this board."
        }, null, 8, ["title"])),
        c(te).length > 1 ? (b(), G(Tt, {
          key: 2,
          to: l.value,
          disabled: !l.value
        }, [
          J(c(zt), {
            "model-value": Ee.value.id,
            options: c(te),
            "option-value": "id",
            "option-label": "title",
            "aria-label": "Swimlane",
            size: "small",
            "onUpdate:modelValue": P[3] || (P[3] = (A) => f.value = A)
          }, null, 8, ["model-value", "options"])
        ], 8, ["to", "disabled"])) : U("", !0)
      ], 64)) : U("", !0),
      le.value ? mt((b(), E("div", kr, [
        (b(), G(ir, {
          ref_key: "boardViewport",
          ref: g,
          key: le.value.lane.id,
          active: e.route.tab === "board",
          columns: le.value.lane.columns,
          context: le.value.context,
          placements: F.value,
          writable: z.value,
          compact: e.compact,
          "pending-ids": L.value,
          paging: le.value.paging,
          destinations: ye,
          person: D,
          move: we,
          "open-issue-state": e.openIssueState,
          "status-host": l.value,
          frozen: !!e.route.issue,
          onVisible: _,
          onHold: H,
          onWindow: O,
          onOpen: h,
          onMore: c(X).more,
          onPrefetch: P[4] || (P[4] = (A) => s("prefetchIssue", A)),
          onCancelPrefetch: P[5] || (P[5] = (A) => s("cancelPrefetch"))
        }, null, 8, ["active", "columns", "context", "placements", "writable", "compact", "pending-ids", "paging", "open-issue-state", "status-host", "frozen", "onMore"]))
      ], 512)), [
        [Ct, e.route.tab === "board"]
      ]) : U("", !0),
      (b(), G(Bt, { max: 1 }, [
        e.route.tab === "backlog" && c(Te) ? (b(), G(c(o), {
          key: 0,
          ref_key: "backlogTable",
          ref: $,
          page: c(Te),
          "page-index": c(Se),
          context: c(ee),
          writable: z.value,
          "can-edit": !!e.fieldControl,
          planning: fe.value,
          fetching: c(Oe),
          person: D,
          "pending-ids": L.value,
          sprints: _e,
          onOpen: h,
          onPage: c(X).pageBacklog,
          onEdit: Ae,
          onApply: Ne
        }, {
          empty: Ie(() => [
            J(Ut, {
              icon: "tabler:list-details",
              role: "status",
              title: r.value.length ? "No issues match these filters." : "No issues in the backlog."
            }, null, 8, ["title"])
          ]),
          _: 1
        }, 8, ["page", "page-index", "context", "writable", "can-edit", "planning", "fetching", "pending-ids", "onPage"])) : U("", !0)
      ], 1024)),
      p.value && z.value && e.fieldControl ? (b(), G(c(a), {
        key: p.value.id,
        board: e.board.board_id,
        work: e.work,
        item: p.value,
        fields: c(ee).fields,
        "field-control": e.fieldControl,
        pending: L.value.has(p.value.id),
        locked: !!k.value,
        "mutation-error": M.value,
        onClose: P[6] || (P[6] = (A) => p.value = void 0),
        onApply: Ne,
        onRetry: P[7] || (P[7] = (A) => k.value && xe(k.value))
      }, null, 8, ["board", "work", "item", "fields", "field-control", "pending", "locked", "mutation-error"])) : U("", !0)
    ], 8, gr)), [
      [Ct, e.route.tab === "board" || e.route.tab === "backlog"]
    ]) : U("", !0);
  }
}), xr = /* @__PURE__ */ Be({
  __name: "DrawerExtensions",
  props: {
    board: {},
    item: {},
    placements: {}
  },
  setup(e) {
    const t = e, n = Y(() => t.item && po(t.placements, t.item.type));
    return (a, o) => e.item && n.value ? (b(), E($e, { key: 0 }, [
      (b(!0), E($e, null, Fe(n.value.badges, (i) => (b(), G($t, {
        key: i.id,
        placement: i,
        input: { item: c(ya)(e.item) }
      }, null, 8, ["placement", "input"]))), 128)),
      (b(!0), E($e, null, Fe(n.value.panels, (i) => (b(), G($t, {
        key: i.id,
        placement: i,
        input: { board: e.board, item: e.item.id }
      }, null, 8, ["placement", "input"]))), 128))
    ], 64)) : U("", !0);
  }
}), $s = ":host{--kanban-green: var(--p-success-700);--kanban-cyan: var(--p-info-700);--kanban-orange: var(--p-warn-600)}:host(.w-theme-dark){--kanban-green: var(--p-success-400);--kanban-cyan: var(--p-info-400);--kanban-orange: var(--p-warn-400)}@media(prefers-color-scheme:dark){:host(:not(.w-theme-light)){--kanban-green: var(--p-success-400);--kanban-cyan: var(--p-info-400);--kanban-orange: var(--p-warn-400)}}.kanban-views{display:flex;flex-direction:column;flex:1 1 0;min-block-size:0;min-inline-size:0;gap:var(--kanban-half);padding:var(--kanban-gutter);position:relative}.kanban-window-tools,.kanban-filter-chips,.kanban-status-nav{display:flex;align-items:center;gap:var(--kanban-quarter);min-inline-size:0}.kanban-window-tools,.kanban-filter-chips{flex-wrap:wrap}.kanban-status-nav{overflow-x:auto;scrollbar-width:none}.kanban-status-nav>button{flex:none}.kanban-status-nav>button[aria-current=true]{background:var(--kx-wash-primary);border-color:var(--p-focus-ring-color)}.kanban-filter-chips>button{max-inline-size:100%;text-align:start}.kanban-filter-anchor{position:relative}.kanban-filter-anchor .kanban-filter-popover{inset:auto!important;inset-block-start:100%!important;inset-inline-end:0!important}@container kanban-page (max-width: 679px){.kanban-filter-anchor .kanban-filter-popover{inset-inline-start:0!important;inset-inline-end:auto!important}}.kanban-filter-fields{display:grid;gap:12px;inline-size:min(16rem,calc(100vw - 5rem))}.kanban-filter-field{display:grid;gap:4px;min-inline-size:0;font-weight:600}.kanban-filter-field>[role=combobox]{font-weight:400}.kanban-filter-trigger[aria-expanded=true]{background:var(--p-content-hover-background)}.kanban-view-notice{display:flex;align-items:center;flex-wrap:wrap;gap:8px;margin:0}.kanban-view-notice>span{flex:1 1 12rem}.kanban-view-notice small{overflow-wrap:anywhere}.kanban-move-notice.kx-notice.error{position:absolute;inset-block-start:var(--kanban-gutter);inset-inline-end:var(--kanban-gutter);inline-size:max-content;max-inline-size:min(24rem,calc(100% - 2 * var(--kanban-gutter)));box-sizing:border-box;z-index:3;background:color-mix(in srgb,var(--p-danger-500) 12%,var(--p-content-background));box-shadow:var(--kx-shadow-md)}.kanban-board-pane{display:flex;flex:1 1 0;min-block-size:0;min-inline-size:0}.kanban-board-viewport{min-inline-size:0;min-block-size:0;flex:1 1 0;overflow-x:auto;overflow-y:hidden;overscroll-behavior-x:contain;scrollbar-width:thin;row-gap:var(--kanban-quarter);column-gap:var(--kanban-half);position:relative}.kanban-board-viewport[data-moving=true]{cursor:grabbing;user-select:none}.kanban-board-track{position:relative;block-size:100%}.kanban-column{container:kanban-lane / inline-size;box-sizing:border-box;display:flex;flex-direction:column;position:absolute;inset-block:0;background:var(--kx-surface-1);border:1px solid var(--p-content-border-color);border-radius:var(--kx-radius-14);transition:background-color var(--kanban-motion),border-color var(--kanban-motion)}.kanban-column[data-drop-target=true]{background:var(--kx-wash-primary);border-color:color-mix(in srgb,var(--p-primary-color) 40%,var(--p-content-border-color))}.kanban-column-head{box-sizing:border-box;display:flex;align-items:center;gap:var(--kanban-half);min-block-size:var(--kx-control-height);padding:var(--kanban-quarter) var(--kanban-half) 0 calc(var(--kanban-half) + var(--kanban-quarter))}.kanban-column-head h2{margin:0;min-inline-size:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:13px;font-weight:600;line-height:1.5;color:var(--p-text-color)}.kanban-column-count{flex:none;margin-inline-start:auto;min-inline-size:22px;padding:0 6px;box-sizing:border-box;border-radius:999px;background:var(--kx-surface-2);color:var(--p-text-muted-color);font-size:11px;font-weight:600;line-height:18px;text-align:center;font-variant-numeric:tabular-nums}.kanban-column-signal{flex:none;inline-size:8px;block-size:8px;border-radius:50%;background:var(--kx-text-faint);box-shadow:0 0 0 3px color-mix(in srgb,var(--kx-text-faint) 18%,transparent)}.kanban-column-signal[data-status-tone=info]{--kanban-signal: var(--p-info-500)}.kanban-column-signal[data-status-tone=success]{--kanban-signal: var(--p-success-500)}.kanban-column-signal[data-status-tone=danger]{--kanban-signal: var(--p-danger-500)}.kanban-column-signal[data-status-tone]{background:var(--kanban-signal, var(--kx-text-faint));box-shadow:0 0 0 3px color-mix(in srgb,var(--kanban-signal, var(--kx-text-faint)) 18%,transparent)}.kanban-column-body{contain:layout paint;overflow:auto;overflow-anchor:none;overscroll-behavior-block:contain;padding:var(--kanban-quarter);min-block-size:0;flex:1;scrollbar-width:thin;scrollbar-gutter:stable both-edges}.kanban-row-track{position:relative}.kanban-row{position:absolute;inset-inline:0}.kanban-board-viewport[data-moving=true] .kanban-row{transition:transform var(--kanban-motion) cubic-bezier(.2,.75,.25,1)}.kanban-drop-slot{box-sizing:border-box;block-size:100%;border-radius:var(--p-content-border-radius);border:1px dashed var(--p-focus-ring-color);background:var(--kx-wash-primary)}.kanban-drag-lift{position:fixed;inset:0 auto auto 0;pointer-events:none;z-index:4;will-change:transform}.kanban-drag-lift .kanban-card.kx-card{border-color:var(--p-focus-ring-color);box-shadow:var(--kx-shadow-lg)}.kanban-card.kx-card{display:grid;grid-template-rows:minmax(0,1fr) 20px;gap:var(--kanban-quarter);box-sizing:border-box;block-size:100%;padding:8px var(--kanban-half);border-radius:var(--kx-radius-10);cursor:default;transition-duration:var(--kanban-motion)}.kanban-card.kx-card:focus-within{border-color:var(--p-focus-ring-color);box-shadow:0 0 0 1px var(--p-focus-ring-color)}.kanban-card[aria-busy=true]{opacity:.6}.kanban-card-title{display:block;align-self:start;inline-size:100%;min-block-size:0;padding:0;border:0;border-radius:var(--kx-radius-4);background:transparent;color:var(--p-text-color);font:inherit;font-size:13px;font-weight:500;line-height:18px;text-align:start;cursor:pointer}.kanban-card-title>span,.kanban-backlog-summary{display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;line-clamp:2;overflow:hidden;overflow-wrap:anywhere}.kanban-card[data-compact=true] .kanban-card-title>span{-webkit-line-clamp:1;line-clamp:1}.kanban-card-meta,.kanban-card-badges{display:flex;align-items:center;min-inline-size:0;gap:var(--kanban-quarter)}.kanban-card-meta{color:var(--p-text-muted-color);font-size:12px;line-height:16px}.kanban-card-type,.kanban-card-priority{display:grid;place-items:center;flex:none;inline-size:14px;block-size:14px;color:var(--p-text-muted-color)}.kanban-card-type svg,.kanban-card-priority svg{inline-size:14px;block-size:14px}.kanban-card-type[data-type=epic]{color:var(--kx-tone-violet)}.kanban-card-type[data-type=story]{color:var(--kanban-green)}.kanban-card-type[data-type=task]{color:var(--kx-tone-blue)}.kanban-card-type[data-type=bug]{color:var(--p-danger-500)}.kanban-card-type[data-type=sub_task]{color:var(--kanban-cyan)}.kanban-card-priority[data-priority=highest]{color:var(--p-danger-500)}.kanban-card-priority[data-priority=high]{color:var(--kanban-orange)}.kanban-card-priority[data-priority=low],.kanban-card-priority[data-priority=lowest]{color:var(--kx-tone-blue)}.kanban-card-key{flex:none;font-weight:500;white-space:nowrap}.kanban-card-badges{flex:0 1 auto;overflow:hidden}.kanban-card-chip.kx-tag-sm{flex:0 1 auto;min-inline-size:40px;max-inline-size:100%;padding-inline:5px;gap:3px}.kanban-card-chip>svg{flex:none}@container kanban-lane (max-width: 238px){.kanban-card-badges{display:none}}.kanban-card-chip>span{min-inline-size:0;overflow:hidden;text-overflow:ellipsis}.kanban-card-chip>b{flex:none;font-weight:600}.kanban-points{flex:none;margin-inline-start:auto;min-inline-size:18px;padding:0 5px;box-sizing:border-box;border-radius:999px;background:var(--kx-surface-2);font-size:11px;font-weight:600;line-height:18px;text-align:center;font-variant-numeric:tabular-nums}.kanban-assignee{display:inline-grid;place-items:center;flex:none;inline-size:20px;block-size:20px;border-radius:50%;line-height:1;font-size:10px;font-weight:700}.kanban-card-meta>.kanban-assignee{margin-inline-start:auto}.kanban-card-meta>.kanban-points+.kanban-assignee{margin-inline-start:0}.kanban-assignee svg{inline-size:12px;block-size:12px}.kanban-tone-blue.kanban-tone-blue{color:var(--kx-tone-blue);background:color-mix(in srgb,var(--kx-tone-blue) 15%,transparent)}.kanban-tone-violet.kanban-tone-violet{color:var(--kx-tone-violet);background:color-mix(in srgb,var(--kx-tone-violet) 15%,transparent)}.kanban-tone-amber.kanban-tone-amber{color:var(--kx-tone-amber);background:color-mix(in srgb,var(--kx-tone-amber) 15%,transparent)}.kanban-tone-success.kanban-tone-success{color:var(--kanban-green);background:var(--kx-wash-success)}.kanban-tone-info.kanban-tone-info{color:var(--kanban-cyan);background:var(--kx-wash-info)}.kanban-card .kanban-card-menu{position:absolute;inset-block-start:6px;inset-inline-end:6px;box-sizing:border-box;inline-size:24px;block-size:24px;min-block-size:0;padding:0;border-radius:var(--kx-radius-6);background:var(--p-content-background);box-shadow:var(--kx-shadow-sm);cursor:grab;touch-action:none;opacity:0;transition:opacity var(--kanban-motion)}.kanban-card:hover .kanban-card-menu,.kanban-card .kanban-card-menu:focus-visible{opacity:1}@media(any-pointer:coarse){.kanban-card .kanban-card-menu{opacity:1}.kanban-card-title{padding-inline-end:24px}}.kanban-card-menu svg{inline-size:15px;block-size:15px}.kanban-board-viewport[data-moving=true] .kanban-card-menu{cursor:grabbing}.kanban-column-footer,.kanban-column-empty{text-align:center;font-size:13px;color:var(--p-text-muted-color)}.kanban-column-empty{display:flex;align-items:center;justify-content:center;gap:var(--kanban-quarter)}.kanban-column-empty svg{inline-size:var(--p-icon-size, 1rem);block-size:var(--p-icon-size, 1rem)}.kanban-column-footer p{margin:4px 0;overflow-wrap:anywhere}.kanban-column-empty{margin:0;padding:12px 8px}@media(prefers-reduced-motion:reduce){.kanban-card-menu,.kanban-card.kx-card,.kanban-board-viewport[data-moving=true] .kanban-row{transition:none}}.kanban-backlog{display:flex;flex-direction:column;flex:1;min-inline-size:0;min-block-size:0}.kanban-backlog-table{min-block-size:0;overflow:auto}.kanban-backlog-issue{display:flex;align-items:center;gap:var(--kanban-half);min-inline-size:0}button.kanban-backlog-title{display:flex;align-items:baseline;gap:var(--kanban-half);min-inline-size:0;padding:0;border:0;border-radius:var(--kx-radius-4);background:transparent;color:var(--p-text-color);font:inherit;font-size:13px;line-height:20px;text-align:start;cursor:pointer}button.kanban-backlog-title:hover .kanban-backlog-summary{color:var(--p-primary-color)}.kanban-backlog-key{flex:none;font-size:12px;font-weight:500;color:var(--p-text-muted-color)}.kanban-backlog-summary{font-weight:500;-webkit-line-clamp:1;line-clamp:1}.kanban-backlog-status{inline-size:9rem}.kanban-backlog-actions{inline-size:44px}.kanban-status-value,.kanban-priority-label,.kanban-person{display:inline-flex;align-items:center;gap:var(--kanban-half);min-inline-size:0;font-size:13px;white-space:nowrap}.kanban-status-value .kanban-column-signal{inline-size:7px;block-size:7px}.kanban-person>span:last-child{overflow:hidden;text-overflow:ellipsis}.kanban-empty-value{color:var(--kx-text-faint)}.kanban-backlog-pager{display:flex;align-items:center;justify-content:end;gap:8px;flex:none;padding-block:4px;border-block-start:1px solid var(--p-content-border-color)}.kanban-row-dialog{inline-size:min(26rem,calc(100% - 1rem))}.kanban-row-form{display:grid;gap:.75rem}.kanban-visually-hidden{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)}@media(max-width:40rem){button.kanban-backlog-title{display:grid;gap:2px}.kanban-backlog-status{inline-size:6.5rem}.kanban-backlog .kanban-backlog-secondary{display:none}}.kanban-glyph-sprite{position:absolute;inline-size:0;block-size:0;overflow:hidden}.kanban-glyph{flex:none;inline-size:1em;block-size:1em}";
function st(e) {
  if (Array.isArray(e)) return e;
  if (e === void 0 || Object.keys(e).length === 0) return [];
  throw new Error("Work returned an invalid collection.");
}
function Ts(e, t, n) {
  const a = be([]), o = be(), i = be(), s = j(!1), r = j(!1), u = j(!1), f = rn();
  let l = !1;
  function g() {
    f(), a.value = [], o.value = void 0, i.value = void 0, s.value = !1, r.value = !1, u.value = !1;
  }
  async function $(x = !1) {
    const L = x ? o.value : void 0;
    if (x && (u.value || L === void 0)) return;
    const M = f();
    l = x, u.value = !0, i.value = void 0;
    try {
      const k = await e(L);
      if (!M()) return;
      const p = new Map((x ? a.value : []).map((z) => [t(z), z]));
      for (const z of st(k.rows)) p.set(t(z), z);
      a.value = Array.from(p.values()), o.value = k.after, r.value = k.incomplete === !0, s.value = !0;
    } catch (k) {
      if (!M()) return;
      lt(k) && (a.value = [], o.value = void 0, s.value = !1, r.value = !1, n?.(k)), i.value = k;
    } finally {
      M() && (u.value = !1);
    }
  }
  return ot(g), { rows: a, after: o, error: i, pending: u, loaded: s, incomplete: r, reset: g, load: $, retry: () => $(l) };
}
const Es = 20, zs = ["description", "acceptance_criteria", "planning_goal"], Pa = ["title", "planning_name", "name", "description", "assignee", "priority", "story_points", "planning_sprint", "due_date"];
function Is(e) {
  return e.compiled;
}
function _r(e) {
  const t = e.values.title ?? e.values.planning_name ?? e.values.name;
  return typeof t == "string" && t ? t : e.key;
}
function Rs(e, t) {
  const n = e.processes.find((o) => o.id === e.item_types.find((i) => i.id === t.type)?.process), a = (o) => n?.states.find((i) => i.id === o)?.name ?? o.replaceAll("_", " ");
  return typeof t.state == "string" ? a(t.state) : Object.values(t.state).map(a).join(", ");
}
function Cr(e, t, n = []) {
  const a = new Map(e.fields.map((i) => [i.code, i])), o = /* @__PURE__ */ new Set([...n, ...Pa, ...t?.fields ?? []]);
  return Array.from(o).flatMap((i) => {
    const s = a.get(i);
    return s && t?.fields.includes(i) ? [s] : [];
  });
}
function As(e, t) {
  const n = e.item_types.find((i) => i.id === t.type), o = e.processes.find((i) => i.id === n?.process)?.states.find((i) => i.id === t.state)?.require;
  return Cr(e, n, o).filter((i) => Object.hasOwn(t.value_states, i.code));
}
function Os(e) {
  return Pa.includes(e.code);
}
function Zt(e) {
  return e != null && e !== "" && (!Array.isArray(e) || e.length > 0);
}
function Ls(e, t, n, a) {
  const o = t.access.write && st(t.transitions).find((f) => f.id === n && f.region === a);
  if (!o) return;
  const i = e.item_types.find((f) => f.id === t.item.type), r = e.processes.find((f) => f.id === i?.process)?.states.find((f) => f.id === o.to), u = new Set([...st(o.require), ...r?.require ?? []].filter((f) => !Zt(t.item.values[f])));
  return e.fields.filter((f) => u.has(f.code) && t.field_edit?.[f.code] !== "field_denied" && (t.field_edit?.[f.code] === "editable" || f.transition_only));
}
function Sr(e, t) {
  if (t === "gate" && e.id !== "reject") return "Finish the required review before moving this issue.";
  if (t === "parallel") return "Complete the required workflow branches before moving this issue.";
  const n = e.when;
  if (n?.rel === "blocks" && n.dir === "inward" && n.where?.field === "category" && n.where.op === "nin" && n.where.value?.length === 2 && n.where.value.includes("completed") && n.where.value.includes("canceled")) {
    if (n.q === "some") return "Link an open blocker to use this transition.";
    if (n.q === "none") return "Resolve or remove open blockers before using this transition.";
  }
  return "The current workflow rules or destination capacity block this transition.";
}
function Vs(e, t) {
  if (!t.access.write) return [];
  const { type: n, state: a } = t.item, o = e.processes.find((l) => l.id === e.item_types.find((g) => g.id === n)?.process), i = st(o?.transitions), s = st(t.transitions).filter((l) => !i.some((g) => g.id === l.id && g.preparer)), r = s.map((l) => ({ edge: l }));
  if (!o) return r;
  const u = new Set(o.states.flatMap(({ run: l }) => [l?.on_pass, l?.on_fail, l?.on_cancel, l?.on_exhausted])), f = typeof a == "string" ? [[void 0, a]] : Object.entries(a);
  for (const [l, g] of f) {
    const $ = o.states.find((x) => x.id === g)?.kind;
    for (const x of i)
      x.preparer || x.people === !1 || x.people !== !0 && (x.auto || u.has(x.id)) || !x.any && !st(x.from).includes(g) || s.some((M) => M.id === x.id && M.region === l) || r.push({ edge: { ...x, region: l }, reason: Sr(x, $) });
  }
  return r;
}
function qs(e, t, n) {
  const a = {}, o = [];
  for (const i of n) {
    const s = t[i];
    JSON.stringify(s) !== JSON.stringify(e[i]) && (Zt(s) ? a[i] = s : Zt(e[i]) && o.push(i));
  }
  return { ...Object.keys(a).length ? { values: a } : {}, ...o.length ? { clear: o } : {} };
}
class Ma extends Ke {
  constructor(t, n) {
    super({ code: t?.code ?? n, retryable: !1 }, 200), this.finding = t;
  }
}
function Pr(e) {
  const t = e.outcomes.find((n) => n.rolled_back || !["applied", "unchanged"].includes(n.status));
  if (t || !e.applied && !e.outcomes.length) {
    const n = e.outcomes.find((a) => a.findings?.length && !a.rolled_back) ?? t;
    throw new Ma(n?.findings?.[0], n?.status);
  }
  return e;
}
const Vn = {
  required_field: "Fill in the required field to continue.",
  field_required: "Fill in the required field to continue.",
  when_failed: "This issue does not meet the conditions for that move.",
  gate_release_required: "Finish the required review before moving this issue.",
  wip_limit: "The destination is at capacity. Move an issue out before trying again.",
  wip_limit_exceeded: "The destination is at capacity. Move an issue out before trying again.",
  item_not_found: "This issue is no longer available.",
  parent_required: "Select a parent issue to continue.",
  parent_type: "Select a parent of an eligible issue type.",
  parent_trashed: "Select a parent that is still on the board.",
  version_mismatch: "This issue changed while you were editing. Review the current issue before saving again."
};
function Ns(e, t) {
  const n = ct(e), a = n.code, o = e instanceof Ma && t?.fields.find((s) => s.code === e.finding?.field), i = a && Object.hasOwn(Vn, a) ? Vn[a] : n.message;
  return { code: a, message: o ? `${o.title}. ${i}` : i };
}
class Bs {
  constructor(t, n = () => crypto.randomUUID()) {
    this.send = t, this.key = n;
  }
  pending;
  get uncertain() {
    return this.pending !== void 0;
  }
  async submit(t) {
    const n = this.pending ?? Object.freeze({ ...JSON.parse(JSON.stringify(t)), key: this.key() });
    this.pending = n;
    try {
      const a = await this.send(n);
      return this.pending = void 0, a;
    } catch (a) {
      throw a instanceof Ke && a.retryable || (this.pending = void 0), a;
    }
  }
}
function Mr(e) {
  if (e && typeof e == "object" && "kind" in e && "id" in e) return e;
}
function qn(e) {
  const t = typeof e == "string" ? { kind: "user", id: e } : Mr(e);
  if (t?.id && (t.kind === "user" || t.kind === "group")) return { type: t.kind, id: t.id };
}
function $r(e) {
  const t = Ba(/* @__PURE__ */ new Map()), n = (o) => o.type + ":" + o.id, a = /* @__PURE__ */ new Set();
  return se(e, async (o) => {
    const i = /* @__PURE__ */ new Map();
    for (const r of o.flatMap((u) => Array.isArray(u) ? u : [u])) {
      const u = qn(r);
      u && !t.has(n(u)) && !a.has(n(u)) && i.set(n(u), u);
    }
    const s = Array.from(i.keys());
    for (const r of s) a.add(r);
    for (let r = 0; r < s.length; r += 50) {
      const u = s.slice(r, r + 50);
      try {
        const { data: f } = await Gn.post("/api/v1/principals/resolve", { refs: u.map((l) => i.get(l)) });
        if (!f?.success || !Array.isArray(f.principals)) continue;
        for (const l of f.principals)
          u.includes(n(l)) && l.label && l.label !== l.id && t.set(n(l), l.label);
      } catch {
      } finally {
        for (const f of u) a.delete(f);
      }
    }
  }, { immediate: !0 }), (o) => {
    const i = qn(o);
    return i ? t.get(n(i)) : void 0;
  };
}
const $a = Symbol("kanban-markdown");
function Tr(e) {
  Fa($a, e);
}
function Fs() {
  const e = Et($a);
  if (!e) throw new Error("Markdown content renders inside the Kanban page.");
  return e;
}
function Er(e, t, n, a = !1, o) {
  return e.boardRead(t, "get", {
    item: { id: n },
    ...a ? { include: ["transitions"] } : {},
    ...o === void 0 ? {} : { min_seq: o }
  });
}
async function js(e, t, n) {
  return zr(await e.boardRead(t, "query", n));
}
function zr(e, t = !1) {
  if (e.reindexing || e.incomplete && !t) throw new Ke({ code: "work_read_incomplete" }, 503);
  return { rows: e.items, after: e.after, incomplete: e.incomplete };
}
function Ws(e, t, n) {
  return e.boardRead(t, "apply", { ...n, mode: "atomic" }).then(Pr);
}
const Ir = {
  key: 1,
  class: "kanban-plugin-state",
  role: "status"
}, Rr = {
  key: 4,
  class: "kanban-plugin-state",
  role: "status"
}, Ar = /* @__PURE__ */ Be({
  __name: "BoardPluginPanel",
  props: {
    role: {},
    board: {},
    schema: {},
    work: {},
    placement: {},
    sequence: {}
  },
  emits: ["open", "changed", "denied"],
  setup(e, { expose: t, emit: n }) {
    const a = Ze(() => import("./SprintsPanel-5o0JUT-s.js")), o = Ze(() => import("./SearchPanel-C5SUot24.js")), i = e, s = n, r = j(), u = j(!1), f = j(!1), l = j(), g = Y(() => i.role === "sprints" ? "Sprints" : "Search"), $ = Y(() => i.schema.plugins?.some((k) => k.active && k.plugin === (i.role === "sprints" ? an : va)));
    t({ refresh: () => l.value?.refresh() });
    const x = Y(() => {
      const k = i.placement;
      if (k?.slot === "board_panel" && k.target === "board:" + i.role && i.board.access[k.access] && i.schema.plugins?.some((p) => p.active && p.plugin === k.plugin)) return k.tag;
    });
    se(x, async (k, p, z) => {
      let F = !0;
      if (z(() => {
        F = !1;
      }), r.value = void 0, f.value = !1, u.value = !!k, !!k)
        try {
          await Yn(k), F && (r.value = k);
        } catch {
          F && (f.value = !0);
        } finally {
          F && (u.value = !1);
        }
    }, { immediate: !0 });
    function L(k) {
      typeof k.detail?.itemId == "string" && k.detail.itemId && s("open", k.detail.itemId);
    }
    function M(k) {
      const p = k.detail?.seq;
      s("changed", typeof p == "number" && Number.isSafeInteger(p) && p >= 0 ? p : void 0);
    }
    return (k, p) => r.value && !f.value ? (b(), G(Kn(r.value), {
      key: 0,
      "^board-id": e.board.board_id,
      "^can-write": String(e.board.access.write),
      onIssueOpen: L,
      onBoardChanged: M,
      onError: p[0] || (p[0] = (z) => f.value = !0)
    }, null, 40, ["^board-id", "^can-write"])) : u.value ? (b(), E("p", Ir, "Loading " + he(g.value) + "…", 1)) : $.value && e.role === "sprints" ? (b(), G(c(a), {
      key: 2,
      ref_key: "panel",
      ref: l,
      board: e.board,
      schema: e.schema,
      work: e.work,
      sequence: e.sequence,
      onOpen: p[1] || (p[1] = (z) => s("open", z)),
      onChanged: p[2] || (p[2] = (z) => s("changed", z)),
      onDenied: p[3] || (p[3] = (z) => s("denied", z))
    }, null, 8, ["board", "schema", "work", "sequence"])) : $.value ? (b(), G(c(o), {
      key: 3,
      ref_key: "panel",
      ref: l,
      board: e.board,
      schema: e.schema,
      work: e.work,
      sequence: e.sequence,
      onOpen: p[4] || (p[4] = (z) => s("open", z)),
      onDenied: p[5] || (p[5] = (z) => s("denied", z))
    }, null, 8, ["board", "schema", "work", "sequence"])) : (b(), E("p", Rr, he(g.value) + " " + he(f.value ? "is temporarily unavailable." : "is not enabled for this board."), 1));
  }
}), Nn = "/work-kanban", Ta = ["board", "backlog", "sprints", "search"];
function Bn(e) {
  if (e)
    try {
      const t = decodeURIComponent(e);
      if (t !== "." && t !== ".." && !/[/\\\s?#]/u.test(t)) return t;
    } catch {
      return;
    }
}
function Or(e) {
  if (!e) return { tab: "board" };
  const [t, n, ...a] = e.split("/"), o = Bn(n);
  if (t !== "board" || !o) return;
  const i = Ta.find((u) => u !== "board" && u === a[0]) ?? "board", s = i === "board" ? a : a.slice(1);
  if (!s.length) return { board: o, tab: i };
  const r = Bn(s[1]);
  if (s.length === 2 && s[0] === "issue" && r) return { board: o, tab: i, issue: r };
}
function nt({ board: e, tab: t, issue: n }) {
  if (!e) return "";
  const a = "board/" + encodeURIComponent(e), o = t === "board" ? a : a + "/" + t;
  return n ? o + "/issue/" + encodeURIComponent(n) : o;
}
function Fn(e, t) {
  return nt({ board: e, tab: "board", issue: t });
}
function jn(e, t) {
  const n = Or(e);
  return n?.issue && n.tab === "board" && t && t.board === n.board ? { ...n, tab: t.tab } : n;
}
function Wn(e, t, n) {
  return { board: t, tab: n.includes(e.tab) ? e.tab : "board" };
}
function Lr(e) {
  const t = nt({ board: e.board, tab: e.tab });
  return { path: t, back: { within: t } };
}
const Vr = {
  class: "kanban-glyph-sprite",
  "aria-hidden": "true",
  focusable: "false"
}, qr = ["id"], Nr = /* @__PURE__ */ Be({
  __name: "GlyphSprite",
  setup(e) {
    return (t, n) => (b(), E("svg", Vr, [
      (b(!0), E($e, null, Fe(c(ho), (a) => (b(), E("symbol", {
        id: c(wa)(a),
        key: a,
        viewBox: "0 0 24 24"
      }, [
        J(c(qe), {
          icon: a,
          width: "24",
          height: "24"
        }, null, 8, ["icon"])
      ], 8, qr))), 128))
    ]));
  }
}), Br = {
  key: 0,
  class: "kx-system-tab-count"
}, Fr = /* @__PURE__ */ Be({
  __name: "SystemTabs",
  props: {
    value: {},
    label: {},
    items: {}
  },
  emits: ["update:value"],
  setup(e) {
    return (t, n) => (b(), G(c(Qa), {
      class: "kx-system-tabs",
      "data-kx-separator": "surface",
      value: e.value,
      "onUpdate:value": n[0] || (n[0] = (a) => t.$emit("update:value", String(a)))
    }, {
      default: Ie(() => [
        J(c(Za), {
          pt: { tabList: { "aria-label": e.label } }
        }, {
          default: Ie(() => [
            (b(!0), E($e, null, Fe(e.items, (a) => (b(), G(c(Xa), Jn({
              key: a.value,
              value: a.value
            }, { ref_for: !0 }, a.controls ? { "aria-controls": a.controls } : {}), {
              default: Ie(() => [
                at(he(a.label), 1),
                a.count !== void 0 ? (b(), E("b", Br, he(a.count), 1)) : U("", !0)
              ]),
              _: 2
            }, 1040, ["value"]))), 128))
          ]),
          _: 1
        }, 8, ["pt"])
      ]),
      _: 1
    }, 8, ["value"]));
  }
}), jr = { class: "kanban-chrome" }, Wr = { class: "kx-head kanban-head" }, Dr = { class: "kx-head-icon" }, Hr = { class: "kx-head-text" }, Ur = { class: "kanban-board-picker-actions" }, Kr = {
  key: 0,
  role: "alert"
}, Jr = ["title"], Yr = { class: "kx-head-actions kanban-actions" }, Gr = /* @__PURE__ */ Be({
  __name: "BoardShell",
  props: {
    boards: {},
    active: {},
    summary: {},
    tab: {},
    tabs: {},
    panel: {},
    hasMore: { type: Boolean },
    paging: { type: Boolean },
    pageError: {},
    issueOpen: { type: Boolean },
    compact: { type: Boolean },
    refreshing: { type: Boolean }
  },
  emits: ["select", "loadMore", "create", "copy", "tab", "density", "refresh"],
  setup(e, { emit: t }) {
    const n = e, a = t, o = j(), i = j(!1);
    se(() => n.refreshing, ($, x, L) => {
      if (i.value = !1, !$) return;
      const M = setTimeout(() => {
        i.value = !0;
      }, 200);
      L(() => clearTimeout(M));
    }, { immediate: !0 });
    const s = Y(() => n.summary ?? "Track issues and plan sprints."), r = { board: "Board", backlog: "Backlog", sprints: "Sprints", search: "Search" }, u = {
      label: { class: "kanban-picker-title" },
      pcFilter: { root: { "aria-label": "Search boards" } },
      overlay: { class: "kanban-picker-overlay" },
      listContainer: { class: "kanban-picker-list" }
    };
    function f() {
      o.value?.hide(), a("create");
    }
    function l($) {
      o.value?.hide(), a("copy", $);
    }
    function g($) {
      const x = Ta.find((L) => L === $);
      x && a("tab", x);
    }
    return ($, x) => (b(), E("div", jr, [
      Q("header", Wr, [
        Q("div", Dr, [
          J(c(qe), {
            icon: "tabler:layout-kanban",
            "aria-hidden": "true"
          })
        ]),
        Q("div", Hr, [
          x[6] || (x[6] = Q("h1", { class: "kanban-visually-hidden" }, "Kanban", -1)),
          J(c(zt), {
            ref_key: "picker",
            ref: o,
            "append-to": "self",
            class: "kanban-board-picker",
            filter: "",
            pt: u,
            "filter-placeholder": "Search boards",
            "model-value": e.active?.board_id,
            options: e.boards,
            "option-label": "title",
            "option-value": "board_id",
            placeholder: "Select a board",
            "aria-label": "Board switcher",
            title: e.active?.title,
            "empty-message": "No boards",
            "empty-filter-message": "No matching boards on loaded pages",
            "onUpdate:modelValue": x[3] || (x[3] = (L) => typeof L == "string" && a("select", L))
          }, {
            dropdownicon: Ie(() => [
              J(c(qe), {
                icon: "tabler:selector",
                "aria-hidden": "true"
              })
            ]),
            footer: Ie(() => [
              Q("div", Ur, [
                e.pageError ? (b(), E("small", Kr, he(e.pageError), 1)) : U("", !0),
                e.hasMore ? (b(), G(c(Le), {
                  key: 1,
                  type: "button",
                  size: "small",
                  text: "",
                  loading: e.paging,
                  label: e.pageError ? "Retry loading boards" : "Load more boards",
                  onClick: x[0] || (x[0] = vt((L) => a("loadMore"), ["stop"]))
                }, null, 8, ["loading", "label"])) : U("", !0),
                J(c(Le), {
                  type: "button",
                  size: "small",
                  text: "",
                  label: "New board",
                  onClick: vt(f, ["stop"])
                }, {
                  icon: Ie(() => [
                    J(c(qe), {
                      icon: "tabler:plus",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                }),
                e.active ? (b(), G(c(Le), {
                  key: 2,
                  type: "button",
                  size: "small",
                  text: "",
                  severity: "secondary",
                  label: "Copy board link",
                  onClick: x[1] || (x[1] = vt((L) => l("board"), ["stop"]))
                }, {
                  icon: Ie(() => [
                    J(c(qe), {
                      icon: "tabler:link",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                })) : U("", !0),
                e.issueOpen ? (b(), G(c(Le), {
                  key: 3,
                  type: "button",
                  size: "small",
                  text: "",
                  severity: "secondary",
                  label: "Copy issue link",
                  onClick: x[2] || (x[2] = vt((L) => l("issue"), ["stop"]))
                }, {
                  icon: Ie(() => [
                    J(c(qe), {
                      icon: "tabler:link",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                })) : U("", !0)
              ])
            ]),
            _: 1
          }, 8, ["model-value", "options", "title"]),
          Q("p", {
            class: "kx-head-sub",
            title: s.value
          }, he(s.value), 9, Jr)
        ]),
        Q("div", Yr, [
          e.active && e.tab === "board" ? (b(), G(c(Le), {
            key: 0,
            class: "kanban-icon-action",
            type: "button",
            text: "",
            severity: "secondary",
            "aria-label": "Compact card density",
            "aria-pressed": e.compact,
            title: e.compact ? "Show standard cards" : "Show compact cards",
            onClick: x[4] || (x[4] = (L) => a("density"))
          }, {
            icon: Ie(({ class: L }) => [
              J(c(qe), {
                icon: e.compact ? "tabler:layout-list" : "tabler:layout-rows",
                class: Qe(L),
                "aria-hidden": "true"
              }, null, 8, ["icon", "class"])
            ]),
            _: 1
          }, 8, ["aria-pressed", "title"])) : U("", !0),
          yt($.$slots, "filters"),
          e.active ? (b(), G(c(Le), {
            key: 1,
            type: "button",
            text: "",
            severity: "secondary",
            class: "kanban-icon-action",
            "aria-label": "Refresh issues",
            title: "Refresh issues",
            loading: i.value,
            disabled: e.refreshing,
            onClick: x[5] || (x[5] = (L) => a("refresh"))
          }, {
            icon: Ie(({ class: L }) => [
              J(c(qe), {
                icon: "tabler:refresh",
                class: Qe(L),
                "aria-hidden": "true"
              }, null, 8, ["class"])
            ]),
            _: 1
          }, 8, ["loading", "disabled"])) : U("", !0),
          yt($.$slots, "create-issue")
        ])
      ]),
      J(Fr, {
        class: "kanban-tabs",
        value: e.tab ?? "",
        label: "Work views",
        items: n.tabs.map((L) => ({ value: L, label: r[L], controls: e.panel })),
        "onUpdate:value": g
      }, null, 8, ["value", "items"])
    ]));
  }
});
class Vt {
  constructor(t) {
    this.page = t;
  }
  rows = /* @__PURE__ */ new Map();
  cursors = /* @__PURE__ */ new Set();
  pending;
  next;
  started = !1;
  get boards() {
    return Array.from(this.rows.values());
  }
  get hasMore() {
    return !this.started || this.next !== void 0;
  }
  remove(t) {
    this.rows.delete(t);
  }
  loadMore() {
    return this.pending ? this.pending : this.hasMore ? (this.pending = this.page(this.next).then(({ boards: t, next: n }) => {
      if (n !== void 0 && this.cursors.has(n)) throw new Error("Work returned a repeated board page. Try again.");
      for (const a of t)
        a.access.read ? this.rows.set(a.board_id, a) : this.rows.delete(a.board_id);
      n !== void 0 && this.cursors.add(n), this.next = n, this.started = !0;
    }).finally(() => {
      this.pending = void 0;
    }), this.pending) : Promise.resolve();
  }
  async resolve(t) {
    if (this.started || await this.loadMore(), t === void 0) return this.boards[0];
    for (; !this.rows.has(t) && this.hasMore; ) await this.loadMore();
    return this.rows.get(t);
  }
}
function qt(e, t) {
  const n = ["board", "backlog"], a = t && on(e?.extensions, t), o = new Set(e?.plugins?.filter((i) => i.active).map((i) => i.plugin));
  for (const [i, s] of [["sprints", an], ["search", va]])
    (a?.some((u) => u.slot === "board_panel" && u.target === "board:" + i && o.has(u.plugin)) || o.has(s)) && n.push(i);
  return n;
}
const Xr = 3;
function Zr(e, t, n, a) {
  let o = new Vt(t.boards), i, s;
  const r = rn(), u = be([]), f = be(), l = be(), g = be(), $ = be(), x = j(!1), L = be(), M = j(!1), k = j(!1), p = be(), z = j(!0), F = Y(() => qt(l.value, f.value?.access)), fe = /* @__PURE__ */ new Map();
  function X() {
    const q = f.value?.board_id;
    if (!(!q || !l.value))
      for (fe.delete(q), fe.set(q, { board: f.value, schema: l.value, readView: g.value }); fe.size > Xr; ) fe.delete(fe.keys().next().value);
  }
  function ee() {
    u.value = o.boards, z.value = o.hasMore;
  }
  function te(q) {
    s !== q && (i?.(), s = q, i = q ? a(q, () => Se(!0, q)) : void 0);
  }
  function Te() {
    f.value = void 0, l.value = void 0, g.value = void 0, $.value = void 0, te();
  }
  async function Se(q = !1, ce) {
    const B = e.value, ue = r();
    if (!B) {
      Te();
      return;
    }
    const I = ce ?? B.board, W = I !== f.value?.board_id || !f.value, Z = W && !q && I ? fe.get(I) : void 0;
    W && (X(), Te()), Z && (f.value = Z.board, l.value = Z.schema, g.value = Z.readView, te(Z.board.board_id), B.board !== Z.board.board_id && n({ path: nt(Wn(B, Z.board.board_id, qt(Z.schema, Z.board.access))) })), M.value = !1, L.value = void 0, x.value = !0;
    const ge = q ? new Vt(t.boards) : o;
    let d;
    const h = B.tab === "board" || B.tab === "backlog" ? B.tab : void 0, _ = ge.resolve(I);
    function H(ae, ye) {
      if (!W || Z || !h) return;
      const ie = ye(da(h)), we = ie.then((xe) => {
        if (ue() && e.value?.tab === h) return eo(t, h, xe);
      });
      return ie.catch(() => {
      }), we.catch(() => {
      }), { board: ae, tab: h, view: ie, page: we };
    }
    const O = I ? t.schema(I) : void 0, D = I && (W && !Z || q) ? Kt(t, I) : void 0, me = I && D ? H(I, D) : void 0;
    O?.catch(() => {
    });
    try {
      if (d = await _, !ue()) return;
      if (o = ge, ee(), !d) {
        I && fe.delete(I), Te(), M.value = !!I;
        return;
      }
      if (d.status && d.status !== "ready") {
        te(), f.value = d, l.value = void 0, g.value = void 0;
        return;
      }
      const ae = O ?? t.schema(d.board_id), ye = D ?? (W && !Z || q ? Kt(t, d.board_id) : g.value);
      $.value = me ?? (ye && H(d.board_id, ye)), te(d.board_id);
      const ie = await ae;
      if (!ue()) return;
      if (g.value = ye, f.value = d, l.value = ie, !Z && (!B.board || ce && B.board !== d.board_id)) {
        const we = Wn(B, d.board_id, qt(ie, d.access));
        n({ path: nt(we) });
      }
    } catch (ae) {
      if (!ue()) return;
      lt(ae) ? (I && fe.delete(I), Te(), d && ae instanceof Ke && ae.status !== 401 ? o.remove(d.board_id) : o = new Vt(t.boards), ee(), M.value = !0) : L.value = ae;
    } finally {
      ue() && (x.value = !1);
    }
  }
  async function Re() {
    if (k.value) return;
    const q = o;
    k.value = !0, p.value = void 0;
    try {
      await q.loadMore(), o === q && ee();
    } catch (ce) {
      o === q && (p.value = ce);
    } finally {
      k.value = !1;
    }
  }
  se([() => e.value?.board, () => !!e.value], ([q, ce]) => {
    (!ce || !f.value || q !== f.value.board_id) && Se();
  }, { immediate: !0 }), ot(() => {
    r(), i?.();
  });
  function Oe(q) {
    !f.value || !F.value.includes(q) || n({ path: nt({ board: f.value.board_id, tab: q }) });
  }
  function ke(q, ce = f.value?.board_id) {
    ce && e.value && n({ path: Fn(ce, q) });
  }
  let Pe;
  se(e, (q, ce) => {
    Pe = ce;
  }, { flush: "sync" });
  function Ee() {
    const q = e.value;
    if (!q?.issue) return;
    const ce = Lr(q);
    n(Pe && !Pe.issue && nt(Pe) === ce.path ? ce : { path: ce.path });
  }
  function le() {
    const q = f.value, ce = e.value;
    if (!q || !ce) return;
    const B = { ...ce, board: q.board_id };
    return {
      board: `${Nn}/${nt({ ...B, issue: void 0 })}`,
      issue: B.issue ? `${Nn}/${Fn(q.board_id, B.issue)}` : void 0
    };
  }
  return {
    boards: u,
    board: f,
    schema: l,
    firstView: $,
    readView: g,
    allowedTabs: F,
    loading: x,
    error: L,
    missing: M,
    paging: k,
    pagingError: p,
    hasMore: z,
    refresh: Se,
    loadMore: Re,
    openTab: Oe,
    openIssue: ke,
    closeIssue: Ee,
    links: le,
    select: (q) => q !== f.value?.board_id ? Se(!1, q) : void 0,
    created: (q) => Se(!0, q)
  };
}
const Qr = ["data-issue-full", "data-issue-open"], es = ["inert"], ts = ["id", "aria-label"], ns = {
  key: 0,
  class: "kanban-copy-status",
  role: "status"
}, as = {
  key: 1,
  class: "kanban-notice kx-notice error",
  role: "alert"
}, is = {
  key: 2,
  class: "kanban-notice",
  role: "status"
}, os = {
  key: 3,
  class: "kanban-notice",
  role: "status"
}, rs = {
  key: 4,
  class: "kanban-views"
}, ss = {
  key: 5,
  class: "kanban-notice",
  role: "status"
}, ls = {
  key: 0,
  class: "kanban-notice",
  role: "status"
}, cs = {
  key: 0,
  class: "kanban-visually-hidden",
  role: "status"
}, Ds = /* @__PURE__ */ Be({
  __name: "KanbanPage",
  setup(e) {
    const t = Ze(() => import("./CreateIssue-BZT-blVw.js")), n = Ze(() => import("./FieldControl-DoB-JqmA.js")), a = () => import("./IssueDrawer-C7-AsUkB.js"), o = Ze(a), i = Ze(() => import("./NewBoardDialog-D5saduAl.js")), s = Ni(), r = Qt(), u = Bi(), f = j(), l = Y((C) => {
      const S = jn(f.value ?? s.value.route, C);
      return S?.board === C?.board && S?.tab === C?.tab && S?.issue === C?.issue ? C : S;
    });
    se(() => s.value.route, () => {
      f.value = void 0;
    }, { flush: "sync" });
    function g(C) {
      const S = jn(C.path, l.value);
      S?.board && (S.board === l.value?.board || S.board === B.value?.board_id) && (f.value = C.path), u("navigate", C);
    }
    const $ = ao((C) => Gn.request(C)), x = j(!1), L = j(!1), M = j(!1), k = j(), p = j(""), z = j(!1), F = j(!1), fe = j(), X = j(), ee = j(), te = j(), Te = j(), Se = j(), Re = Y(() => {
      const C = Se.value?.openedItem;
      return C?.id === l.value?.issue ? C?.state : void 0;
    }), Oe = j(), ke = j(), Pe = be(), Ee = Y(() => Pe.value?.item === l.value?.issue ? Pe.value?.plan : void 0);
    let le;
    const q = Zr(l, $, g, (C, S) => {
      const R = Ca(async (re) => {
        if (re.revalidate && (await S(), await Je()), le !== R || !D.value) return;
        const ve = Math.max(
          ke.value ?? 0,
          re.minSeq ?? 0,
          re.revalidate ? ue.value?.as_of ?? 0 : 0
        ) || void 0;
        re.revalidate && ke.value === ve && Se.value?.refresh(ve), ke.value = ve, await Te.value?.refresh({ ...re, minSeq: ve });
      });
      le = R;
      const ne = Sa(C, R, () => ue.value && B.value?.board_id === C ? { generation: ue.value.generation, title: B.value.title } : void 0);
      return () => {
        ne(), R.stop(), le === R && (le = void 0, ke.value = void 0, Pe.value = void 0);
      };
    }), { boards: ce, board: B, schema: ue, firstView: I, readView: W, allowedTabs: Z, loading: ge, error: d, missing: h, hasMore: _, paging: H, pagingError: O } = q, D = Y(() => !!l.value && B.value?.board_id === l.value.board && !!ue.value), me = Y(() => l.value && !Z.value.includes(l.value.tab) ? l.value.tab : void 0), ae = j(), ye = Y(() => D.value && (l.value?.issue || ae.value === B.value?.board_id) ? B.value?.board_id : void 0), ie = be(), we = Y(() => ie.value?.board === l.value?.board && ie.value?.item.id === l.value?.issue ? ie.value : void 0);
    let xe, Ae;
    function _e() {
      clearTimeout(Ae), Ae = void 0;
    }
    function Ne(C) {
      if (_e(), l.value?.issue) return;
      const S = B.value?.board_id;
      a().catch(() => {
      }), Ae = setTimeout(() => w(C, S), 80);
    }
    ot(_e), se(() => l.value?.tab, _e);
    function w(C, S = B.value?.board_id) {
      if (!S || S !== B.value?.board_id) return;
      const R = B.value.access.write;
      if (xe?.board === S && xe.issue === C && xe.writable === R && xe.sequence === ke.value) return;
      const ne = Er($, S, C, R, ke.value), re = { board: S, issue: C, writable: R, sequence: ke.value, result: ne };
      xe = re, ne.catch(() => {
        xe === re && (xe = void 0);
      });
    }
    function P(C, S, R, ne) {
      const re = xe;
      if (re?.board === C && re.issue === S && re.writable === R && re.sequence === ne)
        return re.result;
    }
    function A(C, S) {
      _e(), w(C, S), q.openIssue(C, S);
    }
    function K(C, S) {
      B.value && (ie.value = { board: B.value.board_id, item: C, assignee: S }), A(C.id);
    }
    se([ye, () => l.value?.issue], ([C, S]) => {
      C && S ? w(S, C) : (_e(), ie.value = void 0);
    }, { flush: "sync" }), se(() => B.value?.board_id, () => {
      xe = void 0;
    }), se(() => D.value && B.value?.board_id, (C, S, R) => {
      if (!C) return;
      const ne = ee.value?.ownerDocument.defaultView;
      if (!ne?.requestIdleCallback) return;
      let re = 0, ve = !0;
      const et = ne.requestAnimationFrame(() => {
        re = ne.requestIdleCallback(() => {
          a().then(() => {
            ve && (ae.value = C);
          }, () => {
          });
        }, { timeout: 600 });
      });
      R(() => {
        ve = !1, ne.cancelAnimationFrame(et), ne.cancelIdleCallback(re);
      });
    });
    const pe = /* @__PURE__ */ new Map();
    se(() => B.value?.board_id, () => pe.clear()), Tr({
      board: Y(() => B.value?.board_id),
      schema: ue,
      resolve(C) {
        const S = B.value?.board_id;
        if (!S) return Promise.reject(new Error("No board is open."));
        let R = pe.get(C);
        return R || (R = $.boardRead(S, "get", { item: { key: C } }).then((ne) => ne.item.id), R.catch(() => pe.delete(C)), pe.set(C, R)), R;
      }
    });
    const Me = Y(() => B.value ? on(ue.value?.extensions, B.value.access) : []), De = Y(() => Me.value.find((C) => C.slot === "board_panel" && C.target === "board:" + l.value?.tab));
    se(l, () => {
      F.value = !1, p.value = "";
    }), se(() => l.value?.issue, (C) => {
      C !== Pe.value?.item && (Pe.value = void 0);
    });
    let We;
    se(() => l.value?.issue, (C, S) => {
      if (C && !S) {
        const R = ee.value?.getRootNode(), ne = R instanceof ShadowRoot || R instanceof Document ? R.activeElement : void 0;
        ne instanceof HTMLElement && ee.value?.contains(ne) && (We = ne);
      } else if (!C) {
        const R = We;
        We = void 0, Je(() => {
          R?.isConnected && R.focus({ preventScroll: !0 });
        });
      }
    }, { flush: "sync" }), se(() => B.value?.board_id, () => {
      M.value = !1, k.value = void 0;
    });
    let He = !1;
    sa(() => {
      He && (le ? je(void 0, !0) : q.refresh(!0)), He = !0;
    });
    function je(C, S = !1) {
      le?.invalidate(C, S);
    }
    function v() {
      le ? je(void 0, !0) : q.refresh(!0), Oe.value?.refresh();
    }
    function y(C) {
      lt(C) && je(void 0, !0);
    }
    function m({ detail: C, plan: S }) {
      Pe.value = { item: C.item.id, plan: S }, K(C.item);
    }
    function T(C) {
      const { id: S, key: R, type: ne, state: re, version: ve } = C;
      return { id: S, key: R, type: ne, state: re, version: ve, values: { title: _r(C) } };
    }
    function V(C, S) {
      je(S), A(C);
    }
    function N() {
      k.value = B.value?.board_id, M.value = !0;
    }
    function de() {
      L.value = !0, x.value = !0;
    }
    async function oe(C) {
      const S = q.links()?.[C];
      if (S)
        try {
          await navigator.clipboard.writeText(new URL(S, document.baseURI).href), p.value = C === "board" ? "Board link copied." : "Issue link copied.";
        } catch {
          p.value = "Could not copy the link.";
        }
    }
    return (C, S) => (b(), E("section", {
      ref_key: "surface",
      ref: fe,
      class: "kanban-page",
      "aria-label": "Kanban",
      "data-issue-full": F.value,
      "data-issue-open": !!(Se.value && l.value?.issue)
    }, [
      J(Gr, {
        boards: c(ce),
        active: c(B),
        summary: Te.value?.boardSummary,
        tab: l.value?.tab,
        tabs: c(Z),
        panel: c(r),
        "has-more": c(_),
        paging: c(H),
        "page-error": c(O) ? c(ct)(c(O)).message : void 0,
        "issue-open": !!l.value?.issue,
        compact: z.value,
        refreshing: c(ge),
        onSelect: c(q).select,
        onLoadMore: c(q).loadMore,
        onCreate: de,
        onCopy: oe,
        onTab: c(q).openTab,
        onDensity: S[1] || (S[1] = (R) => z.value = !z.value),
        onRefresh: v
      }, Un({ _: 2 }, [
        D.value && (l.value?.tab === "board" || l.value?.tab === "backlog") ? {
          name: "filters",
          fn: Ie(() => [
            Q("div", {
              ref_key: "filterHost",
              ref: te,
              class: "kanban-filter-host"
            }, null, 512)
          ]),
          key: "0"
        } : void 0,
        D.value && c(B) && c(ue) && c(B).access.write ? {
          name: "create-issue",
          fn: Ie(() => [
            J(c(Le), {
              type: "button",
              label: "Create issue",
              onClick: N
            }, {
              icon: Ie(({ class: R }) => [
                J(c(qe), {
                  icon: "tabler:plus",
                  class: Qe(R),
                  "aria-hidden": "true"
                }, null, 8, ["class"])
              ]),
              _: 1
            }),
            k.value === c(B).board_id ? (b(), G(c(t), {
              visible: M.value,
              "onUpdate:visible": S[0] || (S[0] = (R) => M.value = R),
              key: c(B).board_id,
              board: c(B),
              schema: c(ue),
              work: c($),
              onCreated: V,
              onDenied: y
            }, null, 8, ["visible", "board", "schema", "work"])) : U("", !0)
          ]),
          key: "1"
        } : void 0
      ]), 1032, ["boards", "active", "summary", "tab", "tabs", "panel", "has-more", "paging", "page-error", "issue-open", "compact", "refreshing", "onSelect", "onLoadMore", "onTab"]),
      Q("div", {
        ref_key: "body",
        ref: X,
        class: "kanban-body"
      }, [
        Q("div", {
          ref_key: "main",
          ref: ee,
          class: "kanban-main",
          inert: F.value || void 0
        }, [
          Q("div", {
            id: c(r),
            class: "kanban-content",
            role: "tabpanel",
            "aria-label": l.value?.tab ?? "Board"
          }, [
            p.value && !l.value?.issue ? (b(), E("div", ns, he(p.value), 1)) : U("", !0),
            c(d) ? (b(), E("div", as, [
              J(c(qe), {
                icon: "tabler:alert-circle",
                "aria-hidden": "true"
              }),
              Q("span", null, he(c(ct)(c(d)).message), 1),
              J(c(Le), {
                label: "Retry",
                text: "",
                size: "small",
                onClick: S[2] || (S[2] = (R) => c(le) ? v() : c(q).refresh(!0))
              })
            ])) : U("", !0),
            l.value ? c(h) ? (b(), E("div", os, "This board is no longer available in Kanban.")) : !D.value && c(ge) ? (b(), E("div", rs, [
              J(la, {
                variant: l.value.tab === "board" ? "board" : "rows",
                label: "Loading boards…",
                compact: z.value
              }, null, 8, ["variant", "compact"])
            ])) : c(B) && !c(ue) && !c(d) ? (b(), E("div", ss, [
              S[8] || (S[8] = at(" Work has not finished setting up this board. ", -1)),
              J(c(Le), {
                label: "Retry",
                text: "",
                size: "small",
                onClick: S[3] || (S[3] = (R) => c(q).refresh(!0))
              })
            ])) : !c(B) && !c(d) ? (b(), G(Ut, {
              key: 6,
              role: "status",
              icon: "tabler:layout-kanban",
              title: "No Kanban boards are available.",
              cta: "New board",
              "cta-icon": "tabler:plus",
              onCta: de
            })) : D.value && l.value && c(B) && c(ue) ? (b(), E($e, { key: 7 }, [
              (b(), G(Bt, { max: 3 }, [
                (b(), G(c(wr), {
                  ref_key: "views",
                  ref: Te,
                  key: c(B).board_id,
                  board: c(B),
                  schema: c(ue),
                  route: l.value,
                  work: c($),
                  "first-view": c(I),
                  "read-view": c(W),
                  sequence: ke.value,
                  "field-control": c(n),
                  "use-principal-names": c($r),
                  invalidate: je,
                  compact: z.value,
                  "filter-host": te.value,
                  "open-issue-state": Re.value,
                  onOpenIssue: K,
                  onMoveForm: m,
                  onPrefetchIssue: Ne,
                  onCancelPrefetch: _e
                }, null, 8, ["board", "schema", "route", "work", "first-view", "read-view", "sequence", "field-control", "use-principal-names", "compact", "filter-host", "open-issue-state"]))
              ], 1024)),
              me.value ? (b(), E("div", ls, he(me.value === "sprints" ? "Sprints" : "Search") + " is not enabled for this board. ", 1)) : (b(), G(Bt, {
                key: c(B).board_id,
                max: 2
              }, [
                l.value.tab === "sprints" || l.value.tab === "search" ? (b(), G(Ar, {
                  ref_key: "plugin",
                  ref: Oe,
                  key: l.value.tab,
                  role: l.value.tab,
                  board: c(B),
                  schema: c(ue),
                  work: c($),
                  sequence: ke.value,
                  placement: De.value,
                  onOpen: A,
                  onChanged: je,
                  onDenied: y
                }, null, 8, ["role", "board", "schema", "work", "sequence", "placement"])) : U("", !0)
              ], 1024))
            ], 64)) : U("", !0) : (b(), E("div", is, "This Kanban link is not valid."))
          ], 8, ts)
        ], 8, es),
        l.value?.issue ? (b(), E("div", cs, he(p.value), 1)) : U("", !0),
        D.value && l.value && c(B) && c(ue) ? (b(), E($e, { key: 1 }, [
          ye.value ? (b(), G(c(o), {
            ref_key: "drawer",
            ref: Se,
            key: ye.value,
            board: c(B),
            schema: c(ue),
            work: c($),
            surface: X.value,
            "initial-issue": P,
            issue: l.value.issue,
            "summary-item": we.value?.item,
            "summary-assignee": we.value?.assignee,
            sequence: ke.value,
            "planned-move": Ee.value,
            "full-page": F.value,
            "copy-status": p.value,
            onClose: c(q).closeIssue,
            onOpen: A,
            onChanged: je,
            onDenied: y,
            onCopy: S[4] || (S[4] = (R) => oe("issue")),
            onMoveFinished: S[5] || (S[5] = (R) => Pe.value = void 0),
            onFullPage: S[6] || (S[6] = (R) => F.value = R)
          }, {
            extensions: Ie(({ issue: R }) => [
              J(c(xr), {
                board: c(B).board_id,
                item: T(R),
                placements: Me.value
              }, null, 8, ["board", "item", "placements"])
            ]),
            _: 1
          }, 8, ["board", "schema", "work", "surface", "issue", "summary-item", "summary-assignee", "sequence", "planned-move", "full-page", "copy-status", "onClose"])) : U("", !0)
        ], 64)) : U("", !0)
      ], 512),
      J(Nr),
      L.value ? (b(), G(c(i), {
        key: 0,
        visible: x.value,
        "onUpdate:visible": S[7] || (S[7] = (R) => x.value = R),
        work: c($),
        onCreated: c(q).created
      }, null, 8, ["visible", "work", "onCreated"])) : U("", !0)
    ], 8, Qr));
  }
});
export {
  ba as A,
  Er as B,
  st as C,
  qs as D,
  Ls as E,
  rn as F,
  Fs as G,
  no as H,
  Ms as I,
  Ke as J,
  Bs as K,
  ct as L,
  Pr as M,
  Ut as N,
  zr as O,
  Ss as P,
  Co as Q,
  fa as R,
  Sn as S,
  Ps as W,
  Ds as _,
  Zt as a,
  Ns as b,
  Is as c,
  Ws as d,
  Mr as e,
  Cr as f,
  $r as g,
  Fr as h,
  Es as i,
  ko as j,
  Nn as k,
  Fn as l,
  lt as m,
  Jt as n,
  Yt as o,
  $s as p,
  js as q,
  zs as r,
  Rs as s,
  _r as t,
  Ts as u,
  As as v,
  Os as w,
  Vs as x,
  Po as y,
  la as z
};
