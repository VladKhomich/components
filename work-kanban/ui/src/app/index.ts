// SPDX-License-Identifier: LicenseRef-KickSide-Community-1.0
import { define, lazyVueConfig, WippyVueElement, type WippyElementConfig, type WippyPropsSchema } from '@wippy-fe/webcomponent-vue'
import pkg from '../../package.json'
import issueStyles from '../issue/styles.css?inline'
import presentationStyles from '../presentation/styles.css?inline'
import type { Navigate } from '../route'
import styles from './styles.css?inline'

// The element shell: the page and its plugins load on first connect.
class KanbanElement extends WippyVueElement<{ route: string }, { navigate: Navigate }> {
  static get wippyConfig(): WippyElementConfig {
    return {
      propsSchema: pkg.wippy.props as WippyPropsSchema,
      hostCssKeys: ['themeConfigUrl', 'primeVueCssUrl', 'iframeCssUrl'],
      containerClasses: ['kanban-surface'],
      inlineCss: [styles, presentationStyles, issueStyles].join('\n'),
    }
  }

  static get vueConfig() {
    return lazyVueConfig(() => import('./kanban-page').then(module => module.config), { surface: 'page', loading: 'Loading…', failed: 'Could not load Kanban. Reload the page to try again.', timeout: 30000 })
  }
}

export async function webComponent() {
  return KanbanElement
}

define(import.meta.url, KanbanElement)
