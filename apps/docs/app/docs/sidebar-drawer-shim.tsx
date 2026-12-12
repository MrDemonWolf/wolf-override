'use client';

import { useEffect } from 'react';

const DRAWER_ID = 'nd-sidebar-mobile';
const TRIGGER_SELECTOR = 'button[aria-label="Open Sidebar"], button[aria-label="Close Sidebar"]';
const FOCUSABLE_SELECTOR =
  'a[href], button:not([disabled]), input:not([disabled]), select:not([disabled]), textarea:not([disabled]), [tabindex]:not([tabindex="-1"])';

/**
 * Keep keyboard and assistive technology users in the guide drawer until they close it.
 * Fumadocs mounts an aside for the drawer. HTML does not allow role="dialog" there, so
 * use its native landmark, name it, and make background controls inert while it is open.
 * Fumadocs still owns the drawer state and its backdrop, including the exit animation.
 */
export default function SidebarDrawerShim() {
  useEffect(() => {
    let lastTrigger: HTMLElement | null = null;
    let wasOpen = false;

    const triggers = () => Array.from(document.querySelectorAll<HTMLButtonElement>(TRIGGER_SELECTOR));
    const drawer = () => document.getElementById(DRAWER_ID);
    const headerTrigger = (panel: HTMLElement | null) => triggers().find((trigger) => !panel?.contains(trigger)) ?? null;

    const suspended = new Set<HTMLElement>();

    /** Restore exactly the controls this drawer suspended, including when leaving the guide. */
    const restoreBackground = () => {
      for (const node of suspended) node.inert = false;
      suspended.clear();
    };

    const sync = () => {
      const panel = drawer();
      const open = panel?.dataset.state === 'open';
      for (const trigger of triggers()) {
        const inDrawer = !!panel && panel.contains(trigger);
        trigger.setAttribute('aria-expanded', String(open));
        trigger.setAttribute('aria-controls', DRAWER_ID);
        trigger.setAttribute('aria-label', inDrawer && open ? 'Close Sidebar' : 'Open Sidebar');
      }
      if (panel) {
        panel.inert = !open;
        panel.setAttribute('aria-label', 'Guide navigation');
      }
      if (open && !wasOpen) {
        for (const node of document.querySelectorAll<HTMLElement>('.skip-link, #nd-subnav, #nd-docs-layout > nav, main')) {
          if (node.inert || node.contains(panel)) continue;
          suspended.add(node);
          node.inert = true;
        }
        const closeButton = panel?.querySelector<HTMLElement>(TRIGGER_SELECTOR);
        const firstControl = panel?.querySelector<HTMLElement>('a[href], button:not([disabled])');
        (closeButton ?? firstControl)?.focus({ preventScroll: true });
      } else if (!open && wasOpen) {
        restoreBackground();
        (lastTrigger ?? headerTrigger(panel))?.focus({ preventScroll: true });
      }
      wasOpen = open;
    };

    const rememberTrigger = (event: Event) => {
      const trigger = event.target instanceof Element ? event.target.closest<HTMLElement>(TRIGGER_SELECTOR) : null;
      if (trigger && !drawer()?.contains(trigger)) lastTrigger = trigger;
    };

    const onKeyDown = (event: KeyboardEvent) => {
      if (event.defaultPrevented) return;
      const panel = drawer();
      if (panel?.dataset.state !== 'open') return;
      if (event.key === 'Escape') {
        event.preventDefault();
        panel.querySelector<HTMLElement>(TRIGGER_SELECTOR)?.click();
        return;
      }
      if (event.key !== 'Tab') return;
      // Wrap Tab without moving focus into the browser toolbar.
      const focusable = Array.from(panel.querySelectorAll<HTMLElement>(FOCUSABLE_SELECTOR)).filter(
        (element) => element.getClientRects().length > 0,
      );
      const first = focusable[0];
      const last = focusable[focusable.length - 1];
      if (!first || !last) return;
      const active = document.activeElement;
      const inside = active instanceof HTMLElement && panel.contains(active);
      if (event.shiftKey ? !inside || active === first : !inside || active === last) {
        event.preventDefault();
        (event.shiftKey ? last : first).focus({ preventScroll: true });
      }
    };

    const observer = new MutationObserver(sync);
    observer.observe(document.body, { childList: true, subtree: true, attributes: true, attributeFilter: ['data-state'] });
    document.addEventListener('click', rememberTrigger, true);
    document.addEventListener('keydown', onKeyDown);
    sync();

    return () => {
      observer.disconnect();
      restoreBackground();
      document.removeEventListener('click', rememberTrigger, true);
      document.removeEventListener('keydown', onKeyDown);
    };
  }, []);

  return null;
}
