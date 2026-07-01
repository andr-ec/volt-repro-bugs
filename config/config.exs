import Config

# Each bug is an independent Volt profile. Build one with:
#
#     mix volt.build <profile>
#
# `vendor/` stands in for `node_modules` (kept out of the name so the fixture
# packages can be committed without .gitignore fighting us). Volt treats any
# `resolve_dirs` entry as a package root, exactly like node_modules.

# Bug #2 — CSS bundler can't resolve a bare `@import` from a package.
config :volt, :css_import,
  root: ".",
  entry: "src/css_import/app.js",
  outdir: "priv/build/css_import",
  resolve_dirs: ["vendor"]

# Bug #3 — resolver ignores a subpath directory's `package.json` "main"/"module".
config :volt, :dir_pkg,
  root: ".",
  entry: "src/dir_pkg/app.js",
  outdir: "priv/build/dir_pkg",
  resolve_dirs: ["vendor"]

# Bug #7 — `?raw` is ignored on `.md` (it is treated as a non-asset module).
config :volt, :md_raw,
  root: ".",
  entry: "src/md_raw/app.js",
  outdir: "priv/build/md_raw",
  resolve_dirs: ["vendor"]

# Bug #10 — a Vue SFC `<style>` block is never delivered to the output.
# `vue` is marked external only so this minimal repro need not vendor the Vue
# runtime; it has no bearing on the missing `<style>` output.
config :volt, :vue_style,
  root: ".",
  entry: "src/vue_style/app.js",
  outdir: "priv/build/vue_style",
  resolve_dirs: ["vendor"],
  external: ["vue"]
