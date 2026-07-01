# Volt bug reproductions (v0.14.12)

Minimal, self-contained reproductions of four issues found while migrating a
Phoenix app's frontend from Vite to [Volt](https://hex.pm/packages/volt). Each
is an independent Volt profile (or a small script) that builds with nothing but
`{:volt, "== 0.14.12"}`.

```bash
mix deps.get
mix volt.build css_import   # bug #2
mix volt.build dir_pkg      # bug #3
mix volt.build md_raw       # bug #7
mix run --no-start repro_vue_dev_style.exs   # bug #10 (dev)
```

`vendor/` stands in for `node_modules` (renamed only so the fixture packages can
be committed); it's wired via each profile's `resolve_dirs: ["vendor"]`.

Line references below are against volt 0.14.12.

---

## #2 — CSS bundler can't resolve a bare (package) `@import`

`src/css_import/styles.css` does `@import "csslib/theme.css";`, where `csslib`
is a package under `vendor/` with an `exports` map for `./theme.css`. Vite (via
LightningCSS with a resolver) follows this into `node_modules`.

**Expected:** built CSS contains `.from-node-module { color: red }`.
**Actual:** the build fails —

```
Build failed: ["CSS bundle error: Error { kind: ResolverError(Os { code: 2, kind: NotFound ... }),
  loc: Some(ErrorLocation { filename: ".../src/css_import/styles.css", line: 2, column: 1 }) }"]
```

**Cause:** `Volt.Builder.Writer` (`lib/volt/builder/writer.ex:100`) calls
`Vize.CSS.compile(css, minify: ...)` with only a minify flag — no resolver and
no package conditions — and `lib/volt/css/dependencies.ex` only accepts relative
`@import`. A bare specifier is never resolved against `resolve_dirs`.

**Workaround:** pre-bundle package CSS with an external tool (e.g. esbuild
`--conditions=style`) and `@import`/`<link>` the flat output.

---

## #3 — resolver ignores a subpath directory's `package.json` "main"/"module"

`src/dir_pkg/app.js` imports `dirlib/sub`. `vendor/dirlib/sub/` is a directory
containing only a `package.json` (`"main": "../dist/sub.js"`, `"module": "..."`,
no `index.js`); the parent package has no `exports` map. Node, esbuild, and Vite
all follow that nested `package.json` to the real file.

**Expected:** `SUB` (value `42`) is bundled.
**Actual:** the build **succeeds silently** but the module is wrong —

```js
(function(e){console.log(e.SUB)})(dirlib_sub);
```

`dirlib/sub` was neither resolved nor reported as an error; it was externalized
into an **undefined global** `dirlib_sub`, so `e.SUB` throws at runtime and `42`
never appears in the output. This silent-externalize-on-unresolved behaviour is
the most dangerous part.

**Cause:** `NPM.Resolution.PackageResolver.resolve_without_exports/5`
(`deps/npm/lib/npm/resolution/package_resolver.ex:313`, subpath clause at `:323`)
only probes `<subpath>.<ext>` and `<subpath>/index.<ext>`; it never reads a
subpath directory's `package.json` `main`/`module`.

**Workaround:** an explicit `aliases: %{"dirlib/sub" => "…/dist/sub.js"}`.
(In our app this was `react-remove-scroll-bar/constants`, a Radix transitive dep.)

---

## #7 — `?raw` is ignored for `.md`

`src/md_raw/app.js` does `import md from "./note.md?raw"`. Vite honours `?raw`
for any extension, returning the file's contents as a string.

**Expected:** `md` is the raw markdown string.
**Actual:** the build fails because the `.md` is compiled as JavaScript —

```
Build failed: [%{message: "Invalid Character ` `"}]
```

**Cause:** `Volt.MIME` lists `.md` in `@non_asset_exts` (`lib/volt/mime.ex:16`),
so `asset?/1` returns false (`:49`) and the `?raw` branch — gated on `asset?` —
never fires. The file is routed to the JS pipeline instead.

**Workaround:** rename raw-imported `.md` files to an extension Volt treats as an
asset (e.g. `.txt`).

---

## #10 — Vue SFC `<style>` dropped in **dev** (prod is fine)

`src/vue_style/Widget.vue` has a `<style>` block. Reproduce with
`mix run --no-start repro_vue_dev_style.exs`:

```
--- result.code (exactly what the dev server returns for ./Widget.vue) ---
const _sfc_main = { name: "Widget" };
import { openBlock as _openBlock, createElementBlock as _createElementBlock } from "vue";
...
_sfc_main.render = _sfc_render;
export default _sfc_main;
--- result.css (the compiled <style>, held separately) ---
"\n.my-widget {\n  color: rebeccapurple;\n  font-weight: 700;\n}\n"

dev module self-imports its style?  false
style was actually compiled?        true
```

**Expected:** the component is styled in development.
**Actual:** the `<style>` is compiled into `result.css` but the module Volt
serves for `./Widget.vue` (`result.code`) never references it, so the browser
never requests it and the component renders unstyled.

**Cause:** `Volt.Plugin.Vue.compile/3` returns `css: result.css` separately
(`lib/volt/plugin/vue.ex:36`) and `embedded_modules/3` returns only the scripts
(`:62-64`); nothing appends a `?vue&type=style` self-import to the module.
`Volt.DevServer.code_for_request/4`'s normal-module clause then serves
`result.code` as-is. Vite's Vue plugin injects that style self-import for exactly
this reason.

**Production is not affected:** `mix volt.build vue_style` collects `result.css`
into the entry CSS file and records it under the manifest entry's `css[]`. (Note
`Volt.Preload.tags/2` only emits `modulepreload` for `.js`, so a consumer must
read `manifest[entry]["css"]` itself to `<link>` those styles.)

**Workaround:** move SFC styles into the global Tailwind/app stylesheet.

---

### Summary

| # | Area | Symptom | Volt source |
|---|------|---------|-------------|
| 2 | CSS | bare `@import` from a package fails to resolve | `builder/writer.ex:100` |
| 3 | JS resolver | subpath directory `package.json` main ignored → silent undefined global | `package_resolver.ex:313,323` |
| 7 | assets | `?raw` ignored on `.md` (non-asset ext) | `mime.ex:16,49` |
| 10 | Vue / dev | SFC `<style>` not served in dev (prod OK) | `plugin/vue.ex:36,62-64` |

---

## Dev-server verification

The failures above are from `mix volt.build` (production). To confirm they also
manifest in **development**, `dev_server_check.exs` stands up the real
`Volt.DevServer` over HTTP (Bandit) and fetches each module the way a browser
would:

```bash
mix run --no-halt dev_server_check.exs
```

Observed (default prefix `/assets`, root `.`):

| # | Request | Result |
|---|---------|--------|
| 10 | `GET /assets/src/vue_style/Widget.vue` | **200**, but the served module is the script + render function importing only `/@vendor/vue.js` — **no style import** (no `.css`, no `?vue&type=style`, no `#639`). The style is never requested, so the component is unstyled. |
| 7 | `GET /assets/src/md_raw/note.md?raw` | **500** — no module is served for `.md?raw` (unhandled; same non-asset root cause). |
| 3 | `GET /assets/src/dir_pkg/app.js` | **200**; `dirlib/sub` is rewritten to `/@vendor/dirlib__slash__sub.js`, which returns **404 `vendor module not found: dirlib/sub`**. |
| 2 | `GET /assets/src/css_import/styles.css` | **500** compilation error (bare `@import` unresolved). |

`vendor/vue` is a tiny stub so the dev server can resolve the SFC's `vue` import;
`bandit`/`req` are dev-only, used solely by this script.
