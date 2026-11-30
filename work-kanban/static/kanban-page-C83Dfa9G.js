import Ma from "primevue/config";
import Ta from "primevue/contextmenu";
import Hn from "primevue/menu";
import $a from "primevue/portal";
import { renderSlot as gt, createCommentVNode as K, h as Nt, Teleport as zt, ref as q, inject as Et, onMounted as jn, onUnmounted as za, watch as se, createApp as Ea, defineComponent as Ne, openBlock as m, createElementBlock as E, createElementVNode as ee, createVNode as J, unref as l, toDisplayString as ke, createTextVNode as it, createBlock as X, createSlots as Dn, withCtx as Ee, normalizeClass as Qe, Fragment as $e, renderList as Fe, computed as Z, onErrorCaptured as Ia, resolveDynamicComponent as Un, mergeProps as Kn, shallowRef as de, onScopeDispose as rt, nextTick as Ke, useId as en, normalizeStyle as dt, isMemoSame as Ra, withDirectives as bt, vShow as Ct, withModifiers as vt, defineAsyncComponent as tt, onDeactivated as Aa, onActivated as La, KeepAlive as Ft, shallowReactive as Oa, provide as Va } from "vue";
import Le from "primevue/button";
import It from "primevue/select";
import { addCollection as qa, Icon as Oe } from "@iconify/vue";
import st from "primevue/skeleton";
import { config as ln, addIcons as Ba, on as Wt, applyThemeMode as kt, host as Na, hostCss as Fa, loadCss as Wa, loadByTagName as Yn, api as Jn } from "@wippy-fe/proxy";
import Ha from "primevue/popover";
import { getActivePinia as ja, createPinia as Da, setActivePinia as Ua } from "pinia";
import Ka from "primevue/tab";
import Ya from "primevue/tablist";
import Ja from "primevue/tabs";
const Ga = "data-wippy-overlay-layer";
function Gn() {
  return typeof window < "u" && typeof window.document < "u";
}
function Xn() {
  return Gn() && typeof HTMLElement < "u" && "popover" in HTMLElement.prototype;
}
function Xa() {
  return Xn() && typeof CSS < "u" && typeof CSS.supports == "function" && CSS.supports("anchor-name: --a") && CSS.supports("position-area", "bottom span-right") && CSS.supports("position-try-fallbacks", "flip-block") && CSS.supports("min-width", "min(anchor-size(width), 100vw)") && CSS.supports("max-width", "stretch");
}
const Za = /\bp-(?:select|multiselect|treeselect|cascadeselect)-overlay\b/;
let Qa = 0;
const Pt = /* @__PURE__ */ new WeakMap();
function cn(e, t) {
  const n = e.style;
  n.setProperty("position", "fixed", "important"), n.setProperty("inset", "auto", "important"), n.setProperty("margin", "0", "important"), n.setProperty("position-anchor", t), n.setProperty("position-area", "bottom span-right"), n.setProperty("position-try-fallbacks", "flip-block, flip-inline, flip-block flip-inline"), n.setProperty("min-width", "min(anchor-size(width), 100vw)", "important"), n.setProperty("max-width", "stretch", "important");
}
function ei(e, t) {
  if (!Za.test(e.className))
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
      const i = e.style;
      (i.top !== "auto" || i.left !== "auto" || i.margin !== "0px" || i.getPropertyPriority("top") !== "important" || i.getPropertyPriority("left") !== "important" || i.getPropertyPriority("margin") !== "important" || i.getPropertyPriority("min-width") !== "important" || i.maxWidth !== "stretch" || i.getPropertyPriority("max-width") !== "important") && cn(e, t);
    });
    a.observe(e, { attributes: !0, attributeFilter: ["style"] }), Pt.set(e, a);
  }
}
function tn(e) {
  const t = Pt.get(e);
  t && (t.disconnect(), Pt.delete(e));
}
function ti(e) {
  const t = e && typeof e.getRootNode == "function" ? e.getRootNode() : null;
  return t instanceof ShadowRoot ? t : null;
}
function Ht(e) {
  e.style.top = "0px", e.style.left = "0px";
  const t = e.getBoundingClientRect();
  e.style.top = `${-window.scrollY - t.top}px`, e.style.left = `${-window.scrollX - t.left}px`;
}
const Mt = /* @__PURE__ */ new Set(), nn = /* @__PURE__ */ new WeakMap();
let un = !1, jt = !1;
const dn = ["w-theme-dark", "w-theme-light"], wt = "data-wippy-theme-root", Dt = /* @__PURE__ */ new WeakMap();
function ni(e) {
  const t = [];
  let n = e ? e.parentNode : null;
  for (; n && n.nodeType === 1; )
    t.push(n), n = n.parentNode;
  return t;
}
function ai(e, t, n) {
  const a = [...ni(t), n.host], i = () => {
    let s;
    for (const r of a) {
      if (dn.some((f) => r.classList.contains(f))) {
        s = r;
        break;
      }
      if (r.hasAttribute(wt))
        break;
    }
    for (const r of dn)
      e.classList.toggle(r, !!(s && s.classList.contains(r)));
    s ? e.setAttribute(wt, "") : e.removeAttribute(wt);
  };
  i();
  const o = new MutationObserver(i);
  for (const s of a)
    o.observe(s, { attributes: !0, attributeFilter: ["class", wt] });
  Dt.set(e, o);
}
function Zn(e) {
  Dt.get(e)?.disconnect(), Dt.delete(e);
}
function ii() {
  jt = !1;
  for (const e of Mt) {
    if (!e.isConnected) {
      for (const t of Array.from(e.children))
        t instanceof HTMLElement && tn(t);
      Mt.delete(e), nn.get(e)?.disconnect(), Zn(e);
      continue;
    }
    e.childElementCount > 0 && Ht(e);
  }
}
function fn() {
  jt || (jt = !0, requestAnimationFrame(ii));
}
function oi(e) {
  const t = document.createElement("div");
  t.setAttribute(Ga, "");
  const n = Xn();
  if (t.style.cssText = n ? "position:fixed;width:0 !important;height:0 !important;margin:0 !important;border:0 !important;padding:0 !important;background:transparent !important;color:inherit !important;overflow:visible !important;" : "position:fixed;top:0;left:0;width:0;height:0;", n && t.setAttribute("popover", "manual"), e.appendChild(t), n) {
    try {
      t.showPopover();
    } catch {
    }
    t.matches(":popover-open") || (t.removeAttribute("popover"), t.style.cssText = "position:fixed;top:0;left:0;width:0;height:0;");
  }
  Ht(t);
  const a = new MutationObserver((i) => {
    const o = t.__wippyAnchorName;
    for (const s of i) {
      if (o)
        for (const r of Array.from(s.addedNodes))
          r instanceof HTMLElement && ei(r, o);
      for (const r of Array.from(s.removedNodes))
        r instanceof HTMLElement && tn(r);
    }
    t.isConnected && t.childElementCount > 0 && Ht(t);
  });
  return a.observe(t, { childList: !0 }), nn.set(t, a), Mt.add(t), un || (un = !0, window.addEventListener("scroll", fn, { capture: !0, passive: !0 }), window.addEventListener("resize", fn, { passive: !0 })), t;
}
function pn(e) {
  if (!(!e.hostRoot || e.layer) && (e.layer = oi(e.hostRoot), ai(e.layer, e.$el, e.hostRoot), Xa())) {
    const t = e.$el ? e.$el.parentElement : null;
    t && (e.anchorName = `--wippy-a-${++Qa}`, e.anchorTrigger = t, t.style.setProperty("anchor-name", e.anchorName), e.layer.__wippyAnchorName = e.anchorName);
  }
}
function vn(e) {
  if (e.anchorTrigger && (e.anchorTrigger.style.removeProperty("anchor-name"), e.anchorTrigger = null), e.anchorName = null, e.layer) {
    for (const t of Array.from(e.layer.children))
      t instanceof HTMLElement && tn(t);
    Mt.delete(e.layer), nn.get(e.layer)?.disconnect(), Zn(e.layer), e.layer.remove(), e.layer = null;
  }
}
let bn = !1;
function ri() {
  if (bn)
    return;
  const e = Hn;
  !e.methods || typeof e.methods.bindOutsideClickListener != "function" || (e.methods.bindOutsideClickListener = function() {
    this.outsideClickListener || (this.outsideClickListener = (t) => {
      const n = t.composedPath(), a = this.container && !n.includes(this.container), i = !(this.target && n.includes(this.target));
      this.overlayVisible && a && i ? this.hide() : !this.popup && a && i && (this.focusedOptionIndex = -1);
    }, document.addEventListener("click", this.outsideClickListener, !0));
  }, bn = !0);
}
let mn = !1;
function si() {
  if (mn)
    return;
  const e = Ta;
  !e.methods || typeof e.methods.bindOutsideClickListener != "function" || (e.methods.bindOutsideClickListener = function() {
    this.outsideClickListener || (this.outsideClickListener = (t) => {
      const n = t.composedPath(), a = this.container && !n.includes(this.container), i = this.visible ? !(this.target && n.includes(this.target)) : !0;
      a && i && this.hide();
    }, document.addEventListener("click", this.outsideClickListener, !0));
  }, mn = !0);
}
let hn = !1;
function li() {
  if (hn)
    return;
  hn = !0;
  const e = $a;
  e.computed = e.computed || {}, e.computed.inline = function() {
    return !!this.disabled || this.appendTo === "self";
  }, e.computed.resolvedTarget = function() {
    return this.appendTo == null || this.appendTo === "body" ? this.hostRoot ? this.layer : document.body : this.appendTo;
  }, e.data = function() {
    return { mounted: !1, hostRoot: null, layer: null, anchorName: null, anchorTrigger: null };
  }, e.mounted = function() {
    Gn() && (this.hostRoot = ti(this.$el), this.mounted = !0, this.hostRoot && (this.inline || pn(this), this.$watch("inline", (t) => {
      t ? vn(this) : pn(this);
    })));
  }, e.render = function() {
    return this.inline ? gt(this.$slots, "default", { key: 0 }) : this.mounted ? Nt(zt, { key: 1, to: this.resolvedTarget || document.body }, [
      gt(this.$slots, "default")
    ]) : K("", !0);
  }, e.unmounted = function() {
    vn(this);
  };
}
const _s = {
  install: (e) => {
    ri(), si(), li(), e.use(Ma, { theme: "none" });
  }
};
var Ut = "data-wippy-visible";
function gn(e) {
  const t = e.getAttribute(Ut);
  return t === "true" ? !0 : t === "false" ? !1 : null;
}
var ci = Object.defineProperty, Qn = (e) => {
  throw TypeError(e);
}, ui = (e, t, n) => t in e ? ci(e, t, { enumerable: !0, configurable: !0, writable: !0, value: n }) : e[t] = n, Me = (e, t, n) => ui(e, typeof t != "symbol" ? t + "" : t, n), ea = (e, t, n) => t.has(e) || Qn("Cannot " + n), di = (e, t, n) => (ea(e, t, "read from private field"), n ? n.call(e) : t.get(e)), fi = (e, t, n) => t.has(e) ? Qn("Cannot add the same private member more than once") : t instanceof WeakSet ? t.add(e) : t.set(e, n), pi = (e, t, n, a) => (ea(e, t, "write to private field"), t.set(e, n), n), vi = [
  "themeConfigUrl",
  "primeVueCssUrl",
  "markdownCssUrl",
  "iframeCssUrl"
], bi = [
  ":where([data-wippy-theme-root]).w-theme-light",
  ":where([data-wippy-theme-root]).w-theme-dark"
].join(`,
`);
function yn(e) {
  const t = e.startsWith("--") ? e : `--${e}`;
  return /^--[-\w\u0080-\uFFFF]+$/.test(t) ? t : null;
}
function mi(...e) {
  const t = /* @__PURE__ */ new Set();
  for (const n of e)
    if (n)
      for (const [a, i] of Object.entries(n)) {
        if ((a === "@light" || a === "@dark") && i && typeof i == "object") {
          for (const [s, r] of Object.entries(i)) {
            const f = typeof r == "string" ? yn(s) : null;
            f && t.add(f);
          }
          continue;
        }
        const o = typeof i == "string" ? yn(a) : null;
        o && t.add(o);
      }
  return [...t].sort();
}
function hi(e) {
  if (e.length === 0)
    return "";
  const t = e.map((n) => `  ${n}: inherit;`).join(`
`);
  return `${bi} {
${t}
}`;
}
function gi(e, t) {
  const n = hi(t);
  n && ta(e, n, "@wippy-fe/css-variables-bridge");
}
function yi(e, t) {
  const a = (t ?? vi).map(async (i) => {
    const o = Fa[i];
    if (!o)
      return console.warn(`[wippy-fe/webcomponent-core] hostCss key "${i}" is undefined — skipping. Remove it from hostCssKeys if the CSS was removed.`), null;
    try {
      return await Wa(o);
    } catch (s) {
      return console.warn(`[wippy-fe/webcomponent-core] Failed to load hostCss "${i}" (${o}):`, s), null;
    }
  });
  return Promise.all(a).then((i) => {
    for (const o of i) {
      if (!o)
        continue;
      const s = document.createElement("style");
      s.textContent = o, s.setAttribute("role", "@wippy-fe/host-css"), e.appendChild(s);
    }
  });
}
function ki(e, t) {
  const n = document.createElement("style");
  n.textContent = t, e.appendChild(n);
}
function ta(e, t, n) {
  if (typeof CSSStyleSheet < "u" && "replaceSync" in CSSStyleSheet.prototype) {
    const i = new CSSStyleSheet();
    i.replaceSync(t), e.adoptedStyleSheets = [...e.adoptedStyleSheets, i];
    return;
  }
  const a = document.createElement("style");
  a.setAttribute("role", n), a.textContent = t, e.appendChild(a);
}
function wi(e, t) {
  ta(e, t, "@wippy-fe/custom-css");
}
function na(e) {
  return e.__wippyHost ?? null;
}
function xi(e) {
  return e.replace(/-([a-z])/g, (t, n) => n.toUpperCase());
}
function _i(e, t, n) {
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
function Rt(e, t) {
  const n = {}, a = [];
  for (const [i, o] of Object.entries(t.properties)) {
    const s = e.getAttribute(i), r = xi(i);
    if (s === null) {
      o.default !== void 0 && (n[r] = o.default);
      continue;
    }
    const f = _i(i, s, o);
    f.error ? a.push(f.error) : n[r] = f.value;
  }
  return { props: n, errors: a };
}
var Ci = class {
  constructor(e, t) {
    Me(this, "_props"), Me(this, "_errors"), Me(this, "_content"), Me(this, "_hostVisibility"), Me(this, "_propsListeners", /* @__PURE__ */ new Set()), Me(this, "_contentListeners", /* @__PURE__ */ new Set()), Me(this, "_hostVisibilityListeners", /* @__PURE__ */ new Set()), Me(this, "_disposed", !1), Me(this, "_emitToDom"), Me(this, "props"), Me(this, "events"), Me(this, "content"), Me(this, "hostVisibility"), this._props = e.props, this._errors = e.errors, this._content = e.content, this._hostVisibility = e.hostVisibility, this._emitToDom = t;
    const n = this;
    this.props = {
      get value() {
        return n._props;
      },
      get errors() {
        return n._errors;
      },
      subscribe(a, i) {
        return n._subscribeProps(a, i);
      }
    }, this.events = {
      emit(a, i) {
        n._disposed || n._emitToDom(a, i);
      }
    }, this.content = e.hasContent ? {
      get value() {
        return n._content;
      },
      subscribe(a, i) {
        return n._subscribeContent(a, i);
      }
    } : null, this.hostVisibility = {
      get value() {
        return n._hostVisibility;
      },
      subscribe(a, i) {
        return n._subscribeHostVisibility(a, i);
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
}, St, Si = class extends HTMLElement {
  constructor() {
    super(), Me(this, "_internals"), Me(this, "_contentObserver", null), Me(this, "_initialized", !1), Me(this, "_container", null), fi(this, St, null), Me(this, "_attachment", 0), Me(this, "_reactive", null), Me(this, "_lastProps", null), Me(this, "_lastErrors", []), Me(this, "_lastContent", null), Me(this, "_themeUnsub", null), Me(this, "_hostVisible", null), this._internals = this.attachInternals(), this._hostVisible = gn(this);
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
    return [.../* @__PURE__ */ new Set([...t, ...n, Ut])];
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
        const o = Rt(this, e.propsSchema);
        e.validateProps && o.errors.push(...e.validateProps(o.props)), n = o.props, a = o.errors, this._lastProps = n, this._lastErrors = a;
      }
      const i = t ? this._lastContent ?? this._extractContent(e.contentTemplate) : null;
      t && this._lastContent === null && (this._lastContent = i), this._reactive = new Ci(
        { props: n, errors: a, content: i, hasContent: t, hostVisibility: this._hostVisible },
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
      const t = this.constructor.wippyConfig, n = this._initialized, a = di(this, St) ?? pi(this, St, this.shadowRoot ?? this.attachShadow({ mode: t.shadowMode ?? "open" }));
      let i;
      if (this._container)
        i = this._container;
      else {
        if (this.onInit(a), e !== this._attachment)
          return;
        t.inlineCss && ki(a, t.inlineCss);
        try {
          const c = ln?.theming, u = mi(
            c?.global?.cssVariables,
            c?.children?.cssVariables
          );
          gi(a, u);
        } catch {
        }
        if (t.customCss !== !1)
          try {
            const c = ln?.theming, u = [c?.global?.customCSS, c?.children?.customCSS].filter(Boolean).join(`
`);
            u && wi(a, u);
          } catch {
          }
        (t.hostCssKeys === void 0 || t.hostCssKeys.length > 0) && yi(a, t.hostCssKeys), i = document.createElement("div"), i.setAttribute("data-wippy-theme-root", "");
        const p = t.containerClasses ?? [];
        p.length > 0 && i.classList.add(...p), a.appendChild(i), this._container = i, Ba(qa);
      }
      this._applyTheme(), this._themeUnsub || (this._themeUnsub = Wt("@theme", (p) => this._applyTheme(p)));
      const { props: o, errors: s } = Rt(this, t.propsSchema);
      t.validateProps && s.push(...t.validateProps(o));
      const r = o;
      this._lastProps = r, this._lastErrors = s;
      let f = null;
      if (t.contentTemplate && (f = this._extractContent(t.contentTemplate), this._lastContent = f, this._contentObserver = new MutationObserver(() => {
        const p = this._extractContent(t.contentTemplate);
        this._lastContent = p, this._reactive?.notifyContent(p), this.onContentChanged(p);
      }), this._contentObserver.observe(this, {
        childList: !0,
        characterData: !0,
        subtree: !0
      })), this.onMount(a, i, r, s, f, n), e !== this._attachment)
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
  _applyTheme(e = Na.getThemeMode?.()) {
    kt(e, this), this._container && kt(e, this._container);
  }
  disconnectedCallback() {
    const e = ++this._attachment;
    this._themeUnsub && (this._themeUnsub(), this._themeUnsub = null), kt("auto", this), this._container && kt("auto", this._container), this._contentObserver && (this._contentObserver.disconnect(), this._contentObserver = null), this.onUnmount(), e === this._attachment && (this.emitEvent("unload"), e === this._attachment && (this._internals.states.clear(), this._reactive?.dispose(), this._reactive = null, this._lastProps = null, this._lastErrors = [], this._lastContent = null, delete this.__wippyHost, delete this.__wippyHostBus));
  }
  attributeChangedCallback(e, t, n) {
    if (t === n)
      return;
    if (e === Ut) {
      const r = this._hostVisible, f = gn(this);
      if (f === r)
        return;
      this._hostVisible = f, this.isConnected && this._initialized && (this._reactive?.notifyHostVisibility(f, r), this.onHostVisibilityChanged(f, r));
      return;
    }
    const a = this.constructor.wippyConfig, { props: i, errors: o } = Rt(this, a.propsSchema);
    a.validateProps && o.push(...a.validateProps(i));
    const s = i;
    this._lastProps = s, this._lastErrors = o, this._reactive?.notifyProps(s, o), this.onPropsChanged(s, o);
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
function Pi(e) {
  return e.__wippyHostBus ?? null;
}
function Mi(e) {
  return e.dataset.wippyPanelId ?? null;
}
var Ti = Object.defineProperty, $i = (e, t, n) => t in e ? Ti(e, t, { enumerable: !0, configurable: !0, writable: !0, value: n }) : e[t] = n, Je = (e, t, n) => $i(e, typeof t != "symbol" ? t + "" : t, n);
function kn(e, t, n) {
  const a = e.createElement("div"), i = n ? t.failed : t.loading;
  a.dataset.lazyState = n ? "failed" : "loading", a.setAttribute("role", n ? "alert" : "status"), a.setAttribute("aria-label", i), a.style.cssText = "display:grid;place-items:center;text-align:center;";
  const o = t.surface === "page";
  if (a.style.cssText += o ? "block-size:100%;min-block-size:0;" : "min-block-size:2rem;font-size:.875rem;", n)
    a.style.color = "var(--p-danger-500, currentColor)", a.textContent = !o && t.iconOnly ? "⚠" : i, !o && t.iconOnly && (a.title = i);
  else {
    const s = e.createElement("style");
    s.textContent = '@media (prefers-reduced-motion: no-preference) { [data-lazy-state="loading"] > [data-wippy-spinner] { animation: wippy-lazy-spin 1s linear infinite; } } @keyframes wippy-lazy-spin { to { transform: rotate(1turn); } }';
    const r = e.createElement("span");
    r.dataset.wippySpinner = "", r.setAttribute("aria-hidden", "true"), r.style.cssText = "display:block;box-sizing:border-box;inline-size:1em;block-size:1em;border:2px solid var(--p-surface-300, currentColor);border-top-color:var(--p-primary-color, currentColor);border-radius:50%;", r.style.fontSize = o ? "2rem" : "1em", a.append(s, r);
  }
  return a;
}
var aa = /* @__PURE__ */ Symbol("wippy:emit"), ia = /* @__PURE__ */ Symbol("wippy:props"), zi = /* @__PURE__ */ Symbol("wippy:props_error"), Ei = /* @__PURE__ */ Symbol("wippy:content"), Ii = /* @__PURE__ */ Symbol("wippy:panel-id"), Ri = /* @__PURE__ */ Symbol("wippy:layout-bus"), Ai = /* @__PURE__ */ Symbol("wippy:host"), oa = /* @__PURE__ */ Symbol("wippy:host-visibility");
function Li() {
  const e = Et(ia);
  if (!e)
    throw new Error("useProps() must be called inside a WippyVueElement");
  return e;
}
function Oi() {
  const e = Et(aa);
  if (!e)
    throw new Error("useEvents() must be called inside a WippyVueElement");
  return e;
}
function Vi() {
  const e = Et(oa);
  if (!e)
    throw new Error("useHostVisibility() must be called inside a WippyVueElement");
  return e;
}
function ra(e) {
  const t = Vi();
  let n = !1, a = null, i = !1;
  function o() {
    if (a)
      return i = !0, a;
    let s;
    try {
      s = Promise.resolve(e());
    } catch (f) {
      s = Promise.reject(f);
    }
    const r = s.finally(() => {
      if (a === r && (a = null, n && i))
        return i = !1, o();
    });
    return a = r, r;
  }
  return jn(() => (n = !0, o())), za(() => {
    n = !1, i = !1;
  }), se(t, (s, r) => {
    if (n && r === !1 && s === !0)
      return o();
  }), t;
}
var xt = /* @__PURE__ */ new WeakMap();
function wn(e, t) {
  const n = xt.get(e);
  if (n)
    return n;
  const a = Promise.resolve().then(t);
  return xt.set(e, a), a.catch(() => {
    xt.get(e) === a && xt.delete(e);
  }), a;
}
var Cs = class extends Si {
  constructor() {
    super(...arguments), Je(this, "_vueApp", null), Je(this, "_mountingApp", !1), Je(this, "_mountState", "idle"), Je(this, "_feedback", null), Je(this, "_propsRef", q({})), Je(this, "_errorsRef", q([])), Je(this, "_contentRef", q(null)), Je(this, "_hostVisibilityRef", q(null)), Je(this, "_bridgeAbort", null);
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
  onMount(e, t, n, a, i, o) {
    const s = this.constructor, r = s.vueConfig, f = new AbortController();
    this._bridgeAbort = f;
    const p = () => !f.signal.aborted && this._bridgeAbort === f;
    this._mountState = "mounting", this._propsRef.value = n, this._errorsRef.value = a, this._contentRef.value = i ?? null, this._hostVisibilityRef.value = this.hostVisible;
    for (const u of a)
      if (this.emitEvent("invalid", { message: u }), !p())
        return;
    this.reactive.props.subscribe((u, $) => {
      this._propsRef.value = u, this._errorsRef.value = [...$];
      for (const x of $)
        this.emitEvent("invalid", { message: x });
    }, { signal: f.signal }), this.reactive.content && this.reactive.content.subscribe((u) => {
      this._contentRef.value = u;
    }, { signal: f.signal }), this.reactive.hostVisibility.subscribe((u) => {
      this._hostVisibilityRef.value = u;
    }, { signal: f.signal });
    const c = (u) => {
      if (!p())
        return;
      const $ = ja(), x = Ea(u.rootComponent);
      let j = !1, z = !1, C, y;
      this._mountingApp = !0;
      try {
        const O = Da();
        if (u.piniaPlugins)
          for (const N of u.piniaPlugins)
            O.use(N);
        x.use(O);
        for (const N of u.plugins ?? [])
          x.use(N);
        if (x.provide(ia, this._propsRef), x.provide(zi, this._errorsRef), x.provide(aa, this.emitEvent.bind(this)), x.provide(Ei, this._contentRef), x.provide(oa, this._hostVisibilityRef), x.provide(Ii, Mi(this)), x.provide(Ri, Pi(this)), x.provide(Ai, na(this)), u.providers?.(x, this), !p())
          return;
        if (y = x.config.errorHandler, r.mountLifecycle && (x.config.errorHandler = (N, F, ie) => {
          z || (C = N), z = !0, y?.(N, F, ie);
        }), x.mount(t), j = !0, z)
          throw C;
        p() && (this._vueApp = x);
      } finally {
        r.mountLifecycle && j && (x.config.errorHandler = y);
        try {
          j && (z || !p()) && x.unmount();
        } finally {
          Ua($), this._mountingApp = !1;
        }
      }
      r.mountLifecycle && queueMicrotask(() => {
        p() && this.isConnected && (this._mountState = "mounted", this.dispatchEvent(new Event("wippy-mounted")));
      });
    };
    if (r.rootComponent) {
      if (this._mountingApp && r.mountLifecycle) {
        queueMicrotask(() => {
          try {
            c(r);
          } catch (u) {
            p() && (this._mountState = "failed", this.emitEvent("error", { message: u instanceof Error ? u.message : String(u), error: u }));
          }
        });
        return;
      }
      try {
        c(r);
      } catch (u) {
        if (p())
          throw this._mountState = "failed", u;
      }
    } else if (r.lazyConfig) {
      const u = t.ownerDocument, $ = r.lazyUi;
      $?.surface === "page" && (t.style.blockSize = "100%", t.style.minBlockSize = "0");
      let x = !1, j, z;
      const C = () => {
        clearTimeout(j), clearTimeout(z), this._feedback?.remove(), this._feedback = null;
      };
      f.signal.addEventListener("abort", C, { once: !0 });
      const y = () => {
        if (!p() || x)
          return;
        const ie = $ ? kn(u, $, !1) : u.createElement("wippy-loading");
        ie.setAttribute("no-bg", ""), this._feedback = ie, t.appendChild(ie);
      }, O = (ie) => {
        if (!p())
          return;
        x = !0, C(), this._mountState = "failed";
        const oe = $?.failed ?? (ie instanceof Error ? ie.message : String(ie)), ne = $ ? kn(u, $, !0) : u.createElement("wippy-error");
        $ || (ne.setAttribute("title", "Failed to load"), ne.setAttribute("message", oe)), this._feedback = ne, t.appendChild(ne), this.emitEvent("error", $ ? { message: oe, error: ie } : { message: oe });
      }, N = $?.delay ?? ($?.surface === "compact" ? 200 : 0);
      N > 0 ? j = setTimeout(y, N) : y(), $ && (z = setTimeout(() => O(new Error("The component did not load in time.")), $.timeout ?? 3e4)), (r.mountLifecycle ? wn(s, r.lazyConfig) : r.lazyConfig()).then((ie) => {
        !p() || x || (x = !0, C(), c(ie));
      }, (ie) => {
        x || O(ie);
      }).catch(O);
    } else
      throw this._mountState = "failed", new Error("WippyVueElement vueConfig must provide rootComponent or lazyConfig");
  }
  onUnmount() {
    this._bridgeAbort?.abort(), this._bridgeAbort = null, this._mountState = "idle", this._feedback?.remove(), this._feedback = null;
    const e = this._vueApp;
    this._vueApp = null, e?.unmount();
  }
};
const qi = { class: "kx-empty" }, Bi = { class: "kx-empty-ico" }, Ni = { class: "kx-empty-title" }, Fi = {
  key: 0,
  class: "kx-empty-sub"
}, Kt = /* @__PURE__ */ Ne({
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
    return (t, n) => (m(), E("div", qi, [
      ee("div", Bi, [
        J(l(Oe), {
          icon: e.icon,
          "aria-hidden": "true"
        }, null, 8, ["icon"])
      ]),
      ee("div", Ni, ke(e.title), 1),
      e.hint || t.$slots.hint ? (m(), E("p", Fi, [
        gt(t.$slots, "hint", {}, () => [
          it(ke(e.hint), 1)
        ])
      ])) : K("", !0),
      e.cta ? (m(), X(l(Le), {
        key: 1,
        label: e.cta,
        onClick: n[0] || (n[0] = (a) => t.$emit("cta"))
      }, Dn({ _: 2 }, [
        e.ctaIcon ? {
          name: "icon",
          fn: Ee(({ class: a }) => [
            J(l(Oe), {
              icon: e.ctaIcon,
              class: Qe(a),
              "aria-hidden": "true"
            }, null, 8, ["icon", "class"])
          ]),
          key: "0"
        } : void 0
      ]), 1032, ["label"])) : K("", !0)
    ]));
  }
}), Wi = ["data-variant"], Hi = { class: "kanban-visually-hidden" }, ji = {
  key: 0,
  class: "kanban-skeleton-board",
  "aria-hidden": "true"
}, Di = { class: "kanban-column-head" }, Ui = { class: "kanban-skeleton-cards" }, Ki = {
  key: 1,
  class: "kanban-skeleton-issue",
  "aria-hidden": "true"
}, Yi = {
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
    return (t, n) => (m(), E("div", {
      class: "kanban-skeleton",
      "data-variant": e.variant,
      role: "status"
    }, [
      ee("span", Hi, ke(e.label), 1),
      e.variant === "board" ? (m(), E("div", ji, [
        (m(), E($e, null, Fe(5, (a) => ee("div", {
          key: a,
          class: "kanban-skeleton-lane"
        }, [
          ee("div", Di, [
            J(l(st), {
              animation: "none",
              width: "34%",
              height: "12px"
            })
          ]),
          ee("div", Ui, [
            (m(), E($e, null, Fe(4, (i) => J(l(st), {
              key: i,
              class: "kanban-skeleton-card",
              animation: "none",
              height: e.compact ? "60px" : "80px"
            }, null, 8, ["height"])), 64))
          ])
        ])), 64))
      ])) : e.variant === "issue" ? (m(), E("div", Ki, [
        J(l(st), {
          animation: "none",
          width: "88%",
          height: "48px"
        }),
        (m(), E($e, null, Fe(6, (a) => J(l(st), {
          key: a,
          animation: "none",
          width: "65%",
          height: "28px"
        })), 64)),
        J(l(st), {
          animation: "none",
          width: "100%",
          height: "58px"
        })
      ])) : (m(), E("div", Yi, [
        (m(!0), E($e, null, Fe(e.rows, (a) => (m(), X(l(st), {
          key: a,
          animation: "none",
          height: "28px"
        }))), 128))
      ]))
    ], 8, Wi));
  }
}), ft = "/api/v1/work", Ji = "kickside.work.kanban:pack", Gi = "kickside.work.kanban:board_app", Xi = "kickside.work.search:plugin";
class Ue extends Error {
  constructor(t, n) {
    super(n === 403 ? "You do not have access to do that." : n === 404 ? "That board or issue is no longer available." : n ? "Work could not complete the request. Try again." : "Could not reach Work. Check your connection and try again."), this.status = n, this.name = "WorkError", this.code = t?.code ?? t?.details?.code ?? t?.kind, this.retryable = t?.retryable ?? t?.details?.retryable ?? (n === void 0 || n >= 500);
  }
  code;
  retryable;
}
function ct(e) {
  return e instanceof Ue && [401, 403, 404].includes(e.status ?? 0);
}
function Ss(e, t, n, a) {
  const i = t.trim();
  return {
    title: e.trim(),
    pack: Ji,
    version: n,
    starter: !1,
    idempotency_key: a,
    ...i ? { declaration: { key_prefix: i } } : {}
  };
}
function Zi(e) {
  async function t(a, i, o) {
    let s;
    try {
      s = await e(o === void 0 ? { method: a, url: i } : { method: a, url: i, data: o });
    } catch (f) {
      const p = f?.response;
      throw new Ue(p?.data, p?.status);
    }
    const r = s.data;
    if (r?.success !== !0 || r.data === void 0) throw new Ue(r, 200);
    return r.data;
  }
  function n(a, i, o = {}) {
    return t("post", `${ft}/boards/${encodeURIComponent(a)}/${i}`, o);
  }
  return {
    boards(a) {
      const i = `ui_app=${encodeURIComponent(Gi)}&include_counts=false&limit=50`, o = a === void 0 ? "" : "&after=" + encodeURIComponent(a);
      return t("get", `${ft}/boards?${i}${o}`);
    },
    packs: () => t("get", `${ft}/packs`),
    createBoard: (a) => t("post", `${ft}/boards`, a),
    schema: (a) => n(a, "get_schema", { include_extensions: !0 }),
    boardRead: n,
    runView: (a, i) => t("post", `${ft}/views/${encodeURIComponent(a)}/run`, i)
  };
}
const xn = {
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
function ut(e) {
  const t = e instanceof Ue ? e.code : void 0, n = t && /^[a-zA-Z0-9_]+$/.test(t) ? t : void 0;
  return {
    message: (n && Object.hasOwn(xn, n) ? xn[n] : void 0) || e instanceof Error && e.message || "Could not complete this action. Try again.",
    code: n
  };
}
function At(e) {
  return Array.isArray(e) ? e : [];
}
function Qi(e) {
  const n = (e?.view.where && "and" in e.view.where ? e.view.where.and : [e?.view.where]).find((a) => a && "field" in a && a.field === "type");
  if (n && "value" in n) {
    if (n.op === "in" && Array.isArray(n.value)) return new Set(n.value);
    if (n.op === "eq") return /* @__PURE__ */ new Set([n.value]);
  }
}
function _n(e, t) {
  const n = Qi(t), a = At(e.compiled.item_types).filter((c) => n ? n.has(c.id) : !c.plugin), i = new Set(a.map((c) => c.process)), o = At(e.compiled.processes), s = /* @__PURE__ */ new Set(), r = o.filter((c) => i.has(c.id)).flatMap((c) => c.states).filter((c) => !s.has(c.id) && !!s.add(c.id)), f = At(e.compiled.fields), p = f.find((c) => c.code === "priority");
  return {
    itemTypes: a,
    statuses: r,
    fields: f,
    definitions: o,
    typeLabels: Object.fromEntries(a.map((c) => [c.id, c.title])),
    statusLabels: Object.fromEntries(r.map((c) => [c.id, c.name || c.id])),
    priorityLabels: Object.fromEntries((p?.options ?? []).map((c) => [c.id, c.label ?? c.id]))
  };
}
function eo(e) {
  return ["key", "number"].includes(e.index) && e.access?.read === void 0;
}
function la(e) {
  return e?.id === "blocked" ? "danger" : e?.category === "completed" || e?.category === "done" || e?.id === "done" ? "success" : e?.category === "started" ? "info" : "secondary";
}
function Yt(e) {
  if (!e || typeof e != "object" || Array.isArray(e)) return;
  const { kind: t, id: n } = e;
  if ((t === "user" || t === "group") && typeof n == "string") return { kind: t, id: n };
}
const Lt = /* @__PURE__ */ new Map();
function to(e) {
  let t = Lt.get(e);
  return t || (t = Yn(e).catch((n) => {
    throw Lt.delete(e), n;
  }), Lt.set(e, t)), t;
}
const Tt = /* @__PURE__ */ Ne({
  __name: "ExtensionElement",
  props: {
    placement: {},
    input: {}
  },
  emits: ["filter"],
  setup(e, { emit: t }) {
    const n = e, a = t, i = q(), o = q(!1), s = Z(() => Object.fromEntries(Object.entries(n.input).map(([r, f]) => [
      "^" + r,
      f != null && typeof f == "object" ? JSON.stringify(f) : f
    ])));
    return se(() => n.placement.tag, async (r, f, p) => {
      let c = !0;
      if (p(() => {
        c = !1;
      }), i.value = void 0, o.value = !1, !!r)
        try {
          await to(r), c && (i.value = r);
        } catch {
          c && (o.value = !0);
        }
    }, { immediate: !0 }), Ia(() => (o.value = !0, !1)), (r, f) => i.value && !o.value ? (m(), X(Un(i.value), Kn({ key: 0 }, s.value, {
      onWorkFilter: f[0] || (f[0] = (p) => a("filter", p.detail))
    }), null, 16)) : K("", !0);
  }
}), no = [{ field: "rank" }], mt = 20, ca = 10, ua = 25;
function an(...e) {
  const t = e.flatMap((n) => n ? "and" in n ? n.and : [n] : []);
  return t.length > 1 ? { and: t } : t[0];
}
function Cn(e, t) {
  const { where: n, scopes: a, order: i } = e.view, o = an(n, ...t.map((r) => r.where)), s = [...a ?? [], ...t.flatMap((r) => r.scope ? [r.scope] : [])];
  return {
    ...o ? { where: o } : {},
    ...s.length ? { scopes: s } : {},
    order: i ?? no
  };
}
function Sn(e, t, n, a) {
  return JSON.stringify([e, t, n.view_id, n.view, a]);
}
function Pn(e, t, n, a = mt) {
  return {
    ...e,
    where: an(e.where, { field: "state", op: "eq", value: t.state }, t.lane),
    after: t.after,
    min_seq: n,
    limit: a
  };
}
function Jt(e, t) {
  const n = /* @__PURE__ */ new Map();
  let a, i = !1, o;
  async function s() {
    const r = await e.boardRead(t, "list_views", { limit: 50, after: a });
    for (const f of Array.isArray(r.views) ? r.views : []) {
      if (!("view" in f)) continue;
      const p = f.view?.type;
      (p === "kanban_board" || p === "kanban_backlog") && !n.has(p) && n.set(p, f);
    }
    a = r.after, i = !a;
  }
  return async (r) => {
    for (; !n.has(r) && !i; )
      o ??= s().finally(() => {
        o = void 0;
      }), await o;
    const f = n.get(r);
    if (f) {
      if (f.view.boards || r === "kanban_board" && f.view.group_by !== "state")
        throw new Error("This saved view no longer selects a single Kanban board.");
      return f;
    }
    throw new Error(r === "kanban_board" ? "This board needs a shared Board view." : "This board needs a shared Backlog view.");
  };
}
function da(e) {
  return e === "board" ? "kanban_board" : "kanban_backlog";
}
function ao(e, t, n) {
  if (!(t === "backlog" && n.view.group_by))
    return e.runView(n.view_id, { limit: t === "board" ? ca : ua });
}
function _t(e) {
  if (e.reindexing) throw new Error("Work is indexing this view. Try again shortly.");
  if (e.incomplete || e.group_limited) throw new Error("Work could only read part of this view. Try narrowing the filters.");
  return e;
}
function io(e, t, n, a) {
  return e.boardRead(t, "get", { item: { id: n }, include: a });
}
function Gt(e) {
  return typeof e.values.title == "string" ? e.values.title : e.key;
}
const oo = /^[a-z][a-z0-9._]*-[a-z0-9._-]*$/, fa = /^[a-zA-Z0-9_.-]+(?::[a-zA-Z0-9_.-]+)*$/, ro = ["card_badge", "drawer_panel", "board_panel", "filter"], so = ["read", "write", "delete", "admin"], lo = /* @__PURE__ */ new Set(["eq", "neq", "in", "nin", "lt", "lte", "gt", "gte", "has", "is_null", "starts_with", "contains"]);
function nt(e) {
  return !!e && typeof e == "object" && !Array.isArray(e);
}
function Ge(e) {
  return typeof e == "string" && e.length <= 255 && !!e.trim() && !e.includes("\0");
}
function co(e) {
  return !nt(e) || !Ge(e.id) || !fa.test(e.id) || !Ge(e.title) || !Ge(e.plugin) || !Ge(e.slot) || !ro.includes(e.slot) || !Ge(e.access) || !so.includes(e.access) || !Number.isSafeInteger(e.order) || !Ge(e.target) || (e.slot !== "filter" || e.tag !== void 0) && (!Ge(e.tag) || !oo.test(e.tag)) ? !1 : e.slot === "filter" ? /^(field|scope|operand):[\w.:-]+$/.test(e.target) : e.slot === "board_panel" ? /^board:[a-z][a-z0-9_-]*$/.test(e.target) : /^item(?::[\w.-]+)?$/.test(e.target);
}
function on(e, t) {
  if (!t.read || !Array.isArray(e)) return [];
  const n = e.filter(co).sort((o, s) => o.order - s.order || (o.id < s.id ? -1 : o.id === s.id ? 0 : 1)), a = /* @__PURE__ */ new Map(), i = /* @__PURE__ */ new Set();
  return n.filter((o) => {
    const s = o.slot === "board_panel" ? o.target : o.id, r = a.get(o.slot) ?? 0;
    return !t[o.access] || i.has(s) || r >= 16 ? !1 : (i.add(s), a.set(o.slot, r + 1), !0);
  });
}
function pa(e, t) {
  const n = e.filter((a) => a.slot === "card_badge" && va(a, t));
  return { visible: n.slice(0, 2), overflow: n.slice(2) };
}
function va(e, t) {
  return e.target === "item" || e.target === "item:" + t;
}
function uo(e, t) {
  return {
    panels: e.filter((n) => n.slot === "drawer_panel" && va(n, t)),
    badges: pa(e, t).overflow
  };
}
function ba(e) {
  return { id: e.id, key: e.key, type: e.type, state: e.state, title: Gt(e) };
}
function ht(e, t = 0) {
  return e === null || typeof e == "boolean" || typeof e == "string" ? !0 : typeof e == "number" ? Number.isFinite(e) : t >= 3 ? !1 : Array.isArray(e) ? e.length <= 100 && e.every((n) => ht(n, t + 1)) : nt(e) && Object.entries(e).length <= 16 && Object.entries(e).every(([n, a]) => /^[a-zA-Z][\w]*$/.test(n) && ht(a, t + 1));
}
function fo(e, t) {
  if (e.slot !== "filter" || !nt(t)) return;
  const n = e.target.indexOf(":"), a = e.target.slice(0, n), i = e.target.slice(n + 1);
  if (a === "scope")
    return t.id !== i || !nt(t.where) || !ht(t.where) || Object.keys(t).length !== 2 || !Object.values(t.where).every(nt) ? void 0 : { scope: { id: i, where: t.where } };
  if (!(Object.keys(t).length !== 3 || !Ge(t.field) || !fa.test(t.field) || !Ge(t.op) || !lo.has(t.op))) {
    if (a === "field" && t.field === i && ht(t.value))
      return { where: { field: i, op: t.op, value: t.value } };
    if (a === "operand" && nt(t.value) && Object.keys(t.value).length === 1) {
      const o = t.value.$operand;
      return !nt(o) || o.id !== i || !ht(o) ? void 0 : { where: { field: t.field, op: t.op, value: { $operand: o } } };
    }
  }
}
const ma = {
  epic: "tabler:bolt",
  story: "tabler:bookmark",
  task: "tabler:square-check",
  bug: "tabler:bug",
  sub_task: "tabler:subtask"
}, Xt = {
  highest: "tabler:chevrons-up",
  high: "tabler:chevron-up",
  medium: "tabler:equal",
  low: "tabler:chevron-down",
  lowest: "tabler:chevrons-down"
};
function po(e) {
  return ma[e] ?? "tabler:point";
}
const Mn = ["blue", "violet", "amber", "success", "info"];
function Tn(e) {
  let t = 0;
  for (const n of e) t = Math.imul(t, 31) + n.charCodeAt(0) | 0;
  return Mn[Math.abs(t) % Mn.length];
}
function vo(e) {
  return e?.trim().split(/\s+/).slice(0, 2).map((t) => Array.from(t)[0]).join("").toUpperCase();
}
const bo = [
  .../* @__PURE__ */ new Set([
    ...Object.values(ma),
    ...Object.values(Xt),
    "tabler:point",
    "tabler:flag",
    "tabler:user",
    "tabler:grip-vertical"
  ])
];
function ha(e) {
  return "kanban-glyph-" + e.replace(/[^a-z0-9]+/gi, "-");
}
const ot = ({ name: e }) => Nt(
  "svg",
  { class: "kanban-glyph", viewBox: "0 0 24 24", "aria-hidden": "true", focusable: "false" },
  [Nt("use", { href: "#" + ha(e) })]
);
ot.props = ["name"];
const mo = {
  key: 0,
  class: "kanban-person"
}, ho = ["title", "aria-label"], go = /* @__PURE__ */ Ne({
  __name: "IssueAssignee",
  props: {
    id: {},
    name: {},
    text: { type: Boolean }
  },
  setup(e) {
    const t = e, n = Z(() => t.name || "Assigned"), a = Z(() => vo(t.name));
    return (i, o) => e.text ? (m(), E("span", mo, [
      ee("span", {
        class: Qe(["kanban-assignee", "kanban-tone-" + l(Tn)(e.id)]),
        "aria-hidden": "true"
      }, [
        a.value ? (m(), E($e, { key: 0 }, [
          it(ke(a.value), 1)
        ], 64)) : (m(), X(l(ot), {
          key: 1,
          name: "tabler:user"
        }))
      ], 2),
      ee("span", null, ke(n.value), 1)
    ])) : (m(), E("span", {
      key: 1,
      class: Qe(["kanban-assignee", "kanban-tone-" + l(Tn)(e.id)]),
      title: n.value,
      role: "img",
      "aria-label": n.value
    }, [
      a.value ? (m(), E($e, { key: 0 }, [
        it(ke(a.value), 1)
      ], 64)) : (m(), X(l(ot), {
        key: 1,
        name: "tabler:user"
      }))
    ], 10, ho));
  }
}), yo = {
  key: 0,
  class: "kanban-priority-label"
}, ko = ["data-priority"], wo = ["data-priority", "aria-label", "title"], xo = /* @__PURE__ */ Ne({
  __name: "IssuePriority",
  props: {
    priority: {},
    label: {},
    text: { type: Boolean }
  },
  setup(e) {
    return (t, n) => e.text ? (m(), E("span", yo, [
      ee("span", {
        class: "kanban-card-priority",
        "data-priority": e.priority,
        "aria-hidden": "true"
      }, [
        J(l(ot), {
          name: l(Xt)[e.priority] ?? "tabler:flag"
        }, null, 8, ["name"])
      ], 8, ko),
      it(" " + ke(e.label ?? e.priority), 1)
    ])) : (m(), E("span", {
      key: 1,
      class: "kanban-card-priority",
      role: "img",
      "data-priority": e.priority,
      "aria-label": "Priority: " + (e.label ?? e.priority),
      title: "Priority: " + (e.label ?? e.priority)
    }, [
      J(l(ot), {
        name: l(Xt)[e.priority] ?? "tabler:flag"
      }, null, 8, ["name"])
    ], 8, wo));
  }
}), _o = ["data-type", "aria-label", "title"], Co = /* @__PURE__ */ Ne({
  __name: "IssueType",
  props: {
    type: {},
    label: {}
  },
  setup(e) {
    return (t, n) => (m(), E("span", {
      class: "kanban-card-type",
      role: "img",
      "data-type": e.type,
      "aria-label": e.label ?? e.type,
      title: e.label ?? e.type
    }, [
      J(l(ot), {
        name: l(po)(e.type)
      }, null, 8, ["name"])
    ], 8, _o));
  }
}), So = ["data-key", "data-card-id", "data-compact", "aria-busy"], Po = ["tabindex", "aria-label", "title"], Mo = { dir: "auto" }, To = { class: "kanban-card-meta" }, $o = { class: "kanban-card-key" }, zo = {
  key: 1,
  class: "kanban-card-badges"
}, Eo = ["title"], Io = ["title"], Ro = { key: 0 }, Ao = ["title", "aria-label"], Lo = ["tabindex", "aria-label", "aria-describedby", "disabled"], $n = /* @__PURE__ */ Ne({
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
    const n = e, a = t, i = Z(() => Gt(n.item)), o = Z(() => pa(n.placements, n.item.type).visible), s = Z(() => typeof n.item.values.priority == "string" ? n.item.values.priority : void 0), r = Z(() => Yt(n.item.values.assignee)), f = Z(() => {
      const p = n.item.values.labels;
      return Array.isArray(p) ? p.filter((c) => typeof c == "string") : [];
    });
    return (p, c) => (m(), E("article", {
      class: "kanban-card kx-card",
      "data-key": e.item.key,
      "data-card-id": e.item.id,
      "data-compact": e.compact || void 0,
      "aria-busy": e.pending || void 0,
      onPointerenter: c[6] || (c[6] = (u) => a("prefetch")),
      onPointerleave: c[7] || (c[7] = (u) => a("cancelPrefetch"))
    }, [
      ee("button", {
        type: "button",
        class: "kanban-card-title kx-focus-outline",
        tabindex: e.tabIndex,
        "aria-label": e.item.key + " " + i.value,
        title: i.value,
        onFocus: c[0] || (c[0] = (u) => {
          a("focus"), a("prefetch");
        }),
        onBlur: c[1] || (c[1] = (u) => a("cancelPrefetch")),
        onClick: c[2] || (c[2] = (u) => a("open"))
      }, [
        ee("span", Mo, ke(i.value), 1)
      ], 40, Po),
      ee("div", To, [
        J(Co, {
          type: e.item.type,
          label: e.context.typeLabels[e.item.type]
        }, null, 8, ["type", "label"]),
        ee("span", $o, ke(e.item.key), 1),
        s.value ? (m(), X(xo, {
          key: 0,
          priority: s.value,
          label: e.context.priorityLabels[s.value]
        }, null, 8, ["priority", "label"])) : K("", !0),
        o.value.length || f.value.length || e.parent ? (m(), E("div", zo, [
          e.parent ? (m(), E("span", {
            key: 0,
            class: "kanban-card-chip kx-tag-sm kx-tone-violet",
            "data-parent": "",
            title: "Parent: " + e.parent.key + " " + l(Gt)(e.parent)
          }, [
            ee("span", null, ke(e.parent.key), 1)
          ], 8, Eo)) : f.value.length ? (m(), E("span", {
            key: 1,
            class: "kanban-card-chip kx-tag-sm kx-tone-neutral",
            title: "Labels: " + f.value.join(", ")
          }, [
            ee("span", null, ke(f.value[0]), 1),
            f.value.length > 1 ? (m(), E("b", Ro, "+" + ke(f.value.length - 1), 1)) : K("", !0)
          ], 8, Io)) : K("", !0),
          (m(!0), E($e, null, Fe(o.value, (u) => (m(), X(Tt, {
            key: u.id,
            placement: u,
            input: { item: l(ba)(e.item) }
          }, null, 8, ["placement", "input"]))), 128))
        ])) : K("", !0),
        typeof e.item.values.story_points == "number" ? (m(), E("span", {
          key: 2,
          class: "kanban-points",
          title: e.item.values.story_points + " story points",
          "aria-label": e.item.values.story_points + " story points"
        }, ke(e.item.values.story_points), 9, Ao)) : K("", !0),
        r.value ? (m(), X(go, {
          key: 3,
          id: r.value.id,
          name: e.person
        }, null, 8, ["id", "name"])) : K("", !0)
      ]),
      e.writable ? (m(), E("button", {
        key: 0,
        type: "button",
        class: "kx-iconbtn kx-focus-outline kanban-card-menu",
        tabindex: e.tabIndex,
        "aria-label": "Move " + e.item.key,
        "aria-describedby": e.moveHelp,
        "aria-haspopup": "menu",
        disabled: e.pending,
        title: "Drag to move, or click for move options",
        onPointerdown: c[3] || (c[3] = (u) => a("pointer", u)),
        onKeydown: c[4] || (c[4] = (u) => a("pickup", u)),
        onClick: c[5] || (c[5] = (u) => a("menu", u))
      }, [
        J(l(ot), { name: "tabler:grip-vertical" })
      ], 40, Lo)) : K("", !0)
    ], 40, So));
  }
}), ga = 8, Oo = 18;
function ya(e, t, n, a, i, o) {
  const s = Math.max(0, Math.floor(e / n) - 1), r = Math.min(a, s + i, Math.ceil((e + t) / n) + 1);
  return Array.from({ length: Math.max(0, r - s) }, (p, c) => c + s);
}
function Vo(e, t, n, a, i) {
  return ya(e, t, n, a, ga);
}
function qo(e, t, n, a, i) {
  return ya(e, t, n, a, Oo);
}
function Bo(e, t, n, a, i, o = "after") {
  if (e === i) return;
  const s = a.filter((u) => u !== e), r = i === void 0 ? -1 : s.indexOf(i);
  if (i !== void 0 && r < 0) return;
  const f = r < 0 ? s.length : r + (o === "after" ? 1 : 0), p = s[f], c = s[f - 1];
  if (!(t === n && (a.indexOf(e) === f || !p && !c)))
    return { item: e, source: t, target: n, ...c ? { after: c } : {}, ...p ? { before: p } : {} };
}
const Ze = (e, t, n) => Math.max(t, Math.min(n, e)), pt = ({ x: e, y: t }) => "translate3d(" + e + "px," + t + "px,0)", Ot = (e) => ({ x: e.clientX, y: e.clientY });
function zn(e, t, n) {
  const a = Math.min(48, (n - t) / 3);
  return e < t + a ? -Math.round(18 * Ze((t + a - e) / a, 0, 1)) : e > n - a ? Math.round(18 * Ze((e - n + a) / a, 0, 1)) : 0;
}
function No(e) {
  const t = de(), n = q(), a = de(), i = de(), o = q(!1), s = q(""), r = q(!1);
  let f, p = 0, c, u, $, x, j = !1;
  const z = (d) => e.columns().find((h) => h.id === d), C = (d) => e.columns().findIndex((h) => h.id === d), y = (d) => e.columnElement(C(d))?.querySelector(".kanban-column-body");
  function O(d) {
    $ = d, n.value ? n.value.style.transform = pt(d) : i.value && (i.value = { ...i.value, transform: pt(d) });
  }
  function N(d) {
    $ = { x: d.left, y: d.top }, i.value = { width: d.width + "px", height: d.height + "px", transform: pt($) };
  }
  function F(d) {
    const h = t.value;
    !h || h.target.column === d.column && h.target.row === d.row || (t.value = { ...h, target: d }, h.target.column !== d.column && e.hold([.../* @__PURE__ */ new Set([h.source.column, d.column])]), s.value = z(d.column)?.title + ", position " + (d.row + 1) + ".");
  }
  function ie(d, h, k, W) {
    t.value = { item: d, source: h, target: h, keyboard: W }, a.value = d, N(k), e.hold([h.column]), s.value = "Picked up " + d.key + ". " + z(h.column)?.title + ", position " + (h.row + 1) + ".", W && e.viewport.value?.focus({ preventScroll: !0 });
  }
  function oe(d, h, k) {
    if (d.button !== 0 || !d.isPrimary || f || t.value || r.value || !e.canMove(k.id)) return;
    const W = d.currentTarget.closest("[data-card-id]");
    if (!W) return;
    const I = Ot(d);
    f = {
      id: d.pointerId,
      source: h,
      item: k,
      rect: W.getBoundingClientRect(),
      start: I,
      point: I,
      overBoard: !0,
      rtl: getComputedStyle(W).direction === "rtl"
    };
  }
  function ne(d) {
    const h = f;
    if (!(!h || d.pointerId !== h.id)) {
      if (h.point = Ot(d), !t.value) {
        if (Math.hypot(h.point.x - h.start.x, h.point.y - h.start.y) < 5) return;
        e.viewport.value?.setPointerCapture(h.id), ie(h.item, h.source, h.rect, !1);
      }
      p || (p = requestAnimationFrame(xe));
    }
  }
  function Ae(d, h) {
    const k = e.viewport.value;
    if (!k) return;
    const { x: W, y: I } = d.point, Y = k.getBoundingClientRect();
    if (d.overBoard = W >= Y.left && W <= Y.right && I >= Y.top && I <= Y.bottom, !d.overBoard) return;
    const re = k.scrollLeft, le = d.rtl ? Y.right - W - re : W - Y.left + re, he = Ze(Math.floor(le / e.columnStride()), 0, e.columns().length - 1), pe = e.columns()[he], ve = e.columnElement(he)?.querySelector(".kanban-column-body");
    if (!pe || !ve) return;
    const We = ve.getBoundingClientRect(), Se = ve.scrollTop, w = e.rowStride(), S = pe.items.length - +(pe.id === h.source.column);
    let R = I - We.top - e.rowGap() + Se;
    const U = h.target.column === pe.id ? h.target.row : void 0;
    U !== void 0 && R >= U * w && (R = Math.max(U * w, R - w)), F({ column: pe.id, row: Ze(Math.floor(R / w + 0.5), 0, S) });
    const be = zn(W, Y.left, Y.right), Pe = zn(I, We.top, Y.bottom), ze = be ? k.scrollWidth - k.clientWidth : 0, Be = be ? Ze(re + be, d.rtl ? -ze : 0, d.rtl ? 0 : ze) : re, je = Pe ? Ze(Se + Pe, 0, ve.scrollHeight - ve.clientHeight) : Se;
    return { viewport: k, scroll: ve, oldX: re, oldY: Se, nextX: Be, nextY: je };
  }
  function xe() {
    p = 0;
    const d = f, h = t.value;
    if (!d || !h) return;
    const k = Ae(d, h);
    if (Ie(d), !k) return;
    const { oldX: W, oldY: I, nextX: Y, nextY: re } = k;
    W !== Y && (k.viewport.scrollLeft = Y), I !== re && (k.scroll.scrollTop = re), (W !== Y || I !== re) && (p = requestAnimationFrame(xe));
  }
  function Ie(d) {
    O({
      x: d.rect.left + d.point.x - d.start.x,
      y: d.rect.top + d.point.y - d.start.y
    });
  }
  function Ve() {
    f && e.viewport.value?.hasPointerCapture(f.id) && e.viewport.value.releasePointerCapture(f.id), f = void 0, cancelAnimationFrame(p), p = 0;
  }
  function qe(d) {
    const h = f;
    if (!h || d.pointerId !== h.id) return;
    const k = t.value;
    k && d.type === "pointerup" && (h.point = Ot(d), Ae(h, k), Ie(h)), Ve(), k && (d.type === "pointerup" && h.overBoard ? B() : G());
  }
  function fe(d) {
    const h = y(d.column);
    if (!h) return;
    const k = h.querySelector(".kanban-row-track")?.getBoundingClientRect();
    if (!k) return;
    const W = k.top + d.row * e.rowStride(), I = h.getBoundingClientRect(), Y = e.viewport.value?.getBoundingClientRect();
    if (!(!Y || W + e.rowStride() < I.top || W > I.bottom || k.right < Y.left || k.left > Y.right))
      return { x: k.left, y: W };
  }
  async function _e(d) {
    const h = n.value;
    if (!h || c?.matchMedia("(prefers-reduced-motion: reduce)").matches) return;
    const k = d ? { transform: pt(d) } : { opacity: 0 };
    u?.cancel(), u = h.animate([{ transform: pt($) }, k], {
      duration: 150,
      easing: "cubic-bezier(.2,.75,.25,1)",
      fill: "forwards"
    }), await u.finished.catch(() => {
    }), d && O(d), u?.cancel();
  }
  function Te(d, h, k) {
    const I = k.items.filter((Y) => Y.id !== d.item.id)[d.target.row];
    return Bo(
      d.item.id,
      h.state,
      k.state,
      k.items.map((Y) => Y.id),
      I?.id,
      I ? "before" : "after"
    );
  }
  function V() {
    i.value = void 0, a.value = void 0, o.value = !1;
  }
  async function G(d = !0) {
    const h = t.value;
    if (!h || r.value) return;
    Ve(), r.value = !0, t.value = void 0, e.hold([]), await Ke(), await _e(fe(h.source)), V(), s.value = "Move cancelled.", r.value = !1;
    const k = z(h.source.column);
    d && h.keyboard && k && await e.focus(h.item.id, k.state);
  }
  function me() {
    const d = t.value;
    if (!x || !d) return;
    const h = z(d.source.column), k = z(d.target.column);
    (!h || !k || (x.sequence === void 0 ? h !== x.source && k !== x.target : (h.asOf ?? -1) >= x.sequence && (k.asOf ?? -1) >= x.sequence)) && (t.value = void 0, x = void 0, r.value = !1);
  }
  se(e.columns, me);
  async function B() {
    const d = t.value;
    if (!d || r.value) return;
    const h = z(d.source.column), k = z(d.target.column), W = h && k && Te(d, h, k);
    if (!h || !k || !W || !e.canMove(d.item.id)) {
      await G();
      return;
    }
    r.value = !0;
    const I = fe(d.target);
    t.value = { ...d, placed: !0 }, e.hold([]);
    const Y = e.move(W);
    await Ke(), await _e(I), o.value = !0;
    const re = await Y;
    if (!j) {
      if (re.status === "applied") {
        V(), s.value = "Moved " + d.item.key + " to " + k.title + ".", x = { sequence: re.sequence, source: h, target: k }, me(), d.keyboard && await e.focus(d.item.id, k.state);
        return;
      }
      o.value = !1, t.value = void 0, await Ke(), await _e(fe(d.source)), V(), s.value = re.status === "fields" ? "Complete the required fields to move " + d.item.key + "." : "Move refused. " + d.item.key + " returned to " + h.title + ".", r.value = !1, d.keyboard && re.status !== "fields" && await e.focus(d.item.id, h.state);
    }
  }
  function P(d, h, k) {
    if (d.key !== " " || t.value || r.value || !e.canMove(k.id)) return;
    const W = d.currentTarget.closest("[data-card-id]");
    W && (d.preventDefault(), d.stopPropagation(), ie(k, h, W.getBoundingClientRect(), !0));
  }
  async function D(d) {
    const h = t.value;
    if (!h?.keyboard || h.placed || r.value) return;
    const { key: k } = d;
    if (k === "Tab") {
      G(!1);
      return;
    }
    if (![" ", "Enter", "ArrowLeft", "ArrowRight", "ArrowUp", "ArrowDown"].includes(k)) return;
    if (d.preventDefault(), k === " " || k === "Enter") {
      await B();
      return;
    }
    const W = k === "ArrowLeft" || k === "ArrowRight", I = k === "ArrowLeft" || k === "ArrowUp" ? -1 : 1, Y = e.viewport.value && getComputedStyle(e.viewport.value).direction === "rtl", re = C(h.target.column), le = e.columns()[Ze(re + (W ? I * (Y ? -1 : 1) : 0), 0, e.columns().length - 1)];
    if (!le) return;
    const he = Ze(h.target.row + (W ? 0 : I), 0, le.items.length - +(le.id === h.source.column));
    F({ column: le.id, row: he }), await e.reveal(le.id, he);
    const pe = fe({ column: le.id, row: he });
    pe && t.value?.target.column === le.id && t.value.target.row === he && O(pe);
  }
  function Q(d) {
    d.key !== "Escape" || !t.value || r.value || (d.preventDefault(), d.stopPropagation(), G());
  }
  function we() {
    t.value && !r.value ? G(!1) : f && Ve();
  }
  return se([e.viewport, e.active], ([d, h], k, W) => {
    const I = d?.ownerDocument.defaultView;
    !h || !I || (c = I, I.addEventListener("pointermove", ne, { passive: !0 }), I.addEventListener("pointerup", qe), I.addEventListener("pointercancel", qe), I.addEventListener("keydown", Q, !0), I.addEventListener("blur", we), W(() => {
      I.removeEventListener("pointermove", ne), I.removeEventListener("pointerup", qe), I.removeEventListener("pointercancel", qe), I.removeEventListener("keydown", Q, !0), I.removeEventListener("blur", we), Ve(), t.value && !r.value && G(!1);
    }));
  }, { flush: "post" }), rt(() => {
    j = !0, Ve(), u?.cancel(), e.hold([]);
  }), { pick: t, moving: r, lift: n, liftItem: a, liftBox: i, landing: o, announcement: s, begin: oe, pickup: P, keyboard: D, finish: B, start: ie, setTarget: F };
}
const Fo = {
  key: 0,
  class: "kanban-window-tools"
}, Wo = {
  key: 1,
  class: "kanban-status-nav",
  "aria-label": "Jump to status"
}, Ho = ["data-moving", "data-compact"], jo = { class: "kanban-column-head" }, Do = ["data-status-tone"], Uo = ["title"], Ko = ["aria-label"], Yo = ["onScrollPassive"], Jo = ["onKeydown"], Go = {
  key: 1,
  class: "kanban-drop-slot",
  "aria-hidden": "true"
}, Xo = {
  key: 0,
  class: "kanban-column-footer"
}, Zo = {
  key: 0,
  role: "alert"
}, Qo = {
  key: 1,
  class: "kanban-column-empty"
}, er = ["id"], tr = {
  class: "kanban-visually-hidden",
  role: "status"
}, En = 2, nr = /* @__PURE__ */ Ne({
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
    const a = e, i = n, o = q(), s = q(), r = de([]), f = q(0), p = q(0), c = q(0), u = q(), $ = de(/* @__PURE__ */ new Map()), x = en(), j = q(0), z = q(0), C = Z(() => (a.compact ? 60 : 80) + z.value), y = Z(() => f.value <= 520), O = q(0);
    se(f, (v) => {
      (!a.frozen || !O.value) && (O.value = v);
    }, { immediate: !0 });
    const N = Z(() => Math.max(
      (y.value ? 260 : 216) + j.value,
      (O.value + j.value) / Math.min(5, a.columns.length || 1)
    )), F = Z(() => Math.max(f.value, N.value * a.columns.length - j.value)), ie = Z(() => {
      const v = a.openIssueState;
      if (!v) return -1;
      const g = typeof v == "string" ? [v] : Object.values(v);
      return a.columns.findIndex((b) => g.includes(b.state));
    });
    se([ie, f, N], ([v]) => {
      v >= 0 && f.value && Pe(v);
    }, { flush: "post" });
    const oe = No({
      viewport: o,
      active: () => a.active,
      columns: () => a.columns,
      columnElement: be,
      columnStride: () => N.value,
      rowStride: () => C.value,
      rowGap: () => z.value,
      canMove: pe,
      hold: (v) => i("hold", v),
      move: (v) => a.move(v),
      reveal: ze,
      focus: (v, g) => Be(v, g, !0)
    }), { pick: ne, moving: Ae, lift: xe, liftItem: Ie, liftBox: Ve, landing: qe, announcement: fe } = oe, _e = Z((v) => {
      if (!f.value || !p.value) return [];
      const g = Vo(c.value, f.value, N.value, a.columns.length), b = ne.value ? [ne.value.source.column, ne.value.target.column].map((T) => a.columns.findIndex((A) => A.id === T)) : [];
      for (const T of new Set(b))
        if (!(T < 0 || g.includes(T))) {
          if (g.length === ga) {
            const A = g.find((L) => L * N.value < c.value - N.value && !b.includes(L)) ?? [...g].reverse().find((L) => !b.includes(L));
            A !== void 0 && g.splice(g.indexOf(A), 1);
          }
          g.push(T);
        }
      return b.length && g.sort((T, A) => T - A), v?.length === g.length && g.every((T, A) => T === v[A]) ? v : g;
    }), Te = de([]);
    let V = 0;
    function G() {
      V = 0;
      const v = _e.value, g = Te.value.filter((L) => v.includes(L)), b = v.filter((L) => !g.includes(L)), T = (L) => L * N.value < c.value + f.value && (L + 1) * N.value > c.value, A = [...b.filter(T), ...b.filter((L) => !T(L))].slice(0, En);
      Te.value = [...g, ...A].sort((L, ue) => L - ue), b.length > A.length && (V = requestAnimationFrame(G));
    }
    se(_e, (v) => {
      cancelAnimationFrame(V), V = 0, v.filter((b) => !Te.value.includes(b)).length <= En || !Te.value.length || ne.value ? Te.value = v : G();
    }, { immediate: !0 });
    const me = Z(() => c.value === 0 ? a.columns[0]?.id : c.value >= F.value - f.value - 1 ? a.columns.at(-1)?.id : a.columns[Math.round(c.value / N.value)]?.id), B = Z(() => a.columns.map((v) => ({ id: v.id, title: v.title + " (" + v.count + ")" }))), P = Z(() => new Map(a.columns.flatMap((v) => v.items.map((g) => [g.id, g]))));
    function D(v) {
      return v.parent ? P.value.get(v.parent) : void 0;
    }
    const Q = Z(() => Object.fromEntries(a.context.statuses.map((v) => [v.id, la(v)]))), we = Z(() => Te.value.find((v) => a.columns[v].items.length > 0));
    let d, h = 0, k = 0, W;
    const I = /* @__PURE__ */ new Map();
    se(() => Te.value.map((v) => a.columns[v].id).join("\0"), () => {
      i("visible", Te.value.map((v) => a.columns[v].id));
    }, { immediate: !0 }), se(() => a.columns, async (v, g) => {
      const b = new Map($.value), T = C.value;
      for (const A of Te.value) {
        const L = v[A], ue = g.find((Re) => Re.id === L.id), ce = be(A)?.querySelector(".kanban-column-body");
        if (!ue || !ce || ue === L || !ce.scrollTop || ne.value?.source.column === L.id || ne.value?.target.column === L.id) continue;
        const ge = Math.floor(ce.scrollTop / T), Ce = ue.items[ge], ye = Ce && L.items.findIndex((Re) => Re.id === Ce.id);
        ye !== void 0 && ye >= 0 && ge !== ye && b.set(L.id, ce.scrollTop + (ye - ge) * T);
      }
      [...b].every(([A, L]) => $.value.get(A) === L) || await Y(b);
    }), se(C, (v, g) => {
      const b = new Map([...$.value, ...I]);
      I.clear();
      for (const [T, A] of b) b.set(T, A * v / g);
      Y(b);
    }), jn(() => {
      const v = o.value;
      if (!v) return;
      const g = () => {
        const b = getComputedStyle(v);
        z.value = parseFloat(b.rowGap) || 0, j.value = parseFloat(b.columnGap) || 0, f.value = v.clientWidth, p.value = v.clientHeight;
      };
      g(), d = new ResizeObserver(([b]) => {
        !b || b.contentRect.width <= 0 || g();
      }), d.observe(v);
    }), se(() => a.active, (v) => {
      v || (cancelAnimationFrame(k), k = 0, I.clear(), W = void 0, h++, s.value?.hide());
    }), rt(() => {
      d?.disconnect(), cancelAnimationFrame(k), cancelAnimationFrame(V), h++;
    });
    async function Y(v) {
      $.value = v, await Ke();
      for (const g of Te.value) {
        const b = be(g)?.querySelector(".kanban-column-body");
        b && (b.scrollTop = v.get(a.columns[g].id) ?? 0);
      }
    }
    const re = Z((v) => {
      const g = Te.value.map(b);
      return v?.length === g.length && g.every((T, A) => T === v[A]) ? v : g;
      function b(T) {
        const A = a.columns[T], L = ne.value, ue = L?.source.column === A.id, ce = L?.target.column === A.id;
        let ge = -1;
        if (L && (ue || ce && L.placed)) {
          const He = L.source.row;
          ge = A.items[He]?.id === L.item.id ? He : A.items.findIndex((yt) => yt.id === L.item.id);
        }
        const Ce = A.items.length - +(ge >= 0), ye = L && ce ? Math.min(L.target.row, Ce) : -1, Re = Ce + +(ye >= 0), M = qo($.value.get(A.id) ?? 0, Math.max(0, p.value - 40), C.value, Re), _ = ue || ce ? L : void 0, H = L?.placed ? Number(ce && ge < 0) - Number(ue && !ce && ge >= 0) : 0, ae = A.count + H, te = v?.find((He) => He.index === T);
        if (te?.column.items === A.items && te.preview === _ && M.length === te.window.length && M[0] === te.window[0] && te.slots === Re)
          return te.column === A ? te : { ...te, column: A, count: ae };
        const De = M.map((He) => {
          if (He === ye) return { row: He, base: He, item: L?.placed ? L.item : void 0 };
          const yt = He - +(ye >= 0 && He > ye), sn = yt + +(ge >= 0 && yt >= ge);
          return { row: He, base: sn, item: A.items[sn] };
        });
        return { column: A, index: T, rows: De, window: M, slots: Re, count: ae, target: ce && !L?.placed, preview: _ };
      }
    });
    function le(v, g) {
      return u.value ? g.some(({ item: b }) => b?.id === u.value) ? u.value : "" : v === we.value ? "first" : "";
    }
    function he(v, g, b) {
      return u.value === v.id || !u.value && g === we.value && b === 0 ? 0 : -1;
    }
    function pe(v) {
      return a.writable && !a.pendingIds.has(v);
    }
    function ve() {
      return o.value && getComputedStyle(o.value).direction === "rtl";
    }
    function We(v, g) {
      I.set(v, g.currentTarget.scrollTop), w();
    }
    function Se(v) {
      W = Math.abs(v.currentTarget.scrollLeft), w();
    }
    function w() {
      k || (k = requestAnimationFrame(() => {
        if (k = 0, W !== void 0 && (c.value = W, W = void 0), I.size) {
          $.value = new Map([...$.value, ...I]);
          for (const [v, g] of I) i("window", v, Math.floor(g / C.value));
          I.clear();
        }
      }));
    }
    const S = {
      mounted(v, { value: g }) {
        const b = $.value.get(g);
        b && (v.scrollTop = b);
      }
    };
    async function R(v) {
      const g = o.value;
      v < 0 || !g || (c.value = Math.min(v * N.value, g.scrollWidth - g.clientWidth), await Ke(), g.scrollLeft = ve() ? -c.value : c.value);
    }
    function U(v) {
      return R(a.columns.findIndex((g) => g.id === v));
    }
    function be(v) {
      return o.value?.querySelector('[data-column-index="' + v + '"]');
    }
    function Pe(v) {
      const g = v * N.value, b = Math.abs(o.value?.scrollLeft ?? 0);
      if (g < b || g + N.value - j.value > b + f.value) return R(v);
    }
    async function ze(v, g) {
      const b = a.columns.findIndex((L) => L.id === v);
      await Pe(b), await Ke();
      const T = be(b)?.querySelector(".kanban-column-body");
      if (!T || g < 0) return;
      const A = g * C.value;
      A < T.scrollTop ? T.scrollTop = A : A + C.value > T.scrollTop + T.clientHeight && (T.scrollTop = A + C.value - T.clientHeight), $.value = new Map($.value).set(v, T.scrollTop), await Ke();
    }
    async function Be(v, g, b = !1) {
      const T = ne.value, A = T?.placed && T.item.id === v ? a.columns.find((Ce) => Ce.id === T.target.column) : a.columns.find((Ce) => Ce.items.some((ye) => ye.id === v)) ?? a.columns.find((Ce) => Ce.state === g);
      if (!A) {
        o.value?.focus();
        return;
      }
      const L = T?.placed && T.item.id === v ? T.target.row : A.items.findIndex((Ce) => Ce.id === v);
      await ze(A.id, L);
      const ue = be(a.columns.indexOf(A)), ce = '[data-card-id="' + CSS.escape(v) + '"] ' + (b ? ".kanban-card-menu" : ".kanban-card-title"), ge = ue?.querySelector(ce);
      if (!ge) {
        ue?.focus({ preventScroll: !0 });
        return;
      }
      u.value = v, ge.focus({ preventScroll: !0 });
    }
    t({ restore: Be });
    function je(v, g, b) {
      if (!(v.target instanceof HTMLElement) || !v.target.classList.contains("kanban-card-title")) return;
      let T = g, A = b;
      if (v.key === "ArrowDown") A++;
      else if (v.key === "ArrowUp") A--;
      else if (v.key === "ArrowRight") T += ve() ? -1 : 1;
      else if (v.key === "ArrowLeft") T += ve() ? 1 : -1;
      else return;
      const L = a.columns[T], ue = L?.items[Math.min(A, L.items.length - 1)];
      !L || !ue || (v.preventDefault(), Be(ue.id, L.state));
    }
    async function Ye(v, g, b, T, A) {
      if (ne.value || Ae.value || !pe(b)) return;
      const L = a.columns.findIndex((M) => M.id === g), ue = a.columns[L], ce = a.columns.find((M) => M.id === T);
      if (!ue || !ce) return;
      const ge = ue.items.findIndex((M) => M.id === b), Ce = ue.items[ge], ye = be(L)?.querySelector('[data-card-id="' + CSS.escape(b) + '"]');
      if (!ye || !Ce) return;
      const Re = A ? Math.max(0, Math.min(ge + A, ue.items.length - 1)) : ce.items.length;
      oe.start(Ce, { column: ue.id, row: ge }, ye.getBoundingClientRect(), v.detail === 0), oe.setTarget({ column: ce.id, row: Re }), await ze(ce.id, Re), await oe.finish();
    }
    async function Xe(v, g, b, T) {
      const A = ++h, L = g.items.length, ue = [
        { label: "Move up", disabled: T === 0, command: () => Ye(v, g.id, b.id, g.id, -1) },
        { label: "Move down", disabled: T === L - 1, command: () => Ye(v, g.id, b.id, g.id, 1) }
      ];
      r.value = [...ue, { label: "Checking eligible statuses…", disabled: !0 }], s.value?.toggle(v);
      try {
        const ce = await a.destinations(b);
        if (A !== h) return;
        r.value = [...ue, ...ce.map((ge) => ({
          label: a.context.statusLabels[ge] ?? ge,
          command: () => {
            const Ce = a.columns.find((ye) => ye.state === ge);
            Ce && Ye(v, g.id, b.id, Ce.id);
          }
        }))];
      } catch (ce) {
        A === h && (r.value = [...ue, { label: ut(ce).message, disabled: !0 }]);
      }
    }
    function et(v) {
      const g = a.paging.get(v.id);
      return g === void 0 || g === !0 ? void 0 : ut(g).message;
    }
    return (v, g) => (m(), E($e, null, [
      (m(), X(zt, {
        to: e.statusHost,
        disabled: !e.statusHost,
        defer: !0
      }, [
        e.active && e.columns.length > 5 ? (m(), E("div", Fo, [
          J(l(It), {
            "model-value": me.value,
            options: B.value,
            "option-value": "id",
            "option-label": "title",
            "aria-label": "Jump to status",
            size: "small",
            "onUpdate:modelValue": U
          }, null, 8, ["model-value", "options"])
        ])) : e.active && y.value && e.columns.length > 1 ? (m(), E("nav", Wo, [
          (m(!0), E($e, null, Fe(e.columns, (b) => (m(), X(l(Le), {
            key: b.id,
            label: b.title,
            "aria-current": me.value === b.id ? "true" : void 0,
            size: "small",
            outlined: "",
            severity: "secondary",
            onClick: (T) => U(b.id)
          }, null, 8, ["label", "aria-current", "onClick"]))), 128))
        ])) : K("", !0)
      ], 8, ["to", "disabled"])),
      ee("section", {
        ref_key: "viewport",
        ref: o,
        class: "kanban-board-viewport kx-focus-outline",
        "data-moving": !!l(ne) || l(Ae) || void 0,
        "data-compact": e.compact || void 0,
        "aria-label": "Workflow board",
        tabindex: "0",
        onScrollPassive: Se,
        onKeydown: g[3] || (g[3] = //@ts-ignore
        (...b) => l(oe).keyboard && l(oe).keyboard(...b))
      }, [
        ee("div", {
          class: "kanban-board-track",
          style: dt({ width: F.value + "px" })
        }, [
          (m(!0), E($e, null, Fe(re.value, ({ column: b, index: T, rows: A, slots: L, count: ue, target: ce }, ge, Ce, ye) => {
            const Re = [
              b,
              T,
              A,
              L,
              ue,
              ce,
              N.value,
              C.value,
              e.context,
              e.placements,
              e.compact,
              e.writable,
              e.pendingIds,
              e.paging,
              le(T, A),
              ...A.map(({ item: _ }) => _ && e.person(_)),
              ...A.map(({ item: _ }) => _ && D(_))
            ];
            if (ye && ye.el && ye.key === b.id && Ra(ye, Re)) return ye;
            const M = (m(), E("section", {
              key: b.id,
              class: "kanban-column kx-focus-outline",
              style: dt({ width: N.value - j.value + "px", insetInlineStart: T * N.value + "px" }),
              "data-state": b.state,
              "data-column-index": T,
              "data-drop-target": ce || void 0,
              "aria-label": b.title,
              tabindex: "-1"
            }, [
              ee("header", jo, [
                ee("span", {
                  class: "kanban-column-signal",
                  "data-status-tone": Q.value[b.state] ?? "secondary",
                  "aria-hidden": "true"
                }, null, 8, Do),
                ee("h2", {
                  title: b.title
                }, ke(b.title), 9, Uo),
                ee("span", {
                  class: "kanban-column-count",
                  "aria-label": ue + " issues"
                }, ke(ue), 9, Ko)
              ]),
              bt((m(), E("div", {
                class: "kanban-column-body",
                onScrollPassive: (_) => We(b.id, _)
              }, [
                ee("div", {
                  class: "kanban-row-track",
                  style: dt({ height: L * C.value + "px" })
                }, [
                  (m(!0), E($e, null, Fe(A, ({ row: _, base: H, item: ae }) => (m(), E("div", {
                    key: ae?.id ?? "drop-slot",
                    class: "kanban-row",
                    style: dt({
                      insetBlockStart: H * C.value + "px",
                      height: C.value - z.value + "px",
                      transform: _ === H ? void 0 : "translateY(" + (_ - H) * C.value + "px)"
                    }),
                    onKeydown: (te) => ae && je(te, T, _)
                  }, [
                    ae ? (m(), X($n, {
                      key: 0,
                      item: ae,
                      context: e.context,
                      placements: e.placements,
                      compact: e.compact,
                      writable: e.writable,
                      pending: e.pendingIds.has(ae.id),
                      person: e.person(ae),
                      parent: D(ae),
                      "move-help": l(x),
                      "tab-index": he(ae, T, _),
                      onOpen: (te) => i("open", ae),
                      onFocus: (te) => u.value = ae.id,
                      onPrefetch: (te) => i("prefetch", ae.id),
                      onCancelPrefetch: g[0] || (g[0] = (te) => i("cancelPrefetch")),
                      onMenu: (te) => Xe(te, b, ae, _),
                      onPickup: (te) => l(oe).pickup(te, { column: b.id, row: _ }, ae),
                      onPointer: (te) => l(oe).begin(te, { column: b.id, row: _ }, ae)
                    }, null, 8, ["item", "context", "placements", "compact", "writable", "pending", "person", "parent", "move-help", "tab-index", "onOpen", "onFocus", "onPrefetch", "onMenu", "onPickup", "onPointer"])) : (m(), E("div", Go))
                  ], 44, Jo))), 128))
                ], 4),
                b.after ? (m(), E("div", Xo, [
                  et(b) ? (m(), E("p", Zo, ke(et(b)), 1)) : K("", !0),
                  J(l(Le), {
                    label: et(b) ? "Retry" : "Load more issues",
                    text: "",
                    size: "small",
                    severity: "secondary",
                    loading: e.paging.get(b.id) === !0,
                    onClick: (_) => i("more", b)
                  }, null, 8, ["label", "loading", "onClick"])
                ])) : L ? K("", !0) : (m(), E("p", Qo, [
                  J(l(Oe), {
                    icon: "tabler:inbox",
                    "aria-hidden": "true"
                  }),
                  g[4] || (g[4] = it(" No issues", -1))
                ]))
              ], 40, Yo)), [
                [S, b.id]
              ])
            ], 12, ["data-state", "data-column-index", "data-drop-target", "aria-label"]));
            return M.memo = Re, M;
          }, g, 1), 128))
        ], 4)
      ], 40, Ho),
      l(Ve) && l(Ie) ? bt((m(), E("div", {
        key: 0,
        ref_key: "lift",
        ref: xe,
        class: "kanban-drag-lift",
        style: dt(l(Ve)),
        inert: "",
        "aria-hidden": "true"
      }, [
        J($n, {
          item: l(Ie),
          context: e.context,
          placements: [],
          compact: e.compact,
          writable: e.writable,
          pending: !1,
          person: e.person(l(Ie)),
          parent: D(l(Ie)),
          "tab-index": -1
        }, null, 8, ["item", "context", "compact", "writable", "person", "parent"])
      ], 4)), [
        [Ct, !l(qe)]
      ]) : K("", !0),
      ee("span", {
        id: l(x),
        class: "kanban-visually-hidden"
      }, "Press Space to pick up, use arrow keys to move, and press Space to drop or Escape to cancel.", 8, er),
      ee("span", tr, ke(l(fe)), 1),
      J(l(Hn), {
        ref_key: "menu",
        ref: s,
        model: r.value,
        popup: ""
      }, null, 8, ["model"])
    ], 64));
  }
});
function In(e, t, n = []) {
  const { item: a, access: i, transitions: o, field_edit: s } = e;
  if (!i.write || a.id !== t.item || a.state !== t.source) return;
  const r = t.before || t.after ? [{
    op: "rank",
    item: a.id,
    ...t.before ? { before: t.before } : {},
    ...t.after ? { after: t.after } : {}
  }] : [];
  if (t.source === t.target)
    return r.length ? (r[0].expect_version = a.version, { operations: r, required: [] }) : void 0;
  const f = o?.find((c) => !c.region && c.to === t.target);
  if (!f) return;
  const p = [.../* @__PURE__ */ new Set([...f.require ?? [], ...n])].filter((c) => a.values[c] == null);
  if (!p.some((c) => s?.[c] !== "editable"))
    return {
      operations: [{ op: "transition", item: a.id, transition: f.id, expect_version: a.version }, ...r],
      required: p
    };
}
function ka(e) {
  let t, n = !1, a = !1, i = !1, o = !1, s = -1 / 0, r;
  function f() {
    o || i || !a || r !== void 0 || (r = setTimeout(async () => {
      r = void 0, a = !1, i = !0, s = Date.now();
      const u = { minSeq: t, revalidate: n };
      n = !1;
      try {
        await e(u);
      } finally {
        i = !1, f();
      }
    }, Math.max(0, 1e3 - (Date.now() - s))));
  }
  function p(u, $ = !1) {
    u !== void 0 && (!Number.isSafeInteger(u) || u < 0) || !$ && u !== void 0 && t !== void 0 && u <= t || (n ||= $, u !== void 0 && (t = Math.max(t ?? 0, u)), a = !0, f());
  }
  function c() {
    o = !0, clearTimeout(r);
  }
  return { invalidate: p, stop: c };
}
function wa(e, t) {
  const n = () => t.invalidate(void 0, !0), a = Wt("component." + e, n), i = Wt("@reconnect", n);
  return () => {
    a(), i();
  };
}
const ar = { class: "kanban-filter-fields" }, ir = ["for"], or = {
  key: 0,
  class: "kanban-filter-chips",
  role: "group",
  "aria-label": "Active filters"
}, rr = /* @__PURE__ */ Ne({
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
    const n = e, a = t, i = q(), o = q(), s = q(!1), r = en(), f = Z(() => {
      const z = n.context.fields.filter(eo), C = [
        { id: "type", title: "Type", options: n.context.itemTypes.map((y) => ({ id: y.id, label: y.title })) },
        { id: "state", title: "Status", options: n.context.statuses.map((y) => ({ id: y.id, label: y.name })) },
        ...z.filter((y) => y.code === "priority" && y.options?.length).map((y) => ({ id: y.code, title: y.title ?? y.code, options: y.options ?? [] }))
      ];
      for (const y of n.placements) {
        if (y.slot !== "filter" || y.tag || !y.target.startsWith("field:")) continue;
        const O = y.target.slice(6);
        if (C.some((F) => F.id === O)) continue;
        const N = n.context.fields.find((F) => F.code === O)?.options;
        N?.length && C.push({ id: O, title: y.title, options: N });
      }
      return C;
    }), p = Z(() => n.placements.filter((z) => z.slot === "filter" && z.tag));
    function c(z, C) {
      const y = n.selection.filter((O) => O.id !== z);
      C && y.push(C), a("apply", y);
    }
    function u(z) {
      const C = n.selection.find((y) => y.id === z)?.selection.where;
      return C && "value" in C ? C.value : void 0;
    }
    function $(z, C) {
      const y = z.options.find((O) => O.id === C);
      c(z.id, y ? {
        id: z.id,
        label: z.title + ": " + (y.label ?? y.id),
        selection: { where: { field: z.id, op: "eq", value: y.id } }
      } : void 0);
    }
    function x(z, C) {
      if (C === null) return c(z.id);
      const y = fo(z, C);
      y && c(z.id, { id: z.id, label: z.title, selection: y });
    }
    function j() {
      s.value = !0, o.value?.querySelector('[role="combobox"]')?.focus({ preventScroll: !0 });
    }
    return (z, C) => (m(), E($e, null, [
      (m(), X(zt, {
        to: e.control,
        disabled: !e.control
      }, [
        ee("div", {
          ref_key: "anchor",
          ref: o,
          class: "kanban-filter-anchor"
        }, [
          J(l(Le), {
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
            onClick: C[0] || (C[0] = vt((y) => i.value?.toggle(y), ["stop"]))
          }, {
            icon: Ee(({ class: y }) => [
              J(l(Oe), {
                icon: "tabler:filter",
                class: Qe(y),
                "aria-hidden": "true"
              }, null, 8, ["class"])
            ]),
            _: 1
          }, 8, ["badge", "aria-label", "aria-expanded"]),
          J(l(Ha), {
            ref_key: "popover",
            ref: i,
            "append-to": "self",
            pt: { root: { class: "kanban-filter-popover" } },
            "aria-label": "Issue filters",
            onShow: j,
            onHide: C[1] || (C[1] = (y) => s.value = !1)
          }, {
            default: Ee(() => [
              ee("div", ar, [
                (m(!0), E($e, null, Fe(f.value, (y) => (m(), E("div", {
                  key: y.id,
                  class: "kanban-filter-field"
                }, [
                  ee("label", {
                    for: l(r) + "-" + y.id
                  }, ke(y.title), 9, ir),
                  J(l(It), {
                    "input-id": l(r) + "-" + y.id,
                    "model-value": u(y.id),
                    options: y.options,
                    "option-label": "label",
                    "option-value": "id",
                    "aria-label": y.title,
                    placeholder: "Any",
                    size: "small",
                    fluid: "",
                    "show-clear": "",
                    "append-to": "self",
                    "onUpdate:modelValue": (O) => $(y, O)
                  }, null, 8, ["input-id", "model-value", "options", "aria-label", "onUpdate:modelValue"])
                ]))), 128)),
                (m(!0), E($e, null, Fe(p.value, (y) => (m(), X(Tt, {
                  key: y.id,
                  placement: y,
                  input: { board: e.board, target: y.target, selection: e.selection.find((O) => O.id === y.id)?.selection },
                  onFilter: (O) => x(y, O)
                }, null, 8, ["placement", "input", "onFilter"]))), 128))
              ])
            ]),
            _: 1
          }, 512)
        ], 512)
      ], 8, ["to", "disabled"])),
      e.selection.length ? (m(), E("div", or, [
        (m(!0), E($e, null, Fe(e.selection, (y) => (m(), X(l(Le), {
          key: y.id,
          label: y.label,
          "icon-pos": "right",
          "aria-label": "Remove " + y.label,
          size: "small",
          severity: "secondary",
          outlined: "",
          rounded: "",
          onClick: (O) => c(y.id)
        }, {
          icon: Ee(() => [
            J(l(Oe), {
              icon: "tabler:x",
              "aria-hidden": "true"
            })
          ]),
          _: 1
        }, 8, ["label", "aria-label", "onClick"]))), 128)),
        e.selection.length ? (m(), X(l(Le), {
          key: 0,
          label: "Clear filters",
          size: "small",
          text: "",
          severity: "secondary",
          onClick: C[2] || (C[2] = (y) => a("apply", []))
        })) : K("", !0)
      ])) : K("", !0)
    ], 64));
  }
});
function Rn(e) {
  return { key: crypto.randomUUID(), mode: "atomic", ops: e };
}
async function sr(e, t, n) {
  const a = await e.boardRead(t, "apply", n), i = (a.outcomes ?? []).find((o) => o.status !== "applied" && o.status !== "unchanged");
  if (i) {
    const o = i.findings?.[0]?.code ?? i.error?.code ?? i.status, s = new Ue({ code: o, retryable: !1 }, i.status === "denied" ? 403 : 409), r = o === "version_mismatch" ? "This issue changed. Open it again to review the latest version before saving." : i.findings?.[0]?.message;
    throw r && (s.message = r), s;
  }
  if (!a.outcomes?.length) throw new Ue({ retryable: !0 });
  return a;
}
function rn() {
  let e = 0;
  return () => {
    const t = ++e;
    return () => t === e;
  };
}
const Zt = 200, An = Zt - mt;
function lr(e, t, n) {
  if (e)
    for (let a = e.length - 1; a >= 0; a--) {
      const i = e[a];
      if (i.row <= t && i.row < n) return i;
    }
}
function Ln(e, t, n) {
  const a = /* @__PURE__ */ new Set();
  return [...e, ...t].filter((i) => !a.has(i.id) && !!a.add(i.id)).slice(0, n);
}
function cr(e, t) {
  let n = e.items.length === t.items.length;
  const a = e.items.map((i, o) => {
    const s = t.items[o];
    return s?.id === i.id && s.version === i.version ? s : (n = !1, i);
  });
  return n ? t.items : a;
}
function ur(e, t) {
  return t == null ? { field: e, op: "is_null", value: !0 } : { field: e, op: "eq", value: t };
}
function Vt(e, t, n, a) {
  const i = new Map(t.filter((s) => typeof s.value == "string").map((s) => [s.value, s]));
  return [.../* @__PURE__ */ new Set([...e.statuses.map((s) => s.id), ...i.keys()])].map((s) => {
    const r = i.get(s);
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
function dr(e, t, n) {
  if (!n) return [{ id: "", columns: Vt(e, t.groups ?? [], t.as_of) }];
  const a = /* @__PURE__ */ new Map();
  for (const o of t.groups ?? [])
    for (const s of o.groups ?? []) {
      const r = JSON.stringify(s.value ?? null), f = a.get(r) ?? { value: s.value, buckets: [] };
      f.buckets.push({ ...s, value: o.value, field: "state" }), a.set(r, f);
    }
  const i = e.fields.find((o) => o.code === n);
  return a.size ? Array.from(a, ([o, s]) => {
    const r = s.value, f = r == null ? "No " + (i?.title ?? n) : i?.options?.find((p) => p.id === r)?.label ?? String(r);
    return { id: o, title: f, columns: Vt(e, s.buckets, t.as_of, ur(n, r)) };
  }) : [{ id: "", columns: Vt(e, [], t.as_of) }];
}
function fr(e) {
  const t = /* @__PURE__ */ new Map(), n = de([]), a = de(), i = de([]), o = de(), s = de([void 0]), r = q(0), f = de(), p = q(!1), c = q(!1), u = de(/* @__PURE__ */ new Map()), $ = Z(() => _n(e.schema(), a.value)), x = rn(), j = de([]), z = de(/* @__PURE__ */ new Set());
  let C = /* @__PURE__ */ new Map(), y = /* @__PURE__ */ new Map(), O = 0, N = 0, F = 0;
  const ie = () => ({
    filters: n.value,
    saved: a.value,
    lanes: i.value,
    backlog: o.value,
    anchors: s.value,
    backlogIndex: r.value,
    visible: j.value,
    subgroupLimited: c.value,
    columnEdges: C,
    rowOffsets: y,
    sequence: N
  }), oe = /* @__PURE__ */ new Map();
  let ne = e.firstView;
  function Ae(P, D = !1) {
    ct(P) && (oe.clear(), t.clear(), xe(), D || e.accessLost()), f.value = P;
  }
  function xe() {
    O++, x(), N = 0, a.value = void 0, j.value = [], z.value = /* @__PURE__ */ new Set(), C = /* @__PURE__ */ new Map(), y = /* @__PURE__ */ new Map(), i.value = [], o.value = void 0, s.value = [void 0], r.value = 0, f.value = void 0, c.value = !1, p.value = !1, u.value = /* @__PURE__ */ new Map();
  }
  const Ie = () => JSON.stringify([e.board().board_id, e.schema().generation, e.tab()]);
  se([() => e.board().board_id, () => e.schema().generation, e.tab], ([P, D, Q], [we, d, h]) => {
    P !== we && (F = 0), P !== we || D !== d ? (oe.clear(), t.clear()) : oe.set(h, ie()), n.value = [], xe();
    const k = oe.get(Q);
    k && (n.value = k.filters, a.value = k.saved, i.value = k.lanes, o.value = k.backlog, s.value = k.anchors, r.value = k.backlogIndex, j.value = k.visible, c.value = k.subgroupLimited, C = k.columnEdges, y = k.rowOffsets, N = k.sequence);
  }, { flush: "sync" }), se(() => e.board().access.read, (P) => {
    P || (oe.clear(), xe());
  }, { flush: "sync" }), rt(() => {
    O++, x();
  });
  function Ve(P) {
    n.value = P, xe();
  }
  function qe(P) {
    return Math.max(N, F, P ?? 0) || void 0;
  }
  function fe(P) {
    const D = e.tab();
    if (D !== "board" && D !== "backlog" || p.value) return;
    const Q = Math.max(F, P ?? 0), we = D === "backlog" ? !!o.value && o.value.as_of >= Q : !!i.value.length && i.value.every((d) => d.columns.every((h) => !j.value.length || j.value.includes(h.id) ? (h.asOf ?? 0) >= Q : !0));
    !f.value && we || _e({ minSeq: P, revalidate: !1 });
  }
  async function _e({ minSeq: P, revalidate: D } = { revalidate: !1 }, Q) {
    F = Math.max(F, P ?? 0), D && (oe.clear(), t.clear());
    const we = e.tab();
    if (we !== "board" && we !== "backlog") return;
    const d = e.board();
    if (!d.access.read) {
      xe();
      return;
    }
    const h = Ie(), k = x(), W = a.value, I = n.value, Y = !D && ne?.board === d.board_id && ne.tab === we ? ne : void 0;
    ne = void 0, p.value = !0, f.value = void 0;
    try {
      const re = e.readView?.() ?? Jt(e.work, d.board_id), le = !D && t.get(h) || await (Y?.view ?? re(da(we)));
      if (!k()) return;
      W && Sn(d.board_id, e.schema().generation, W, I) !== Sn(d.board_id, e.schema().generation, le, I) && (i.value = [], o.value = void 0, s.value = [void 0], r.value = 0, C.clear(), y.clear()), t.set(h, le);
      const he = Cn(le, I), pe = qe(P), ve = Y && !I.length ? await Y.page : void 0;
      if (!k()) return;
      const We = ve && ve.as_of >= (pe ?? 0) ? ve : void 0;
      if (we === "backlog") {
        const Se = Q ?? r.value, w = s.value[Se], S = ua, R = _t(We ?? (I.length || le.view.group_by ? await e.work.boardRead(d.board_id, "query", { ...he, limit: S, after: w, min_seq: pe }) : await e.work.runView(le.view_id, { limit: S, after: w, min_seq: pe })));
        if (!k()) return;
        o.value = R, r.value = Se, N = Math.max(N, R.as_of);
      } else {
        const Se = i.value.flatMap((g) => g.columns), w = Se.filter((g) => j.value.includes(g.id) && !z.value.has(g.id)), S = le.view.sub_group_by, R = !!Se.length && !D && !S;
        if (R && !w.length) return;
        const U = R ? an(he.where, { field: "state", op: "in", value: w.map((g) => g.state) }) : he.where, be = Math.min(Zt, Math.max(ca, ...w.map((g) => g.items.length))), Pe = { ...he, where: U, group_by: "state", sub_group_by: S, limit: be, min_seq: pe };
        let ze = We ?? (R || I.length ? await e.work.boardRead(d.board_id, "query", Pe) : await e.work.runView(le.view_id, { limit: be, min_seq: pe }));
        if (!k()) return;
        const Be = !!S && (ze.group_limited === !0 || !!ze.group_after);
        if (Be && (ze = await e.work.boardRead(d.board_id, "query", { ...Pe, sub_group_by: void 0 }), !k()))
          return;
        _t(ze);
        const je = dr(_n(e.schema(), le), ze, Be ? void 0 : S), Ye = new Map(Se.map((g) => [g.id, g])), Xe = new Set(w.map((g) => g.id)), et = await Promise.all(je.map(async (g) => ({
          ...g,
          columns: await Promise.all(g.columns.map(async (b) => {
            const T = Ye.get(b.id);
            if (!T) return b;
            if (z.value.has(b.id) || R && !Xe.has(b.id)) return T;
            if (D || (b.items = cr(b, T)), T.items.length <= Zt || b.count <= b.items.length) return b;
            const A = y.get(b.id) ?? 0, L = Xe.has(b.id) && A >= An ? lr(C.get(b.id), A, T.items.length) : void 0, ue = T.items.findIndex((_) => _.id === b.items.at(-1)?.id) + 1, ce = Ln(b.items, T.items.slice(ue || b.items.length), b.count);
            if (!L) return { ...b, items: ce, after: ce.length < b.count ? T.after : void 0 };
            const ge = ce.findIndex((_) => _.id === L.cursor.id) + 1 || L.row, Ce = Math.min(2 * mt, T.items.length - L.row), ye = _t(await e.work.boardRead(
              d.board_id,
              "query",
              Pn(he, { ...b, after: L.cursor }, pe, Ce)
            )), Re = Ln([...ce.slice(0, ge), ...ye.items ?? []], ce.slice(ge + Ce), b.count), M = ge + Ce >= ce.length ? ye.after : T.after;
            return { ...b, items: Re, after: Re.length < b.count ? M : void 0 };
          }))
        })));
        if (!k()) return;
        const v = new Map(i.value.flatMap((g) => g.columns.map((b) => [b.id, b])));
        i.value = et.map((g) => ({
          ...g,
          columns: g.columns.map((b) => {
            const T = v.get(b.id), A = T !== Ye.get(b.id) || u.value.get(b.id) === !0;
            return T && (A || z.value.has(b.id)) ? T : b;
          })
        })), c.value = Be, N = Math.max(N, ze.as_of);
      }
      a.value = le;
    } catch (re) {
      k() && Ae(re, D);
    } finally {
      k() && (p.value = !1);
    }
  }
  function Te(P, D) {
    const Q = new Map(u.value);
    D === void 0 ? Q.delete(P) : Q.set(P, D), u.value = Q;
  }
  async function V(P) {
    if (u.value.get(P.id) === !0 || !P.after || !a.value) return;
    const D = O, Q = e.board().board_id, we = P.after, d = Pn(Cn(a.value, n.value), P, qe());
    Te(P.id, !0);
    try {
      const h = _t(await e.work.boardRead(Q, "query", d));
      if (D !== O) return;
      const k = new Set(P.items.map((I) => I.id)), W = (h.items ?? []).filter((I) => !k.has(I.id));
      W.length && i.value.some((I) => I.columns.includes(P)) && C.set(P.id, [...C.get(P.id) ?? [], { row: P.items.length, cursor: we }]), i.value = i.value.map((I) => ({
        ...I,
        columns: I.columns.map((Y) => Y === P ? {
          ...Y,
          after: h.after,
          items: [...Y.items, ...W]
        } : Y)
      })), N = Math.max(N, h.as_of), Te(P.id);
    } catch (h) {
      if (D !== O) return;
      Te(P.id, h), ct(h) && Ae(h);
    }
  }
  function G(P, D) {
    const Q = y.get(P) ?? 0;
    return y.set(P, D), D >= An && Math.floor(D / mt) !== Math.floor(Q / mt);
  }
  function me(P) {
    return P.length ? p.value ? !0 : i.value.some((D) => D.columns.some((Q) => P.includes(Q.id) && (Q.asOf ?? 0) < F)) : !1;
  }
  async function B(P) {
    const D = o.value;
    if (!(p.value || !D)) {
      if (P === 1) {
        if (!D.after) return;
        s.value = [...s.value.slice(0, r.value + 1), D.after];
      } else if (!r.value) return;
      await _e(void 0, r.value + P);
    }
  }
  return {
    context: $,
    lanes: i,
    backlog: o,
    backlogIndex: r,
    error: f,
    fetching: p,
    paging: u,
    subgroupLimited: c,
    visible: j,
    held: z,
    select: Ve,
    activate: fe,
    refresh: _e,
    more: V,
    pageBacklog: B,
    visibleRow: G,
    visibleNeedsRefresh: me
  };
}
const pr = ["aria-label"], vr = {
  key: 0,
  class: "kanban-view-notice",
  role: "status"
}, br = {
  key: 4,
  class: "kanban-board-pane"
}, mr = /* @__PURE__ */ Ne({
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
    const a = tt(() => import("./BacklogEditor-D86pKvgv.js")), i = tt(() => import("./BacklogTable-Bjs6Ixc-.js")), o = e, s = n, r = de([]), f = /* @__PURE__ */ new Map(), p = q(""), c = q(), u = q(), $ = q(), x = de(), j = de(/* @__PURE__ */ new Set()), z = de(), C = de(), y = de(), O = Z(() => o.board.access.read && o.board.access.write), N = Z(() => on(o.schema.extensions, o.board.access)), F = fr({
      board: () => o.board,
      schema: () => o.schema,
      tab: () => o.route.tab,
      work: o.work,
      firstView: o.firstView,
      readView: () => o.readView,
      accessLost: () => {
        y.value = void 0, C.value = void 0, s("accessLost"), P(void 0, !0);
      }
    }), { context: ie, lanes: oe, backlog: ne, backlogIndex: Ae, error: xe, fetching: Ie, paging: Ve, subgroupLimited: qe } = F, fe = Z(() => oe.value.find((w) => w.id === p.value) ?? oe.value[0]), _e = Z((w) => {
      if (!o.board.access.read) return;
      const S = o.schema.generation;
      if (o.route.tab !== "board") return w?.generation === S ? w : void 0;
      if (fe.value) return { generation: S, lane: fe.value, context: ie.value, paging: Ve.value };
    }), Te = Z(() => oe.value.some((w) => w.columns.some((S) => S.count > 0))), V = Z((w) => {
      if (o.route.tab !== "board" || !oe.value.length || r.value.length) return w;
      const S = new Map(ie.value.statuses.map((Pe) => [Pe.id, la(Pe)]));
      let R = 0, U = 0, be = 0;
      for (const { columns: Pe } of oe.value)
        for (const { count: ze, state: Be } of Pe) {
          const je = S.get(Be);
          je !== "success" && (R += ze), je === "info" && (U += ze), je === "danger" && (be += ze);
        }
      return `${R.toLocaleString()} open · ${U.toLocaleString()} in progress · ${be.toLocaleString()} blocked`;
    }), G = o.usePrincipalNames?.(() => ((o.route.tab === "backlog" ? ne.value?.items : fe.value?.columns.filter((S) => F.visible.value.includes(S.id)).flatMap((S) => S.items)) ?? []).map((S) => Yt(S.values.assignee)));
    let me = !0;
    rt(() => {
      me = !1;
    });
    let B;
    function P(w, S = !1) {
      (o.invalidate ?? B?.invalidate)?.(w, S);
    }
    t({ refresh: F.refresh, boardSummary: V }), se(() => o.board.board_id, (w, S, R) => {
      if (o.invalidate) return;
      const U = ka(async (Pe) => {
        Pe.revalidate && await o.revalidate?.(), me && o.board.board_id === w && await F.refresh(Pe);
      });
      B = U;
      const be = wa(w, U);
      U.invalidate(), R(() => {
        be(), U.stop(), B === U && (B = void 0);
      });
    }, { immediate: !0, flush: "sync" });
    let D = !1;
    Aa(() => {
      D = !0;
    }), La(() => {
      D && (D = !1, P());
    });
    let Q = !1;
    ra(() => {
      Q && !o.invalidate && P(void 0, !0), Q = !0;
    }), se([() => o.board.board_id, () => o.schema.generation], () => {
      f.clear(), r.value = [], p.value = "";
    }), se(() => o.route.tab, (w) => {
      r.value = f.get(w) ?? [], y.value = void 0, z.value = void 0, C.value = void 0, F.activate(o.sequence);
    }, { immediate: !0 }), se(() => o.schema.generation, () => P()), se(() => o.board.access.write, (w) => {
      w || (y.value = void 0, C.value = void 0);
    }), se(N, (w) => {
      const S = new Set(w.map((U) => U.id)), R = r.value.filter((U) => !U.id.includes(":") || S.has(U.id));
      R.length !== r.value.length && we(R);
    });
    function we(w) {
      f.set(o.route.tab, w), r.value = w, F.select(w.map((S) => S.selection)), F.activate(o.sequence);
    }
    function d(w) {
      const S = typeof w.state == "string" ? w.state : void 0;
      x.value = { item: w.id, status: S }, s("openIssue", w, I(w));
    }
    function h(w) {
      if (o.route.tab !== "board") return;
      const S = F.visible.value;
      F.visible.value = w, S.length && F.visibleNeedsRefresh(w.filter((R) => !S.includes(R))) && P();
    }
    function k(w) {
      const S = F.held.value;
      S.size === w.length && w.every((R) => S.has(R)) || (F.held.value = new Set(w), S.size && !w.length && P());
    }
    function W(w, S) {
      o.route.tab === "board" && F.visibleRow(w, S) && P();
    }
    se(() => o.route.issue, async (w, S) => {
      if (w || !S) return;
      const R = x.value ?? { item: S };
      await Ke(), o.route.tab === "board" && u.value?.restore(R.item, R.status), o.route.tab === "backlog" && $.value?.restore(R.item);
    });
    function I(w) {
      return G?.(Yt(w.values.assignee));
    }
    async function Y(w) {
      const S = await io(o.work, o.board.board_id, w, ["transitions"]), R = ie.value.itemTypes.find((be) => be.id === S.item.type)?.process, U = ie.value.definitions.find((be) => be.id === R)?.transitions;
      return { ...S, transitions: S.transitions?.filter((be) => !U?.some((Pe) => Pe.id === be.id && Pe.preparer)) };
    }
    function re(w, S) {
      const R = ie.value.itemTypes.find((U) => U.id === w.type)?.process;
      return ie.value.definitions.find((U) => U.id === R)?.states.find((U) => U.id === S)?.require;
    }
    async function le(w) {
      if (!O.value) return [];
      const S = await Y(w.id);
      return !S.access.write || S.item.state !== w.state ? [] : [...new Set((S.transitions ?? []).filter((R) => In(
        S,
        { item: w.id, source: String(S.item.state), target: R.to },
        re(w, R.to)
      )).map((R) => R.to))];
    }
    function he(w, S) {
      const R = new Set(j.value);
      S ? R.add(w) : R.delete(w), j.value = R;
    }
    async function pe(w) {
      if (!O.value || j.value.has(w.item) || C.value) return { status: "rejected" };
      const S = o.board.board_id;
      he(w.item, !0), z.value = void 0;
      try {
        const R = await Y(w.item);
        if (!me || o.board.board_id !== S || !O.value) return { status: "rejected" };
        const U = In(R, w, re(R.item, w.target));
        if (!U) throw new Error("Work does not currently allow this move. Check the issue’s status and required fields.");
        if (U.required.length)
          return x.value = { item: w.item, status: w.source }, s("moveForm", { detail: R, plan: U }), { status: "fields" };
        const be = await ve(Rn(U.operations));
        if (be) return { status: "applied", sequence: be.seq ?? be.as_of };
      } catch (R) {
        o.board.board_id === S && (z.value = R);
      } finally {
        he(w.item, !1);
      }
      return { status: "rejected" };
    }
    async function ve(w) {
      if (!O.value || C.value && C.value !== w) return;
      const S = w.ops[0].item, R = o.board.board_id;
      z.value = void 0, he(S, !0);
      try {
        const U = await sr(o.work, R, w);
        return !me || o.board.board_id !== R ? void 0 : (C.value = void 0, y.value = void 0, P(U.seq ?? U.as_of), U);
      } catch (U) {
        if (!me || o.board.board_id !== R) return;
        U instanceof Ue && U.retryable ? (C.value = w, await F.refresh()) : (C.value = void 0, ct(U) && P(void 0, !0)), z.value = U;
      } finally {
        he(S, !1);
      }
    }
    function We(w) {
      !O.value || C.value || (z.value = void 0, y.value = w);
    }
    function Se(w) {
      w.length && ve(Rn(w));
    }
    return (w, S) => e.board.access.read ? bt((m(), E("section", {
      key: 0,
      class: "kanban-views",
      "aria-label": e.route.tab === "board" ? "Board" : "Backlog view"
    }, [
      bt(ee("div", {
        ref_key: "statusHost",
        ref: c,
        class: "kanban-status-host"
      }, null, 512), [
        [Ct, e.route.tab === "board"]
      ]),
      e.route.tab === "board" || e.route.tab === "backlog" ? (m(), X(rr, {
        key: 0,
        board: e.board.board_id,
        context: l(ie),
        placements: N.value,
        selection: r.value,
        control: e.filterHost,
        onApply: we
      }, null, 8, ["board", "context", "placements", "selection", "control"])) : K("", !0),
      l(xe) || z.value && !y.value ? (m(), E("div", {
        key: 1,
        class: Qe(["kx-notice error kanban-view-notice", { "kanban-move-notice": e.route.tab === "board" && !l(xe) }]),
        role: "alert"
      }, [
        J(l(Oe), {
          icon: "tabler:alert-circle",
          "aria-hidden": "true"
        }),
        ee("span", null, ke(l(ut)(l(xe) || z.value).message), 1),
        l(xe) ? (m(), X(l(Le), {
          key: 0,
          label: "Retry",
          text: "",
          size: "small",
          onClick: S[0] || (S[0] = (R) => P(void 0, !0))
        })) : K("", !0),
        C.value ? (m(), X(l(Le), {
          key: 1,
          label: "Retry write",
          text: "",
          size: "small",
          disabled: j.value.size > 0,
          onClick: S[1] || (S[1] = (R) => ve(C.value))
        }, null, 8, ["disabled"])) : K("", !0),
        !l(xe) && !C.value ? (m(), X(l(Le), {
          key: 2,
          text: "",
          rounded: "",
          size: "small",
          severity: "secondary",
          "aria-label": "Dismiss move message",
          onClick: S[2] || (S[2] = (R) => z.value = void 0)
        }, {
          icon: Ee(() => [
            J(l(Oe), {
              icon: "tabler:x",
              "aria-hidden": "true"
            })
          ]),
          _: 1
        })) : K("", !0)
      ], 2)) : K("", !0),
      l(Ie) && !fe.value && !l(ne) ? (m(), X(sa, {
        key: 2,
        variant: e.route.tab === "board" ? "board" : "rows",
        label: "Loading issues…",
        compact: e.compact
      }, null, 8, ["variant", "compact"])) : K("", !0),
      e.route.tab === "board" && fe.value ? (m(), E($e, { key: 3 }, [
        l(qe) ? (m(), E("p", vr, "Work could not load the swimlanes. Showing status columns.")) : K("", !0),
        Te.value ? K("", !0) : (m(), X(Kt, {
          key: 1,
          icon: "tabler:layout-kanban",
          role: "status",
          title: r.value.length ? "No issues match these filters." : "No issues on this board."
        }, null, 8, ["title"])),
        l(oe).length > 1 ? (m(), X(zt, {
          key: 2,
          to: c.value,
          disabled: !c.value
        }, [
          J(l(It), {
            "model-value": fe.value.id,
            options: l(oe),
            "option-value": "id",
            "option-label": "title",
            "aria-label": "Swimlane",
            size: "small",
            "onUpdate:modelValue": S[3] || (S[3] = (R) => p.value = R)
          }, null, 8, ["model-value", "options"])
        ], 8, ["to", "disabled"])) : K("", !0)
      ], 64)) : K("", !0),
      _e.value ? bt((m(), E("div", br, [
        (m(), X(nr, {
          ref_key: "boardViewport",
          ref: u,
          key: _e.value.lane.id,
          active: e.route.tab === "board",
          columns: _e.value.lane.columns,
          context: _e.value.context,
          placements: N.value,
          writable: O.value,
          compact: e.compact,
          "pending-ids": j.value,
          paging: _e.value.paging,
          destinations: le,
          person: I,
          move: pe,
          "open-issue-state": e.openIssueState,
          "status-host": c.value,
          frozen: !!e.route.issue,
          onVisible: h,
          onHold: k,
          onWindow: W,
          onOpen: d,
          onMore: l(F).more,
          onPrefetch: S[4] || (S[4] = (R) => s("prefetchIssue", R)),
          onCancelPrefetch: S[5] || (S[5] = (R) => s("cancelPrefetch"))
        }, null, 8, ["active", "columns", "context", "placements", "writable", "compact", "pending-ids", "paging", "open-issue-state", "status-host", "frozen", "onMore"]))
      ], 512)), [
        [Ct, e.route.tab === "board"]
      ]) : K("", !0),
      (m(), X(Ft, { max: 1 }, [
        e.route.tab === "backlog" && l(ne) ? (m(), X(l(i), {
          key: 0,
          ref_key: "backlogTable",
          ref: $,
          page: l(ne),
          "page-index": l(Ae),
          context: l(ie),
          writable: O.value,
          "can-edit": !!e.fieldControl,
          fetching: l(Ie),
          person: I,
          "pending-ids": j.value,
          onOpen: d,
          onPage: l(F).pageBacklog,
          onEdit: We
        }, {
          empty: Ee(() => [
            J(Kt, {
              icon: "tabler:list-details",
              role: "status",
              title: r.value.length ? "No issues match these filters." : "No issues in the backlog."
            }, null, 8, ["title"])
          ]),
          _: 1
        }, 8, ["page", "page-index", "context", "writable", "can-edit", "fetching", "pending-ids", "onPage"])) : K("", !0)
      ], 1024)),
      y.value && O.value && e.fieldControl ? (m(), X(l(a), {
        key: y.value.id,
        board: e.board.board_id,
        work: e.work,
        item: y.value,
        fields: l(ie).fields,
        "field-control": e.fieldControl,
        pending: j.value.has(y.value.id),
        locked: !!C.value,
        "mutation-error": z.value,
        onClose: S[6] || (S[6] = (R) => y.value = void 0),
        onApply: Se,
        onRetry: S[7] || (S[7] = (R) => C.value && ve(C.value))
      }, null, 8, ["board", "work", "item", "fields", "field-control", "pending", "locked", "mutation-error"])) : K("", !0)
    ], 8, pr)), [
      [Ct, e.route.tab === "board" || e.route.tab === "backlog"]
    ]) : K("", !0);
  }
}), hr = /* @__PURE__ */ Ne({
  __name: "DrawerExtensions",
  props: {
    board: {},
    item: {},
    placements: {}
  },
  setup(e) {
    const t = e, n = Z(() => t.item && uo(t.placements, t.item.type));
    return (a, i) => e.item && n.value ? (m(), E($e, { key: 0 }, [
      (m(!0), E($e, null, Fe(n.value.badges, (o) => (m(), X(Tt, {
        key: o.id,
        placement: o,
        input: { item: l(ba)(e.item) }
      }, null, 8, ["placement", "input"]))), 128)),
      (m(!0), E($e, null, Fe(n.value.panels, (o) => (m(), X(Tt, {
        key: o.id,
        placement: o,
        input: { board: e.board, item: e.item.id }
      }, null, 8, ["placement", "input"]))), 128))
    ], 64)) : K("", !0);
  }
}), Ps = ":host{--kanban-green: var(--p-success-700);--kanban-cyan: var(--p-info-700);--kanban-orange: var(--p-warn-600)}:host(.w-theme-dark){--kanban-green: var(--p-success-400);--kanban-cyan: var(--p-info-400);--kanban-orange: var(--p-warn-400)}@media(prefers-color-scheme:dark){:host(:not(.w-theme-light)){--kanban-green: var(--p-success-400);--kanban-cyan: var(--p-info-400);--kanban-orange: var(--p-warn-400)}}.kanban-views{display:flex;flex-direction:column;flex:1 1 0;min-block-size:0;min-inline-size:0;gap:var(--kanban-half);padding:var(--kanban-gutter);position:relative}.kanban-window-tools,.kanban-filter-chips,.kanban-status-nav{display:flex;align-items:center;gap:var(--kanban-quarter);min-inline-size:0}.kanban-window-tools,.kanban-filter-chips{flex-wrap:wrap}.kanban-status-nav{overflow-x:auto;scrollbar-width:none}.kanban-status-nav>button{flex:none}.kanban-status-nav>button[aria-current=true]{background:var(--kx-wash-primary);border-color:var(--p-focus-ring-color)}.kanban-filter-chips>button{max-inline-size:100%;text-align:start}.kanban-filter-anchor{position:relative}.kanban-filter-anchor .kanban-filter-popover{inset:auto!important;inset-block-start:100%!important;inset-inline-end:0!important}@container kanban-page (max-width: 679px){.kanban-filter-anchor .kanban-filter-popover{inset-inline-start:0!important;inset-inline-end:auto!important}}.kanban-filter-fields{display:grid;gap:12px;inline-size:min(16rem,calc(100vw - 5rem))}.kanban-filter-field{display:grid;gap:4px;min-inline-size:0;font-weight:600}.kanban-filter-field>[role=combobox]{font-weight:400}.kanban-filter-trigger[aria-expanded=true]{background:var(--p-content-hover-background)}.kanban-view-notice{display:flex;align-items:center;flex-wrap:wrap;gap:8px;margin:0}.kanban-view-notice>span{flex:1 1 12rem}.kanban-view-notice small{overflow-wrap:anywhere}.kanban-move-notice.kx-notice.error{position:absolute;inset-block-start:var(--kanban-gutter);inset-inline-end:var(--kanban-gutter);inline-size:max-content;max-inline-size:min(24rem,calc(100% - 2 * var(--kanban-gutter)));box-sizing:border-box;z-index:3;background:color-mix(in srgb,var(--p-danger-500) 12%,var(--p-content-background));box-shadow:var(--kx-shadow-md)}.kanban-board-pane{display:flex;flex:1 1 0;min-block-size:0;min-inline-size:0}.kanban-board-viewport{min-inline-size:0;min-block-size:0;flex:1 1 0;overflow-x:auto;overflow-y:hidden;overscroll-behavior-x:contain;scrollbar-width:thin;row-gap:var(--kanban-quarter);column-gap:var(--kanban-half);position:relative}.kanban-board-viewport[data-moving=true]{cursor:grabbing;user-select:none}.kanban-board-track{position:relative;block-size:100%}.kanban-column{container:kanban-lane / inline-size;box-sizing:border-box;display:flex;flex-direction:column;position:absolute;inset-block:0;background:var(--kx-surface-1);border:1px solid var(--p-content-border-color);border-radius:var(--kx-radius-14);transition:background-color var(--kanban-motion),border-color var(--kanban-motion)}.kanban-column[data-drop-target=true]{background:var(--kx-wash-primary);border-color:color-mix(in srgb,var(--p-primary-color) 40%,var(--p-content-border-color))}.kanban-column-head{box-sizing:border-box;display:flex;align-items:center;gap:var(--kanban-half);min-block-size:var(--kx-control-height);padding:var(--kanban-quarter) var(--kanban-half) 0 calc(var(--kanban-half) + var(--kanban-quarter))}.kanban-column-head h2{margin:0;min-inline-size:0;overflow:hidden;text-overflow:ellipsis;white-space:nowrap;font-size:13px;font-weight:600;line-height:1.5;color:var(--p-text-color)}.kanban-column-count{flex:none;margin-inline-start:auto;min-inline-size:22px;padding:0 6px;box-sizing:border-box;border-radius:999px;background:var(--kx-surface-2);color:var(--p-text-muted-color);font-size:11px;font-weight:600;line-height:18px;text-align:center;font-variant-numeric:tabular-nums}.kanban-column-signal{flex:none;inline-size:8px;block-size:8px;border-radius:50%;background:var(--kx-text-faint);box-shadow:0 0 0 3px color-mix(in srgb,var(--kx-text-faint) 18%,transparent)}.kanban-column-signal[data-status-tone=info]{--kanban-signal: var(--p-info-500)}.kanban-column-signal[data-status-tone=success]{--kanban-signal: var(--p-success-500)}.kanban-column-signal[data-status-tone=danger]{--kanban-signal: var(--p-danger-500)}.kanban-column-signal[data-status-tone]{background:var(--kanban-signal, var(--kx-text-faint));box-shadow:0 0 0 3px color-mix(in srgb,var(--kanban-signal, var(--kx-text-faint)) 18%,transparent)}.kanban-column-body{contain:layout paint;overflow:auto;overflow-anchor:none;overscroll-behavior-block:contain;padding:var(--kanban-quarter);min-block-size:0;flex:1;scrollbar-width:thin;scrollbar-gutter:stable both-edges}.kanban-row-track{position:relative}.kanban-row{position:absolute;inset-inline:0}.kanban-board-viewport[data-moving=true] .kanban-row{transition:transform var(--kanban-motion) cubic-bezier(.2,.75,.25,1)}.kanban-drop-slot{box-sizing:border-box;block-size:100%;border-radius:var(--p-content-border-radius);border:1px dashed var(--p-focus-ring-color);background:var(--kx-wash-primary)}.kanban-drag-lift{position:fixed;inset:0 auto auto 0;pointer-events:none;z-index:4;will-change:transform}.kanban-drag-lift .kanban-card.kx-card{border-color:var(--p-focus-ring-color);box-shadow:var(--kx-shadow-lg)}.kanban-card.kx-card{display:grid;grid-template-rows:minmax(0,1fr) 20px;gap:var(--kanban-quarter);box-sizing:border-box;block-size:100%;padding:8px var(--kanban-half);border-radius:var(--kx-radius-10);cursor:default;transition-duration:var(--kanban-motion)}.kanban-card.kx-card:focus-within{border-color:var(--p-focus-ring-color);box-shadow:0 0 0 1px var(--p-focus-ring-color)}.kanban-card[aria-busy=true]{opacity:.6}.kanban-card-title{display:block;align-self:start;inline-size:100%;min-block-size:0;padding:0;border:0;border-radius:var(--kx-radius-4);background:transparent;color:var(--p-text-color);font:inherit;font-size:13px;font-weight:500;line-height:18px;text-align:start;cursor:pointer}.kanban-card-title>span,.kanban-backlog-summary{display:-webkit-box;-webkit-box-orient:vertical;-webkit-line-clamp:2;line-clamp:2;overflow:hidden;overflow-wrap:anywhere}.kanban-card[data-compact=true] .kanban-card-title>span{-webkit-line-clamp:1;line-clamp:1}.kanban-card-meta,.kanban-card-badges{display:flex;align-items:center;min-inline-size:0;gap:var(--kanban-quarter)}.kanban-card-meta{color:var(--p-text-muted-color);font-size:12px;line-height:16px}.kanban-card-type,.kanban-card-priority{display:grid;place-items:center;flex:none;inline-size:14px;block-size:14px;color:var(--p-text-muted-color)}.kanban-card-type svg,.kanban-card-priority svg{inline-size:14px;block-size:14px}.kanban-card-type[data-type=epic]{color:var(--kx-tone-violet)}.kanban-card-type[data-type=story]{color:var(--kanban-green)}.kanban-card-type[data-type=task]{color:var(--kx-tone-blue)}.kanban-card-type[data-type=bug]{color:var(--p-danger-500)}.kanban-card-type[data-type=sub_task]{color:var(--kanban-cyan)}.kanban-card-priority[data-priority=highest]{color:var(--p-danger-500)}.kanban-card-priority[data-priority=high]{color:var(--kanban-orange)}.kanban-card-priority[data-priority=low],.kanban-card-priority[data-priority=lowest]{color:var(--kx-tone-blue)}.kanban-card-key{flex:none;font-weight:500;white-space:nowrap}.kanban-card-badges{flex:0 1 auto;overflow:hidden}.kanban-card-chip.kx-tag-sm{flex:0 1 auto;min-inline-size:40px;max-inline-size:100%;padding-inline:5px;gap:3px}.kanban-card-chip>svg{flex:none}@container kanban-lane (max-width: 238px){.kanban-card-badges{display:none}}.kanban-card-chip>span{min-inline-size:0;overflow:hidden;text-overflow:ellipsis}.kanban-card-chip>b{flex:none;font-weight:600}.kanban-points{flex:none;margin-inline-start:auto;min-inline-size:18px;padding:0 5px;box-sizing:border-box;border-radius:999px;background:var(--kx-surface-2);font-size:11px;font-weight:600;line-height:18px;text-align:center;font-variant-numeric:tabular-nums}.kanban-assignee{display:inline-grid;place-items:center;flex:none;inline-size:20px;block-size:20px;border-radius:50%;line-height:1;font-size:10px;font-weight:700}.kanban-card-meta>.kanban-assignee{margin-inline-start:auto}.kanban-card-meta>.kanban-points+.kanban-assignee{margin-inline-start:0}.kanban-assignee svg{inline-size:12px;block-size:12px}.kanban-tone-blue.kanban-tone-blue{color:var(--kx-tone-blue);background:color-mix(in srgb,var(--kx-tone-blue) 15%,transparent)}.kanban-tone-violet.kanban-tone-violet{color:var(--kx-tone-violet);background:color-mix(in srgb,var(--kx-tone-violet) 15%,transparent)}.kanban-tone-amber.kanban-tone-amber{color:var(--kx-tone-amber);background:color-mix(in srgb,var(--kx-tone-amber) 15%,transparent)}.kanban-tone-success.kanban-tone-success{color:var(--kanban-green);background:var(--kx-wash-success)}.kanban-tone-info.kanban-tone-info{color:var(--kanban-cyan);background:var(--kx-wash-info)}.kanban-card .kanban-card-menu{position:absolute;inset-block-start:6px;inset-inline-end:6px;box-sizing:border-box;inline-size:24px;block-size:24px;min-block-size:0;padding:0;border-radius:var(--kx-radius-6);background:var(--p-content-background);box-shadow:var(--kx-shadow-sm);cursor:grab;touch-action:none;opacity:0;transition:opacity var(--kanban-motion)}.kanban-card:hover .kanban-card-menu,.kanban-card .kanban-card-menu:focus-visible{opacity:1}@media(any-pointer:coarse){.kanban-card .kanban-card-menu{opacity:1}.kanban-card-title{padding-inline-end:24px}}.kanban-card-menu svg{inline-size:15px;block-size:15px}.kanban-board-viewport[data-moving=true] .kanban-card-menu{cursor:grabbing}.kanban-column-footer,.kanban-column-empty{text-align:center;font-size:13px;color:var(--p-text-muted-color)}.kanban-column-empty{display:flex;align-items:center;justify-content:center;gap:var(--kanban-quarter)}.kanban-column-empty svg{inline-size:var(--p-icon-size, 1rem);block-size:var(--p-icon-size, 1rem)}.kanban-column-footer p{margin:4px 0;overflow-wrap:anywhere}.kanban-column-empty{margin:0;padding:12px 8px}@media(prefers-reduced-motion:reduce){.kanban-card-menu,.kanban-card.kx-card,.kanban-board-viewport[data-moving=true] .kanban-row{transition:none}}.kanban-backlog{display:flex;flex-direction:column;flex:1;min-inline-size:0;min-block-size:0}.kanban-backlog-table{min-block-size:0;overflow:auto}.kanban-backlog-issue{display:flex;align-items:center;gap:var(--kanban-half);min-inline-size:0}button.kanban-backlog-title{display:flex;align-items:baseline;gap:var(--kanban-half);min-inline-size:0;padding:0;border:0;border-radius:var(--kx-radius-4);background:transparent;color:var(--p-text-color);font:inherit;font-size:13px;line-height:20px;text-align:start;cursor:pointer}button.kanban-backlog-title:hover .kanban-backlog-summary{color:var(--p-primary-color)}.kanban-backlog-key{flex:none;font-size:12px;font-weight:500;color:var(--p-text-muted-color)}.kanban-backlog-summary{font-weight:500;-webkit-line-clamp:1;line-clamp:1}.kanban-backlog-status{inline-size:9rem}.kanban-backlog-actions{inline-size:44px}.kanban-status-value,.kanban-priority-label,.kanban-person{display:inline-flex;align-items:center;gap:var(--kanban-half);min-inline-size:0;font-size:13px;white-space:nowrap}.kanban-status-value .kanban-column-signal{inline-size:7px;block-size:7px}.kanban-person>span:last-child{overflow:hidden;text-overflow:ellipsis}.kanban-empty-value{color:var(--kx-text-faint)}.kanban-backlog-pager{display:flex;align-items:center;justify-content:end;gap:8px;flex:none;padding-block:4px;border-block-start:1px solid var(--p-content-border-color)}.kanban-row-dialog{inline-size:min(26rem,calc(100% - 1rem))}.kanban-row-form{display:grid;gap:.75rem}.kanban-visually-hidden{position:absolute;width:1px;height:1px;overflow:hidden;clip-path:inset(50%)}@media(max-width:40rem){button.kanban-backlog-title{display:grid;gap:2px}.kanban-backlog-status{inline-size:6.5rem}.kanban-backlog .kanban-backlog-secondary{display:none}}.kanban-glyph-sprite{position:absolute;inline-size:0;block-size:0;overflow:hidden}.kanban-glyph{flex:none;inline-size:1em;block-size:1em}";
function lt(e) {
  if (Array.isArray(e)) return e;
  if (e === void 0 || Object.keys(e).length === 0) return [];
  throw new Error("Work returned an invalid collection.");
}
function Ms(e, t, n) {
  const a = de([]), i = de(), o = de(), s = q(!1), r = q(!1), f = q(!1), p = rn();
  let c = !1;
  function u() {
    p(), a.value = [], i.value = void 0, o.value = void 0, s.value = !1, r.value = !1, f.value = !1;
  }
  async function $(x = !1) {
    const j = x ? i.value : void 0;
    if (x && (f.value || j === void 0)) return;
    const z = p();
    c = x, f.value = !0, o.value = void 0;
    try {
      const C = await e(j);
      if (!z()) return;
      const y = new Map((x ? a.value : []).map((O) => [t(O), O]));
      for (const O of lt(C.rows)) y.set(t(O), O);
      a.value = Array.from(y.values()), i.value = C.after, r.value = C.incomplete === !0, s.value = !0;
    } catch (C) {
      if (!z()) return;
      ct(C) && (a.value = [], i.value = void 0, s.value = !1, r.value = !1, n?.(C)), o.value = C;
    } finally {
      z() && (f.value = !1);
    }
  }
  return rt(u), { rows: a, after: i, error: o, pending: f, loaded: s, incomplete: r, reset: u, load: $, retry: () => $(c) };
}
const Ts = 20, $s = ["description", "acceptance_criteria"], xa = ["title", "name", "description", "assignee", "priority", "story_points", "due_date"];
function zs(e) {
  return e.compiled;
}
function gr(e) {
  const t = e.values.title ?? e.values.name;
  return typeof t == "string" && t ? t : e.key;
}
function Es(e, t) {
  const n = e.processes.find((i) => i.id === e.item_types.find((o) => o.id === t.type)?.process), a = (i) => n?.states.find((o) => o.id === i)?.name ?? i.replaceAll("_", " ");
  return typeof t.state == "string" ? a(t.state) : Object.values(t.state).map(a).join(", ");
}
function yr(e, t, n = []) {
  const a = new Map(e.fields.map((o) => [o.code, o])), i = /* @__PURE__ */ new Set([...n, ...xa, ...t?.fields ?? []]);
  return Array.from(i).flatMap((o) => {
    const s = a.get(o);
    return s && t?.fields.includes(o) ? [s] : [];
  });
}
function Is(e, t) {
  const n = e.item_types.find((o) => o.id === t.type), i = e.processes.find((o) => o.id === n?.process)?.states.find((o) => o.id === t.state)?.require;
  return yr(e, n, i).filter((o) => Object.hasOwn(t.value_states, o.code));
}
function Rs(e) {
  return xa.includes(e.code);
}
function Qt(e) {
  return e != null && e !== "" && (!Array.isArray(e) || e.length > 0);
}
function As(e, t, n, a) {
  const i = t.access.write && lt(t.transitions).find((p) => p.id === n && p.region === a);
  if (!i) return;
  const o = e.item_types.find((p) => p.id === t.item.type), r = e.processes.find((p) => p.id === o?.process)?.states.find((p) => p.id === i.to), f = new Set([...lt(i.require), ...r?.require ?? []].filter((p) => !Qt(t.item.values[p])));
  return e.fields.filter((p) => f.has(p.code) && t.field_edit?.[p.code] !== "field_denied" && (t.field_edit?.[p.code] === "editable" || p.transition_only));
}
function kr(e, t) {
  if (t === "gate" && e.id !== "reject") return "Finish the required review before moving this issue.";
  if (t === "parallel") return "Complete the required workflow branches before moving this issue.";
  const n = e.when;
  if (n?.rel === "blocks" && n.dir === "inward" && n.where?.field === "category" && n.where.op === "nin" && n.where.value?.length === 2 && n.where.value.includes("completed") && n.where.value.includes("canceled")) {
    if (n.q === "some") return "Link an open blocker to use this transition.";
    if (n.q === "none") return "Resolve or remove open blockers before using this transition.";
  }
  return "The current workflow rules or destination capacity block this transition.";
}
function Ls(e, t) {
  if (!t.access.write) return [];
  const { type: n, state: a } = t.item, i = e.processes.find((c) => c.id === e.item_types.find((u) => u.id === n)?.process), o = lt(i?.transitions), s = lt(t.transitions).filter((c) => !o.some((u) => u.id === c.id && u.preparer)), r = s.map((c) => ({ edge: c }));
  if (!i) return r;
  const f = new Set(i.states.flatMap(({ run: c }) => [c?.on_pass, c?.on_fail, c?.on_cancel, c?.on_exhausted])), p = typeof a == "string" ? [[void 0, a]] : Object.entries(a);
  for (const [c, u] of p) {
    const $ = i.states.find((x) => x.id === u)?.kind;
    for (const x of o)
      x.preparer || x.people === !1 || x.people !== !0 && (x.auto || f.has(x.id)) || !x.any && !lt(x.from).includes(u) || s.some((z) => z.id === x.id && z.region === c) || r.push({ edge: { ...x, region: c }, reason: kr(x, $) });
  }
  return r;
}
function Os(e, t, n) {
  const a = {}, i = [];
  for (const o of n) {
    const s = t[o];
    JSON.stringify(s) !== JSON.stringify(e[o]) && (Qt(s) ? a[o] = s : Qt(e[o]) && i.push(o));
  }
  return { ...Object.keys(a).length ? { values: a } : {}, ...i.length ? { clear: i } : {} };
}
class _a extends Ue {
  constructor(t, n) {
    super({ code: t?.code ?? n, retryable: !1 }, 200), this.finding = t;
  }
}
function wr(e) {
  const t = e.outcomes.find((n) => n.rolled_back || !["applied", "unchanged"].includes(n.status));
  if (t || !e.applied && !e.outcomes.length) {
    const n = e.outcomes.find((a) => a.findings?.length && !a.rolled_back) ?? t;
    throw new _a(n?.findings?.[0], n?.status);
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
function Vs(e, t) {
  const n = ut(e), a = n.code, i = e instanceof _a && t?.fields.find((s) => s.code === e.finding?.field), o = a && Object.hasOwn(On, a) ? On[a] : n.message;
  return { code: a, message: i ? `${i.title}. ${o}` : o };
}
class qs {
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
      throw a instanceof Ue && a.retryable || (this.pending = void 0), a;
    }
  }
}
function xr(e) {
  if (e && typeof e == "object" && "kind" in e && "id" in e) return e;
}
function Vn(e) {
  const t = typeof e == "string" ? { kind: "user", id: e } : xr(e);
  if (t?.id && (t.kind === "user" || t.kind === "group")) return { type: t.kind, id: t.id };
}
function _r(e) {
  const t = Oa(/* @__PURE__ */ new Map()), n = (i) => i.type + ":" + i.id, a = /* @__PURE__ */ new Set();
  return se(e, async (i) => {
    const o = /* @__PURE__ */ new Map();
    for (const r of i.flatMap((f) => Array.isArray(f) ? f : [f])) {
      const f = Vn(r);
      f && !t.has(n(f)) && !a.has(n(f)) && o.set(n(f), f);
    }
    const s = Array.from(o.keys());
    for (const r of s) a.add(r);
    for (let r = 0; r < s.length; r += 50) {
      const f = s.slice(r, r + 50);
      try {
        const { data: p } = await Jn.post("/api/v1/principals/resolve", { refs: f.map((c) => o.get(c)) });
        if (!p?.success || !Array.isArray(p.principals)) continue;
        for (const c of p.principals)
          f.includes(n(c)) && c.label && c.label !== c.id && t.set(n(c), c.label);
      } catch {
      } finally {
        for (const p of f) a.delete(p);
      }
    }
  }, { immediate: !0 }), (i) => {
    const o = Vn(i);
    return o ? t.get(n(o)) : void 0;
  };
}
const Ca = Symbol("kanban-markdown");
function Cr(e) {
  Va(Ca, e);
}
function Bs() {
  const e = Et(Ca);
  if (!e) throw new Error("Markdown content renders inside the Kanban page.");
  return e;
}
function Sr(e, t, n, a = !1, i) {
  return e.boardRead(t, "get", {
    item: { id: n },
    ...a ? { include: ["transitions"] } : {},
    ...i === void 0 ? {} : { min_seq: i }
  });
}
async function Ns(e, t, n) {
  return Pr(await e.boardRead(t, "query", n));
}
function Pr(e, t = !1) {
  if (e.reindexing || e.incomplete && !t) throw new Ue({ code: "work_read_incomplete" }, 503);
  return { rows: e.items, after: e.after, incomplete: e.incomplete };
}
function Fs(e, t, n) {
  return e.boardRead(t, "apply", { ...n, mode: "atomic" }).then(wr);
}
const Mr = {
  key: 1,
  class: "kanban-plugin-state",
  role: "status"
}, Tr = {
  key: 2,
  class: "kanban-plugin-state",
  role: "status"
}, $r = /* @__PURE__ */ Ne({
  __name: "BoardPanel",
  props: {
    placement: {},
    board: {},
    sequence: {}
  },
  emits: ["open", "changed"],
  setup(e, { emit: t }) {
    const n = e, a = t, i = q(), o = q(!1), s = q(!1);
    se(() => n.placement.tag, async (p, c, u) => {
      let $ = !0;
      if (u(() => {
        $ = !1;
      }), i.value = void 0, s.value = !1, o.value = !!p, !!p)
        try {
          await Yn(p), $ && (i.value = p);
        } catch {
          $ && (s.value = !0);
        } finally {
          $ && (o.value = !1);
        }
    }, { immediate: !0 });
    function r(p) {
      typeof p.detail?.itemId == "string" && p.detail.itemId && a("open", p.detail.itemId);
    }
    function f(p) {
      const c = p.detail?.seq;
      a("changed", typeof c == "number" && Number.isSafeInteger(c) && c >= 0 ? c : void 0);
    }
    return (p, c) => i.value && !s.value ? (m(), X(Un(i.value), {
      key: 0,
      "^board-id": e.board.board_id,
      "^can-write": String(e.board.access.write),
      "^sequence": e.sequence,
      onIssueOpen: r,
      onBoardChanged: f,
      onError: c[0] || (c[0] = (u) => s.value = !0)
    }, null, 40, ["^board-id", "^can-write", "^sequence"])) : o.value ? (m(), E("p", Mr, "Loading " + ke(e.placement.title) + "…", 1)) : (m(), E("p", Tr, ke(e.placement.title) + " is temporarily unavailable.", 1));
  }
}), qn = "/work-kanban", zr = /* @__PURE__ */ new Set(["board", "issue"]), Er = /^[a-z][a-z0-9_-]*$/;
function Bn(e) {
  if (e)
    try {
      const t = decodeURIComponent(e);
      if (t !== "." && t !== ".." && !/[/\\\s?#]/u.test(t)) return t;
    } catch {
      return;
    }
}
function Ir(e) {
  if (!e) return { tab: "board" };
  const [t, n, ...a] = e.split("/"), i = Bn(n);
  if (t !== "board" || !i) return;
  const o = a[0], s = o && !zr.has(o) && Er.test(o) ? o : "board", r = s === "board" ? a : a.slice(1);
  if (!r.length) return { board: i, tab: s };
  const f = Bn(r[1]);
  if (r.length === 2 && r[0] === "issue" && f) return { board: i, tab: s, issue: f };
}
function at({ board: e, tab: t, issue: n }) {
  if (!e) return "";
  const a = "board/" + encodeURIComponent(e), i = t === "board" ? a : a + "/" + t;
  return n ? i + "/issue/" + encodeURIComponent(n) : i;
}
function Nn(e, t) {
  return at({ board: e, tab: "board", issue: t });
}
function Fn(e, t) {
  const n = Ir(e);
  return n?.issue && n.tab === "board" && t && t.board === n.board ? { ...n, tab: t.tab } : n;
}
function Wn(e, t, n) {
  return { board: t, tab: n.includes(e.tab) ? e.tab : "board" };
}
function Rr(e) {
  const t = at({ board: e.board, tab: e.tab });
  return { path: t, back: { within: t } };
}
const Ar = {
  class: "kanban-glyph-sprite",
  "aria-hidden": "true",
  focusable: "false"
}, Lr = ["id"], Or = /* @__PURE__ */ Ne({
  __name: "GlyphSprite",
  setup(e) {
    return (t, n) => (m(), E("svg", Ar, [
      (m(!0), E($e, null, Fe(l(bo), (a) => (m(), E("symbol", {
        id: l(ha)(a),
        key: a,
        viewBox: "0 0 24 24"
      }, [
        J(l(Oe), {
          icon: a,
          width: "24",
          height: "24"
        }, null, 8, ["icon"])
      ], 8, Lr))), 128))
    ]));
  }
}), Vr = {
  key: 0,
  class: "kx-system-tab-count"
}, qr = /* @__PURE__ */ Ne({
  __name: "SystemTabs",
  props: {
    value: {},
    label: {},
    items: {}
  },
  emits: ["update:value"],
  setup(e) {
    return (t, n) => (m(), X(l(Ja), {
      class: "kx-system-tabs",
      "data-kx-separator": "surface",
      value: e.value,
      "onUpdate:value": n[0] || (n[0] = (a) => t.$emit("update:value", String(a)))
    }, {
      default: Ee(() => [
        J(l(Ya), {
          pt: { tabList: { "aria-label": e.label } }
        }, {
          default: Ee(() => [
            (m(!0), E($e, null, Fe(e.items, (a) => (m(), X(l(Ka), Kn({
              key: a.value,
              value: a.value
            }, { ref_for: !0 }, a.controls ? { "aria-controls": a.controls } : {}), {
              default: Ee(() => [
                it(ke(a.label), 1),
                a.count !== void 0 ? (m(), E("b", Vr, ke(a.count), 1)) : K("", !0)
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
}), Br = { class: "kanban-chrome" }, Nr = { class: "kx-head kanban-head" }, Fr = { class: "kx-head-icon" }, Wr = { class: "kx-head-text" }, Hr = { class: "kanban-board-picker-actions" }, jr = {
  key: 0,
  role: "alert"
}, Dr = ["title"], Ur = { class: "kx-head-actions kanban-actions" }, Kr = /* @__PURE__ */ Ne({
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
    const n = e, a = t, i = q(), o = q(!1);
    se(() => n.refreshing, (u, $, x) => {
      if (o.value = !1, !u) return;
      const j = setTimeout(() => {
        o.value = !0;
      }, 200);
      x(() => clearTimeout(j));
    }, { immediate: !0 });
    const s = Z(() => n.summary ?? "Track and plan issues."), r = {
      label: { class: "kanban-picker-title" },
      pcFilter: { root: { "aria-label": "Search boards" } },
      overlay: { class: "kanban-picker-overlay" },
      listContainer: { class: "kanban-picker-list" }
    };
    function f() {
      i.value?.hide(), a("create");
    }
    function p(u) {
      i.value?.hide(), a("copy", u);
    }
    function c(u) {
      n.tabs.some(($) => $.value === u) && a("tab", u);
    }
    return (u, $) => (m(), E("div", Br, [
      ee("header", Nr, [
        ee("div", Fr, [
          J(l(Oe), {
            icon: "tabler:layout-kanban",
            "aria-hidden": "true"
          })
        ]),
        ee("div", Wr, [
          $[6] || ($[6] = ee("h1", { class: "kanban-visually-hidden" }, "Kanban", -1)),
          J(l(It), {
            ref_key: "picker",
            ref: i,
            "append-to": "self",
            class: "kanban-board-picker",
            filter: "",
            pt: r,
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
            "onUpdate:modelValue": $[3] || ($[3] = (x) => typeof x == "string" && a("select", x))
          }, {
            dropdownicon: Ee(() => [
              J(l(Oe), {
                icon: "tabler:selector",
                "aria-hidden": "true"
              })
            ]),
            footer: Ee(() => [
              ee("div", Hr, [
                e.pageError ? (m(), E("small", jr, ke(e.pageError), 1)) : K("", !0),
                e.hasMore ? (m(), X(l(Le), {
                  key: 1,
                  type: "button",
                  size: "small",
                  text: "",
                  loading: e.paging,
                  label: e.pageError ? "Retry loading boards" : "Load more boards",
                  onClick: $[0] || ($[0] = vt((x) => a("loadMore"), ["stop"]))
                }, null, 8, ["loading", "label"])) : K("", !0),
                J(l(Le), {
                  type: "button",
                  size: "small",
                  text: "",
                  label: "New board",
                  onClick: vt(f, ["stop"])
                }, {
                  icon: Ee(() => [
                    J(l(Oe), {
                      icon: "tabler:plus",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                }),
                e.active ? (m(), X(l(Le), {
                  key: 2,
                  type: "button",
                  size: "small",
                  text: "",
                  severity: "secondary",
                  label: "Copy board link",
                  onClick: $[1] || ($[1] = vt((x) => p("board"), ["stop"]))
                }, {
                  icon: Ee(() => [
                    J(l(Oe), {
                      icon: "tabler:link",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                })) : K("", !0),
                e.issueOpen ? (m(), X(l(Le), {
                  key: 3,
                  type: "button",
                  size: "small",
                  text: "",
                  severity: "secondary",
                  label: "Copy issue link",
                  onClick: $[2] || ($[2] = vt((x) => p("issue"), ["stop"]))
                }, {
                  icon: Ee(() => [
                    J(l(Oe), {
                      icon: "tabler:link",
                      "aria-hidden": "true"
                    })
                  ]),
                  _: 1
                })) : K("", !0)
              ])
            ]),
            _: 1
          }, 8, ["model-value", "options", "title"]),
          ee("p", {
            class: "kx-head-sub",
            title: s.value
          }, ke(s.value), 9, Dr)
        ]),
        ee("div", Ur, [
          e.active && e.tab === "board" ? (m(), X(l(Le), {
            key: 0,
            class: "kanban-icon-action",
            type: "button",
            text: "",
            severity: "secondary",
            "aria-label": "Compact card density",
            "aria-pressed": e.compact,
            title: e.compact ? "Show standard cards" : "Show compact cards",
            onClick: $[4] || ($[4] = (x) => a("density"))
          }, {
            icon: Ee(({ class: x }) => [
              J(l(Oe), {
                icon: e.compact ? "tabler:layout-list" : "tabler:layout-rows",
                class: Qe(x),
                "aria-hidden": "true"
              }, null, 8, ["icon", "class"])
            ]),
            _: 1
          }, 8, ["aria-pressed", "title"])) : K("", !0),
          gt(u.$slots, "filters"),
          e.active ? (m(), X(l(Le), {
            key: 1,
            type: "button",
            text: "",
            severity: "secondary",
            class: "kanban-icon-action",
            "aria-label": "Refresh issues",
            title: "Refresh issues",
            loading: o.value,
            disabled: e.refreshing,
            onClick: $[5] || ($[5] = (x) => a("refresh"))
          }, {
            icon: Ee(({ class: x }) => [
              J(l(Oe), {
                icon: "tabler:refresh",
                class: Qe(x),
                "aria-hidden": "true"
              }, null, 8, ["class"])
            ]),
            _: 1
          }, 8, ["loading", "disabled"])) : K("", !0),
          gt(u.$slots, "create-issue")
        ])
      ]),
      J(qr, {
        class: "kanban-tabs",
        value: e.tab ?? "",
        label: "Work views",
        items: n.tabs.map((x) => ({ ...x, controls: e.panel })),
        "onUpdate:value": c
      }, null, 8, ["value", "items"])
    ]));
  }
});
class qt {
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
const Sa = ["board", "backlog"], Yr = /* @__PURE__ */ new Set([...Sa, "issue"]);
function $t(e) {
  return e.target.slice(6);
}
function Pa(e, t) {
  if (!t) return [];
  const n = new Set(e?.plugins?.filter((a) => a.active).map((a) => a.plugin));
  return on(e?.extensions, t).filter((a) => a.slot === "board_panel" && n.has(a.plugin) && !Yr.has($t(a)));
}
function Bt(e, t) {
  const n = [...Sa, ...Pa(e, t).map($t)];
  return !n.includes("search") && e?.plugins?.some((a) => a.active && a.plugin === Xi) && n.push("search"), n;
}
const Jr = 3;
function Gr(e, t, n, a) {
  let i = new qt(t.boards), o, s;
  const r = rn(), f = de([]), p = de(), c = de(), u = de(), $ = de(), x = q(!1), j = de(), z = q(!1), C = q(!1), y = de(), O = q(!0), N = Z(() => Bt(c.value, p.value?.access)), F = /* @__PURE__ */ new Map();
  function ie() {
    const V = p.value?.board_id;
    if (!(!V || !c.value))
      for (F.delete(V), F.set(V, { board: p.value, schema: c.value, readView: u.value }); F.size > Jr; ) F.delete(F.keys().next().value);
  }
  function oe() {
    f.value = i.boards, O.value = i.hasMore;
  }
  function ne(V) {
    s !== V && (o?.(), s = V, o = V ? a(V, () => xe(!0, V)) : void 0);
  }
  function Ae() {
    p.value = void 0, c.value = void 0, u.value = void 0, $.value = void 0, ne();
  }
  async function xe(V = !1, G) {
    const me = e.value, B = r();
    if (!me) {
      Ae();
      return;
    }
    const P = G ?? me.board, D = P !== p.value?.board_id || !p.value, Q = D && !V && P ? F.get(P) : void 0;
    D && (ie(), Ae()), Q && (p.value = Q.board, c.value = Q.schema, u.value = Q.readView, ne(Q.board.board_id), me.board !== Q.board.board_id && n({ path: at(Wn(me, Q.board.board_id, Bt(Q.schema, Q.board.access))) })), z.value = !1, j.value = void 0, x.value = !0;
    const we = V ? new qt(t.boards) : i;
    let d;
    const h = me.tab === "board" ? "board" : me.tab === "backlog" ? "backlog" : void 0, k = we.resolve(P);
    function W(le, he) {
      if (!D || Q || !h) return;
      const pe = he(da(h)), ve = pe.then((We) => {
        if (B() && e.value?.tab === h) return ao(t, h, We);
      });
      return pe.catch(() => {
      }), ve.catch(() => {
      }), { board: le, tab: h, view: pe, page: ve };
    }
    const I = P ? t.schema(P) : void 0, Y = P && (D && !Q || V) ? Jt(t, P) : void 0, re = P && Y ? W(P, Y) : void 0;
    I?.catch(() => {
    });
    try {
      if (d = await k, !B()) return;
      if (i = we, oe(), !d) {
        P && F.delete(P), Ae(), z.value = !!P;
        return;
      }
      if (d.status && d.status !== "ready") {
        ne(), p.value = d, c.value = void 0, u.value = void 0;
        return;
      }
      const le = I ?? t.schema(d.board_id), he = Y ?? (D && !Q || V ? Jt(t, d.board_id) : u.value);
      $.value = re ?? (he && W(d.board_id, he)), ne(d.board_id);
      const pe = await le;
      if (!B()) return;
      if (u.value = he, p.value = d, c.value = pe, !Q && (!me.board || G && me.board !== d.board_id)) {
        const ve = Wn(me, d.board_id, Bt(pe, d.access));
        n({ path: at(ve) });
      }
    } catch (le) {
      if (!B()) return;
      ct(le) ? (P && F.delete(P), Ae(), d && le instanceof Ue && le.status !== 401 ? i.remove(d.board_id) : i = new qt(t.boards), oe(), z.value = !0) : j.value = le;
    } finally {
      B() && (x.value = !1);
    }
  }
  async function Ie() {
    if (C.value) return;
    const V = i;
    C.value = !0, y.value = void 0;
    try {
      await V.loadMore(), i === V && oe();
    } catch (G) {
      i === V && (y.value = G);
    } finally {
      C.value = !1;
    }
  }
  se([() => e.value?.board, () => !!e.value], ([V, G]) => {
    (!G || !p.value || V !== p.value.board_id) && xe();
  }, { immediate: !0 }), rt(() => {
    r(), o?.();
  });
  function Ve(V) {
    !p.value || !N.value.includes(V) || n({ path: at({ board: p.value.board_id, tab: V }) });
  }
  function qe(V, G = p.value?.board_id) {
    G && e.value && n({ path: Nn(G, V) });
  }
  let fe;
  se(e, (V, G) => {
    fe = G;
  }, { flush: "sync" });
  function _e() {
    const V = e.value;
    if (!V?.issue) return;
    const G = Rr(V);
    n(fe && !fe.issue && at(fe) === G.path ? G : { path: G.path });
  }
  function Te() {
    const V = p.value, G = e.value;
    if (!V || !G) return;
    const me = { ...G, board: V.board_id };
    return {
      board: `${qn}/${at({ ...me, issue: void 0 })}`,
      issue: me.issue ? `${qn}/${Nn(V.board_id, me.issue)}` : void 0
    };
  }
  return {
    boards: f,
    board: p,
    schema: c,
    firstView: $,
    readView: u,
    allowedTabs: N,
    loading: x,
    error: j,
    missing: z,
    paging: C,
    pagingError: y,
    hasMore: O,
    refresh: xe,
    loadMore: Ie,
    openTab: Ve,
    openIssue: qe,
    closeIssue: _e,
    links: Te,
    select: (V) => V !== p.value?.board_id ? xe(!1, V) : void 0,
    created: (V) => xe(!0, V)
  };
}
const Xr = ["data-issue-full", "data-issue-open"], Zr = ["inert"], Qr = ["id", "aria-label"], es = {
  key: 0,
  class: "kanban-copy-status",
  role: "status"
}, ts = {
  key: 1,
  class: "kanban-notice kx-notice error",
  role: "alert"
}, ns = {
  key: 2,
  class: "kanban-notice",
  role: "status"
}, as = {
  key: 3,
  class: "kanban-notice",
  role: "status"
}, is = {
  key: 4,
  class: "kanban-views"
}, os = {
  key: 5,
  class: "kanban-notice",
  role: "status"
}, rs = {
  key: 0,
  class: "kanban-notice",
  role: "status"
}, ss = {
  key: 0,
  class: "kanban-visually-hidden",
  role: "status"
}, Ws = /* @__PURE__ */ Ne({
  __name: "KanbanPage",
  setup(e) {
    const t = tt(() => import("./CreateIssue-Be-B7vrC.js")), n = tt(() => import("./FieldControl-CUbDyqBI.js")), a = () => import("./IssueDrawer-D6OZyyE_.js"), i = tt(a), o = tt(() => import("./NewBoardDialog-CSZZBbl0.js")), s = tt(() => import("./SearchPanel-Bn9rHMzW.js")), r = Li(), f = en(), p = Oi(), c = q(), u = Z((M) => {
      const _ = Fn(c.value ?? r.value.route, M);
      return _?.board === M?.board && _?.tab === M?.tab && _?.issue === M?.issue ? M : _;
    });
    se(() => r.value.route, () => {
      c.value = void 0;
    }, { flush: "sync" });
    function $(M) {
      const _ = Fn(M.path, u.value);
      _?.board && (_.board === u.value?.board || _.board === B.value?.board_id) && (c.value = M.path), p("navigate", M);
    }
    const x = Zi((M) => Jn.request(M)), j = q(!1), z = q(!1), C = q(!1), y = q(), O = q(""), N = q(!1), F = q(!1), ie = q(), oe = q(), ne = q(), Ae = q(), xe = q(), Ie = q(), Ve = Z(() => {
      const M = Ie.value?.openedItem;
      return M?.id === u.value?.issue ? M?.state : void 0;
    }), qe = q(), fe = q(), _e = de(), Te = Z(() => _e.value?.item === u.value?.issue ? _e.value?.plan : void 0);
    let V;
    const G = Gr(u, x, $, (M, _) => {
      const H = ka(async (te) => {
        if (te.revalidate && (await _(), await Ke()), V !== H || !re.value) return;
        const De = Math.max(
          fe.value ?? 0,
          te.minSeq ?? 0,
          te.revalidate ? P.value?.as_of ?? 0 : 0
        ) || void 0;
        te.revalidate && fe.value === De && Ie.value?.refresh(De), fe.value = De, await xe.value?.refresh({ ...te, minSeq: De });
      });
      V = H;
      const ae = wa(M, H);
      return () => {
        ae(), H.stop(), V === H && (V = void 0, fe.value = void 0, _e.value = void 0);
      };
    }), { boards: me, board: B, schema: P, firstView: D, readView: Q, allowedTabs: we, loading: d, error: h, missing: k, hasMore: W, paging: I, pagingError: Y } = G, re = Z(() => !!u.value && B.value?.board_id === u.value.board && !!P.value), le = Z(() => u.value && !we.value.includes(u.value.tab) ? u.value.tab : void 0), he = q(), pe = Z(() => re.value && (u.value?.issue || he.value === B.value?.board_id) ? B.value?.board_id : void 0), ve = de(), We = Z(() => ve.value?.board === u.value?.board && ve.value?.item.id === u.value?.issue ? ve.value : void 0);
    let Se, w;
    function S() {
      clearTimeout(w), w = void 0;
    }
    function R(M) {
      if (S(), u.value?.issue) return;
      const _ = B.value?.board_id;
      a().catch(() => {
      }), w = setTimeout(() => U(M, _), 80);
    }
    rt(S), se(() => u.value?.tab, S);
    function U(M, _ = B.value?.board_id) {
      if (!_ || _ !== B.value?.board_id) return;
      const H = B.value.access.write;
      if (Se?.board === _ && Se.issue === M && Se.writable === H && Se.sequence === fe.value) return;
      const ae = Sr(x, _, M, H, fe.value), te = { board: _, issue: M, writable: H, sequence: fe.value, result: ae };
      Se = te, ae.catch(() => {
        Se === te && (Se = void 0);
      });
    }
    function be(M, _, H, ae) {
      const te = Se;
      if (te?.board === M && te.issue === _ && te.writable === H && te.sequence === ae)
        return te.result;
    }
    function Pe(M, _) {
      S(), U(M, _), G.openIssue(M, _);
    }
    function ze(M, _) {
      B.value && (ve.value = { board: B.value.board_id, item: M, assignee: _ }), Pe(M.id);
    }
    se([pe, () => u.value?.issue], ([M, _]) => {
      M && _ ? U(_, M) : (S(), ve.value = void 0);
    }, { flush: "sync" }), se(() => B.value?.board_id, () => {
      Se = void 0;
    }), se(() => re.value && B.value?.board_id, (M, _, H) => {
      if (!M) return;
      const ae = ne.value?.ownerDocument.defaultView;
      if (!ae?.requestIdleCallback) return;
      let te = 0, De = !0;
      const He = ae.requestAnimationFrame(() => {
        te = ae.requestIdleCallback(() => {
          a().then(() => {
            De && (he.value = M);
          }, () => {
          });
        }, { timeout: 600 });
      });
      H(() => {
        De = !1, ae.cancelAnimationFrame(He), ae.cancelIdleCallback(te);
      });
    });
    const Be = /* @__PURE__ */ new Map();
    se(() => B.value?.board_id, () => Be.clear()), Cr({
      board: Z(() => B.value?.board_id),
      schema: P,
      resolve(M) {
        const _ = B.value?.board_id;
        if (!_) return Promise.reject(new Error("No board is open."));
        let H = Be.get(M);
        return H || (H = x.boardRead(_, "get", { item: { key: M } }).then((ae) => ae.item.id), H.catch(() => Be.delete(M)), Be.set(M, H)), H;
      }
    });
    const je = Z(() => B.value ? on(P.value?.extensions, B.value.access) : []), Ye = Z(() => Pa(P.value, B.value?.access)), Xe = Z(() => Ye.value.find((M) => $t(M) === u.value?.tab)), et = { board: "Board", backlog: "Backlog", search: "Search" }, v = Z(() => we.value.map((M) => ({
      value: M,
      label: et[M] ?? Ye.value.find((_) => $t(_) === M)?.title ?? M
    })));
    se(u, () => {
      F.value = !1, O.value = "";
    }), se(() => u.value?.issue, (M) => {
      M !== _e.value?.item && (_e.value = void 0);
    });
    let g;
    se(() => u.value?.issue, (M, _) => {
      if (M && !_) {
        const H = ne.value?.getRootNode(), ae = H instanceof ShadowRoot || H instanceof Document ? H.activeElement : void 0;
        ae instanceof HTMLElement && ne.value?.contains(ae) && (g = ae);
      } else if (!M) {
        const H = g;
        g = void 0, Ke(() => {
          H?.isConnected && H.focus({ preventScroll: !0 });
        });
      }
    }, { flush: "sync" }), se(() => B.value?.board_id, () => {
      C.value = !1, y.value = void 0;
    });
    let b = !1;
    ra(() => {
      b && (V ? T(void 0, !0) : G.refresh(!0)), b = !0;
    });
    function T(M, _ = !1) {
      V?.invalidate(M, _);
    }
    function A() {
      V ? T(void 0, !0) : G.refresh(!0), qe.value?.refresh();
    }
    function L(M) {
      ct(M) && T(void 0, !0);
    }
    function ue({ detail: M, plan: _ }) {
      _e.value = { item: M.item.id, plan: _ }, ze(M.item);
    }
    function ce(M) {
      const { id: _, key: H, type: ae, state: te, version: De } = M;
      return { id: _, key: H, type: ae, state: te, version: De, values: { title: gr(M) } };
    }
    function ge(M, _) {
      T(_), Pe(M);
    }
    function Ce() {
      y.value = B.value?.board_id, C.value = !0;
    }
    function ye() {
      z.value = !0, j.value = !0;
    }
    async function Re(M) {
      const _ = G.links()?.[M];
      if (_)
        try {
          await navigator.clipboard.writeText(new URL(_, document.baseURI).href), O.value = M === "board" ? "Board link copied." : "Issue link copied.";
        } catch {
          O.value = "Could not copy the link.";
        }
    }
    return (M, _) => (m(), E("section", {
      ref_key: "surface",
      ref: ie,
      class: "kanban-page",
      "aria-label": "Kanban",
      "data-issue-full": F.value,
      "data-issue-open": !!(Ie.value && u.value?.issue)
    }, [
      J(Kr, {
        boards: l(me),
        active: l(B),
        summary: xe.value?.boardSummary,
        tab: u.value?.tab,
        tabs: v.value,
        panel: l(f),
        "has-more": l(W),
        paging: l(I),
        "page-error": l(Y) ? l(ut)(l(Y)).message : void 0,
        "issue-open": !!u.value?.issue,
        compact: N.value,
        refreshing: l(d),
        onSelect: l(G).select,
        onLoadMore: l(G).loadMore,
        onCreate: ye,
        onCopy: Re,
        onTab: l(G).openTab,
        onDensity: _[1] || (_[1] = (H) => N.value = !N.value),
        onRefresh: A
      }, Dn({ _: 2 }, [
        re.value && (u.value?.tab === "board" || u.value?.tab === "backlog") ? {
          name: "filters",
          fn: Ee(() => [
            ee("div", {
              ref_key: "filterHost",
              ref: Ae,
              class: "kanban-filter-host"
            }, null, 512)
          ]),
          key: "0"
        } : void 0,
        re.value && l(B) && l(P) && l(B).access.write ? {
          name: "create-issue",
          fn: Ee(() => [
            J(l(Le), {
              type: "button",
              label: "Create issue",
              onClick: Ce
            }, {
              icon: Ee(({ class: H }) => [
                J(l(Oe), {
                  icon: "tabler:plus",
                  class: Qe(H),
                  "aria-hidden": "true"
                }, null, 8, ["class"])
              ]),
              _: 1
            }),
            y.value === l(B).board_id ? (m(), X(l(t), {
              visible: C.value,
              "onUpdate:visible": _[0] || (_[0] = (H) => C.value = H),
              key: l(B).board_id,
              board: l(B),
              schema: l(P),
              work: l(x),
              onCreated: ge,
              onDenied: L
            }, null, 8, ["visible", "board", "schema", "work"])) : K("", !0)
          ]),
          key: "1"
        } : void 0
      ]), 1032, ["boards", "active", "summary", "tab", "tabs", "panel", "has-more", "paging", "page-error", "issue-open", "compact", "refreshing", "onSelect", "onLoadMore", "onTab"]),
      ee("div", {
        ref_key: "body",
        ref: oe,
        class: "kanban-body"
      }, [
        ee("div", {
          ref_key: "main",
          ref: ne,
          class: "kanban-main",
          inert: F.value || void 0
        }, [
          ee("div", {
            id: l(f),
            class: "kanban-content",
            role: "tabpanel",
            "aria-label": u.value?.tab ?? "Board"
          }, [
            O.value && !u.value?.issue ? (m(), E("div", es, ke(O.value), 1)) : K("", !0),
            l(h) ? (m(), E("div", ts, [
              J(l(Oe), {
                icon: "tabler:alert-circle",
                "aria-hidden": "true"
              }),
              ee("span", null, ke(l(ut)(l(h)).message), 1),
              J(l(Le), {
                label: "Retry",
                text: "",
                size: "small",
                onClick: _[2] || (_[2] = (H) => l(V) ? A() : l(G).refresh(!0))
              })
            ])) : K("", !0),
            u.value ? l(k) ? (m(), E("div", as, "This board is no longer available in Kanban.")) : !re.value && l(d) ? (m(), E("div", is, [
              J(sa, {
                variant: u.value.tab === "board" ? "board" : "rows",
                label: "Loading boards…",
                compact: N.value
              }, null, 8, ["variant", "compact"])
            ])) : l(B) && !l(P) && !l(h) ? (m(), E("div", os, [
              _[8] || (_[8] = it(" Work has not finished setting up this board. ", -1)),
              J(l(Le), {
                label: "Retry",
                text: "",
                size: "small",
                onClick: _[3] || (_[3] = (H) => l(G).refresh(!0))
              })
            ])) : !l(B) && !l(h) ? (m(), X(Kt, {
              key: 6,
              role: "status",
              icon: "tabler:layout-kanban",
              title: "No Kanban boards are available.",
              cta: "New board",
              "cta-icon": "tabler:plus",
              onCta: ye
            })) : re.value && u.value && l(B) && l(P) ? (m(), E($e, { key: 7 }, [
              (m(), X(Ft, { max: 3 }, [
                (m(), X(l(mr), {
                  ref_key: "views",
                  ref: xe,
                  key: l(B).board_id,
                  board: l(B),
                  schema: l(P),
                  route: u.value,
                  work: l(x),
                  "first-view": l(D),
                  "read-view": l(Q),
                  sequence: fe.value,
                  "field-control": l(n),
                  "use-principal-names": l(_r),
                  invalidate: T,
                  compact: N.value,
                  "filter-host": Ae.value,
                  "open-issue-state": Ve.value,
                  onOpenIssue: ze,
                  onMoveForm: ue,
                  onPrefetchIssue: R,
                  onCancelPrefetch: S
                }, null, 8, ["board", "schema", "route", "work", "first-view", "read-view", "sequence", "field-control", "use-principal-names", "compact", "filter-host", "open-issue-state"]))
              ], 1024)),
              le.value ? (m(), E("div", rs, " This view is not enabled for this board. ")) : (m(), X(Ft, {
                key: l(B).board_id,
                max: 2
              }, [
                Xe.value ? (m(), X($r, {
                  key: Xe.value.id,
                  placement: Xe.value,
                  board: l(B),
                  sequence: fe.value,
                  onOpen: Pe,
                  onChanged: T
                }, null, 8, ["placement", "board", "sequence"])) : u.value.tab === "search" ? (m(), X(l(s), {
                  ref_key: "search",
                  ref: qe,
                  key: "search",
                  board: l(B),
                  schema: l(P),
                  work: l(x),
                  sequence: fe.value,
                  onOpen: Pe,
                  onDenied: L
                }, null, 8, ["board", "schema", "work", "sequence"])) : K("", !0)
              ], 1024))
            ], 64)) : K("", !0) : (m(), E("div", ns, "This Kanban link is not valid."))
          ], 8, Qr)
        ], 8, Zr),
        u.value?.issue ? (m(), E("div", ss, ke(O.value), 1)) : K("", !0),
        re.value && u.value && l(B) && l(P) ? (m(), E($e, { key: 1 }, [
          pe.value ? (m(), X(l(i), {
            ref_key: "drawer",
            ref: Ie,
            key: pe.value,
            board: l(B),
            schema: l(P),
            work: l(x),
            surface: oe.value,
            "initial-issue": be,
            issue: u.value.issue,
            "summary-item": We.value?.item,
            "summary-assignee": We.value?.assignee,
            sequence: fe.value,
            "planned-move": Te.value,
            "full-page": F.value,
            "copy-status": O.value,
            onClose: l(G).closeIssue,
            onOpen: Pe,
            onChanged: T,
            onDenied: L,
            onCopy: _[4] || (_[4] = (H) => Re("issue")),
            onMoveFinished: _[5] || (_[5] = (H) => _e.value = void 0),
            onFullPage: _[6] || (_[6] = (H) => F.value = H)
          }, {
            extensions: Ee(({ issue: H }) => [
              J(l(hr), {
                board: l(B).board_id,
                item: ce(H),
                placements: je.value
              }, null, 8, ["board", "item", "placements"])
            ]),
            _: 1
          }, 8, ["board", "schema", "work", "surface", "issue", "summary-item", "summary-assignee", "sequence", "planned-move", "full-page", "copy-status", "onClose"])) : K("", !0)
        ], 64)) : K("", !0)
      ], 512),
      J(Or),
      z.value ? (m(), X(l(o), {
        key: 0,
        visible: j.value,
        "onUpdate:visible": _[7] || (_[7] = (H) => j.value = H),
        work: l(x),
        onCreated: l(G).created
      }, null, 8, ["visible", "work", "onCreated"])) : K("", !0)
    ], 8, Xr));
  }
});
export {
  la as A,
  Sr as B,
  lt as C,
  Os as D,
  As as E,
  rn as F,
  Bs as G,
  Ji as H,
  Ss as I,
  Ue as J,
  qs as K,
  ut as L,
  xo as M,
  Kt as N,
  Pr as O,
  _s as P,
  io as Q,
  Cs as W,
  Ws as _,
  Qt as a,
  Vs as b,
  zs as c,
  Fs as d,
  xr as e,
  yr as f,
  _r as g,
  qr as h,
  Ts as i,
  go as j,
  qn as k,
  Nn as l,
  ct as m,
  Gt as n,
  Yt as o,
  Ps as p,
  Ns as q,
  $s as r,
  Es as s,
  gr as t,
  Ms as u,
  Is as v,
  Rs as w,
  Ls as x,
  Co as y,
  sa as z
};
