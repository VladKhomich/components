import Ta from "primevue/config";
import za from "primevue/contextmenu";
import jn from "primevue/menu";
import Ea from "primevue/portal";
import { renderSlot as gt, createCommentVNode as U, h as qt, Teleport as $t, ref as W, inject as Tt, onMounted as Dn, onUnmounted as Ia, watch as se, createApp as Ra, defineComponent as Ne, openBlock as b, createElementBlock as z, createElementVNode as Q, createVNode as J, unref as c, toDisplayString as he, createTextVNode as at, createBlock as G, createSlots as Hn, withCtx as Ie, normalizeClass as Qe, Fragment as $e, renderList as Fe, computed as Y, onErrorCaptured as Aa, resolveDynamicComponent as Un, mergeProps as Kn, shallowRef as ve, onScopeDispose as ot, nextTick as Je, useId as Zt, normalizeStyle as ut, isMemoSame as La, withDirectives as bt, vShow as _t, withModifiers as pt, defineAsyncComponent as Ze, onDeactivated as Oa, onActivated as Va, KeepAlive as Bt, shallowReactive as qa, provide as Ba } from "vue";
import Oe from "primevue/button";
import zt from "primevue/select";
import { addCollection as Na, Icon as qe } from "@iconify/vue";
import rt from "primevue/skeleton";
import { config as sn, addIcons as Fa, on as Nt, applyThemeMode as kt, host as Wa, hostCss as ja, loadCss as Da, loadByTagName as Jn, api as Yn } from "@wippy-fe/proxy";
import Ha from "primevue/popover";
import { getActivePinia as Ua, createPinia as Ka, setActivePinia as Ja } from "pinia";
import Ya from "primevue/tab";
import Ga from "primevue/tablist";
import Xa from "primevue/tabs";
const Za = "data-wippy-overlay-layer";
function Gn() {
  return typeof window < "u" && typeof window.document < "u";
}
function Xn() {
  return Gn() && typeof HTMLElement < "u" && "popover" in HTMLElement.prototype;
}
function Qa() {
  return Xn() && typeof CSS < "u" && typeof CSS.supports == "function" && CSS.supports("anchor-name: --a") && CSS.supports("position-area", "bottom span-right") && CSS.supports("position-try-fallbacks", "flip-block") && CSS.supports("min-width", "min(anchor-size(width), 100vw)") && CSS.supports("max-width", "stretch");
}
const ei = /\bp-(?:select|multiselect|treeselect|cascadeselect)-overlay\b/;
let ti = 0;
const St = /* @__PURE__ */ new WeakMap();
function ln(e, t) {
  const n = e.style;
  n.setProperty("position", "fixed", "important"), n.setProperty("inset", "auto", "important"), n.setProperty("margin", "0", "important"), n.setProperty("position-anchor", t), n.setProperty("position-area", "bottom span-right"), n.setProperty("position-try-fallbacks", "flip-block, flip-inline, flip-block flip-inline"), n.setProperty("min-width", "min(anchor-size(width), 100vw)", "important"), n.setProperty("max-width", "stretch", "important");
}
function ni(e, t) {
  if (!ei.test(e.className))
    return;
  const n = e.style.cssText;
  ln(e, t), e.getAttribute("popover") !== "manual" && e.setAttribute("popover", "manual");
  try {
    e.matches(":popover-open") || e.showPopover();
  } catch {
  }
  if (!e.matches(":popover-open")) {
    e.removeAttribute("popover"), e.style.cssText = n;
    return;
  }
  if (!St.has(e)) {
    const a = new MutationObserver(() => {
      const o = e.style;
      (o.top !== "auto" || o.left !== "auto" || o.margin !== "0px" || o.getPropertyPriority("top") !== "important" || o.getPropertyPriority("left") !== "important" || o.getPropertyPriority("margin") !== "important" || o.getPropertyPriority("min-width") !== "important" || o.maxWidth !== "stretch" || o.getPropertyPriority("max-width") !== "important") && ln(e, t);
    });
    a.observe(e, { attributes: !0, attributeFilter: ["style"] }), St.set(e, a);
  }
}
function Qt(e) {
  const t = St.get(e);
  t && (t.disconnect(), St.delete(e));
}
function ai(e) {
  const t = e && typeof e.getRootNode == "function" ? e.getRootNode() : null;
  return t instanceof ShadowRoot ? t : null;
}
function Ft(e) {
  e.style.top = "0px", e.style.left = "0px";
  const t = e.getBoundingClientRect();
  e.style.top = `${-window.scrollY - t.top}px`, e.style.left = `${-window.scrollX - t.left}px`;
}
const Pt = /* @__PURE__ */ new Set(), en = /* @__PURE__ */ new WeakMap();
let cn = !1, Wt = !1;
const un = ["w-theme-dark", "w-theme-light"], wt = "data-wippy-theme-root", jt = /* @__PURE__ */ new WeakMap();
function ii(e) {
  const t = [];
  let n = e ? e.parentNode : null;
  for (; n && n.nodeType === 1; )
    t.push(n), n = n.parentNode;
  return t;
}
function oi(e, t, n) {
  const a = [...ii(t), n.host], o = () => {
    let s;
    for (const r of a) {
      if (un.some((u) => r.classList.contains(u))) {
        s = r;
        break;
      }
      if (r.hasAttribute(wt))
        break;
    }
    for (const r of un)
      e.classList.toggle(r, !!(s && s.classList.contains(r)));
    s ? e.setAttribute(wt, "") : e.removeAttribute(wt);
  };
  o();
  const i = new MutationObserver(o);
  for (const s of a)
    i.observe(s, { attributes: !0, attributeFilter: ["class", wt] });
  jt.set(e, i);
}
function Zn(e) {
  jt.get(e)?.disconnect(), jt.delete(e);
}
function ri() {
  Wt = !1;
  for (const e of Pt) {
    if (!e.isConnected) {
      for (const t of Array.from(e.children))
        t instanceof HTMLElement && Qt(t);
      Pt.delete(e), en.get(e)?.disconnect(), Zn(e);
      continue;
    }
    e.childElementCount > 0 && Ft(e);
  }
}
function dn() {
  Wt || (Wt = !0, requestAnimationFrame(ri));
}
function si(e) {
  const t = document.createElement("div");
  t.setAttribute(Za, "");
  const n = Xn();
  if (t.style.cssText = n ? "position:fixed;width:0 !important;height:0 !important;margin:0 !important;border:0 !important;padding:0 !important;background:transparent !important;color:inherit !important;overflow:visible !important;" : "position:fixed;top:0;left:0;width:0;height:0;", n && t.setAttribute("popover", "manual"), e.appendChild(t), n) {
    try {
      t.showPopover();
    } catch {
    }
    t.matches(":popover-open") || (t.removeAttribute("popover"), t.style.cssText = "position:fixed;top:0;left:0;width:0;height:0;");
  }
  Ft(t);
  const a = new MutationObserver((o) => {
    const i = t.__wippyAnchorName;
    for (const s of o) {
      if (i)
        for (const r of Array.from(s.addedNodes))
          r instanceof HTMLElement && ni(r, i);
      for (const r of Array.from(s.removedNodes))
        r instanceof HTMLElement && Qt(r);
    }
    t.isConnected && t.childElementCount > 0 && Ft(t);
  });
  return a.observe(t, { childList: !0 }), en.set(t, a), Pt.add(t), cn || (cn = !0, window.addEventListener("scroll", dn, { capture: !0, passive: !0 }), window.addEventListener("resize", dn, { passive: !0 })), t;
}
function fn(e) {
  if (!(!e.hostRoot || e.layer) && (e.layer = si(e.hostRoot), oi(e.layer, e.$el, e.hostRoot), Qa())) {
    const t = e.$el ? e.$el.parentElement : null;
    t && (e.anchorName = `--wippy-a-${++ti}`, e.anchorTrigger = t, t.style.setProperty("anchor-name", e.anchorName), e.layer.__wippyAnchorName = e.anchorName);
  }
}
function pn(e) {
  if (e.anchorTrigger && (e.anchorTrigger.style.removeProperty("anchor-name"), e.anchorTrigger = null), e.anchorName = null, e.layer) {
    for (const t of Array.from(e.layer.children))
      t instanceof HTMLElement && Qt(t);
    Pt.delete(e.layer), en.get(e.layer)?.disconnect(), Zn(e.layer), e.layer.remove(), e.layer = null;
  }
}
let vn = !1;
function li() {
  if (vn)
    return;
  const e = jn;
  !e.methods || typeof e.methods.bindOutsideClickListener != "function" || (e.methods.bindOutsideClickListener = function() {
    this.outsideClickListener || (this.outsideClickListener = (t) => {
      const n = t.composedPath(), a = this.container && !n.includes(this.container), o = !(this.target && n.includes(this.target));
      this.overlayVisible && a && o ? this.hide() : !this.popup && a && o && (this.focusedOptionIndex = -1);
    }, document.addEventListener("click", this.outsideClickListener, !0));
  }, vn = !0);
}
let bn = !1;
function ci() {
  if (bn)
    return;
  const e = za;
  !e.methods || typeof e.methods.bindOutsideClickListener != "function" || (e.methods.bindOutsideClickListener = function() {
    this.outsideClickListener || (this.outsideClickListener = (t) => {
      const n = t.composedPath(), a = this.container && !n.includes(this.container), o = this.visible ? !(this.target && n.includes(this.target)) : !0;
      a && o && this.hide();
    }, document.addEventListener("click", this.outsideClickListener, !0));
  }, bn = !0);
}
let mn = !1;
function ui() {
  if (mn)
    return;
  mn = !0;
  const e = Ea;
  e.computed = e.computed || {}, e.computed.inline = function() {
    return !!this.disabled || this.appendTo === "self";
  }, e.computed.resolvedTarget = function() {
    return this.appendTo == null || this.appendTo === "body" ? this.hostRoot ? this.layer : document.body : this.appendTo;
  }, e.data = function() {
    return { mounted: !1, hostRoot: null, layer: null, anchorName: null, anchorTrigger: null };
  }, e.mounted = function() {
    Gn() && (this.hostRoot = ai(this.$el), this.mounted = !0, this.hostRoot && (this.inline || fn(this), this.$watch("inline", (t) => {
      t ? pn(this) : fn(this);
    })));
  }, e.render = function() {
    return this.inline ? gt(this.$slots, "default", { key: 0 }) : this.mounted ? qt($t, { key: 1, to: this.resolvedTarget || document.body }, [
      gt(this.$slots, "default")
    ]) : U("", !0);
  }, e.unmounted = function() {
    pn(this);
  };
}
const ws = {
  install: (e) => {
    li(), ci(), ui(), e.use(Ta, { theme: "none" });
  }
};
var Dt = "data-wippy-visible";
function hn(e) {
  const t = e.getAttribute(Dt);
  return t === "true" ? !0 : t === "false" ? !1 : null;
}
var di = Object.defineProperty, Qn = (e) => {
  throw TypeError(e);
}, fi = (e, t, n) => t in e ? di(e, t, { enumerable: !0, configurable: !0, writable: !0, value: n }) : e[t] = n, Ce = (e, t, n) => fi(e, typeof t != "symbol" ? t + "" : t, n), ea = (e, t, n) => t.has(e) || Qn("Cannot " + n), pi = (e, t, n) => (ea(e, t, "read from private field"), n ? n.call(e) : t.get(e)), vi = (e, t, n) => t.has(e) ? Qn("Cannot add the same private member more than once") : t instanceof WeakSet ? t.add(e) : t.set(e, n), bi = (e, t, n, a) => (ea(e, t, "write to private field"), t.set(e, n), n), mi = [
  "themeConfigUrl",
  "primeVueCssUrl",
  "markdownCssUrl",
  "iframeCssUrl"
], hi = [
  ":where([data-wippy-theme-root]).w-theme-light",
  ":where([data-wippy-theme-root]).w-theme-dark"
].join(`,
`);
function gn(e) {
  const t = e.startsWith("--") ? e : `--${e}`;
  return /^--[-\w\u0080-\uFFFF]+$/.test(t) ? t : null;
}
function gi(...e) {
  const t = /* @__PURE__ */ new Set();
  for (const n of e)
    if (n)
      for (const [a, o] of Object.entries(n)) {
        if ((a === "@light" || a === "@dark") && o && typeof o == "object") {
          for (const [s, r] of Object.entries(o)) {
            const u = typeof r == "string" ? gn(s) : null;
            u && t.add(u);
          }
          continue;
        }
        const i = typeof o == "string" ? gn(a) : null;
        i && t.add(i);
      }
  return [...t].sort();
}
function yi(e) {
  if (e.length === 0)
    return "";
  const t = e.map((n) => `  ${n}: inherit;`).join(`
`);
  return `${hi} {
${t}
}`;
}
function ki(e, t) {
  const n = yi(t);
  n && ta(e, n, "@wippy-fe/css-variables-bridge");
}
function wi(e, t) {
  const a = (t ?? mi).map(async (o) => {
    const i = ja[o];
    if (!i)
      return console.warn(`[wippy-fe/webcomponent-core] hostCss key "${o}" is undefined — skipping. Remove it from hostCssKeys if the CSS was removed.`), null;
    try {
      return await Da(i);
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
function xi(e, t) {
  const n = document.createElement("style");
  n.textContent = t, e.appendChild(n);
}
function ta(e, t, n) {
  if (typeof CSSStyleSheet < "u" && "replaceSync" in CSSStyleSheet.prototype) {
    const o = new CSSStyleSheet();
    o.replaceSync(t), e.adoptedStyleSheets = [...e.adoptedStyleSheets, o];
    return;
  }
  const a = document.createElement("style");
  a.setAttribute("role", n), a.textContent = t, e.appendChild(a);
}
function _i(e, t) {
  ta(e, t, "@wippy-fe/custom-css");
}
function na(e) {
  return e.__wippyHost ?? null;
}
function Ci(e) {
  return e.replace(/-([a-z])/g, (t, n) => n.toUpperCase());
}
function Si(e, t, n) {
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
function Et(e, t) {
  const n = {}, a = [];
  for (const [o, i] of Object.entries(t.properties)) {
    const s = e.getAttribute(o), r = Ci(o);
    if (s === null) {
      i.default !== void 0 && (n[r] = i.default);
      continue;
    }
    const u = Si(o, s, i);
    u.error ? a.push(u.error) : n[r] = u.value;
  }
  return { props: n, errors: a };
}
var Pi = class {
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
}, Ct, Mi = class extends HTMLElement {
  constructor() {
    super(), Ce(this, "_internals"), Ce(this, "_contentObserver", null), Ce(this, "_initialized", !1), Ce(this, "_container", null), vi(this, Ct, null), Ce(this, "_attachment", 0), Ce(this, "_reactive", null), Ce(this, "_lastProps", null), Ce(this, "_lastErrors", []), Ce(this, "_lastContent", null), Ce(this, "_themeUnsub", null), Ce(this, "_hostVisible", null), this._internals = this.attachInternals(), this._hostVisible = hn(this);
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
    return [.../* @__PURE__ */ new Set([...t, ...n, Dt])];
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
    return na(this);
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
        const i = Et(this, e.propsSchema);
        e.validateProps && i.errors.push(...e.validateProps(i.props)), n = i.props, a = i.errors, this._lastProps = n, this._lastErrors = a;
      }
      const o = t ? this._lastContent ?? this._extractContent(e.contentTemplate) : null;
      t && this._lastContent === null && (this._lastContent = o), this._reactive = new Pi(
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
      const t = this.constructor.wippyConfig, n = this._initialized, a = pi(this, Ct) ?? bi(this, Ct, this.shadowRoot ?? this.attachShadow({ mode: t.shadowMode ?? "open" }));
      let o;
      if (this._container)
        o = this._container;
      else {
        if (this.onInit(a), e !== this._attachment)
          return;
        t.inlineCss && xi(a, t.inlineCss);
        try {
          const l = sn?.theming, k = gi(
            l?.global?.cssVariables,
            l?.children?.cssVariables
          );
          ki(a, k);
        } catch {
        }
        if (t.customCss !== !1)
          try {
            const l = sn?.theming, k = [l?.global?.customCSS, l?.children?.customCSS].filter(Boolean).join(`
`);
            k && _i(a, k);
          } catch {
          }
        (t.hostCssKeys === void 0 || t.hostCssKeys.length > 0) && wi(a, t.hostCssKeys), o = document.createElement("div"), o.setAttribute("data-wippy-theme-root", "");
        const f = t.containerClasses ?? [];
        f.length > 0 && o.classList.add(...f), a.appendChild(o), this._container = o, Fa(Na);
      }
      this._applyTheme(), this._themeUnsub || (this._themeUnsub = Nt("@theme", (f) => this._applyTheme(f)));
      const { props: i, errors: s } = Et(this, t.propsSchema);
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
  _applyTheme(e = Wa.getThemeMode?.()) {
    kt(e, this), this._container && kt(e, this._container);
  }
  disconnectedCallback() {
    const e = ++this._attachment;
    this._themeUnsub && (this._themeUnsub(), this._themeUnsub = null), kt("auto", this), this._container && kt("auto", this._container), this._contentObserver && (this._contentObserver.disconnect(), this._contentObserver = null), this.onUnmount(), e === this._attachment && (this.emitEvent("unload"), e === this._attachment && (this._internals.states.clear(), this._reactive?.dispose(), this._reactive = null, this._lastProps = null, this._lastErrors = [], this._lastContent = null, delete this.__wippyHost, delete this.__wippyHostBus));
  }
  attributeChangedCallback(e, t, n) {
    if (t === n)
      return;
    if (e === Dt) {
      const r = this._hostVisible, u = hn(this);
      if (u === r)
        return;
      this._hostVisible = u, this.isConnected && this._initialized && (this._reactive?.notifyHostVisibility(u, r), this.onHostVisibilityChanged(u, r));
      return;
    }
    const a = this.constructor.wippyConfig, { props: o, errors: i } = Et(this, a.propsSchema);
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
Ct = /* @__PURE__ */ new WeakMap();
function $i(e) {
  return e.__wippyHostBus ?? null;
}
function Ti(e) {
  return e.dataset.wippyPanelId ?? null;
}
var zi = Object.defineProperty, Ei = (e, t, n) => t in e ? zi(e, t, { enumerable: !0, configurable: !0, writable: !0, value: n }) : e[t] = n, Ye = (e, t, n) => Ei(e, typeof t != "symbol" ? t + "" : t, n);
function yn(e, t, n) {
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
var aa = /* @__PURE__ */ Symbol("wippy:emit"), ia = /* @__PURE__ */ Symbol("wippy:props"), Ii = /* @__PURE__ */ Symbol("wippy:props_error"), Ri = /* @__PURE__ */ Symbol("wippy:content"), Ai = /* @__PURE__ */ Symbol("wippy:panel-id"), Li = /* @__PURE__ */ Symbol("wippy:layout-bus"), Oi = /* @__PURE__ */ Symbol("wippy:host"), oa = /* @__PURE__ */ Symbol("wippy:host-visibility");
function Vi() {
  const e = Tt(ia);
  if (!e)
    throw new Error("useProps() must be called inside a WippyVueElement");
  return e;
}
function qi() {
  const e = Tt(aa);
  if (!e)
    throw new Error("useEvents() must be called inside a WippyVueElement");
  return e;
}
function Bi() {
  const e = Tt(oa);
  if (!e)
    throw new Error("useHostVisibility() must be called inside a WippyVueElement");
  return e;
}
function ra(e) {
  const t = Bi();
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
  return Dn(() => (n = !0, i())), Ia(() => {
    n = !1, o = !1;
  }), se(t, (s, r) => {
    if (n && r === !1 && s === !0)
      return i();
  }), t;
}
var xt = /* @__PURE__ */ new WeakMap();
function kn(e, t) {
  const n = xt.get(e);
  if (n)
    return n;
  const a = Promise.resolve().then(t);
  return xt.set(e, a), a.catch(() => {
    xt.get(e) === a && xt.delete(e);
  }), a;
}
var xs = class extends Mi {
  constructor() {
    super(...arguments), Ye(this, "_vueApp", null), Ye(this, "_mountingApp", !1), Ye(this, "_mountState", "idle"), Ye(this, "_feedback", null), Ye(this, "_propsRef", W({})), Ye(this, "_errorsRef", W([])), Ye(this, "_contentRef", W(null)), Ye(this, "_hostVisibilityRef", W(null)), Ye(this, "_bridgeAbort", null);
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
    e.mountLifecycle && !e.rootComponent && e.lazyConfig && await kn(this, e.lazyConfig);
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
    for (const k of a)
      if (this.emitEvent("invalid", { message: k }), !f())
        return;
    this.reactive.props.subscribe((k, $) => {
      this._propsRef.value = k, this._errorsRef.value = [...$];
      for (const _ of $)
        this.emitEvent("invalid", { message: _ });
    }, { signal: u.signal }), this.reactive.content && this.reactive.content.subscribe((k) => {
      this._contentRef.value = k;
    }, { signal: u.signal }), this.reactive.hostVisibility.subscribe((k) => {
      this._hostVisibilityRef.value = k;
    }, { signal: u.signal });
    const l = (k) => {
      if (!f())
        return;
      const $ = Ua(), _ = Ra(k.rootComponent);
      let O = !1, M = !1, y, p;
      this._mountingApp = !0;
      try {
        const E = Ka();
        if (k.piniaPlugins)
          for (const F of k.piniaPlugins)
            E.use(F);
        _.use(E);
        for (const F of k.plugins ?? [])
          _.use(F);
        if (_.provide(ia, this._propsRef), _.provide(Ii, this._errorsRef), _.provide(aa, this.emitEvent.bind(this)), _.provide(Ri, this._contentRef), _.provide(oa, this._hostVisibilityRef), _.provide(Ai, Ti(this)), _.provide(Li, $i(this)), _.provide(Oi, na(this)), k.providers?.(_, this), !f())
          return;
        if (p = _.config.errorHandler, r.mountLifecycle && (_.config.errorHandler = (F, de, X) => {
          M || (y = F), M = !0, p?.(F, de, X);
        }), _.mount(t), O = !0, M)
          throw y;
        f() && (this._vueApp = _);
      } finally {
        r.mountLifecycle && O && (_.config.errorHandler = p);
        try {
          O && (M || !f()) && _.unmount();
        } finally {
          Ja($), this._mountingApp = !1;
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
          } catch (k) {
            f() && (this._mountState = "failed", this.emitEvent("error", { message: k instanceof Error ? k.message : String(k), error: k }));
          }
        });
        return;
      }
      try {
        l(r);
      } catch (k) {
        if (f())
          throw this._mountState = "failed", k;
      }
    } else if (r.lazyConfig) {
      const k = t.ownerDocument, $ = r.lazyUi;
      $?.surface === "page" && (t.style.blockSize = "100%", t.style.minBlockSize = "0");
      let _ = !1, O, M;
      const y = () => {
        clearTimeout(O), clearTimeout(M), this._feedback?.remove(), this._feedback = null;
      };
      u.signal.addEventListener("abort", y, { once: !0 });
      const p = () => {
        if (!f() || _)
          return;
        const X = $ ? yn(k, $, !1) : k.createElement("wippy-loading");
        X.setAttribute("no-bg", ""), this._feedback = X, t.appendChild(X);
      }, E = (X) => {
        if (!f())
          return;
        _ = !0, y(), this._mountState = "failed";
        const ee = $?.failed ?? (X instanceof Error ? X.message : String(X)), te = $ ? yn(k, $, !0) : k.createElement("wippy-error");
        $ || (te.setAttribute("title", "Failed to load"), te.setAttribute("message", ee)), this._feedback = te, t.appendChild(te), this.emitEvent("error", $ ? { message: ee, error: X } : { message: ee });
      }, F = $?.delay ?? ($?.surface === "compact" ? 200 : 0);
      F > 0 ? O = setTimeout(p, F) : p(), $ && (M = setTimeout(() => E(new Error("The component did not load in time.")), $.timeout ?? 3e4)), (r.mountLifecycle ? kn(s, r.lazyConfig) : r.lazyConfig()).then((X) => {
        !f() || _ || (_ = !0, y(), l(X));
      }, (X) => {
        _ || E(X);
      }).catch(E);
    } else
      throw this._mountState = "failed", new Error("WippyVueElement vueConfig must provide rootComponent or lazyConfig");
  }
  onUnmount() {
    this._bridgeAbort?.abort(), this._bridgeAbort = null, this._mountState = "idle", this._feedback?.remove(), this._feedback = null;
    const e = this._vueApp;
    this._vueApp = null, e?.unmount();
  }
};
const Ni = { class: "kx-empty" }, Fi = { class: "kx-empty-ico" }, Wi = { class: "kx-empty-title" }, ji = {
  key: 0,
  class: "kx-empty-sub"
}, Ht = /* @__PURE__ */ Ne({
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
    return (t, n) => (b(), z("div", Ni, [
      Q("div", Fi, [
        J(c(qe), {
          icon: e.icon,
          "aria-hidden": "true"
        }, null, 8, ["icon"])
      ]),
      Q("div", Wi, he(e.title), 1),
      e.hint || t.$slots.hint ? (b(), z("p", ji, [
        gt(t.$slots, "hint", {}, () => [
          at(he(e.hint), 1)
        ])
      ])) : U("", !0),
      e.cta ? (b(), G(c(Oe), {
        key: 1,
        label: e.cta,
        onClick: n[0] || (n[0] = (a) => t.$emit("cta"))
      }, Hn({ _: 2 }, [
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
}), Di = ["data-variant"], Hi = { class: "kanban-visually-hidden" }, Ui = {
  key: 0,
  class: "kanban-skeleton-board",
  "aria-hidden": "true"
}, Ki = { class: "kanban-column-head" }, Ji = { class: "kanban-skeleton-cards" }, Yi = {
  key: 1,
  class: "kanban-skeleton-issue",
  "aria-hidden": "true"
}, Gi = {
  key: 2,
  class: "kanban-skeleton-rows",
  "aria-hidden": "true"
}, sa = /* @__PURE__ */ Ne({
  __name: "KanbanSkeleton",
  props: {
    variant: {},
    label: {},
    compact: { type: Boolean },
    rows: { default: 5 }
  },
  setup(e) {
    return (t, n) => (b(), z("div", {
      class: "kanban-skeleton",
      "data-variant": e.variant,
      role: "status"
    }, [
      Q("span", Hi, he(e.label), 1),
      e.variant === "board" ? (b(), z("div", Ui, [
        (b(), z($e, null, Fe(5, (a) => Q("div", {
          key: a,
          class: "kanban-skeleton-lane"
        }, [
          Q("div", Ki, [
            J(c(rt), {
              animation: "none",
              width: "34%",
              height: "12px"
            })
          ]),
          Q("div", Ji, [
            (b(), z($e, null, Fe(4, (o) => J(c(rt), {
              key: o,
              class: "kanban-skeleton-card",
              animation: "none",
              height: e.compact ? "60px" : "80px"
            }, null, 8, ["height"])), 64))
          ])
        ])), 64))
      ])) : e.variant === "issue" ? (b(), z("div", Yi, [
        J(c(rt), {
          animation: "none",
          width: "88%",
          height: "48px"
        }),
        (b(), z($e, null, Fe(6, (a) => J(c(rt), {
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
      ])) : (b(), z("div", Gi, [
        (b(!0), z($e, null, Fe(e.rows, (a) => (b(), G(c(rt), {
          key: a,
          animation: "none",
          height: "28px"
        }))), 128))
      ]))
    ], 8, Di));
  }
}), Xi = [{ field: "rank" }], mt = 20, la = 10, ca = 25;
function tn(...e) {
  const t = e.flatMap((n) => n ? "and" in n ? n.and : [n] : []);
  return t.length > 1 ? { and: t } : t[0];
}
function wn(e, t) {
  const { where: n, scopes: a, order: o } = e.view, i = tn(n, ...t.map((r) => r.where)), s = [...a ?? [], ...t.flatMap((r) => r.scope ? [r.scope] : [])];
  return {
    ...i ? { where: i } : {},
    ...s.length ? { scopes: s } : {},
    order: o ?? Xi
  };
}
function xn(e, t, n, a) {
  return JSON.stringify([e, t, n.view_id, n.view, a]);
}
function _n(e, t, n, a = mt) {
  return {
    ...e,
    where: tn(e.where, { field: "state", op: "eq", value: t.state }, t.lane),
    after: t.after,
    min_seq: n,
    limit: a
  };
}
function Ut(e, t) {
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
function ua(e) {
  return e === "board" ? "kanban_board" : "kanban_backlog";
}
function Zi(e, t, n) {
  if (!(t === "backlog" && n.view.group_by))
    return e.runView(n.view_id, { limit: t === "board" ? la : ca });
}
function vt(e) {
  if (e.reindexing) throw new Error("Work is indexing this view. Try again shortly.");
  if (e.incomplete || e.group_limited) throw new Error("Work could only read part of this view. Try narrowing the filters.");
  return e;
}
function da(e, t, n, a) {
  return e.boardRead(t, "get", { item: { id: n }, include: a });
}
function Kt(e) {
  return typeof e.values.title == "string" ? e.values.title : e.key;
}
function Cn(e, t, n) {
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
async function Qi(e, t, n, a) {
  const o = await da(e, t, n);
  if (!o.access.write || o.field_edit?.planning_sprint !== "editable") return { choices: [] };
  const i = vt(await e.boardRead(t, "query", {
    where: { and: [
      { field: "type", op: "eq", value: "sprint" },
      { field: "state", op: "in", value: ["planned", "active"] }
    ] },
    limit: 20,
    after: a
  })), s = (i.items ?? []).map((r) => ({
    id: r.id,
    label: typeof r.values.planning_name == "string" ? r.values.planning_name : r.key,
    operation: Cn(o, { planning_sprint: { board: t, item: r.id } }, ["planning_sprint"])
  }));
  return !a && o.item.values.planning_sprint != null && s.unshift({
    id: "",
    label: "Backlog",
    operation: Cn(o, { planning_sprint: null }, ["planning_sprint"])
  }), { choices: s, after: i.after };
}
const dt = "/api/v1/work", eo = "kickside.work.kanban:pack", to = "kickside.work.kanban:board_app", nn = "kickside.work.planning:plugin", fa = "kickside.work.search:plugin";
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
function _s(e, t, n, a) {
  const o = t.trim();
  return {
    title: e.trim(),
    pack: eo,
    version: n,
    starter: !1,
    idempotency_key: a,
    ...o ? { declaration: { key_prefix: o } } : {}
  };
}
function no(e) {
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
      const o = `ui_app=${encodeURIComponent(to)}&include_counts=false&limit=50`, i = a === void 0 ? "" : "&after=" + encodeURIComponent(a);
      return t("get", `${dt}/boards?${o}${i}`);
    },
    packs: () => t("get", `${dt}/packs`),
    createBoard: (a) => t("post", `${dt}/boards`, a),
    schema: (a) => n(a, "get_schema", { include_extensions: !0 }),
    boardRead: n,
    runView: (a, o) => t("post", `${dt}/views/${encodeURIComponent(a)}/run`, o)
  };
}
const Sn = {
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
    message: (n && Object.hasOwn(Sn, n) ? Sn[n] : void 0) || e instanceof Error && e.message || "Could not complete this action. Try again.",
    code: n
  };
}
function It(e) {
  return Array.isArray(e) ? e : [];
}
function ao(e) {
  const n = (e?.view.where && "and" in e.view.where ? e.view.where.and : [e?.view.where]).find((a) => a && "field" in a && a.field === "type");
  if (n && "value" in n) {
    if (n.op === "in" && Array.isArray(n.value)) return new Set(n.value);
    if (n.op === "eq") return /* @__PURE__ */ new Set([n.value]);
  }
}
function Pn(e, t) {
  const n = ao(t), a = It(e.compiled.item_types).filter((l) => n ? n.has(l.id) : !["sprint", "milestone"].includes(l.id)), o = new Set(a.map((l) => l.process)), i = It(e.compiled.processes), s = /* @__PURE__ */ new Set(), r = i.filter((l) => o.has(l.id)).flatMap((l) => l.states).filter((l) => !s.has(l.id) && !!s.add(l.id)), u = It(e.compiled.fields), f = u.find((l) => l.code === "priority");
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
function io(e) {
  return ["key", "number"].includes(e.index) && e.access?.read === void 0;
}
function pa(e) {
  return e?.id === "blocked" ? "danger" : e?.category === "completed" || e?.category === "done" || e?.id === "done" ? "success" : e?.category === "started" ? "info" : "secondary";
}
function Jt(e) {
  if (!e || typeof e != "object" || Array.isArray(e)) return;
  const { kind: t, id: n } = e;
  if ((t === "user" || t === "group") && typeof n == "string") return { kind: t, id: n };
}
const Rt = /* @__PURE__ */ new Map();
function oo(e) {
  let t = Rt.get(e);
  return t || (t = Jn(e).catch((n) => {
    throw Rt.delete(e), n;
  }), Rt.set(e, t)), t;
}
const Mt = /* @__PURE__ */ Ne({
  __name: "ExtensionElement",
  props: {
    placement: {},
    input: {}
  },
  emits: ["filter"],
  setup(e, { emit: t }) {
    const n = e, a = t, o = W(), i = W(!1), s = Y(() => Object.fromEntries(Object.entries(n.input).map(([r, u]) => [
      "^" + r,
      u != null && typeof u == "object" ? JSON.stringify(u) : u
    ])));
    return se(() => n.placement.tag, async (r, u, f) => {
      let l = !0;
      if (f(() => {
        l = !1;
      }), o.value = void 0, i.value = !1, !!r)
        try {
          await oo(r), l && (o.value = r);
        } catch {
          l && (i.value = !0);
        }
    }, { immediate: !0 }), Aa(() => (i.value = !0, !1)), (r, u) => o.value && !i.value ? (b(), G(Un(o.value), Kn({ key: 0 }, s.value, {
      onWorkFilter: u[0] || (u[0] = (f) => a("filter", f.detail))
    }), null, 16)) : U("", !0);
  }
}), ro = /^[a-z][a-z0-9._]*-[a-z0-9._-]*$/, va = /^[a-zA-Z0-9_.-]+(?::[a-zA-Z0-9_.-]+)*$/, so = ["card_badge", "drawer_panel", "board_panel", "filter"], lo = ["read", "write", "delete", "admin"], co = /* @__PURE__ */ new Set(["eq", "neq", "in", "nin", "lt", "lte", "gt", "gte", "has", "is_null", "starts_with", "contains"]);
function tt(e) {
  return !!e && typeof e == "object" && !Array.isArray(e);
}
function Ge(e) {
  return typeof e == "string" && e.length <= 255 && !!e.trim() && !e.includes("\0");
}
function uo(e) {
  return !tt(e) || !Ge(e.id) || !va.test(e.id) || !Ge(e.title) || !Ge(e.plugin) || !Ge(e.slot) || !so.includes(e.slot) || !Ge(e.access) || !lo.includes(e.access) || !Number.isSafeInteger(e.order) || !Ge(e.target) || (e.slot !== "filter" || e.tag !== void 0) && (!Ge(e.tag) || !ro.test(e.tag)) ? !1 : e.slot === "filter" ? /^(field|scope|operand):[\w.:-]+$/.test(e.target) : e.slot === "board_panel" ? /^board:[a-z][a-z0-9_-]*$/.test(e.target) : /^item(?::[\w.-]+)?$/.test(e.target);
}
function an(e, t) {
  if (!t.read || !Array.isArray(e)) return [];
  const n = e.filter(uo).sort((i, s) => i.order - s.order || (i.id < s.id ? -1 : i.id === s.id ? 0 : 1)), a = /* @__PURE__ */ new Map(), o = /* @__PURE__ */ new Set();
  return n.filter((i) => {
    const s = i.slot === "board_panel" ? i.target : i.id, r = a.get(i.slot) ?? 0;
    return !t[i.access] || o.has(s) || r >= 16 ? !1 : (o.add(s), a.set(i.slot, r + 1), !0);
  });
}
function ba(e, t) {
  const n = e.filter((a) => a.slot === "card_badge" && ma(a, t));
  return { visible: n.slice(0, 2), overflow: n.slice(2) };
}
function ma(e, t) {
  return e.target === "item" || e.target === "item:" + t;
}
function fo(e, t) {
  return {
    panels: e.filter((n) => n.slot === "drawer_panel" && ma(n, t)),
    badges: ba(e, t).overflow
  };
}
function ha(e) {
  return { id: e.id, key: e.key, type: e.type, state: e.state, title: Kt(e) };
}
function ht(e, t = 0) {
  return e === null || typeof e == "boolean" || typeof e == "string" ? !0 : typeof e == "number" ? Number.isFinite(e) : t >= 3 ? !1 : Array.isArray(e) ? e.length <= 100 && e.every((n) => ht(n, t + 1)) : tt(e) && Object.entries(e).length <= 16 && Object.entries(e).every(([n, a]) => /^[a-zA-Z][\w]*$/.test(n) && ht(a, t + 1));
}
function po(e, t) {
  if (e.slot !== "filter" || !tt(t)) return;
  const n = e.target.indexOf(":"), a = e.target.slice(0, n), o = e.target.slice(n + 1);
  if (a === "scope")
    return t.id !== o || !tt(t.where) || !ht(t.where) || Object.keys(t).length !== 2 || !Object.values(t.where).every(tt) ? void 0 : { scope: { id: o, where: t.where } };
  if (!(Object.keys(t).length !== 3 || !Ge(t.field) || !va.test(t.field) || !Ge(t.op) || !co.has(t.op))) {
    if (a === "field" && t.field === o && ht(t.value))
      return { where: { field: o, op: t.op, value: t.value } };
    if (a === "operand" && tt(t.value) && Object.keys(t.value).length === 1) {
      const i = t.value.$operand;
      return !tt(i) || i.id !== o || !ht(i) ? void 0 : { where: { field: t.field, op: t.op, value: { $operand: i } } };
    }
  }
}
const ga = {
  epic: "tabler:bolt",
  story: "tabler:bookmark",
  task: "tabler:square-check",
  bug: "tabler:bug",
  sub_task: "tabler:subtask"
}, Yt = {
  highest: "tabler:chevrons-up",
  high: "tabler:chevron-up",
  medium: "tabler:equal",
  low: "tabler:chevron-down",
  lowest: "tabler:chevrons-down"
};
function vo(e) {
  return ga[e] ?? "tabler:point";
}
const Mn = ["blue", "violet", "amber", "success", "info"];
function $n(e) {
  let t = 0;
  for (const n of e) t = Math.imul(t, 31) + n.charCodeAt(0) | 0;
  return Mn[Math.abs(t) % Mn.length];
}
function bo(e) {
  return e?.trim().split(/\s+/).slice(0, 2).map((t) => Array.from(t)[0]).join("").toUpperCase();
}
const mo = [
  .../* @__PURE__ */ new Set([
    ...Object.values(ga),
    ...Object.values(Yt),
    "tabler:point",
    "tabler:flag",
    "tabler:user",
    "tabler:grip-vertical"
  ])
];
function ya(e) {
  return "kanban-glyph-" + e.replace(/[^a-z0-9]+/gi, "-");
}
const it = ({ name: e }) => qt(
  "svg",
  { class: "kanban-glyph", viewBox: "0 0 24 24", "aria-hidden": "true", focusable: "false" },
  [qt("use", { href: "#" + ya(e) })]
);
it.props = ["name"];
const ho = {
  key: 0,
  class: "kanban-person"
}, go = ["title", "aria-label"], yo = /* @__PURE__ */ Ne({
  __name: "IssueAssignee",
  props: {
    id: {},
    name: {},
    text: { type: Boolean }
  },
  setup(e) {
    const t = e, n = Y(() => t.name || "Assigned"), a = Y(() => bo(t.name));
    return (o, i) => e.text ? (b(), z("span", ho, [
      Q("span", {
        class: Qe(["kanban-assignee", "kanban-tone-" + c($n)(e.id)]),
        "aria-hidden": "true"
      }, [
        a.value ? (b(), z($e, { key: 0 }, [
          at(he(a.value), 1)
        ], 64)) : (b(), G(c(it), {
          key: 1,
          name: "tabler:user"
        }))
      ], 2),
      Q("span", null, he(n.value), 1)
    ])) : (b(), z("span", {
      key: 1,
      class: Qe(["kanban-assignee", "kanban-tone-" + c($n)(e.id)]),
      title: n.value,
      role: "img",
      "aria-label": n.value
    }, [
      a.value ? (b(), z($e, { key: 0 }, [
        at(he(a.value), 1)
      ], 64)) : (b(), G(c(it), {
        key: 1,
        name: "tabler:user"
      }))
    ], 10, go));
  }
}), ko = {
  key: 0,
  class: "kanban-priority-label"
}, wo = ["data-priority"], xo = ["data-priority", "aria-label", "title"], _o = /* @__PURE__ */ Ne({
  __name: "IssuePriority",
  props: {
    priority: {},
    label: {},
    text: { type: Boolean }
  },
  setup(e) {
    return (t, n) => e.text ? (b(), z("span", ko, [
      Q("span", {
        class: "kanban-card-priority",
        "data-priority": e.priority,
        "aria-hidden": "true"
      }, [
        J(c(it), {
          name: c(Yt)[e.priority] ?? "tabler:flag"
        }, null, 8, ["name"])
      ], 8, wo),
      at(" " + he(e.label ?? e.priority), 1)
    ])) : (b(), z("span", {
      key: 1,
      class: "kanban-card-priority",
      role: "img",
      "data-priority": e.priority,
      "aria-label": "Priority: " + (e.label ?? e.priority),
      title: "Priority: " + (e.label ?? e.priority)
    }, [
      J(c(it), {
        name: c(Yt)[e.priority] ?? "tabler:flag"
      }, null, 8, ["name"])
    ], 8, xo));
  }
}), Co = ["data-type", "aria-label", "title"], So = /* @__PURE__ */ Ne({
  __name: "IssueType",
  props: {
    type: {},
    label: {}
  },
  setup(e) {
    return (t, n) => (b(), z("span", {
      class: "kanban-card-type",
      role: "img",
      "data-type": e.type,
      "aria-label": e.label ?? e.type,
      title: e.label ?? e.type
    }, [
      J(c(it), {
        name: c(vo)(e.type)
      }, null, 8, ["name"])
    ], 8, Co));
  }
}), Po = ["data-key", "data-card-id", "data-compact", "aria-busy"], Mo = ["tabindex", "aria-label", "title"], $o = { dir: "auto" }, To = { class: "kanban-card-meta" }, zo = { class: "kanban-card-key" }, Eo = {
  key: 1,
  class: "kanban-card-badges"
}, Io = ["title"], Ro = ["title"], Ao = { key: 0 }, Lo = ["title", "aria-label"], Oo = ["tabindex", "aria-label", "aria-describedby", "disabled"], Tn = /* @__PURE__ */ Ne({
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
    const n = e, a = t, o = Y(() => Kt(n.item)), i = Y(() => ba(n.placements, n.item.type).visible), s = Y(() => typeof n.item.values.priority == "string" ? n.item.values.priority : void 0), r = Y(() => Jt(n.item.values.assignee)), u = Y(() => {
      const f = n.item.values.labels;
      return Array.isArray(f) ? f.filter((l) => typeof l == "string") : [];
    });
    return (f, l) => (b(), z("article", {
      class: "kanban-card kx-card",
      "data-key": e.item.key,
      "data-card-id": e.item.id,
      "data-compact": e.compact || void 0,
      "aria-busy": e.pending || void 0,
      onPointerenter: l[6] || (l[6] = (k) => a("prefetch")),
      onPointerleave: l[7] || (l[7] = (k) => a("cancelPrefetch"))
    }, [
      Q("button", {
        type: "button",
        class: "kanban-card-title kx-focus-outline",
        tabindex: e.tabIndex,
        "aria-label": e.item.key + " " + o.value,
        title: o.value,
        onFocus: l[0] || (l[0] = (k) => {
          a("focus"), a("prefetch");
        }),
        onBlur: l[1] || (l[1] = (k) => a("cancelPrefetch")),
        onClick: l[2] || (l[2] = (k) => a("open"))
      }, [
        Q("span", $o, he(o.value), 1)
      ], 40, Mo),
      Q("div", To, [
        J(So, {
          type: e.item.type,
          label: e.context.typeLabels[e.item.type]
        }, null, 8, ["type", "label"]),
        Q("span", zo, he(e.item.key), 1),
        s.value ? (b(), G(_o, {
          key: 0,
          priority: s.value,
          label: e.context.priorityLabels[s.value]
        }, null, 8, ["priority", "label"])) : U("", !0),
        i.value.length || u.value.length || e.parent ? (b(), z("div", Eo, [
          e.parent ? (b(), z("span", {
            key: 0,
            class: "kanban-card-chip kx-tag-sm kx-tone-violet",
            "data-parent": "",
            title: "Parent: " + e.parent.key + " " + c(Kt)(e.parent)
          }, [
            Q("span", null, he(e.parent.key), 1)
          ], 8, Io)) : u.value.length ? (b(), z("span", {
            key: 1,
            class: "kanban-card-chip kx-tag-sm kx-tone-neutral",
            title: "Labels: " + u.value.join(", ")
          }, [
            Q("span", null, he(u.value[0]), 1),
            u.value.length > 1 ? (b(), z("b", Ao, "+" + he(u.value.length - 1), 1)) : U("", !0)
          ], 8, Ro)) : U("", !0),
          (b(!0), z($e, null, Fe(i.value, (k) => (b(), G(Mt, {
            key: k.id,
            placement: k,
            input: { item: c(ha)(e.item) }
          }, null, 8, ["placement", "input"]))), 128))
        ])) : U("", !0),
        typeof e.item.values.story_points == "number" ? (b(), z("span", {
          key: 2,
          class: "kanban-points",
          title: e.item.values.story_points + " story points",
          "aria-label": e.item.values.story_points + " story points"
        }, he(e.item.values.story_points), 9, Lo)) : U("", !0),
        r.value ? (b(), G(yo, {
          key: 3,
          id: r.value.id,
          name: e.person
        }, null, 8, ["id", "name"])) : U("", !0)
      ]),
      e.writable ? (b(), z("button", {
        key: 0,
        type: "button",
        class: "kx-iconbtn kx-focus-outline kanban-card-menu",
        tabindex: e.tabIndex,
        "aria-label": "Move " + e.item.key,
        "aria-describedby": e.moveHelp,
        "aria-haspopup": "menu",
        disabled: e.pending,
        title: "Drag to move, or click for move options",
        onPointerdown: l[3] || (l[3] = (k) => a("pointer", k)),
        onKeydown: l[4] || (l[4] = (k) => a("pickup", k)),
        onClick: l[5] || (l[5] = (k) => a("menu", k))
      }, [
        J(c(it), { name: "tabler:grip-vertical" })
      ], 40, Oo)) : U("", !0)
    ], 40, Po));
  }
}), ka = 8, Vo = 18;
function wa(e, t, n, a, o, i) {
  const s = Math.max(0, Math.floor(e / n) - 1), r = Math.min(a, s + o, Math.ceil((e + t) / n) + 1);
  return Array.from({ length: Math.max(0, r - s) }, (f, l) => l + s);
}
function qo(e, t, n, a, o) {
  return wa(e, t, n, a, ka);
}
function Bo(e, t, n, a, o) {
  return wa(e, t, n, a, Vo);
}
function No(e, t, n, a, o, i = "after") {
  if (e === o) return;
  const s = a.filter((k) => k !== e), r = o === void 0 ? -1 : s.indexOf(o);
  if (o !== void 0 && r < 0) return;
  const u = r < 0 ? s.length : r + (i === "after" ? 1 : 0), f = s[u], l = s[u - 1];
  if (!(t === n && (a.indexOf(e) === u || !f && !l)))
    return { item: e, source: t, target: n, ...l ? { after: l } : {}, ...f ? { before: f } : {} };
}
const Xe = (e, t, n) => Math.max(t, Math.min(n, e)), ft = ({ x: e, y: t }) => "translate3d(" + e + "px," + t + "px,0)", At = (e) => ({ x: e.clientX, y: e.clientY });
function zn(e, t, n) {
  const a = Math.min(48, (n - t) / 3);
  return e < t + a ? -Math.round(18 * Xe((t + a - e) / a, 0, 1)) : e > n - a ? Math.round(18 * Xe((e - n + a) / a, 0, 1)) : 0;
}
function Fo(e) {
  const t = ve(), n = W(), a = ve(), o = ve(), i = W(!1), s = W(""), r = W(!1);
  let u, f = 0, l, k, $, _, O = !1;
  const M = (d) => e.columns().find((h) => h.id === d), y = (d) => e.columns().findIndex((h) => h.id === d), p = (d) => e.columnElement(y(d))?.querySelector(".kanban-column-body");
  function E(d) {
    $ = d, n.value ? n.value.style.transform = ft(d) : o.value && (o.value = { ...o.value, transform: ft(d) });
  }
  function F(d) {
    $ = { x: d.left, y: d.top }, o.value = { width: d.width + "px", height: d.height + "px", transform: ft($) };
  }
  function de(d) {
    const h = t.value;
    !h || h.target.column === d.column && h.target.row === d.row || (t.value = { ...h, target: d }, h.target.column !== d.column && e.hold([.../* @__PURE__ */ new Set([h.source.column, d.column])]), s.value = M(d.column)?.title + ", position " + (d.row + 1) + ".");
  }
  function X(d, h, x, H) {
    t.value = { item: d, source: h, target: h, keyboard: H }, a.value = d, F(x), e.hold([h.column]), s.value = "Picked up " + d.key + ". " + M(h.column)?.title + ", position " + (h.row + 1) + ".", H && e.viewport.value?.focus({ preventScroll: !0 });
  }
  function ee(d, h, x) {
    if (d.button !== 0 || !d.isPrimary || u || t.value || r.value || !e.canMove(x.id)) return;
    const H = d.currentTarget.closest("[data-card-id]");
    if (!H) return;
    const L = At(d);
    u = {
      id: d.pointerId,
      source: h,
      item: x,
      rect: H.getBoundingClientRect(),
      start: L,
      point: L,
      overBoard: !0,
      rtl: getComputedStyle(H).direction === "rtl"
    };
  }
  function te(d) {
    const h = u;
    if (!(!h || d.pointerId !== h.id)) {
      if (h.point = At(d), !t.value) {
        if (Math.hypot(h.point.x - h.start.x, h.point.y - h.start.y) < 5) return;
        e.viewport.value?.setPointerCapture(h.id), X(h.item, h.source, h.rect, !1);
      }
      f || (f = requestAnimationFrame(Se));
    }
  }
  function Te(d, h) {
    const x = e.viewport.value;
    if (!x) return;
    const { x: H, y: L } = d.point, D = x.getBoundingClientRect();
    if (d.overBoard = H >= D.left && H <= D.right && L >= D.top && L <= D.bottom, !d.overBoard) return;
    const me = x.scrollLeft, ae = d.rtl ? D.right - H - me : H - D.left + me, ye = Xe(Math.floor(ae / e.columnStride()), 0, e.columns().length - 1), ie = e.columns()[ye], we = e.columnElement(ye)?.querySelector(".kanban-column-body");
    if (!ie || !we) return;
    const xe = we.getBoundingClientRect(), Ae = we.scrollTop, _e = e.rowStride(), Be = ie.items.length - +(ie.id === h.source.column);
    let w = L - xe.top - e.rowGap() + Ae;
    const P = h.target.column === ie.id ? h.target.row : void 0;
    P !== void 0 && w >= P * _e && (w = Math.max(P * _e, w - _e)), de({ column: ie.id, row: Xe(Math.floor(w / _e + 0.5), 0, Be) });
    const A = zn(H, D.left, D.right), K = zn(L, xe.top, D.bottom), fe = A ? x.scrollWidth - x.clientWidth : 0, Me = A ? Xe(me + A, d.rtl ? -fe : 0, d.rtl ? 0 : fe) : me, De = K ? Xe(Ae + K, 0, we.scrollHeight - we.clientHeight) : Ae;
    return { viewport: x, scroll: we, oldX: me, oldY: Ae, nextX: Me, nextY: De };
  }
  function Se() {
    f = 0;
    const d = u, h = t.value;
    if (!d || !h) return;
    const x = Te(d, h);
    if (Re(d), !x) return;
    const { oldX: H, oldY: L, nextX: D, nextY: me } = x;
    H !== D && (x.viewport.scrollLeft = D), L !== me && (x.scroll.scrollTop = me), (H !== D || L !== me) && (f = requestAnimationFrame(Se));
  }
  function Re(d) {
    E({
      x: d.rect.left + d.point.x - d.start.x,
      y: d.rect.top + d.point.y - d.start.y
    });
  }
  function Le() {
    u && e.viewport.value?.hasPointerCapture(u.id) && e.viewport.value.releasePointerCapture(u.id), u = void 0, cancelAnimationFrame(f), f = 0;
  }
  function ke(d) {
    const h = u;
    if (!h || d.pointerId !== h.id) return;
    const x = t.value;
    x && d.type === "pointerup" && (h.point = At(d), Te(h, x), Re(h)), Le(), x && (d.type === "pointerup" && h.overBoard ? be() : ce());
  }
  function Pe(d) {
    const h = p(d.column);
    if (!h) return;
    const x = h.querySelector(".kanban-row-track")?.getBoundingClientRect();
    if (!x) return;
    const H = x.top + d.row * e.rowStride(), L = h.getBoundingClientRect(), D = e.viewport.value?.getBoundingClientRect();
    if (!(!D || H + e.rowStride() < L.top || H > L.bottom || x.right < D.left || x.left > D.right))
      return { x: x.left, y: H };
  }
  async function ze(d) {
    const h = n.value;
    if (!h || l?.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const x = d ? { transform: ft(d) } : { opacity: 0 };
    k?.cancel(), k = h.animate([{ transform: ft($) }, x], {
      duration: 150,
      easing: "cubic-bezier(.2,.75,.25,1)",
      fill: "forwards"
    }), await k.finished.catch(() => {
    }), d && E(d), k?.cancel();
  }
  function le(d, h, x) {
    const L = x.items.filter((D) => D.id !== d.item.id)[d.target.row];
    return No(
      d.item.id,
      h.state,
      x.state,
      x.items.map((D) => D.id),
      L?.id,
      L ? "before" : "after"
    );
  }
  function q() {
    o.value = void 0, a.value = void 0, i.value = !1;
  }
  async function ce(d = !0) {
    const h = t.value;
    if (!h || r.value) return;
    Le(), r.value = !0, t.value = void 0, e.hold([]), await Je(), await ze(Pe(h.source)), q(), s.value = "Move cancelled.", r.value = !1;
    const x = M(h.source.column);
    d && h.keyboard && x && await e.focus(h.item.id, x.state);
  }
  function N() {
    const d = t.value;
    if (!_ || !d) return;
    const h = M(d.source.column), x = M(d.target.column);
    (!h || !x || (_.sequence === void 0 ? h !== _.source && x !== _.target : (h.asOf ?? -1) >= _.sequence && (x.asOf ?? -1) >= _.sequence)) && (t.value = void 0, _ = void 0, r.value = !1);
  }
  se(e.columns, N);
  async function be() {
    const d = t.value;
    if (!d || r.value) return;
    const h = M(d.source.column), x = M(d.target.column), H = h && x && le(d, h, x);
    if (!h || !x || !H || !e.canMove(d.item.id)) {
      await ce();
      return;
    }
    r.value = !0;
    const L = Pe(d.target);
    t.value = { ...d, placed: !0 }, e.hold([]);
    const D = e.move(H);
    await Je(), await ze(L), i.value = !0;
    const me = await D;
    if (!O) {
      if (me.status === "applied") {
        q(), s.value = "Moved " + d.item.key + " to " + x.title + ".", _ = { sequence: me.sequence, source: h, target: x }, N(), d.keyboard && await e.focus(d.item.id, x.state);
        return;
      }
      i.value = !1, t.value = void 0, await Je(), await ze(Pe(d.source)), q(), s.value = me.status === "fields" ? "Complete the required fields to move " + d.item.key + "." : "Move refused. " + d.item.key + " returned to " + h.title + ".", r.value = !1, d.keyboard && me.status !== "fields" && await e.focus(d.item.id, h.state);
    }
  }
  function I(d, h, x) {
    if (d.key !== " " || t.value || r.value || !e.canMove(x.id)) return;
    const H = d.currentTarget.closest("[data-card-id]");
    H && (d.preventDefault(), d.stopPropagation(), X(x, h, H.getBoundingClientRect(), !0));
  }
  async function j(d) {
    const h = t.value;
    if (!h?.keyboard || h.placed || r.value) return;
    const { key: x } = d;
    if (x === "Tab") {
      ce(!1);
      return;
    }
    if (![" ", "Enter", "ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"].includes(x)) return;
    if (d.preventDefault(), x === " " || x === "Enter") {
      await be();
      return;
    }
    const H = x === "ArrowLeft" || x === "ArrowRight", L = x === "ArrowLeft" || x === "ArrowUp" ? -1 : 1, D = e.viewport.value && getComputedStyle(e.viewport.value).direction === "rtl", me = y(h.target.column), ae = e.columns()[Xe(me + (H ? L * (D ? -1 : 1) : 0), 0, e.columns().length - 1)];
    if (!ae) return;
    const ye = Xe(h.target.row + (H ? 0 : L), 0, ae.items.length - +(ae.id === h.source.column));
    de({ column: ae.id, row: ye }), await e.reveal(ae.id, ye);
    const ie = Pe({ column: ae.id, row: ye });
    ie && t.value?.target.column === ae.id && t.value.target.row === ye && E(ie);
  }
  function Z(d) {
    d.key !== "Escape" || !t.value || r.value || (d.preventDefault(), d.stopPropagation(), ce());
  }
  function ge() {
    t.value && !r.value ? ce(!1) : u && Le();
  }
  return se([e.viewport, e.active], ([d, h], x, H) => {
    const L = d?.ownerDocument.defaultView;
    !h || !L || (l = L, L.addEventListener("pointermove", te, { passive: !0 }), L.addEventListener("pointerup", ke), L.addEventListener("pointercancel", ke), L.addEventListener("keydown", Z, !0), L.addEventListener("blur", ge), H(() => {
      L.removeEventListener("pointermove", te), L.removeEventListener("pointerup", ke), L.removeEventListener("pointercancel", ke), L.removeEventListener("keydown", Z, !0), L.removeEventListener("blur", ge), Le(), t.value && !r.value && ce(!1);
    }));
  }, { flush: "post" }), ot(() => {
    O = !0, Le(), k?.cancel(), e.hold([]);
  }), { pick: t, moving: r, lift: n, liftItem: a, liftBox: o, landing: i, announcement: s, begin: ee, pickup: I, keyboard: j, finish: be, start: X, setTarget: de };
}
const Wo = {
  key: 0,
  class: "kanban-window-tools"
}, jo = {
  key: 1,
  class: "kanban-status-nav",
  "aria-label": "Jump to status"
}, Do = ["data-moving", "data-compact"], Ho = { class: "kanban-column-head" }, Uo = ["data-status-tone"], Ko = ["title"], Jo = ["aria-label"], Yo = ["onScrollPassive"], Go = ["onKeydown"], Xo = {
  key: 1,
  class: "kanban-drop-slot",
  "aria-hidden": "true"
}, Zo = {
  key: 0,
  class: "kanban-column-footer"
}, Qo = {
  key: 0,
  role: "alert"
}, er = {
  key: 1,
  class: "kanban-column-empty"
}, tr = ["id"], nr = {
  class: "kanban-visually-hidden",
  role: "status"
}, En = 2, ar = /* @__PURE__ */ Ne({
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
    const a = e, o = n, i = W(), s = W(), r = ve([]), u = W(0), f = W(0), l = W(0), k = W(), $ = ve(/* @__PURE__ */ new Map()), _ = Zt(), O = W(0), M = W(0), y = Y(() => (a.compact ? 60 : 80) + M.value), p = Y(() => u.value <= 520), E = W(0);
    se(u, (v) => {
      (!a.frozen || !E.value) && (E.value = v);
    }, { immediate: !0 });
    const F = Y(() => Math.max(
      (p.value ? 260 : 216) + O.value,
      (E.value + O.value) / Math.min(5, a.columns.length || 1)
    )), de = Y(() => Math.max(u.value, F.value * a.columns.length - O.value)), X = Y(() => {
      const v = a.openIssueState;
      if (!v) return -1;
      const g = typeof v == "string" ? [v] : Object.values(v);
      return a.columns.findIndex((m) => g.includes(m.state));
    });
    se([X, u, F], ([v]) => {
      v >= 0 && u.value && K(v);
    }, { flush: "post" });
    const ee = Fo({
      viewport: i,
      active: () => a.active,
      columns: () => a.columns,
      columnElement: A,
      columnStride: () => F.value,
      rowStride: () => y.value,
      rowGap: () => M.value,
      canMove: ie,
      hold: (v) => o("hold", v),
      move: (v) => a.move(v),
      reveal: fe,
      focus: (v, g) => Me(v, g, !0)
    }), { pick: te, moving: Te, lift: Se, liftItem: Re, liftBox: Le, landing: ke, announcement: Pe } = ee, ze = Y((v) => {
      if (!u.value || !f.value) return [];
      const g = qo(l.value, u.value, F.value, a.columns.length), m = te.value ? [te.value.source.column, te.value.target.column].map((T) => a.columns.findIndex((V) => V.id === T)) : [];
      for (const T of new Set(m))
        if (!(T < 0 || g.includes(T))) {
          if (g.length === ka) {
            const V = g.find((B) => B * F.value < l.value - F.value && !m.includes(B)) ?? [...g].reverse().find((B) => !m.includes(B));
            V !== void 0 && g.splice(g.indexOf(V), 1);
          }
          g.push(T);
        }
      return m.length && g.sort((T, V) => T - V), v?.length === g.length && g.every((T, V) => T === v[V]) ? v : g;
    }), le = ve([]);
    let q = 0;
    function ce() {
      q = 0;
      const v = ze.value, g = le.value.filter((B) => v.includes(B)), m = v.filter((B) => !g.includes(B)), T = (B) => B * F.value < l.value + u.value && (B + 1) * F.value > l.value, V = [...m.filter(T), ...m.filter((B) => !T(B))].slice(0, En);
      le.value = [...g, ...V].sort((B, ue) => B - ue), m.length > V.length && (q = requestAnimationFrame(ce));
    }
    se(ze, (v) => {
      cancelAnimationFrame(q), q = 0, v.filter((m) => !le.value.includes(m)).length <= En || !le.value.length || te.value ? le.value = v : ce();
    }, { immediate: !0 });
    const N = Y(() => l.value === 0 ? a.columns[0]?.id : l.value >= de.value - u.value - 1 ? a.columns.at(-1)?.id : a.columns[Math.round(l.value / F.value)]?.id), be = Y(() => a.columns.map((v) => ({ id: v.id, title: v.title + " (" + v.count + ")" }))), I = Y(() => new Map(a.columns.flatMap((v) => v.items.map((g) => [g.id, g]))));
    function j(v) {
      return v.parent ? I.value.get(v.parent) : void 0;
    }
    const Z = Y(() => Object.fromEntries(a.context.statuses.map((v) => [v.id, pa(v)]))), ge = Y(() => le.value.find((v) => a.columns[v].items.length > 0));
    let d, h = 0, x = 0, H;
    const L = /* @__PURE__ */ new Map();
    se(() => le.value.map((v) => a.columns[v].id).join("\0"), () => {
      o("visible", le.value.map((v) => a.columns[v].id));
    }, { immediate: !0 }), se(() => a.columns, async (v, g) => {
      const m = new Map($.value), T = y.value;
      for (const V of le.value) {
        const B = v[V], ue = g.find((ne) => ne.id === B.id), oe = A(V)?.querySelector(".kanban-column-body");
        if (!ue || !oe || ue === B || !oe.scrollTop || te.value?.source.column === B.id || te.value?.target.column === B.id) continue;
        const C = Math.floor(oe.scrollTop / T), S = ue.items[C], R = S && B.items.findIndex((ne) => ne.id === S.id);
        R !== void 0 && R >= 0 && C !== R && m.set(B.id, oe.scrollTop + (R - C) * T);
      }
      [...m].every(([V, B]) => $.value.get(V) === B) || await D(m);
    }), se(y, (v, g) => {
      const m = new Map([...$.value, ...L]);
      L.clear();
      for (const [T, V] of m) m.set(T, V * v / g);
      D(m);
    }), Dn(() => {
      const v = i.value;
      if (!v) return;
      const g = () => {
        const m = getComputedStyle(v);
        M.value = parseFloat(m.rowGap) || 0, O.value = parseFloat(m.columnGap) || 0, u.value = v.clientWidth, f.value = v.clientHeight;
      };
      g(), d = new ResizeObserver(([m]) => {
        !m || m.contentRect.width <= 0 || g();
      }), d.observe(v);
    }), se(() => a.active, (v) => {
      v || (cancelAnimationFrame(x), x = 0, L.clear(), H = void 0, h++, s.value?.hide());
    }), ot(() => {
      d?.disconnect(), cancelAnimationFrame(x), cancelAnimationFrame(q), h++;
    });
    async function D(v) {
      $.value = v, await Je();
      for (const g of le.value) {
        const m = A(g)?.querySelector(".kanban-column-body");
        m && (m.scrollTop = v.get(a.columns[g].id) ?? 0);
      }
    }
    const me = Y((v) => {
      const g = le.value.map(m);
      return v?.length === g.length && g.every((T, V) => T === v[V]) ? v : g;
      function m(T) {
        const V = a.columns[T], B = te.value, ue = B?.source.column === V.id, oe = B?.target.column === V.id;
        let C = -1;
        if (B && (ue || oe && B.placed)) {
          const Ue = B.source.row;
          C = V.items[Ue]?.id === B.item.id ? Ue : V.items.findIndex((yt) => yt.id === B.item.id);
        }
        const S = V.items.length - +(C >= 0), R = B && oe ? Math.min(B.target.row, S) : -1, ne = S + +(R >= 0), re = Bo($.value.get(V.id) ?? 0, Math.max(0, f.value - 40), y.value, ne), pe = ue || oe ? B : void 0, et = B?.placed ? Number(oe && C < 0) - Number(ue && !oe && C >= 0) : 0, Ve = V.count + et, Ee = v?.find((Ue) => Ue.index === T);
        if (Ee?.column.items === V.items && Ee.preview === pe && re.length === Ee.window.length && re[0] === Ee.window[0] && Ee.slots === ne)
          return Ee.column === V ? Ee : { ...Ee, column: V, count: Ve };
        const $a = re.map((Ue) => {
          if (Ue === R) return { row: Ue, base: Ue, item: B?.placed ? B.item : void 0 };
          const yt = Ue - +(R >= 0 && Ue > R), rn = yt + +(C >= 0 && yt >= C);
          return { row: Ue, base: rn, item: V.items[rn] };
        });
        return { column: V, index: T, rows: $a, window: re, slots: ne, count: Ve, target: oe && !B?.placed, preview: pe };
      }
    });
    function ae(v, g) {
      return k.value ? g.some(({ item: m }) => m?.id === k.value) ? k.value : "" : v === ge.value ? "first" : "";
    }
    function ye(v, g, m) {
      return k.value === v.id || !k.value && g === ge.value && m === 0 ? 0 : -1;
    }
    function ie(v) {
      return a.writable && !a.pendingIds.has(v);
    }
    function we() {
      return i.value && getComputedStyle(i.value).direction === "rtl";
    }
    function xe(v, g) {
      L.set(v, g.currentTarget.scrollTop), _e();
    }
    function Ae(v) {
      H = Math.abs(v.currentTarget.scrollLeft), _e();
    }
    function _e() {
      x || (x = requestAnimationFrame(() => {
        if (x = 0, H !== void 0 && (l.value = H, H = void 0), L.size) {
          $.value = new Map([...$.value, ...L]);
          for (const [v, g] of L) o("window", v, Math.floor(g / y.value));
          L.clear();
        }
      }));
    }
    const Be = {
      mounted(v, { value: g }) {
        const m = $.value.get(g);
        m && (v.scrollTop = m);
      }
    };
    async function w(v) {
      const g = i.value;
      v < 0 || !g || (l.value = Math.min(v * F.value, g.scrollWidth - g.clientWidth), await Je(), g.scrollLeft = we() ? -l.value : l.value);
    }
    function P(v) {
      return w(a.columns.findIndex((g) => g.id === v));
    }
    function A(v) {
      return i.value?.querySelector('[data-column-index="' + v + '"]');
    }
    function K(v) {
      const g = v * F.value, m = Math.abs(i.value?.scrollLeft ?? 0);
      if (g < m || g + F.value - O.value > m + u.value) return w(v);
    }
    async function fe(v, g) {
      const m = a.columns.findIndex((B) => B.id === v);
      await K(m), await Je();
      const T = A(m)?.querySelector(".kanban-column-body");
      if (!T || g < 0) return;
      const V = g * y.value;
      V < T.scrollTop ? T.scrollTop = V : V + y.value > T.scrollTop + T.clientHeight && (T.scrollTop = V + y.value - T.clientHeight), $.value = new Map($.value).set(v, T.scrollTop), await Je();
    }
    async function Me(v, g, m = !1) {
      const T = te.value, V = T?.placed && T.item.id === v ? a.columns.find((S) => S.id === T.target.column) : a.columns.find((S) => S.items.some((R) => R.id === v)) ?? a.columns.find((S) => S.state === g);
      if (!V) {
        i.value?.focus();
        return;
      }
      const B = T?.placed && T.item.id === v ? T.target.row : V.items.findIndex((S) => S.id === v);
      await fe(V.id, B);
      const ue = A(a.columns.indexOf(V)), oe = '[data-card-id="' + CSS.escape(v) + '"] ' + (m ? ".kanban-card-menu" : ".kanban-card-title"), C = ue?.querySelector(oe);
      if (!C) {
        ue?.focus({ preventScroll: !0 });
        return;
      }
      k.value = v, C.focus({ preventScroll: !0 });
    }
    t({ restore: Me });
    function De(v, g, m) {
      if (!(v.target instanceof HTMLElement) || !v.target.classList.contains("kanban-card-title")) return;
      let T = g, V = m;
      if (v.key === "ArrowDown") V++;
      else if (v.key === "ArrowUp") V--;
      else if (v.key === "ArrowRight") T += we() ? -1 : 1;
      else if (v.key === "ArrowLeft") T += we() ? 1 : -1;
      else return;
      const B = a.columns[T], ue = B?.items[Math.min(V, B.items.length - 1)];
      !B || !ue || (v.preventDefault(), Me(ue.id, B.state));
    }
    async function je(v, g, m, T, V) {
      if (te.value || Te.value || !ie(m)) return;
      const B = a.columns.findIndex((re) => re.id === g), ue = a.columns[B], oe = a.columns.find((re) => re.id === T);
      if (!ue || !oe) return;
      const C = ue.items.findIndex((re) => re.id === m), S = ue.items[C], R = A(B)?.querySelector('[data-card-id="' + CSS.escape(m) + '"]');
      if (!R || !S) return;
      const ne = V ? Math.max(0, Math.min(C + V, ue.items.length - 1)) : oe.items.length;
      ee.start(S, { column: ue.id, row: C }, R.getBoundingClientRect(), v.detail === 0), ee.setTarget({ column: oe.id, row: ne }), await fe(oe.id, ne), await ee.finish();
    }
    async function He(v, g, m, T) {
      const V = ++h, B = g.items.length, ue = [
        { label: "Move up", disabled: T === 0, command: () => je(v, g.id, m.id, g.id, -1) },
        { label: "Move down", disabled: T === B - 1, command: () => je(v, g.id, m.id, g.id, 1) }
      ];
      r.value = [...ue, { label: "Checking eligible statuses…", disabled: !0 }], s.value?.toggle(v);
      try {
        const oe = await a.destinations(m);
        if (V !== h) return;
        r.value = [...ue, ...oe.map((C) => ({
          label: a.context.statusLabels[C] ?? C,
          command: () => {
            const S = a.columns.find((R) => R.state === C);
            S && je(v, g.id, m.id, S.id);
          }
        }))];
      } catch (oe) {
        V === h && (r.value = [...ue, { label: ct(oe).message, disabled: !0 }]);
      }
    }
    function We(v) {
      const g = a.paging.get(v.id);
      return g === void 0 || g === !0 ? void 0 : ct(g).message;
    }
    return (v, g) => (b(), z($e, null, [
      (b(), G($t, {
        to: e.statusHost,
        disabled: !e.statusHost,
        defer: !0
      }, [
        e.active && e.columns.length > 5 ? (b(), z("div", Wo, [
          J(c(zt), {
            "model-value": N.value,
            options: be.value,
            "option-value": "id",
            "option-label": "title",
            "aria-label": "Jump to status",
            size: "small",
            "onUpdate:modelValue": P
          }, null, 8, ["model-value", "options"])
        ])) : e.active && p.value && e.columns.length > 1 ? (b(), z("nav", jo, [
          (b(!0), z($e, null, Fe(e.columns, (m) => (b(), G(c(Oe), {
            key: m.id,
            label: m.title,
            "aria-current": N.value === m.id ? "true" : void 0,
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
        onKeydown: g[3] || (g[3] = //@ts-ignore
        (...m) => c(ee).keyboard && c(ee).keyboard(...m))
      }, [
        Q("div", {
          class: "kanban-board-track",
          style: ut({ width: de.value + "px" })
        }, [
          (b(!0), z($e, null, Fe(me.value, ({ column: m, index: T, rows: V, slots: B, count: ue, target: oe }, C, S, R) => {
            const ne = [
              m,
              T,
              V,
              B,
              ue,
              oe,
              F.value,
              y.value,
              e.context,
              e.placements,
              e.compact,
              e.writable,
              e.pendingIds,
              e.paging,
              ae(T, V),
              ...V.map(({ item: pe }) => pe && e.person(pe)),
              ...V.map(({ item: pe }) => pe && j(pe))
            ];
            if (R && R.el && R.key === m.id && La(R, ne)) return R;
            const re = (b(), z("section", {
              key: m.id,
              class: "kanban-column kx-focus-outline",
              style: ut({ width: F.value - O.value + "px", insetInlineStart: T * F.value + "px" }),
              "data-state": m.state,
              "data-column-index": T,
              "data-drop-target": oe || void 0,
              "aria-label": m.title,
              tabindex: "-1"
            }, [
              Q("header", Ho, [
                Q("span", {
                  class: "kanban-column-signal",
                  "data-status-tone": Z.value[m.state] ?? "secondary",
                  "aria-hidden": "true"
                }, null, 8, Uo),
                Q("h2", {
                  title: m.title
                }, he(m.title), 9, Ko),
                Q("span", {
                  class: "kanban-column-count",
                  "aria-label": ue + " issues"
                }, he(ue), 9, Jo)
              ]),
              bt((b(), z("div", {
                class: "kanban-column-body",
                onScrollPassive: (pe) => xe(m.id, pe)
              }, [
                Q("div", {
                  class: "kanban-row-track",
                  style: ut({ height: B * y.value + "px" })
                }, [
                  (b(!0), z($e, null, Fe(V, ({ row: pe, base: et, item: Ve }) => (b(), z("div", {
                    key: Ve?.id ?? "drop-slot",
                    class: "kanban-row",
                    style: ut({
                      insetBlockStart: et * y.value + "px",
                      height: y.value - M.value + "px",
                      transform: pe === et ? void 0 : "translateY(" + (pe - et) * y.value + "px)"
                    }),
                    onKeydown: (Ee) => Ve && De(Ee, T, pe)
                  }, [
                    Ve ? (b(), G(Tn, {
                      key: 0,
                      item: Ve,
                      context: e.context,
                      placements: e.placements,
                      compact: e.compact,
                      writable: e.writable,
                      pending: e.pendingIds.has(Ve.id),
                      person: e.person(Ve),
                      parent: j(Ve),
                      "move-help": c(_),
                      "tab-index": ye(Ve, T, pe),
                      onOpen: (Ee) => o("open", Ve),
                      onFocus: (Ee) => k.value = Ve.id,
                      onPrefetch: (Ee) => o("prefetch", Ve.id),
                      onCancelPrefetch: g[0] || (g[0] = (Ee) => o("cancelPrefetch")),
                      onMenu: (Ee) => He(Ee, m, Ve, pe),
                      onPickup: (Ee) => c(ee).pickup(Ee, { column: m.id, row: pe }, Ve),
                      onPointer: (Ee) => c(ee).begin(Ee, { column: m.id, row: pe }, Ve)
                    }, null, 8, ["item", "context", "placements", "compact", "writable", "pending", "person", "parent", "move-help", "tab-index", "onOpen", "onFocus", "onPrefetch", "onMenu", "onPickup", "onPointer"])) : (b(), z("div", Xo))
                  ], 44, Go))), 128))
                ], 4),
                m.after ? (b(), z("div", Zo, [
                  We(m) ? (b(), z("p", Qo, he(We(m)), 1)) : U("", !0),
                  J(c(Oe), {
                    label: We(m) ? "Retry" : "Load more issues",
                    text: "",
                    size: "small",
                    severity: "secondary",
                    loading: e.paging.get(m.id) === !0,
                    onClick: (pe) => o("more", m)
                  }, null, 8, ["label", "loading", "onClick"])
                ])) : B ? U("", !0) : (b(), z("p", er, [
                  J(c(qe), {
                    icon: "tabler:inbox",
                    "aria-hidden": "true"
                  }),
                  g[4] || (g[4] = at(" No issues", -1))
                ]))
              ], 40, Yo)), [
                [Be, m.id]
              ])
            ], 12, ["data-state", "data-column-index", "data-drop-target", "aria-label"]));
            return re.memo = ne, re;
          }, g, 1), 128))
        ], 4)
      ], 40, Do),
      c(Le) && c(Re) ? bt((b(), z("div", {
        key: 0,
        ref_key: "lift",
        ref: Se,
        class: "kanban-drag-lift",
        style: ut(c(Le)),
        inert: "",
        "aria-hidden": "true"
      }, [
        J(Tn, {
          item: c(Re),
          context: e.context,
          placements: [],
          compact: e.compact,
          writable: e.writable,
          pending: !1,
          person: e.person(c(Re)),
          parent: j(c(Re)),
          "tab-index": -1
        }, null, 8, ["item", "context", "compact", "writable", "person", "parent"])
      ], 4)), [
        [_t, !c(ke)]
      ]) : U("", !0),
      Q("span", {
        id: c(_),
        class: "kanban-visually-hidden"
      }, "Press Space to pick up, use arrow keys to move, and press Space to drop or Escape to cancel.", 8, tr),
      Q("span", nr, he(c(Pe)), 1),
      J(c(jn), {
        ref_key: "menu",
        ref: s,
        model: r.value,
        popup: ""
      }, null, 8, ["model"])
    ], 64));
  }
});
function In(e, t, n = []) {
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
function xa(e) {
  let t, n = !1, a = !1, o = !1, i = !1, s = -1 / 0, r;
  function u() {
    i || o || !a || r !== void 0 || (r = setTimeout(async () => {
      r = void 0, a = !1, o = !0, s = Date.now();
      const k = { minSeq: t, revalidate: n };
      n = !1;
      try {
        await e(k);
      } finally {
        o = !1, u();
      }
    }, Math.max(0, 1e3 - (Date.now() - s))));
  }
  function f(k, $ = !1) {
    k !== void 0 && (!Number.isSafeInteger(k) || k < 0) || !$ && k !== void 0 && t !== void 0 && k <= t || (n ||= $, k !== void 0 && (t = Math.max(t ?? 0, k)), a = !0, u());
  }
  function l() {
    i = !0, clearTimeout(r);
  }
  return { invalidate: f, stop: l };
}
function _a(e, t) {
  const n = () => t.invalidate(void 0, !0), a = Nt("component." + e, n), o = Nt("@reconnect", n);
  return () => {
    a(), o();
  };
}
const ir = { class: "kanban-filter-fields" }, or = ["for"], rr = {
  key: 0,
  class: "kanban-filter-chips",
  role: "group",
  "aria-label": "Active filters"
}, sr = /* @__PURE__ */ Ne({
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
    const n = e, a = t, o = W(), i = W(), s = W(!1), r = Zt(), u = Y(() => {
      const M = n.context.fields.filter(io), y = [
        { id: "type", title: "Type", options: n.context.itemTypes.map((p) => ({ id: p.id, label: p.title })) },
        { id: "state", title: "Status", options: n.context.statuses.map((p) => ({ id: p.id, label: p.name })) },
        ...M.filter((p) => p.code === "priority" && p.options?.length).map((p) => ({ id: p.code, title: p.title ?? p.code, options: p.options ?? [] }))
      ];
      for (const p of n.placements) {
        if (p.slot !== "filter" || p.tag || !p.target.startsWith("field:")) continue;
        const E = p.target.slice(6);
        if (y.some((de) => de.id === E)) continue;
        const F = n.context.fields.find((de) => de.code === E)?.options;
        F?.length && y.push({ id: E, title: p.title, options: F });
      }
      return y;
    }), f = Y(() => n.placements.filter((M) => M.slot === "filter" && M.tag));
    function l(M, y) {
      const p = n.selection.filter((E) => E.id !== M);
      y && p.push(y), a("apply", p);
    }
    function k(M) {
      const y = n.selection.find((p) => p.id === M)?.selection.where;
      return y && "value" in y ? y.value : void 0;
    }
    function $(M, y) {
      const p = M.options.find((E) => E.id === y);
      l(M.id, p ? {
        id: M.id,
        label: M.title + ": " + (p.label ?? p.id),
        selection: { where: { field: M.id, op: "eq", value: p.id } }
      } : void 0);
    }
    function _(M, y) {
      if (y === null) return l(M.id);
      const p = po(M, y);
      p && l(M.id, { id: M.id, label: M.title, selection: p });
    }
    function O() {
      s.value = !0, i.value?.querySelector('[role="combobox"]')?.focus({ preventScroll: !0 });
    }
    return (M, y) => (b(), z($e, null, [
      (b(), G($t, {
        to: e.control,
        disabled: !e.control
      }, [
        Q("div", {
          ref_key: "anchor",
          ref: i,
          class: "kanban-filter-anchor"
        }, [
          J(c(Oe), {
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
            onClick: y[0] || (y[0] = pt((p) => o.value?.toggle(p), ["stop"]))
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
          J(c(Ha), {
            ref_key: "popover",
            ref: o,
            "append-to": "self",
            pt: { root: { class: "kanban-filter-popover" } },
            "aria-label": "Issue filters",
            onShow: O,
            onHide: y[1] || (y[1] = (p) => s.value = !1)
          }, {
            default: Ie(() => [
              Q("div", ir, [
                (b(!0), z($e, null, Fe(u.value, (p) => (b(), z("div", {
                  key: p.id,
                  class: "kanban-filter-field"
                }, [
                  Q("label", {
                    for: c(r) + "-" + p.id
                  }, he(p.title), 9, or),
                  J(c(zt), {
                    "input-id": c(r) + "-" + p.id,
                    "model-value": k(p.id),
                    options: p.options,
                    "option-label": "label",
                    "option-value": "id",
                    "aria-label": p.title,
                    placeholder: "Any",
                    size: "small",
                    fluid: "",
                    "show-clear": "",
                    "append-to": "self",
                    "onUpdate:modelValue": (E) => $(p, E)
                  }, null, 8, ["input-id", "model-value", "options", "aria-label", "onUpdate:modelValue"])
                ]))), 128)),
                (b(!0), z($e, null, Fe(f.value, (p) => (b(), G(Mt, {
                  key: p.id,
                  placement: p,
                  input: { board: e.board, target: p.target, selection: e.selection.find((E) => E.id === p.id)?.selection },
                  onFilter: (E) => _(p, E)
                }, null, 8, ["placement", "input", "onFilter"]))), 128))
              ])
            ]),
            _: 1
          }, 512)
        ], 512)
      ], 8, ["to", "disabled"])),
      e.selection.length ? (b(), z("div", rr, [
        (b(!0), z($e, null, Fe(e.selection, (p) => (b(), G(c(Oe), {
          key: p.id,
          label: p.label,
          "icon-pos": "right",
          "aria-label": "Remove " + p.label,
          size: "small",
          severity: "secondary",
          outlined: "",
          rounded: "",
          onClick: (E) => l(p.id)
        }, {
          icon: Ie(() => [
            J(c(qe), {
              icon: "tabler:x",
              "aria-hidden": "true"
            })
          ]),
          _: 1
        }, 8, ["label", "aria-label", "onClick"]))), 128)),
        e.selection.length ? (b(), G(c(Oe), {
          key: 0,
          label: "Clear filters",
          size: "small",
          text: "",
          severity: "secondary",
          onClick: y[2] || (y[2] = (p) => a("apply", []))
        })) : U("", !0)
      ])) : U("", !0)
    ], 64));
  }
});
function Rn(e) {
  return { key: crypto.randomUUID(), mode: "atomic", ops: e };
}
async function lr(e, t, n) {
  const a = await e.boardRead(t, "apply", n), o = (a.outcomes ?? []).find((i) => i.status !== "applied" && i.status !== "unchanged");
  if (o) {
    const i = o.findings?.[0]?.code ?? o.error?.code ?? o.status, s = new Ke({ code: i, retryable: !1 }, o.status === "denied" ? 403 : 409), r = i === "version_mismatch" ? "This issue changed. Open it again to review the latest version before saving." : o.findings?.[0]?.message;
    throw r && (s.message = r), s;
  }
  if (!a.outcomes?.length) throw new Ke({ retryable: !0 });
  return a;
}
function on() {
  let e = 0;
  return () => {
    const t = ++e;
    return () => t === e;
  };
}
const Gt = 200, An = Gt - mt;
function cr(e, t, n) {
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
function ur(e, t) {
  let n = e.items.length === t.items.length;
  const a = e.items.map((o, i) => {
    const s = t.items[i];
    return s?.id === o.id && s.version === o.version ? s : (n = !1, o);
  });
  return n ? t.items : a;
}
function dr(e, t) {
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
function fr(e, t, n) {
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
    return { id: i, title: u, columns: Lt(e, s.buckets, t.as_of, dr(n, r)) };
  }) : [{ id: "", columns: Lt(e, [], t.as_of) }];
}
function pr(e) {
  const t = /* @__PURE__ */ new Map(), n = ve([]), a = ve(), o = ve([]), i = ve(), s = ve([void 0]), r = W(0), u = ve(), f = W(!1), l = W(!1), k = ve(/* @__PURE__ */ new Map()), $ = Y(() => Pn(e.schema(), a.value)), _ = on(), O = ve([]), M = ve(/* @__PURE__ */ new Set());
  let y = /* @__PURE__ */ new Map(), p = /* @__PURE__ */ new Map(), E = 0, F = 0, de = 0;
  const X = () => ({
    filters: n.value,
    saved: a.value,
    lanes: o.value,
    backlog: i.value,
    anchors: s.value,
    backlogIndex: r.value,
    visible: O.value,
    subgroupLimited: l.value,
    columnEdges: y,
    rowOffsets: p,
    sequence: F
  }), ee = /* @__PURE__ */ new Map();
  let te = e.firstView;
  function Te(I, j = !1) {
    lt(I) && (ee.clear(), t.clear(), Se(), j || e.accessLost()), u.value = I;
  }
  function Se() {
    E++, _(), F = 0, a.value = void 0, O.value = [], M.value = /* @__PURE__ */ new Set(), y = /* @__PURE__ */ new Map(), p = /* @__PURE__ */ new Map(), o.value = [], i.value = void 0, s.value = [void 0], r.value = 0, u.value = void 0, l.value = !1, f.value = !1, k.value = /* @__PURE__ */ new Map();
  }
  const Re = () => JSON.stringify([e.board().board_id, e.schema().generation, e.tab()]);
  se([() => e.board().board_id, () => e.schema().generation, e.tab], ([I, j, Z], [ge, d, h]) => {
    I !== ge && (de = 0), I !== ge || j !== d ? (ee.clear(), t.clear()) : ee.set(h, X()), n.value = [], Se();
    const x = ee.get(Z);
    x && (n.value = x.filters, a.value = x.saved, o.value = x.lanes, i.value = x.backlog, s.value = x.anchors, r.value = x.backlogIndex, O.value = x.visible, l.value = x.subgroupLimited, y = x.columnEdges, p = x.rowOffsets, F = x.sequence);
  }, { flush: "sync" }), se(() => e.board().access.read, (I) => {
    I || (ee.clear(), Se());
  }, { flush: "sync" }), ot(() => {
    E++, _();
  });
  function Le(I) {
    n.value = I, Se();
  }
  function ke(I) {
    return Math.max(F, de, I ?? 0) || void 0;
  }
  function Pe(I) {
    const j = e.tab();
    if (j !== "board" && j !== "backlog" || f.value) return;
    const Z = Math.max(de, I ?? 0), ge = j === "backlog" ? !!i.value && i.value.as_of >= Z : !!o.value.length && o.value.every((d) => d.columns.every((h) => !O.value.length || O.value.includes(h.id) ? (h.asOf ?? 0) >= Z : !0));
    !u.value && ge || ze({ minSeq: I, revalidate: !1 });
  }
  async function ze({ minSeq: I, revalidate: j } = { revalidate: !1 }, Z) {
    de = Math.max(de, I ?? 0), j && (ee.clear(), t.clear());
    const ge = e.tab();
    if (ge !== "board" && ge !== "backlog") return;
    const d = e.board();
    if (!d.access.read) {
      Se();
      return;
    }
    const h = Re(), x = _(), H = a.value, L = n.value, D = !j && te?.board === d.board_id && te.tab === ge ? te : void 0;
    te = void 0, f.value = !0, u.value = void 0;
    try {
      const me = e.readView?.() ?? Ut(e.work, d.board_id), ae = !j && t.get(h) || await (D?.view ?? me(ua(ge)));
      if (!x()) return;
      H && xn(d.board_id, e.schema().generation, H, L) !== xn(d.board_id, e.schema().generation, ae, L) && (o.value = [], i.value = void 0, s.value = [void 0], r.value = 0, y.clear(), p.clear()), t.set(h, ae);
      const ye = wn(ae, L), ie = ke(I), we = D && !L.length ? await D.page : void 0;
      if (!x()) return;
      const xe = we && we.as_of >= (ie ?? 0) ? we : void 0;
      if (ge === "backlog") {
        const Ae = Z ?? r.value, _e = s.value[Ae], Be = ca, w = vt(xe ?? (L.length || ae.view.group_by ? await e.work.boardRead(d.board_id, "query", { ...ye, limit: Be, after: _e, min_seq: ie }) : await e.work.runView(ae.view_id, { limit: Be, after: _e, min_seq: ie })));
        if (!x()) return;
        i.value = w, r.value = Ae, F = Math.max(F, w.as_of);
      } else {
        const Ae = o.value.flatMap((g) => g.columns), _e = Ae.filter((g) => O.value.includes(g.id) && !M.value.has(g.id)), Be = ae.view.sub_group_by, w = !!Ae.length && !j && !Be;
        if (w && !_e.length) return;
        const P = w ? tn(ye.where, { field: "state", op: "in", value: _e.map((g) => g.state) }) : ye.where, A = Math.min(Gt, Math.max(la, ..._e.map((g) => g.items.length))), K = { ...ye, where: P, group_by: "state", sub_group_by: Be, limit: A, min_seq: ie };
        let fe = xe ?? (w || L.length ? await e.work.boardRead(d.board_id, "query", K) : await e.work.runView(ae.view_id, { limit: A, min_seq: ie }));
        if (!x()) return;
        const Me = !!Be && (fe.group_limited === !0 || !!fe.group_after);
        if (Me && (fe = await e.work.boardRead(d.board_id, "query", { ...K, sub_group_by: void 0 }), !x()))
          return;
        vt(fe);
        const De = fr(Pn(e.schema(), ae), fe, Me ? void 0 : Be), je = new Map(Ae.map((g) => [g.id, g])), He = new Set(_e.map((g) => g.id)), We = await Promise.all(De.map(async (g) => ({
          ...g,
          columns: await Promise.all(g.columns.map(async (m) => {
            const T = je.get(m.id);
            if (!T) return m;
            if (M.value.has(m.id) || w && !He.has(m.id)) return T;
            if (j || (m.items = ur(m, T)), T.items.length <= Gt || m.count <= m.items.length) return m;
            const V = p.get(m.id) ?? 0, B = He.has(m.id) && V >= An ? cr(y.get(m.id), V, T.items.length) : void 0, ue = T.items.findIndex((pe) => pe.id === m.items.at(-1)?.id) + 1, oe = Ln(m.items, T.items.slice(ue || m.items.length), m.count);
            if (!B) return { ...m, items: oe, after: oe.length < m.count ? T.after : void 0 };
            const C = oe.findIndex((pe) => pe.id === B.cursor.id) + 1 || B.row, S = Math.min(2 * mt, T.items.length - B.row), R = vt(await e.work.boardRead(
              d.board_id,
              "query",
              _n(ye, { ...m, after: B.cursor }, ie, S)
            )), ne = Ln([...oe.slice(0, C), ...R.items ?? []], oe.slice(C + S), m.count), re = C + S >= oe.length ? R.after : T.after;
            return { ...m, items: ne, after: ne.length < m.count ? re : void 0 };
          }))
        })));
        if (!x()) return;
        const v = new Map(o.value.flatMap((g) => g.columns.map((m) => [m.id, m])));
        o.value = We.map((g) => ({
          ...g,
          columns: g.columns.map((m) => {
            const T = v.get(m.id), V = T !== je.get(m.id) || k.value.get(m.id) === !0;
            return T && (V || M.value.has(m.id)) ? T : m;
          })
        })), l.value = Me, F = Math.max(F, fe.as_of);
      }
      a.value = ae;
    } catch (me) {
      x() && Te(me, j);
    } finally {
      x() && (f.value = !1);
    }
  }
  function le(I, j) {
    const Z = new Map(k.value);
    j === void 0 ? Z.delete(I) : Z.set(I, j), k.value = Z;
  }
  async function q(I) {
    if (k.value.get(I.id) === !0 || !I.after || !a.value) return;
    const j = E, Z = e.board().board_id, ge = I.after, d = _n(wn(a.value, n.value), I, ke());
    le(I.id, !0);
    try {
      const h = vt(await e.work.boardRead(Z, "query", d));
      if (j !== E) return;
      const x = new Set(I.items.map((L) => L.id)), H = (h.items ?? []).filter((L) => !x.has(L.id));
      H.length && o.value.some((L) => L.columns.includes(I)) && y.set(I.id, [...y.get(I.id) ?? [], { row: I.items.length, cursor: ge }]), o.value = o.value.map((L) => ({
        ...L,
        columns: L.columns.map((D) => D === I ? {
          ...D,
          after: h.after,
          items: [...D.items, ...H]
        } : D)
      })), F = Math.max(F, h.as_of), le(I.id);
    } catch (h) {
      if (j !== E) return;
      le(I.id, h), lt(h) && Te(h);
    }
  }
  function ce(I, j) {
    const Z = p.get(I) ?? 0;
    return p.set(I, j), j >= An && Math.floor(j / mt) !== Math.floor(Z / mt);
  }
  function N(I) {
    return I.length ? f.value ? !0 : o.value.some((j) => j.columns.some((Z) => I.includes(Z.id) && (Z.asOf ?? 0) < de)) : !1;
  }
  async function be(I) {
    const j = i.value;
    if (!(f.value || !j)) {
      if (I === 1) {
        if (!j.after) return;
        s.value = [...s.value.slice(0, r.value + 1), j.after];
      } else if (!r.value) return;
      await ze(void 0, r.value + I);
    }
  }
  return {
    context: $,
    lanes: o,
    backlog: i,
    backlogIndex: r,
    error: u,
    fetching: f,
    paging: k,
    subgroupLimited: l,
    visible: O,
    held: M,
    select: Le,
    activate: Pe,
    refresh: ze,
    more: q,
    pageBacklog: be,
    visibleRow: ce,
    visibleNeedsRefresh: N
  };
}
const vr = ["aria-label"], br = {
  key: 0,
  class: "kanban-view-notice",
  role: "status"
}, mr = {
  key: 4,
  class: "kanban-board-pane"
}, hr = /* @__PURE__ */ Ne({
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
    const a = Ze(() => import("./BacklogEditor-CFhhaF4P.js")), o = Ze(() => import("./BacklogTable-1vw0SpFG.js")), i = e, s = n, r = ve([]), u = /* @__PURE__ */ new Map(), f = W(""), l = W(), k = W(), $ = W(), _ = ve(), O = ve(/* @__PURE__ */ new Set()), M = ve(), y = ve(), p = ve(), E = Y(() => i.board.access.read && i.board.access.write), F = Y(() => an(i.schema.extensions, i.board.access)), de = Y(() => i.schema.plugins?.some((w) => w.plugin === nn && w.active) === !0), X = pr({
      board: () => i.board,
      schema: () => i.schema,
      tab: () => i.route.tab,
      work: i.work,
      firstView: i.firstView,
      readView: () => i.readView,
      accessLost: () => {
        p.value = void 0, y.value = void 0, s("accessLost"), j(void 0, !0);
      }
    }), { context: ee, lanes: te, backlog: Te, backlogIndex: Se, error: Re, fetching: Le, paging: ke, subgroupLimited: Pe } = X, ze = Y(() => te.value.find((w) => w.id === f.value) ?? te.value[0]), le = Y((w) => {
      if (!i.board.access.read) return;
      const P = i.schema.generation;
      if (i.route.tab !== "board") return w?.generation === P ? w : void 0;
      if (ze.value) return { generation: P, lane: ze.value, context: ee.value, paging: ke.value };
    }), q = Y(() => te.value.some((w) => w.columns.some((P) => P.count > 0))), ce = Y((w) => {
      if (i.route.tab !== "board" || !te.value.length || r.value.length) return w;
      const P = new Map(ee.value.statuses.map((Me) => [Me.id, pa(Me)]));
      let A = 0, K = 0, fe = 0;
      for (const { columns: Me } of te.value)
        for (const { count: De, state: je } of Me) {
          const He = P.get(je);
          He !== "success" && (A += De), He === "info" && (K += De), He === "danger" && (fe += De);
        }
      return `${A.toLocaleString()} open · ${K.toLocaleString()} in progress · ${fe.toLocaleString()} blocked`;
    }), N = i.usePrincipalNames?.(() => ((i.route.tab === "backlog" ? Te.value?.items : ze.value?.columns.filter((P) => X.visible.value.includes(P.id)).flatMap((P) => P.items)) ?? []).map((P) => Jt(P.values.assignee)));
    let be = !0;
    ot(() => {
      be = !1;
    });
    let I;
    function j(w, P = !1) {
      (i.invalidate ?? I?.invalidate)?.(w, P);
    }
    t({ refresh: X.refresh, boardSummary: ce }), se(() => i.board.board_id, (w, P, A) => {
      if (i.invalidate) return;
      const K = xa(async (Me) => {
        Me.revalidate && await i.revalidate?.(), be && i.board.board_id === w && await X.refresh(Me);
      });
      I = K;
      const fe = _a(w, K);
      K.invalidate(), A(() => {
        fe(), K.stop(), I === K && (I = void 0);
      });
    }, { immediate: !0, flush: "sync" });
    let Z = !1;
    Oa(() => {
      Z = !0;
    }), Va(() => {
      Z && (Z = !1, j());
    });
    let ge = !1;
    ra(() => {
      ge && !i.invalidate && j(void 0, !0), ge = !0;
    }), se([() => i.board.board_id, () => i.schema.generation], () => {
      u.clear(), r.value = [], f.value = "";
    }), se(() => i.route.tab, (w) => {
      r.value = u.get(w) ?? [], p.value = void 0, M.value = void 0, y.value = void 0, X.activate(i.sequence);
    }, { immediate: !0 }), se(() => i.schema.generation, () => j()), se(() => i.board.access.write, (w) => {
      w || (p.value = void 0, y.value = void 0);
    }), se(F, (w) => {
      const P = new Set(w.map((K) => K.id)), A = r.value.filter((K) => !K.id.includes(":") || P.has(K.id));
      A.length !== r.value.length && d(A);
    });
    function d(w) {
      u.set(i.route.tab, w), r.value = w, X.select(w.map((P) => P.selection)), X.activate(i.sequence);
    }
    function h(w) {
      const P = typeof w.state == "string" ? w.state : void 0;
      _.value = { item: w.id, status: P }, s("openIssue", w, D(w));
    }
    function x(w) {
      if (i.route.tab !== "board") return;
      const P = X.visible.value;
      X.visible.value = w, P.length && X.visibleNeedsRefresh(w.filter((A) => !P.includes(A))) && j();
    }
    function H(w) {
      const P = X.held.value;
      P.size === w.length && w.every((A) => P.has(A)) || (X.held.value = new Set(w), P.size && !w.length && j());
    }
    function L(w, P) {
      i.route.tab === "board" && X.visibleRow(w, P) && j();
    }
    se(() => i.route.issue, async (w, P) => {
      if (w || !P) return;
      const A = _.value ?? { item: P };
      await Je(), i.route.tab === "board" && k.value?.restore(A.item, A.status), i.route.tab === "backlog" && $.value?.restore(A.item);
    });
    function D(w) {
      return N?.(Jt(w.values.assignee));
    }
    async function me(w) {
      const P = await da(i.work, i.board.board_id, w, ["transitions"]), A = ee.value.itemTypes.find((fe) => fe.id === P.item.type)?.process, K = ee.value.definitions.find((fe) => fe.id === A)?.transitions;
      return { ...P, transitions: P.transitions?.filter((fe) => !K?.some((Me) => Me.id === fe.id && Me.preparer)) };
    }
    function ae(w, P) {
      const A = ee.value.itemTypes.find((K) => K.id === w.type)?.process;
      return ee.value.definitions.find((K) => K.id === A)?.states.find((K) => K.id === P)?.require;
    }
    async function ye(w) {
      if (!E.value) return [];
      const P = await me(w.id);
      return !P.access.write || P.item.state !== w.state ? [] : [...new Set((P.transitions ?? []).filter((A) => In(
        P,
        { item: w.id, source: String(P.item.state), target: A.to },
        ae(w, A.to)
      )).map((A) => A.to))];
    }
    function ie(w, P) {
      const A = new Set(O.value);
      P ? A.add(w) : A.delete(w), O.value = A;
    }
    async function we(w) {
      if (!E.value || O.value.has(w.item) || y.value) return { status: "rejected" };
      const P = i.board.board_id;
      ie(w.item, !0), M.value = void 0;
      try {
        const A = await me(w.item);
        if (!be || i.board.board_id !== P || !E.value) return { status: "rejected" };
        const K = In(A, w, ae(A.item, w.target));
        if (!K) throw new Error("Work does not currently allow this move. Check the issue’s status and required fields.");
        if (K.required.length)
          return _.value = { item: w.item, status: w.source }, s("moveForm", { detail: A, plan: K }), { status: "fields" };
        const fe = await xe(Rn(K.operations));
        if (fe) return { status: "applied", sequence: fe.seq ?? fe.as_of };
      } catch (A) {
        i.board.board_id === P && (M.value = A);
      } finally {
        ie(w.item, !1);
      }
      return { status: "rejected" };
    }
    async function xe(w) {
      if (!E.value || y.value && y.value !== w) return;
      const P = w.ops[0].item, A = i.board.board_id;
      M.value = void 0, ie(P, !0);
      try {
        const K = await lr(i.work, A, w);
        return !be || i.board.board_id !== A ? void 0 : (y.value = void 0, p.value = void 0, j(K.seq ?? K.as_of), K);
      } catch (K) {
        if (!be || i.board.board_id !== A) return;
        K instanceof Ke && K.retryable ? (y.value = w, await X.refresh()) : (y.value = void 0, lt(K) && j(void 0, !0)), M.value = K;
      } finally {
        ie(P, !1);
      }
    }
    function Ae(w) {
      !E.value || y.value || (M.value = void 0, p.value = w);
    }
    function _e(w, P) {
      return Qi(i.work, i.board.board_id, w, P);
    }
    function Be(w) {
      w.length && xe(Rn(w));
    }
    return (w, P) => e.board.access.read ? bt((b(), z("section", {
      key: 0,
      class: "kanban-views",
      "aria-label": e.route.tab === "board" ? "Board" : "Backlog view"
    }, [
      bt(Q("div", {
        ref_key: "statusHost",
        ref: l,
        class: "kanban-status-host"
      }, null, 512), [
        [_t, e.route.tab === "board"]
      ]),
      e.route.tab === "board" || e.route.tab === "backlog" ? (b(), G(sr, {
        key: 0,
        board: e.board.board_id,
        context: c(ee),
        placements: F.value,
        selection: r.value,
        control: e.filterHost,
        onApply: d
      }, null, 8, ["board", "context", "placements", "selection", "control"])) : U("", !0),
      c(Re) || M.value && !p.value ? (b(), z("div", {
        key: 1,
        class: Qe(["kx-notice error kanban-view-notice", { "kanban-move-notice": e.route.tab === "board" && !c(Re) }]),
        role: "alert"
      }, [
        J(c(qe), {
          icon: "tabler:alert-circle",
          "aria-hidden": "true"
        }),
        Q("span", null, he(c(ct)(c(Re) || M.value).message), 1),
        c(Re) ? (b(), G(c(Oe), {
          key: 0,
          label: "Retry",
          text: "",
          size: "small",
          onClick: P[0] || (P[0] = (A) => j(void 0, !0))
        })) : U("", !0),
        y.value ? (b(), G(c(Oe), {
          key: 1,
          label: "Retry write",
          text: "",
          size: "small",
          disabled: O.value.size > 0,
          onClick: P[1] || (P[1] = (A) => xe(y.value))
        }, null, 8, ["disabled"])) : U("", !0),
        !c(Re) && !y.value ? (b(), G(c(Oe), {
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
      c(Le) && !ze.value && !c(Te) ? (b(), G(sa, {
        key: 2,
        variant: e.route.tab === "board" ? "board" : "rows",
        label: "Loading issues…",
        compact: e.compact
      }, null, 8, ["variant", "compact"])) : U("", !0),
      e.route.tab === "board" && ze.value ? (b(), z($e, { key: 3 }, [
        c(Pe) ? (b(), z("p", br, "Work could not load the swimlanes. Showing status columns.")) : U("", !0),
        q.value ? U("", !0) : (b(), G(Ht, {
          key: 1,
          icon: "tabler:layout-kanban",
          role: "status",
          title: r.value.length ? "No issues match these filters." : "No issues on this board."
        }, null, 8, ["title"])),
        c(te).length > 1 ? (b(), G($t, {
          key: 2,
          to: l.value,
          disabled: !l.value
        }, [
          J(c(zt), {
            "model-value": ze.value.id,
            options: c(te),
            "option-value": "id",
            "option-label": "title",
            "aria-label": "Swimlane",
            size: "small",
            "onUpdate:modelValue": P[3] || (P[3] = (A) => f.value = A)
          }, null, 8, ["model-value", "options"])
        ], 8, ["to", "disabled"])) : U("", !0)
      ], 64)) : U("", !0),
      le.value ? bt((b(), z("div", mr, [
        (b(), G(ar, {
          ref_key: "boardViewport",
          ref: k,
          key: le.value.lane.id,
          active: e.route.tab === "board",
          columns: le.value.lane.columns,
          context: le.value.context,
          placements: F.value,
          writable: E.value,
          compact: e.compact,
          "pending-ids": O.value,
          paging: le.value.paging,
          destinations: ye,
          person: D,
          move: we,
          "open-issue-state": e.openIssueState,
          "status-host": l.value,
          frozen: !!e.route.issue,
          onVisible: x,
          onHold: H,
          onWindow: L,
          onOpen: h,
          onMore: c(X).more,
          onPrefetch: P[4] || (P[4] = (A) => s("prefetchIssue", A)),
          onCancelPrefetch: P[5] || (P[5] = (A) => s("cancelPrefetch"))
        }, null, 8, ["active", "columns", "context", "placements", "writable", "compact", "pending-ids", "paging", "open-issue-state", "status-host", "frozen", "onMore"]))
      ], 512)), [
        [_t, e.route.tab === "board"]
      ]) : U("", !0),
      (b(), G(Bt, { max: 1 }, [
        e.route.tab === "backlog" && c(Te) ? (b(), G(c(o), {
          key: 0,
          ref_key: "backlogTable",
          ref: $,
          page: c(Te),
          "page-index": c(Se),
          context: c(ee),
          writable: E.value,
          "can-edit": !!e.fieldControl,
          planning: de.value,
          fetching: c(Le),
          person: D,
          "pending-ids": O.value,
          sprints: _e,
          onOpen: h,
          onPage: c(X).pageBacklog,
          onEdit: Ae,
          onApply: Be
        }, {
          empty: Ie(() => [
            J(Ht, {
              icon: "tabler:list-details",
              role: "status",
              title: r.value.length ? "No issues match these filters." : "No issues in the backlog."
            }, null, 8, ["title"])
          ]),
          _: 1
        }, 8, ["page", "page-index", "context", "writable", "can-edit", "planning", "fetching", "pending-ids", "onPage"])) : U("", !0)
      ], 1024)),
      p.value && E.value && e.fieldControl ? (b(), G(c(a), {
        key: p.value.id,
        board: e.board.board_id,
        work: e.work,
        item: p.value,
        fields: c(ee).fields,
        "field-control": e.fieldControl,
        pending: O.value.has(p.value.id),
        locked: !!y.value,
        "mutation-error": M.value,
        onClose: P[6] || (P[6] = (A) => p.value = void 0),
        onApply: Be,
        onRetry: P[7] || (P[7] = (A) => y.value && xe(y.value))
      }, null, 8, ["board", "work", "item", "fields", "field-control", "pending", "locked", "mutation-error"])) : U("", !0)
    ], 8, vr)), [
      [_t, e.route.tab === "board" || e.route.tab === "backlog"]
    ]) : U("", !0);
  }
}), gr = /* @__PURE__ */ Ne({
  __name: "DrawerExtensions",
  props: {
    board: {},
    item: {},
    placements: {}
  },
  setup(e) {
    const t = e, n = Y(() => t.item && fo(t.placements, t.item.type));
    return (a, o) => e.item && n.value ? (b(), z($e, { key: 0 }, [
      (b(!0), z($e, null, Fe(n.value.badges, (i) => (b(), G(Mt, {
        key: i.id,
        placement: i,
        input: { item: c(ha)(e.item) }
      }, null, 8, ["placement", "input"]))), 128)),
      (b(!0), z($e, null, Fe(n.value.panels, (i) => (b(), G(Mt, {
        key: i.id,
        placement: i,
        input: { board: e.board, item: e.item.id }
      }, null, 8, ["placement", "input"]))), 128))
    ], 64)) : U("", !0);
  }
}), Cs = ":host{--kanban-green: var(--p-success-700);--kanban-cyan: var(--p-info-700);--kanban-orange: var(--p-warn-600)}:host(.w-theme-dark){--kanban-green: var(--p-success-400);--kanban-cyan: var(--p-info-400);--kanban-orange: var(--p-warn-400)}@media(prefers-color-scheme:dark){:host(:not(.w-theme-light)){--kanban-green: var(--p-success-400);--kanban-cyan: var(--p-info-400);--kanban-orange: var(--p-warn-400)}}.kanban-views{display:flex;flex-direction:column;flex:1 1 0;min-block-size:0;min-inline-size:0;gap:var(--kanban-half);padding:var(--kanban-gutter);position:relative}.kanban-window-tools,.kanban-filter-chips,.kanban-status-nav{display:flex;align-items:center;gap:var(--kanban-quarter);min-inline-size:0}.kanban-window-tools,.kanban-filter-chips{flex-wrap:wrap}.kanban-status-nav{overflow-x:auto;scrollbar-width:none}.kanban-status-nav>button{flex:none}.kanban-status-nav>button[aria-current=true]{background:var(--kx-wash-primary);border-color:var(--p-focus-ring-color)}.kanban-filter-chips>button{max-inline-size:100%;text-align:start}.kanban-filter-anchor{position:relative}.kanban-filter-anchor .kanban-filter-popover{inset:auto!important;inset-block-start:100%!important;inset-inline-end:0!important}@container kanban-page (max-width: 679px){.kanban-filter-anchor .kanban-filter-popover{inset-inline-start:0!important;inset-inline-end:auto!important}}.kanban-filter-fields{display:grid;gap:12px;inline-size:min(16rem,calc(100vw - 5rem))}.kanban-filter-field{display:grid;gap:4px;min-inline-size:0;font-weight:600}.kanban-filter-field>[role=combobox]{font-weight:400}.kanban-filter-trigger[aria-expanded=true]{background:var(--p-content-hover-background)}.kanban-view-notice{display:flex;align-items:center;flex-wrap:wrap;gap:8px;margin:0}.kanban-view-notice>span{flex:1 1 12rem}.kanban-view-notice small{overflow-wrap:anywhere}.kanban-move-notice.kx-notice.error{position:absolute;inset-block-start:var(--kanban-gutter);inset-inline-end:var(--kanban-gutter);inline-size:max-content;max-inline-size:min(24rem,calc(100% - 2 * var(--kanban-gutter)));box-sizing:border-box;z-index:3;background:color-mix(in srgb,var(--p-danger-500) 12%,var(--p-content-background));box-shadow:var(--kx-shadow-md)}.kanban-board-pane{display:flex;flex:1 1 0;min-block-size:0;min-inline-size:0}.kanban-board-viewport{min-inline-size:0;min-block-size:0;flex:1 1 0;overflow-x:auto;overflow-y:hidden;overscroll-behavior-x:contain;scrollbar-width:thin;row-gap:var(--kanban-quarter);column-gap:var(--kanban-half);position:relative}.kanban-board-viewport[data-moving=true]{cursor:grabbing;user-select:none}.kanban-board-track{position:relative;block-size:100%}.kanban-column{container:kanban-lane / inline-size;box-sizing:border-box;display:flex;flex-direction:column;position:absolute;inset-block:0;background:var(--kx-surface-1);border:1px solid var(--p-content-border-color);border-radius:var(--kx-radius-14);transition:background-color var(--kanban-motion),border-color var(--kanban-motion)}.kanban-column[data-drop-target=true]{background:var(--kx-wash-primary);border-color:color-mix(in srgb,var(--p-primary-color) 40%,var(--p-content-border-color))}.kanban-column-head{box-sizing:border-box;display:flex;align-items:center;gap:var(--kanban-half);min-block-size:var(--kx-control-height);padding:var(--kanban-quarter) var(--kanban-half) 0 calc(var(--kanban-half) + var(--kanban-quarter))}.kanban-column-head h2{margin:0;min-inline-size:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:13px;font-weight:600;line-height:1.5;color:var(--p-text-color)}.kanban-column-count{flex:none;margin-inline-start:auto;min-inline-size:22px;padding:0 6px;box-sizing:border-box;border-radius:999px;background:var(--kx-surface-2);color:var(--p-text-muted-color);font-size:11px;font-weight:600;line-height:18px;text-align:center;font-variant-numeric:tabular-nums}.kanban-column-signal{flex:none;inline-size:8px;block-size:8px;border-radius:50%;background:var(--kx-text-faint);box-shadow:0 0 0 3px color-mix(in srgb,var(--kx-text-faint) 18%,transparent)}.kanban-column-signal[data-status-tone=info]{--kanban-signal: var(--p-info-500)}.kanban-column-signal[data-status-tone=success]{--kanban-signal: var(--p-success-500)}.kanban-column-signal[data-status-tone=danger]{--kanban-signal: var(--p-danger-500)}.kanban-column-signal[data-status-tone]{background:var(--kanban-signal, var(--kx-text-faint));box-shadow:0 0 0 3px color-mix(in srgb,var(--kanban-signal, var(--kx-text-faint)) 18%,transparent)}.kanban-column-body{contain:layout paint;overflow:auto;overflow-anchor:none;overscroll-behavior-block:contain;padding:var(--kanban-quarter);min-block-size:0;flex:1;scrollbar-width:thin;scrollbar-gutter:stable both-edges}.kanban-row-track{position:relative}.kanban-row{position:absolute;inset-inline:0}.kanban-board-viewport[data-moving=true] .kanban-row{transition:transform var(--kanban-motion) cubic-bezier(.2,.75,.25,1)}.kanban-drop-slot{box-sizing:border-box;block-size:100%;border-radius:var(--p-content-border-radius);border:1px dashed var(--p-focus-ring-color);background:var(--kx-wash-primary)}.kanban-drag-lift{position:fixed;inset:0 auto auto 0;pointer-events:none;z-index:4;will-change:transform}.kanban-drag-lift .kanban-card.kx-card{border-color:var(--p-focus-ring-color);box-shadow:var(--kx-shadow-lg)}.kanban-card.kx-card{display:grid;grid-template-rows:minmax(0,1fr) 20px;gap:var(--kanban-quarter);box-sizing:border-box;block-size:100%;padding:8px var(--kanban-half);border-radius:var(--kx-radius-10);cursor:default;transition-duration:var(--kanban-motion)}.kanban-card.kx-card:focus-within{border-color:var(--p-focus-ring-color);box-shadow:0 0 0 1px var(--p-focus-ring-color)}.kanban-card[aria-busy=true]{opacity:.6}.kanban-card-title{display:block;align-self:start;inline-size:100%;min-block-size:0;padding:0;border:0;border-radius:var(--kx-radius-4);background:transparent;color:var(--p-text-color);font:inherit;font-size:13px;font-weight:500;line-height:18px;text-align:start;cursor:pointer}.kanban-card-title>span,.kanban-backlog-summary{display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;line-clamp:2;overflow:hidden;overflow-wrap:anywhere}.kanban-card[data-compact=true] .kanban-card-title>span{-webkit-line-clamp:1;line-clamp:1}.kanban-card-meta,.kanban-card-badges{display:flex;align-items:center;min-inline-size:0;gap:var(--kanban-quarter)}.kanban-card-meta{color:var(--p-text-muted-color);font-size:12px;line-height:16px}.kanban-card-type,.kanban-card-priority{display:grid;place-items:center;flex:none;inline-size:14px;block-size:14px;color:var(--p-text-muted-color)}.kanban-card-type svg,.kanban-card-priority svg{inline-size:14px;block-size:14px}.kanban-card-type[data-type=epic]{color:var(--kx-tone-violet)}.kanban-card-type[data-type=story]{color:var(--kanban-green)}.kanban-card-type[data-type=task]{color:var(--kx-tone-blue)}.kanban-card-type[data-type=bug]{color:var(--p-danger-500)}.kanban-card-type[data-type=sub_task]{color:var(--kanban-cyan)}.kanban-card-priority[data-priority=highest]{color:var(--p-danger-500)}.kanban-card-priority[data-priority=high]{color:var(--kanban-orange)}.kanban-card-priority[data-priority=low],.kanban-card-priority[data-priority=lowest]{color:var(--kx-tone-blue)}.kanban-card-key{flex:none;font-weight:500;white-space:nowrap}.kanban-card-badges{flex:0 1 auto;overflow:hidden}.kanban-card-chip.kx-tag-sm{flex:0 1 auto;min-inline-size:40px;max-inline-size:100%;padding-inline:5px;gap:3px}.kanban-card-chip>svg{flex:none}@container kanban-lane (max-width: 238px){.kanban-card-badges{display:none}}.kanban-card-chip>span{min-inline-size:0;overflow:hidden;text-overflow:ellipsis}.kanban-card-chip>b{flex:none;font-weight:600}.kanban-points{flex:none;margin-inline-start:auto;min-inline-size:18px;padding:0 5px;box-sizing:border-box;border-radius:999px;background:var(--kx-surface-2);font-size:11px;font-weight:600;line-height:18px;text-align:center;font-variant-numeric:tabular-nums}.kanban-assignee{display:inline-grid;place-items:center;flex:none;inline-size:20px;block-size:20px;border-radius:50%;line-height:1;font-size:10px;font-weight:700}.kanban-card-meta>.kanban-assignee{margin-inline-start:auto}.kanban-card-meta>.kanban-points+.kanban-assignee{margin-inline-start:0}.kanban-assignee svg{inline-size:12px;block-size:12px}.kanban-tone-blue.kanban-tone-blue{color:var(--kx-tone-blue);background:color-mix(in srgb,var(--kx-tone-blue) 15%,transparent)}.kanban-tone-violet.kanban-tone-violet{color:var(--kx-tone-violet);background:color-mix(in srgb,var(--kx-tone-violet) 15%,transparent)}.kanban-tone-amber.kanban-tone-amber{color:var(--kx-tone-amber);background:color-mix(in srgb,var(--kx-tone-amber) 15%,transparent)}.kanban-tone-success.kanban-tone-success{color:var(--kanban-green);background:var(--kx-wash-success)}.kanban-tone-info.kanban-tone-info{color:var(--kanban-cyan);background:var(--kx-wash-info)}.kanban-card .kanban-card-menu{position:absolute;inset-block-start:6px;inset-inline-end:6px;box-sizing:border-box;inline-size:24px;block-size:24px;min-block-size:0;padding:0;border-radius:var(--kx-radius-6);background:var(--p-content-background);box-shadow:var(--kx-shadow-sm);cursor:grab;touch-action:none;opacity:0;transition:opacity var(--kanban-motion)}.kanban-card:hover .kanban-card-menu,.kanban-card .kanban-card-menu:focus-visible{opacity:1}@media(any-pointer:coarse){.kanban-card .kanban-card-menu{opacity:1}.kanban-card-title{padding-inline-end:24px}}.kanban-card-menu svg{inline-size:15px;block-size:15px}.kanban-board-viewport[data-moving=true] .kanban-card-menu{cursor:grabbing}.kanban-column-footer,.kanban-column-empty{text-align:center;font-size:13px;color:var(--p-text-muted-color)}.kanban-column-empty{display:flex;align-items:center;justify-content:center;gap:var(--kanban-quarter)}.kanban-column-empty svg{inline-size:var(--p-icon-size, 1rem);block-size:var(--p-icon-size, 1rem)}.kanban-column-footer p{margin:4px 0;overflow-wrap:anywhere}.kanban-column-empty{margin:0;padding:12px 8px}@media(prefers-reduced-motion:reduce){.kanban-card-menu,.kanban-card.kx-card,.kanban-board-viewport[data-moving=true] .kanban-row{transition:none}}.kanban-backlog{display:flex;flex-direction:column;flex:1;min-inline-size:0;min-block-size:0}.kanban-backlog-table{min-block-size:0;overflow:auto}.kanban-backlog-issue{display:flex;align-items:center;gap:var(--kanban-half);min-inline-size:0}button.kanban-backlog-title{display:flex;align-items:baseline;gap:var(--kanban-half);min-inline-size:0;padding:0;border:0;border-radius:var(--kx-radius-4);background:transparent;color:var(--p-text-color);font:inherit;font-size:13px;line-height:20px;text-align:start;cursor:pointer}button.kanban-backlog-title:hover .kanban-backlog-summary{color:var(--p-primary-color)}.kanban-backlog-key{flex:none;font-size:12px;font-weight:500;color:var(--p-text-muted-color)}.kanban-backlog-summary{font-weight:500;-webkit-line-clamp:1;line-clamp:1}.kanban-backlog-status{inline-size:9rem}.kanban-backlog-actions{inline-size:44px}.kanban-status-value,.kanban-priority-label,.kanban-person{display:inline-flex;align-items:center;gap:var(--kanban-half);min-inline-size:0;font-size:13px;white-space:nowrap}.kanban-status-value .kanban-column-signal{inline-size:7px;block-size:7px}.kanban-person>span:last-child{overflow:hidden;text-overflow:ellipsis}.kanban-empty-value{color:var(--kx-text-faint)}.kanban-backlog-pager{display:flex;align-items:center;justify-content:end;gap:8px;flex:none;padding-block:4px;border-block-start:1px solid var(--p-content-border-color)}.kanban-row-dialog{inline-size:min(26rem,calc(100% - 1rem))}.kanban-row-form{display:grid;gap:.75rem}.kanban-visually-hidden{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)}@media(max-width:40rem){button.kanban-backlog-title{display:grid;gap:2px}.kanban-backlog-status{inline-size:6.5rem}.kanban-backlog .kanban-backlog-secondary{display:none}}.kanban-glyph-sprite{position:absolute;inline-size:0;block-size:0;overflow:hidden}.kanban-glyph{flex:none;inline-size:1em;block-size:1em}";
function st(e) {
  if (Array.isArray(e)) return e;
  if (e === void 0 || Object.keys(e).length === 0) return [];
  throw new Error("Work returned an invalid collection.");
}
function Ss(e, t, n) {
  const a = ve([]), o = ve(), i = ve(), s = W(!1), r = W(!1), u = W(!1), f = on();
  let l = !1;
  function k() {
    f(), a.value = [], o.value = void 0, i.value = void 0, s.value = !1, r.value = !1, u.value = !1;
  }
  async function $(_ = !1) {
    const O = _ ? o.value : void 0;
    if (_ && (u.value || O === void 0)) return;
    const M = f();
    l = _, u.value = !0, i.value = void 0;
    try {
      const y = await e(O);
      if (!M()) return;
      const p = new Map((_ ? a.value : []).map((E) => [t(E), E]));
      for (const E of st(y.rows)) p.set(t(E), E);
      a.value = Array.from(p.values()), o.value = y.after, r.value = y.incomplete === !0, s.value = !0;
    } catch (y) {
      if (!M()) return;
      lt(y) && (a.value = [], o.value = void 0, s.value = !1, r.value = !1, n?.(y)), i.value = y;
    } finally {
      M() && (u.value = !1);
    }
  }
  return ot(k), { rows: a, after: o, error: i, pending: u, loaded: s, incomplete: r, reset: k, load: $, retry: () => $(l) };
}
const Ps = 20, Ms = ["description", "acceptance_criteria", "planning_goal"], Ca = ["title", "planning_name", "name", "description", "assignee", "priority", "story_points", "planning_sprint", "due_date"];
function $s(e) {
  return e.compiled;
}
function yr(e) {
  const t = e.values.title ?? e.values.planning_name ?? e.values.name;
  return typeof t == "string" && t ? t : e.key;
}
function Ts(e, t) {
  const n = e.processes.find((o) => o.id === e.item_types.find((i) => i.id === t.type)?.process), a = (o) => n?.states.find((i) => i.id === o)?.name ?? o.replaceAll("_", " ");
  return typeof t.state == "string" ? a(t.state) : Object.values(t.state).map(a).join(", ");
}
function kr(e, t, n = []) {
  const a = new Map(e.fields.map((i) => [i.code, i])), o = /* @__PURE__ */ new Set([...n, ...Ca, ...t?.fields ?? []]);
  return Array.from(o).flatMap((i) => {
    const s = a.get(i);
    return s && t?.fields.includes(i) ? [s] : [];
  });
}
function zs(e, t) {
  const n = e.item_types.find((i) => i.id === t.type), o = e.processes.find((i) => i.id === n?.process)?.states.find((i) => i.id === t.state)?.require;
  return kr(e, n, o).filter((i) => Object.hasOwn(t.value_states, i.code));
}
function Es(e) {
  return Ca.includes(e.code);
}
function Xt(e) {
  return e != null && e !== "" && (!Array.isArray(e) || e.length > 0);
}
function Is(e, t, n, a) {
  const o = t.access.write && st(t.transitions).find((f) => f.id === n && f.region === a);
  if (!o) return;
  const i = e.item_types.find((f) => f.id === t.item.type), r = e.processes.find((f) => f.id === i?.process)?.states.find((f) => f.id === o.to), u = new Set([...st(o.require), ...r?.require ?? []].filter((f) => !Xt(t.item.values[f])));
  return e.fields.filter((f) => u.has(f.code) && t.field_edit?.[f.code] !== "field_denied" && (t.field_edit?.[f.code] === "editable" || f.transition_only));
}
function wr(e, t) {
  if (t === "gate" && e.id !== "reject") return "Finish the required review before moving this issue.";
  if (t === "parallel") return "Complete the required workflow branches before moving this issue.";
  const n = e.when;
  if (n?.rel === "blocks" && n.dir === "inward" && n.where?.field === "category" && n.where.op === "nin" && n.where.value?.length === 2 && n.where.value.includes("completed") && n.where.value.includes("canceled")) {
    if (n.q === "some") return "Link an open blocker to use this transition.";
    if (n.q === "none") return "Resolve or remove open blockers before using this transition.";
  }
  return "The current workflow rules or destination capacity block this transition.";
}
function Rs(e, t) {
  if (!t.access.write) return [];
  const { type: n, state: a } = t.item, o = e.processes.find((l) => l.id === e.item_types.find((k) => k.id === n)?.process), i = st(o?.transitions), s = st(t.transitions).filter((l) => !i.some((k) => k.id === l.id && k.preparer)), r = s.map((l) => ({ edge: l }));
  if (!o) return r;
  const u = new Set(o.states.flatMap(({ run: l }) => [l?.on_pass, l?.on_fail, l?.on_cancel, l?.on_exhausted])), f = typeof a == "string" ? [[void 0, a]] : Object.entries(a);
  for (const [l, k] of f) {
    const $ = o.states.find((_) => _.id === k)?.kind;
    for (const _ of i)
      _.preparer || _.people === !1 || _.people !== !0 && (_.auto || u.has(_.id)) || !_.any && !st(_.from).includes(k) || s.some((M) => M.id === _.id && M.region === l) || r.push({ edge: { ..._, region: l }, reason: wr(_, $) });
  }
  return r;
}
function As(e, t, n) {
  const a = {}, o = [];
  for (const i of n) {
    const s = t[i];
    JSON.stringify(s) !== JSON.stringify(e[i]) && (Xt(s) ? a[i] = s : Xt(e[i]) && o.push(i));
  }
  return { ...Object.keys(a).length ? { values: a } : {}, ...o.length ? { clear: o } : {} };
}
class Sa extends Ke {
  constructor(t, n) {
    super({ code: t?.code ?? n, retryable: !1 }, 200), this.finding = t;
  }
}
function xr(e) {
  const t = e.outcomes.find((n) => n.rolled_back || !["applied", "unchanged"].includes(n.status));
  if (t || !e.applied && !e.outcomes.length) {
    const n = e.outcomes.find((a) => a.findings?.length && !a.rolled_back) ?? t;
    throw new Sa(n?.findings?.[0], n?.status);
  }
  return e;
}
const On = {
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
function Ls(e, t) {
  const n = ct(e), a = n.code, o = e instanceof Sa && t?.fields.find((s) => s.code === e.finding?.field), i = a && Object.hasOwn(On, a) ? On[a] : n.message;
  return { code: a, message: o ? `${o.title}. ${i}` : i };
}
class Os {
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
function _r(e) {
  if (e && typeof e == "object" && "kind" in e && "id" in e) return e;
}
function Vn(e) {
  const t = typeof e == "string" ? { kind: "user", id: e } : _r(e);
  if (t?.id && (t.kind === "user" || t.kind === "group")) return { type: t.kind, id: t.id };
}
function Cr(e) {
  const t = qa(/* @__PURE__ */ new Map()), n = (o) => o.type + ":" + o.id, a = /* @__PURE__ */ new Set();
  return se(e, async (o) => {
    const i = /* @__PURE__ */ new Map();
    for (const r of o.flatMap((u) => Array.isArray(u) ? u : [u])) {
      const u = Vn(r);
      u && !t.has(n(u)) && !a.has(n(u)) && i.set(n(u), u);
    }
    const s = Array.from(i.keys());
    for (const r of s) a.add(r);
    for (let r = 0; r < s.length; r += 50) {
      const u = s.slice(r, r + 50);
      try {
        const { data: f } = await Yn.post("/api/v1/principals/resolve", { refs: u.map((l) => i.get(l)) });
        if (!f?.success || !Array.isArray(f.principals)) continue;
        for (const l of f.principals)
          u.includes(n(l)) && l.label && l.label !== l.id && t.set(n(l), l.label);
      } catch {
      } finally {
        for (const f of u) a.delete(f);
      }
    }
  }, { immediate: !0 }), (o) => {
    const i = Vn(o);
    return i ? t.get(n(i)) : void 0;
  };
}
const Pa = Symbol("kanban-markdown");
function Sr(e) {
  Ba(Pa, e);
}
function Vs() {
  const e = Tt(Pa);
  if (!e) throw new Error("Markdown content renders inside the Kanban page.");
  return e;
}
function Pr(e, t, n, a = !1, o) {
  return e.boardRead(t, "get", {
    item: { id: n },
    ...a ? { include: ["transitions"] } : {},
    ...o === void 0 ? {} : { min_seq: o }
  });
}
async function qs(e, t, n) {
  return Mr(await e.boardRead(t, "query", n));
}
function Mr(e, t = !1) {
  if (e.reindexing || e.incomplete && !t) throw new Ke({ code: "work_read_incomplete" }, 503);
  return { rows: e.items, after: e.after, incomplete: e.incomplete };
}
function Bs(e, t, n) {
  return e.boardRead(t, "apply", { ...n, mode: "atomic" }).then(xr);
}
const $r = {
  key: 1,
  class: "kanban-plugin-state",
  role: "status"
}, Tr = {
  key: 4,
  class: "kanban-plugin-state",
  role: "status"
}, zr = /* @__PURE__ */ Ne({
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
    const a = Ze(() => import("./SprintsPanel-DnovSTqW.js")), o = Ze(() => import("./SearchPanel-58ckND5S.js")), i = e, s = n, r = W(), u = W(!1), f = W(!1), l = W(), k = Y(() => i.role === "sprints" ? "Sprints" : "Search"), $ = Y(() => i.schema.plugins?.some((y) => y.active && y.plugin === (i.role === "sprints" ? nn : fa)));
    t({ refresh: () => l.value?.refresh() });
    const _ = Y(() => {
      const y = i.placement;
      if (y?.slot === "board_panel" && y.target === "board:" + i.role && i.board.access[y.access] && i.schema.plugins?.some((p) => p.active && p.plugin === y.plugin)) return y.tag;
    });
    se(_, async (y, p, E) => {
      let F = !0;
      if (E(() => {
        F = !1;
      }), r.value = void 0, f.value = !1, u.value = !!y, !!y)
        try {
          await Jn(y), F && (r.value = y);
        } catch {
          F && (f.value = !0);
        } finally {
          F && (u.value = !1);
        }
    }, { immediate: !0 });
    function O(y) {
      typeof y.detail?.itemId == "string" && y.detail.itemId && s("open", y.detail.itemId);
    }
    function M(y) {
      const p = y.detail?.seq;
      s("changed", typeof p == "number" && Number.isSafeInteger(p) && p >= 0 ? p : void 0);
    }
    return (y, p) => r.value && !f.value ? (b(), G(Un(r.value), {
      key: 0,
      "^board-id": e.board.board_id,
      "^can-write": String(e.board.access.write),
      onIssueOpen: O,
      onBoardChanged: M,
      onError: p[0] || (p[0] = (E) => f.value = !0)
    }, null, 40, ["^board-id", "^can-write"])) : u.value ? (b(), z("p", $r, "Loading " + he(k.value) + "…", 1)) : $.value && e.role === "sprints" ? (b(), G(c(a), {
      key: 2,
      ref_key: "panel",
      ref: l,
      board: e.board,
      schema: e.schema,
      work: e.work,
      sequence: e.sequence,
      onOpen: p[1] || (p[1] = (E) => s("open", E)),
      onChanged: p[2] || (p[2] = (E) => s("changed", E)),
      onDenied: p[3] || (p[3] = (E) => s("denied", E))
    }, null, 8, ["board", "schema", "work", "sequence"])) : $.value ? (b(), G(c(o), {
      key: 3,
      ref_key: "panel",
      ref: l,
      board: e.board,
      schema: e.schema,
      work: e.work,
      sequence: e.sequence,
      onOpen: p[4] || (p[4] = (E) => s("open", E)),
      onDenied: p[5] || (p[5] = (E) => s("denied", E))
    }, null, 8, ["board", "schema", "work", "sequence"])) : (b(), z("p", Tr, he(k.value) + " " + he(f.value ? "is temporarily unavailable." : "is not enabled for this board."), 1));
  }
}), qn = "/work-kanban", Ma = ["board", "backlog", "sprints", "search"];
function Bn(e) {
  if (e)
    try {
      const t = decodeURIComponent(e);
      if (t !== "." && t !== ".." && !/[/\\\s?#]/u.test(t)) return t;
    } catch {
      return;
    }
}
function Er(e) {
  if (!e) return { tab: "board" };
  const [t, n, ...a] = e.split("/"), o = Bn(n);
  if (t !== "board" || !o) return;
  const i = Ma.find((u) => u !== "board" && u === a[0]) ?? "board", s = i === "board" ? a : a.slice(1);
  if (!s.length) return { board: o, tab: i };
  const r = Bn(s[1]);
  if (s.length === 2 && s[0] === "issue" && r) return { board: o, tab: i, issue: r };
}
function nt({ board: e, tab: t, issue: n }) {
  if (!e) return "";
  const a = "board/" + encodeURIComponent(e), o = t === "board" ? a : a + "/" + t;
  return n ? o + "/issue/" + encodeURIComponent(n) : o;
}
function Nn(e, t) {
  return nt({ board: e, tab: "board", issue: t });
}
function Fn(e, t) {
  const n = Er(e);
  return n?.issue && n.tab === "board" && t && t.board === n.board ? { ...n, tab: t.tab } : n;
}
function Wn(e, t, n) {
  return { board: t, tab: n.includes(e.tab) ? e.tab : "board" };
}
function Ir(e) {
  const t = nt({ board: e.board, tab: e.tab });
  return { path: t, back: { within: t } };
}
const Rr = {
  class: "kanban-glyph-sprite",
  "aria-hidden": "true",
  focusable: "false"
}, Ar = ["id"], Lr = /* @__PURE__ */ Ne({
  __name: "GlyphSprite",
  setup(e) {
    return (t, n) => (b(), z("svg", Rr, [
      (b(!0), z($e, null, Fe(c(mo), (a) => (b(), z("symbol", {
        id: c(ya)(a),
        key: a,
        viewBox: "0 0 24 24"
      }, [
        J(c(qe), {
          icon: a,
          width: "24",
          height: "24"
        }, null, 8, ["icon"])
      ], 8, Ar))), 128))
    ]));
  }
}), Or = {
  key: 0,
  class: "kx-system-tab-count"
}, Vr = /* @__PURE__ */ Ne({
  __name: "SystemTabs",
  props: {
    value: {},
    label: {},
    items: {}
  },
  emits: ["update:value"],
  setup(e) {
    return (t, n) => (b(), G(c(Xa), {
      class: "kx-system-tabs",
      "data-kx-separator": "surface",
      value: e.value,
      "onUpdate:value": n[0] || (n[0] = (a) => t.$emit("update:value", String(a)))
    }, {
      default: Ie(() => [
        J(c(Ga), {
          pt: { tabList: { "aria-label": e.label } }
        }, {
          default: Ie(() => [
            (b(!0), z($e, null, Fe(e.items, (a) => (b(), G(c(Ya), Kn({
              key: a.value,
              value: a.value
            }, { ref_for: !0 }, a.controls ? { "aria-controls": a.controls } : {}), {
              default: Ie(() => [
                at(he(a.label), 1),
                a.count !== void 0 ? (b(), z("b", Or, he(a.count), 1)) : U("", !0)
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
}), qr = { class: "kanban-chrome" }, Br = { class: "kx-head kanban-head" }, Nr = { class: "kx-head-icon" }, Fr = { class: "kx-head-text" }, Wr = { class: "kanban-board-picker-actions" }, jr = {
  key: 0,
  role: "alert"
}, Dr = ["title"], Hr = { class: "kx-head-actions kanban-actions" }, Ur = /* @__PURE__ */ Ne({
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
    const n = e, a = t, o = W(), i = W(!1);
    se(() => n.refreshing, ($, _, O) => {
      if (i.value = !1, !$) return;
      const M = setTimeout(() => {
        i.value = !0;
      }, 200);
      O(() => clearTimeout(M));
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
    function k($) {
      const _ = Ma.find((O) => O === $);
      _ && a("tab", _);
    }
    return ($, _) => (b(), z("div", qr, [
      Q("header", Br, [
        Q("div", Nr, [
          J(c(qe), {
            icon: "tabler:layout-kanban",
            "aria-hidden": "true"
          })
        ]),
        Q("div", Fr, [
          _[6] || (_[6] = Q("h1", { class: "kanban-visually-hidden" }, "Kanban", -1)),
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
            "onUpdate:modelValue": _[3] || (_[3] = (O) => typeof O == "string" && a("select", O))
          }, {
            dropdownicon: Ie(() => [
              J(c(qe), {
                icon: "tabler:selector",
                "aria-hidden": "true"
              })
            ]),
            footer: Ie(() => [
              Q("div", Wr, [
                e.pageError ? (b(), z("small", jr, he(e.pageError), 1)) : U("", !0),
                e.hasMore ? (b(), G(c(Oe), {
                  key: 1,
                  type: "button",
                  size: "small",
                  text: "",
                  loading: e.paging,
                  label: e.pageError ? "Retry loading boards" : "Load more boards",
                  onClick: _[0] || (_[0] = pt((O) => a("loadMore"), ["stop"]))
                }, null, 8, ["loading", "label"])) : U("", !0),
                J(c(Oe), {
                  type: "button",
                  size: "small",
                  text: "",
                  label: "New board",
                  onClick: pt(f, ["stop"])
                }, {
                  icon: Ie(() => [
                    J(c(qe), {
                      icon: "tabler:plus",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                }),
                e.active ? (b(), G(c(Oe), {
                  key: 2,
                  type: "button",
                  size: "small",
                  text: "",
                  severity: "secondary",
                  label: "Copy board link",
                  onClick: _[1] || (_[1] = pt((O) => l("board"), ["stop"]))
                }, {
                  icon: Ie(() => [
                    J(c(qe), {
                      icon: "tabler:link",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                })) : U("", !0),
                e.issueOpen ? (b(), G(c(Oe), {
                  key: 3,
                  type: "button",
                  size: "small",
                  text: "",
                  severity: "secondary",
                  label: "Copy issue link",
                  onClick: _[2] || (_[2] = pt((O) => l("issue"), ["stop"]))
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
          }, he(s.value), 9, Dr)
        ]),
        Q("div", Hr, [
          e.active && e.tab === "board" ? (b(), G(c(Oe), {
            key: 0,
            class: "kanban-icon-action",
            type: "button",
            text: "",
            severity: "secondary",
            "aria-label": "Compact card density",
            "aria-pressed": e.compact,
            title: e.compact ? "Show standard cards" : "Show compact cards",
            onClick: _[4] || (_[4] = (O) => a("density"))
          }, {
            icon: Ie(({ class: O }) => [
              J(c(qe), {
                icon: e.compact ? "tabler:layout-list" : "tabler:layout-rows",
                class: Qe(O),
                "aria-hidden": "true"
              }, null, 8, ["icon", "class"])
            ]),
            _: 1
          }, 8, ["aria-pressed", "title"])) : U("", !0),
          gt($.$slots, "filters"),
          e.active ? (b(), G(c(Oe), {
            key: 1,
            type: "button",
            text: "",
            severity: "secondary",
            class: "kanban-icon-action",
            "aria-label": "Refresh issues",
            title: "Refresh issues",
            loading: i.value,
            disabled: e.refreshing,
            onClick: _[5] || (_[5] = (O) => a("refresh"))
          }, {
            icon: Ie(({ class: O }) => [
              J(c(qe), {
                icon: "tabler:refresh",
                class: Qe(O),
                "aria-hidden": "true"
              }, null, 8, ["class"])
            ]),
            _: 1
          }, 8, ["loading", "disabled"])) : U("", !0),
          gt($.$slots, "create-issue")
        ])
      ]),
      J(Vr, {
        class: "kanban-tabs",
        value: e.tab ?? "",
        label: "Work views",
        items: n.tabs.map((O) => ({ value: O, label: r[O], controls: e.panel })),
        "onUpdate:value": k
      }, null, 8, ["value", "items"])
    ]));
  }
});
class Ot {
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
function Vt(e, t) {
  const n = ["board", "backlog"], a = t && an(e?.extensions, t), o = new Set(e?.plugins?.filter((i) => i.active).map((i) => i.plugin));
  for (const [i, s] of [["sprints", nn], ["search", fa]])
    (a?.some((u) => u.slot === "board_panel" && u.target === "board:" + i && o.has(u.plugin)) || o.has(s)) && n.push(i);
  return n;
}
const Kr = 3;
function Jr(e, t, n, a) {
  let o = new Ot(t.boards), i, s;
  const r = on(), u = ve([]), f = ve(), l = ve(), k = ve(), $ = ve(), _ = W(!1), O = ve(), M = W(!1), y = W(!1), p = ve(), E = W(!0), F = Y(() => Vt(l.value, f.value?.access)), de = /* @__PURE__ */ new Map();
  function X() {
    const q = f.value?.board_id;
    if (!(!q || !l.value))
      for (de.delete(q), de.set(q, { board: f.value, schema: l.value, readView: k.value }); de.size > Kr; ) de.delete(de.keys().next().value);
  }
  function ee() {
    u.value = o.boards, E.value = o.hasMore;
  }
  function te(q) {
    s !== q && (i?.(), s = q, i = q ? a(q, () => Se(!0, q)) : void 0);
  }
  function Te() {
    f.value = void 0, l.value = void 0, k.value = void 0, $.value = void 0, te();
  }
  async function Se(q = !1, ce) {
    const N = e.value, be = r();
    if (!N) {
      Te();
      return;
    }
    const I = ce ?? N.board, j = I !== f.value?.board_id || !f.value, Z = j && !q && I ? de.get(I) : void 0;
    j && (X(), Te()), Z && (f.value = Z.board, l.value = Z.schema, k.value = Z.readView, te(Z.board.board_id), N.board !== Z.board.board_id && n({ path: nt(Wn(N, Z.board.board_id, Vt(Z.schema, Z.board.access))) })), M.value = !1, O.value = void 0, _.value = !0;
    const ge = q ? new Ot(t.boards) : o;
    let d;
    const h = N.tab === "board" || N.tab === "backlog" ? N.tab : void 0, x = ge.resolve(I);
    function H(ae, ye) {
      if (!j || Z || !h) return;
      const ie = ye(ua(h)), we = ie.then((xe) => {
        if (be() && e.value?.tab === h) return Zi(t, h, xe);
      });
      return ie.catch(() => {
      }), we.catch(() => {
      }), { board: ae, tab: h, view: ie, page: we };
    }
    const L = I ? t.schema(I) : void 0, D = I && (j && !Z || q) ? Ut(t, I) : void 0, me = I && D ? H(I, D) : void 0;
    L?.catch(() => {
    });
    try {
      if (d = await x, !be()) return;
      if (o = ge, ee(), !d) {
        I && de.delete(I), Te(), M.value = !!I;
        return;
      }
      if (d.status && d.status !== "ready") {
        te(), f.value = d, l.value = void 0, k.value = void 0;
        return;
      }
      const ae = L ?? t.schema(d.board_id), ye = D ?? (j && !Z || q ? Ut(t, d.board_id) : k.value);
      $.value = me ?? (ye && H(d.board_id, ye)), te(d.board_id);
      const ie = await ae;
      if (!be()) return;
      if (k.value = ye, f.value = d, l.value = ie, !Z && (!N.board || ce && N.board !== d.board_id)) {
        const we = Wn(N, d.board_id, Vt(ie, d.access));
        n({ path: nt(we) });
      }
    } catch (ae) {
      if (!be()) return;
      lt(ae) ? (I && de.delete(I), Te(), d && ae instanceof Ke && ae.status !== 401 ? o.remove(d.board_id) : o = new Ot(t.boards), ee(), M.value = !0) : O.value = ae;
    } finally {
      be() && (_.value = !1);
    }
  }
  async function Re() {
    if (y.value) return;
    const q = o;
    y.value = !0, p.value = void 0;
    try {
      await q.loadMore(), o === q && ee();
    } catch (ce) {
      o === q && (p.value = ce);
    } finally {
      y.value = !1;
    }
  }
  se([() => e.value?.board, () => !!e.value], ([q, ce]) => {
    (!ce || !f.value || q !== f.value.board_id) && Se();
  }, { immediate: !0 }), ot(() => {
    r(), i?.();
  });
  function Le(q) {
    !f.value || !F.value.includes(q) || n({ path: nt({ board: f.value.board_id, tab: q }) });
  }
  function ke(q, ce = f.value?.board_id) {
    ce && e.value && n({ path: Nn(ce, q) });
  }
  let Pe;
  se(e, (q, ce) => {
    Pe = ce;
  }, { flush: "sync" });
  function ze() {
    const q = e.value;
    if (!q?.issue) return;
    const ce = Ir(q);
    n(Pe && !Pe.issue && nt(Pe) === ce.path ? ce : { path: ce.path });
  }
  function le() {
    const q = f.value, ce = e.value;
    if (!q || !ce) return;
    const N = { ...ce, board: q.board_id };
    return {
      board: `${qn}/${nt({ ...N, issue: void 0 })}`,
      issue: N.issue ? `${qn}/${Nn(q.board_id, N.issue)}` : void 0
    };
  }
  return {
    boards: u,
    board: f,
    schema: l,
    firstView: $,
    readView: k,
    allowedTabs: F,
    loading: _,
    error: O,
    missing: M,
    paging: y,
    pagingError: p,
    hasMore: E,
    refresh: Se,
    loadMore: Re,
    openTab: Le,
    openIssue: ke,
    closeIssue: ze,
    links: le,
    select: (q) => q !== f.value?.board_id ? Se(!1, q) : void 0,
    created: (q) => Se(!0, q)
  };
}
const Yr = ["data-issue-full", "data-issue-open"], Gr = ["inert"], Xr = ["id", "aria-label"], Zr = {
  key: 0,
  class: "kanban-copy-status",
  role: "status"
}, Qr = {
  key: 1,
  class: "kanban-notice kx-notice error",
  role: "alert"
}, es = {
  key: 2,
  class: "kanban-notice",
  role: "status"
}, ts = {
  key: 3,
  class: "kanban-notice",
  role: "status"
}, ns = {
  key: 4,
  class: "kanban-views"
}, as = {
  key: 5,
  class: "kanban-notice",
  role: "status"
}, is = {
  key: 0,
  class: "kanban-notice",
  role: "status"
}, os = {
  key: 0,
  class: "kanban-visually-hidden",
  role: "status"
}, Ns = /* @__PURE__ */ Ne({
  __name: "KanbanPage",
  setup(e) {
    const t = Ze(() => import("./CreateIssue-Jz1ZAXW0.js")), n = Ze(() => import("./FieldControl-CH3wNdhA.js")), a = () => import("./IssueDrawer-GZPs2MgI.js"), o = Ze(a), i = Ze(() => import("./NewBoardDialog-DTmzlfnv.js")), s = Vi(), r = Zt(), u = qi(), f = W(), l = Y((C) => {
      const S = Fn(f.value ?? s.value.route, C);
      return S?.board === C?.board && S?.tab === C?.tab && S?.issue === C?.issue ? C : S;
    });
    se(() => s.value.route, () => {
      f.value = void 0;
    }, { flush: "sync" });
    function k(C) {
      const S = Fn(C.path, l.value);
      S?.board && (S.board === l.value?.board || S.board === N.value?.board_id) && (f.value = C.path), u("navigate", C);
    }
    const $ = no((C) => Yn.request(C)), _ = W(!1), O = W(!1), M = W(!1), y = W(), p = W(""), E = W(!1), F = W(!1), de = W(), X = W(), ee = W(), te = W(), Te = W(), Se = W(), Re = Y(() => {
      const C = Se.value?.openedItem;
      return C?.id === l.value?.issue ? C?.state : void 0;
    }), Le = W(), ke = W(), Pe = ve(), ze = Y(() => Pe.value?.item === l.value?.issue ? Pe.value?.plan : void 0);
    let le;
    const q = Jr(l, $, k, (C, S) => {
      const R = xa(async (re) => {
        if (re.revalidate && (await S(), await Je()), le !== R || !D.value) return;
        const pe = Math.max(
          ke.value ?? 0,
          re.minSeq ?? 0,
          re.revalidate ? be.value?.as_of ?? 0 : 0
        ) || void 0;
        re.revalidate && ke.value === pe && Se.value?.refresh(pe), ke.value = pe, await Te.value?.refresh({ ...re, minSeq: pe });
      });
      le = R;
      const ne = _a(C, R);
      return () => {
        ne(), R.stop(), le === R && (le = void 0, ke.value = void 0, Pe.value = void 0);
      };
    }), { boards: ce, board: N, schema: be, firstView: I, readView: j, allowedTabs: Z, loading: ge, error: d, missing: h, hasMore: x, paging: H, pagingError: L } = q, D = Y(() => !!l.value && N.value?.board_id === l.value.board && !!be.value), me = Y(() => l.value && !Z.value.includes(l.value.tab) ? l.value.tab : void 0), ae = W(), ye = Y(() => D.value && (l.value?.issue || ae.value === N.value?.board_id) ? N.value?.board_id : void 0), ie = ve(), we = Y(() => ie.value?.board === l.value?.board && ie.value?.item.id === l.value?.issue ? ie.value : void 0);
    let xe, Ae;
    function _e() {
      clearTimeout(Ae), Ae = void 0;
    }
    function Be(C) {
      if (_e(), l.value?.issue) return;
      const S = N.value?.board_id;
      a().catch(() => {
      }), Ae = setTimeout(() => w(C, S), 80);
    }
    ot(_e), se(() => l.value?.tab, _e);
    function w(C, S = N.value?.board_id) {
      if (!S || S !== N.value?.board_id) return;
      const R = N.value.access.write;
      if (xe?.board === S && xe.issue === C && xe.writable === R && xe.sequence === ke.value) return;
      const ne = Pr($, S, C, R, ke.value), re = { board: S, issue: C, writable: R, sequence: ke.value, result: ne };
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
      N.value && (ie.value = { board: N.value.board_id, item: C, assignee: S }), A(C.id);
    }
    se([ye, () => l.value?.issue], ([C, S]) => {
      C && S ? w(S, C) : (_e(), ie.value = void 0);
    }, { flush: "sync" }), se(() => N.value?.board_id, () => {
      xe = void 0;
    }), se(() => D.value && N.value?.board_id, (C, S, R) => {
      if (!C) return;
      const ne = ee.value?.ownerDocument.defaultView;
      if (!ne?.requestIdleCallback) return;
      let re = 0, pe = !0;
      const et = ne.requestAnimationFrame(() => {
        re = ne.requestIdleCallback(() => {
          a().then(() => {
            pe && (ae.value = C);
          }, () => {
          });
        }, { timeout: 600 });
      });
      R(() => {
        pe = !1, ne.cancelAnimationFrame(et), ne.cancelIdleCallback(re);
      });
    });
    const fe = /* @__PURE__ */ new Map();
    se(() => N.value?.board_id, () => fe.clear()), Sr({
      board: Y(() => N.value?.board_id),
      schema: be,
      resolve(C) {
        const S = N.value?.board_id;
        if (!S) return Promise.reject(new Error("No board is open."));
        let R = fe.get(C);
        return R || (R = $.boardRead(S, "get", { item: { key: C } }).then((ne) => ne.item.id), R.catch(() => fe.delete(C)), fe.set(C, R)), R;
      }
    });
    const Me = Y(() => N.value ? an(be.value?.extensions, N.value.access) : []), De = Y(() => Me.value.find((C) => C.slot === "board_panel" && C.target === "board:" + l.value?.tab));
    se(l, () => {
      F.value = !1, p.value = "";
    }), se(() => l.value?.issue, (C) => {
      C !== Pe.value?.item && (Pe.value = void 0);
    });
    let je;
    se(() => l.value?.issue, (C, S) => {
      if (C && !S) {
        const R = ee.value?.getRootNode(), ne = R instanceof ShadowRoot || R instanceof Document ? R.activeElement : void 0;
        ne instanceof HTMLElement && ee.value?.contains(ne) && (je = ne);
      } else if (!C) {
        const R = je;
        je = void 0, Je(() => {
          R?.isConnected && R.focus({ preventScroll: !0 });
        });
      }
    }, { flush: "sync" }), se(() => N.value?.board_id, () => {
      M.value = !1, y.value = void 0;
    });
    let He = !1;
    ra(() => {
      He && (le ? We(void 0, !0) : q.refresh(!0)), He = !0;
    });
    function We(C, S = !1) {
      le?.invalidate(C, S);
    }
    function v() {
      le ? We(void 0, !0) : q.refresh(!0), Le.value?.refresh();
    }
    function g(C) {
      lt(C) && We(void 0, !0);
    }
    function m({ detail: C, plan: S }) {
      Pe.value = { item: C.item.id, plan: S }, K(C.item);
    }
    function T(C) {
      const { id: S, key: R, type: ne, state: re, version: pe } = C;
      return { id: S, key: R, type: ne, state: re, version: pe, values: { title: yr(C) } };
    }
    function V(C, S) {
      We(S), A(C);
    }
    function B() {
      y.value = N.value?.board_id, M.value = !0;
    }
    function ue() {
      O.value = !0, _.value = !0;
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
    return (C, S) => (b(), z("section", {
      ref_key: "surface",
      ref: de,
      class: "kanban-page",
      "aria-label": "Kanban",
      "data-issue-full": F.value,
      "data-issue-open": !!(Se.value && l.value?.issue)
    }, [
      J(Ur, {
        boards: c(ce),
        active: c(N),
        summary: Te.value?.boardSummary,
        tab: l.value?.tab,
        tabs: c(Z),
        panel: c(r),
        "has-more": c(x),
        paging: c(H),
        "page-error": c(L) ? c(ct)(c(L)).message : void 0,
        "issue-open": !!l.value?.issue,
        compact: E.value,
        refreshing: c(ge),
        onSelect: c(q).select,
        onLoadMore: c(q).loadMore,
        onCreate: ue,
        onCopy: oe,
        onTab: c(q).openTab,
        onDensity: S[1] || (S[1] = (R) => E.value = !E.value),
        onRefresh: v
      }, Hn({ _: 2 }, [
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
        D.value && c(N) && c(be) && c(N).access.write ? {
          name: "create-issue",
          fn: Ie(() => [
            J(c(Oe), {
              type: "button",
              label: "Create issue",
              onClick: B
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
            y.value === c(N).board_id ? (b(), G(c(t), {
              visible: M.value,
              "onUpdate:visible": S[0] || (S[0] = (R) => M.value = R),
              key: c(N).board_id,
              board: c(N),
              schema: c(be),
              work: c($),
              onCreated: V,
              onDenied: g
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
            p.value && !l.value?.issue ? (b(), z("div", Zr, he(p.value), 1)) : U("", !0),
            c(d) ? (b(), z("div", Qr, [
              J(c(qe), {
                icon: "tabler:alert-circle",
                "aria-hidden": "true"
              }),
              Q("span", null, he(c(ct)(c(d)).message), 1),
              J(c(Oe), {
                label: "Retry",
                text: "",
                size: "small",
                onClick: S[2] || (S[2] = (R) => c(le) ? v() : c(q).refresh(!0))
              })
            ])) : U("", !0),
            l.value ? c(h) ? (b(), z("div", ts, "This board is no longer available in Kanban.")) : !D.value && c(ge) ? (b(), z("div", ns, [
              J(sa, {
                variant: l.value.tab === "board" ? "board" : "rows",
                label: "Loading boards…",
                compact: E.value
              }, null, 8, ["variant", "compact"])
            ])) : c(N) && !c(be) && !c(d) ? (b(), z("div", as, [
              S[8] || (S[8] = at(" Work has not finished setting up this board. ", -1)),
              J(c(Oe), {
                label: "Retry",
                text: "",
                size: "small",
                onClick: S[3] || (S[3] = (R) => c(q).refresh(!0))
              })
            ])) : !c(N) && !c(d) ? (b(), G(Ht, {
              key: 6,
              role: "status",
              icon: "tabler:layout-kanban",
              title: "No Kanban boards are available.",
              cta: "New board",
              "cta-icon": "tabler:plus",
              onCta: ue
            })) : D.value && l.value && c(N) && c(be) ? (b(), z($e, { key: 7 }, [
              (b(), G(Bt, { max: 3 }, [
                (b(), G(c(hr), {
                  ref_key: "views",
                  ref: Te,
                  key: c(N).board_id,
                  board: c(N),
                  schema: c(be),
                  route: l.value,
                  work: c($),
                  "first-view": c(I),
                  "read-view": c(j),
                  sequence: ke.value,
                  "field-control": c(n),
                  "use-principal-names": c(Cr),
                  invalidate: We,
                  compact: E.value,
                  "filter-host": te.value,
                  "open-issue-state": Re.value,
                  onOpenIssue: K,
                  onMoveForm: m,
                  onPrefetchIssue: Be,
                  onCancelPrefetch: _e
                }, null, 8, ["board", "schema", "route", "work", "first-view", "read-view", "sequence", "field-control", "use-principal-names", "compact", "filter-host", "open-issue-state"]))
              ], 1024)),
              me.value ? (b(), z("div", is, he(me.value === "sprints" ? "Sprints" : "Search") + " is not enabled for this board. ", 1)) : (b(), G(Bt, {
                key: c(N).board_id,
                max: 2
              }, [
                l.value.tab === "sprints" || l.value.tab === "search" ? (b(), G(zr, {
                  ref_key: "plugin",
                  ref: Le,
                  key: l.value.tab,
                  role: l.value.tab,
                  board: c(N),
                  schema: c(be),
                  work: c($),
                  sequence: ke.value,
                  placement: De.value,
                  onOpen: A,
                  onChanged: We,
                  onDenied: g
                }, null, 8, ["role", "board", "schema", "work", "sequence", "placement"])) : U("", !0)
              ], 1024))
            ], 64)) : U("", !0) : (b(), z("div", es, "This Kanban link is not valid."))
          ], 8, Xr)
        ], 8, Gr),
        l.value?.issue ? (b(), z("div", os, he(p.value), 1)) : U("", !0),
        D.value && l.value && c(N) && c(be) ? (b(), z($e, { key: 1 }, [
          ye.value ? (b(), G(c(o), {
            ref_key: "drawer",
            ref: Se,
            key: ye.value,
            board: c(N),
            schema: c(be),
            work: c($),
            surface: X.value,
            "initial-issue": P,
            issue: l.value.issue,
            "summary-item": we.value?.item,
            "summary-assignee": we.value?.assignee,
            sequence: ke.value,
            "planned-move": ze.value,
            "full-page": F.value,
            "copy-status": p.value,
            onClose: c(q).closeIssue,
            onOpen: A,
            onChanged: We,
            onDenied: g,
            onCopy: S[4] || (S[4] = (R) => oe("issue")),
            onMoveFinished: S[5] || (S[5] = (R) => Pe.value = void 0),
            onFullPage: S[6] || (S[6] = (R) => F.value = R)
          }, {
            extensions: Ie(({ issue: R }) => [
              J(c(gr), {
                board: c(N).board_id,
                item: T(R),
                placements: Me.value
              }, null, 8, ["board", "item", "placements"])
            ]),
            _: 1
          }, 8, ["board", "schema", "work", "surface", "issue", "summary-item", "summary-assignee", "sequence", "planned-move", "full-page", "copy-status", "onClose"])) : U("", !0)
        ], 64)) : U("", !0)
      ], 512),
      J(Lr),
      O.value ? (b(), G(c(i), {
        key: 0,
        visible: _.value,
        "onUpdate:visible": S[7] || (S[7] = (R) => _.value = R),
        work: c($),
        onCreated: c(q).created
      }, null, 8, ["visible", "work", "onCreated"])) : U("", !0)
    ], 8, Yr));
  }
});
export {
  pa as A,
  Pr as B,
  st as C,
  As as D,
  Is as E,
  on as F,
  Vs as G,
  eo as H,
  _s as I,
  Ke as J,
  Os as K,
  ct as L,
  xr as M,
  Ht as N,
  Mr as O,
  ws as P,
  _o as Q,
  da as R,
  Cn as S,
  xs as W,
  Ns as _,
  Xt as a,
  Ls as b,
  $s as c,
  Bs as d,
  _r as e,
  kr as f,
  Cr as g,
  Vr as h,
  Ps as i,
  yo as j,
  qn as k,
  Nn as l,
  lt as m,
  Kt as n,
  Jt as o,
  Cs as p,
  qs as q,
  Ms as r,
  Ts as s,
  yr as t,
  Ss as u,
  zs as v,
  Es as w,
  Rs as x,
  So as y,
  sa as z
};
