test_that("bulmaNavbarBurger and bulmaNavbarMenu render expected markup and deps", {
  ui <- bulmaPage(
    bulmaNavbar(
      color = "primary",
      bulmaNavbarBrand(
        bulmaNavbarItem("home", href = "Item 1"),
        bulmaNavbarBurger()
      ),
      bulmaNavbarMenu(
        bulmaNavbarItem("Item 1"),
        bulmaNavbarItem("Item 2")
      )
    )
  )

  rendered <- htmltools::renderTags(ui)
  expect_match(rendered$html, 'class="button navbar-burger is-primary"')
  expect_match(rendered$html, 'data-target="navMenu"')
  expect_match(rendered$html, 'id="navMenu" class="navbar-menu"')

  dep_names <- vapply(rendered$dependencies, `[[`, character(1), "name")
  expect_true("bulmaJS" %in% dep_names)
  expect_true("js" %in% dep_names)
})

test_that("clicking navbar-burger toggles is-active without double-toggling", {
  node <- Sys.which("node")
  skip_if(!nzchar(node), "node is required to execute browser JS scripts")

  bulma_js <- system.file("bulma-js-0.11", "bulma.js", package = "shinybulma")
  burger_js <- system.file("js-0.7.2", "bulma-burger-js.js", package = "shinybulma")
  expect_true(nzchar(bulma_js) && file.exists(bulma_js))
  expect_true(nzchar(burger_js) && file.exists(burger_js))

  script <- tempfile(fileext = ".js")
  on.exit(unlink(script), add = TRUE)

  js_code <- '
const fs = require("fs");
const vm = require("vm");
const assert = require("assert");

const [bulmaPath, burgerPath] = process.argv.slice(2);

class ClassList {
  constructor(initial = []) {
    this.set = new Set(initial);
  }
  add(c) { this.set.add(c); }
  remove(c) { this.set.delete(c); }
  contains(c) { return this.set.has(c); }
  toggle(c) {
    if (this.set.has(c)) { this.set.delete(c); return false; }
    this.set.add(c); return true;
  }
}

class HTMLElement {
  constructor(tagName, { id = "", classes = [], dataset = {}, parent = null } = {}) {
    this.tagName = tagName;
    this.id = id;
    this.classList = new ClassList(classes);
    this.dataset = dataset;
    this.parentNode = parent;
    this.children = [];
    this.listeners = {};
    this.attributes = {};
    this.scrollHeight = 50;
  }
  appendChild(child) {
    child.parentNode = this;
    this.children.push(child);
    return child;
  }
  hasAttribute(name) { return Object.prototype.hasOwnProperty.call(this.attributes, name); }
  getAttribute(name) { return this.attributes[name] ?? null; }
  setAttribute(name, val) { this.attributes[name] = String(val); }
  removeAttribute(name) { delete this.attributes[name]; }
  addEventListener(type, fn) {
    this.listeners[type] = this.listeners[type] || [];
    this.listeners[type].push(fn);
  }
  click(eventTarget = this) {
    let cur = this;
    const event = { target: eventTarget };
    while (cur) {
      for (const fn of cur.listeners.click || []) fn(event);
      cur = cur.parentNode;
    }
  }
  querySelectorAll(sel) {
    const out = [];
    const walk = (node) => {
      for (const ch of node.children) {
        if (matches(ch, sel)) out.push(ch);
        walk(ch);
      }
    };
    walk(this);
    return out;
  }
  querySelector(sel) {
    return this.querySelectorAll(sel)[0] || null;
  }
}

function matches(el, sel) {
  if (sel.startsWith(".")) return el.classList.contains(sel.slice(1));
  return false;
}

const body = new HTMLElement("BODY");
const navbar = body.appendChild(new HTMLElement("NAV", { classes: ["navbar"] }));
const brand = navbar.appendChild(new HTMLElement("DIV", { classes: ["navbar-brand"] }));
const burger = brand.appendChild(new HTMLElement("BUTTON", {
  classes: ["button", "navbar-burger", "is-primary"],
  dataset: { target: "navMenu" }
}));
const burgerSpan = burger.appendChild(new HTMLElement("SPAN"));
const menu = navbar.appendChild(new HTMLElement("DIV", {
  id: "navMenu",
  classes: ["navbar-menu"]
}));

const docListeners = {};
const document = {
  body,
  addEventListener(type, fn) {
    docListeners[type] = docListeners[type] || [];
    docListeners[type].push(fn);
  },
  querySelectorAll(sel) { return body.querySelectorAll(sel); },
  querySelector(sel) { return body.querySelector(sel); },
  getElementById(id) {
    const stack = [body];
    while (stack.length) {
      const node = stack.shift();
      if (node.id === id) return node;
      stack.push(...node.children);
    }
    return null;
  },
  createElement(tag) { return new HTMLElement(tag); }
};
body.parentNode = document;
document.listeners = docListeners;

function $(target) {
  const els = target === document
    ? [document]
    : (typeof target === "string" ? body.querySelectorAll(target) : [target]);
  return {
    length: els.length,
    click(fn) { document.addEventListener("click", fn); },
    closest(sel) {
      let cur = els[0];
      while (cur && cur !== document) {
        if (matches(cur, sel)) return $(cur);
        cur = cur.parentNode;
      }
      return { length: 0 };
    },
    is(pseudo) { return pseudo === ":visible" ? els.length > 0 : false; },
    removeClass(c) { els.forEach((e) => e.classList.remove(c)); },
    addClass(c) { els.forEach((e) => e.classList.add(c)); }
  };
}

const context = vm.createContext({
  window: null,
  document,
  HTMLElement,
  $,
  jQuery: $,
  console,
  setTimeout,
  clearTimeout
});
context.window = context;

vm.runInContext(fs.readFileSync(bulmaPath, "utf8"), context);
vm.runInContext(fs.readFileSync(burgerPath, "utf8"), context);

for (const fn of docListeners.DOMContentLoaded || []) {
  fn();
}

// First click on burger opens both burger and menu
burger.click(burger);
assert.strictEqual(burger.classList.contains("is-active"), true, "burger should be active after first click");
assert.strictEqual(menu.classList.contains("is-active"), true, "menu should be active after first click");

// Second click on burger closes both burger and menu
burger.click(burger);
assert.strictEqual(burger.classList.contains("is-active"), false, "burger should be inactive after second click");
assert.strictEqual(menu.classList.contains("is-active"), false, "menu should be inactive after second click");

// Clicking a child span inside burger also opens both
burgerSpan.click(burgerSpan);
assert.strictEqual(burger.classList.contains("is-active"), true, "burger should be active after span click");
assert.strictEqual(menu.classList.contains("is-active"), true, "menu should be active after span click");

// Clicking outside burger closes both
body.click(body);
assert.strictEqual(burger.classList.contains("is-active"), false, "burger should close on outside click");
assert.strictEqual(menu.classList.contains("is-active"), false, "menu should close on outside click");
'
  writeLines(js_code, script)

  status <- system2(
    node,
    args = c(script, bulma_js, burger_js),
    stdout = TRUE,
    stderr = TRUE
  )
  exit_code <- attr(status, "status")
  if (is.null(exit_code)) exit_code <- 0L
  expect_equal(exit_code, 0L, info = paste(status, collapse = "\n"))
})
