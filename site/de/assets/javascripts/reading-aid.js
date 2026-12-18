/* Reading aid: an opt-in switch in the header that sets the first letters
   of each word in bold (the idea behind "bionic" reading styles). Off by
   default, the choice lives in localStorage only - no cookie, no request.

   Self-contained on purpose (one JS, one CSS file, no vendored library):
   the blog takes both files over unchanged. The word splitting is a few
   lines because it runs on DOM text nodes, so markup, links and search
   highlights stay intact without a library that parses HTML strings.

   How it stays reversible: every word start gets wrapped in
   <span class="nx-ra"> (style only, no ARIA, nothing hidden), the rest of
   the word stays plain text. Switching off replaces each span by its text
   and normalizes the parents, which restores the original text exactly.

   Scope: prose only (paragraphs, list items, table cells, admonitions,
   quotes) inside .md-content. Never code, keys, headings, diagrams, form
   controls, anchors of headings or anything outside the content. Runs
   again on every page change (navigation.instant, via document$), and
   switches off without a reload. Only the site loads this file; the PDF
   does not. */
(() => {
  const KEY = "nx-reading-aid";

  // Labels per page language (<html lang>). English is the fallback.
  const TEXT = {
    en: { label: "Reading aid", tip: "Reading aid: sets the start of each word in bold" },
    de: { label: "Lesehilfe", tip: "Lesehilfe: setzt den Anfang jedes Wortes fett" },
  };
  const lang = (document.documentElement.lang || "en").slice(0, 2);
  const text = TEXT[lang] || TEXT.en;

  const PROSE = "p, li, td, th, dt, dd, blockquote, figcaption";
  const SKIP = [
    "pre", "code", "kbd", "samp", "script", "style", "svg", "math",
    "h1", "h2", "h3", "h4", "h5", "h6", "summary",
    "button", "input", "select", "textarea", "label",
    "figure.nx-diagram", ".mermaid", ".highlight", ".headerlink",
    ".tabbed-labels", ".admonition-title", ".nx-ra",
  ].join(", ");

  // A word: letters, then letters, marks, digits and inner apostrophes or
  // hyphens. Digits and symbols alone stay untouched.
  const WORD = /\p{L}[\p{L}\p{M}\p{N}'’-]*/gu;

  // Bold part of a word: one letter up to three, then half, rounded up.
  const boldLength = (chars) => (chars <= 3 ? 1 : Math.ceil(chars / 2));

  const enabled = () => {
    try {
      return localStorage.getItem(KEY) === "1";
    } catch (e) {
      return false;
    }
  };
  const store = (on) => {
    try {
      if (on) localStorage.setItem(KEY, "1");
      else localStorage.removeItem(KEY);
    } catch (e) {
      /* Storage blocked: the choice then lasts for this page only. */
    }
  };

  const textNodes = (root) => {
    const found = [];
    const walker = document.createTreeWalker(root, NodeFilter.SHOW_TEXT, {
      acceptNode(node) {
        if (!node.nodeValue.trim()) return NodeFilter.FILTER_REJECT;
        const parent = node.parentElement;
        if (!parent || !parent.closest(PROSE) || parent.closest(SKIP)) return NodeFilter.FILTER_REJECT;
        return NodeFilter.FILTER_ACCEPT;
      },
    });
    while (walker.nextNode()) found.push(walker.currentNode);
    return found;
  };

  const wrap = (node) => {
    const value = node.nodeValue;
    const fragment = document.createDocumentFragment();
    let last = 0;
    let changed = false;
    for (const match of value.matchAll(WORD)) {
      const chars = Array.from(match[0]);
      if (chars.length < 2) continue;
      const cut = boldLength(chars.length);
      const head = chars.slice(0, cut).join("");
      if (match.index > last) fragment.append(value.slice(last, match.index));
      const span = document.createElement("span");
      span.className = "nx-ra";
      span.textContent = head;
      fragment.append(span, match[0].slice(head.length));
      last = match.index + match[0].length;
      changed = true;
    }
    if (!changed) return;
    if (last < value.length) fragment.append(value.slice(last));
    node.replaceWith(fragment);
  };

  const apply = () => {
    const root = document.querySelector(".md-content");
    // Idempotent: the plain rest of an already wrapped word is a text node
    // too, so a second run would nest new spans into every word. A fresh
    // page (instant navigation) has no spans yet and is processed in full.
    if (!root || root.querySelector("span.nx-ra")) return;
    textNodes(root).forEach(wrap);
  };

  const remove = () => {
    const parents = new Set();
    document.querySelectorAll("span.nx-ra").forEach((span) => {
      parents.add(span.parentNode);
      span.replaceWith(span.textContent);
    });
    parents.forEach((parent) => parent.normalize());
  };

  const button = () => {
    let el = document.querySelector(".nx-ra-toggle");
    if (el) return el;
    const inner = document.querySelector(".md-header__inner");
    if (!inner) return null;
    el = document.createElement("button");
    el.type = "button";
    el.className = "md-header__button nx-ra-toggle";
    el.setAttribute("aria-label", text.label);
    el.title = text.tip;
    el.setAttribute("aria-pressed", "false");
    // Decorative glyph; the name comes from aria-label.
    el.innerHTML = '<span class="nx-ra-glyph" aria-hidden="true"><b>Ab</b>c</span>';
    el.addEventListener("click", () => {
      const on = el.getAttribute("aria-pressed") !== "true";
      el.setAttribute("aria-pressed", String(on));
      store(on);
      if (on) apply();
      else remove();
    });
    const anchor = inner.querySelector('[data-md-component="palette"]') || inner.querySelector('label[for="__search"]');
    inner.insertBefore(el, anchor);
    return el;
  };

  const start = () => {
    const el = button();
    const on = enabled();
    if (el) el.setAttribute("aria-pressed", String(on));
    if (on) apply();
  };

  if (typeof document$ !== "undefined" && document$.subscribe) document$.subscribe(start);
  else if (document.readyState === "loading") document.addEventListener("DOMContentLoaded", start);
  else start();
})();
