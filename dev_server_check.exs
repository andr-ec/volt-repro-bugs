# Stands up the real Volt dev server over HTTP (Bandit) and fetches modules the
# way a browser would, to confirm each bug manifests in *development*, not only
# in `mix volt.build`.
#
#     mix run --no-halt dev_server_check.exs
#
# Source modules are served at "<prefix>/<path-from-root>"; the default prefix
# is "/assets" and this project's root is ".".

Application.ensure_all_started(:volt)
Application.ensure_all_started(:bandit)
Application.ensure_all_started(:req)

port = 4399
{:ok, _} = Bandit.start_link(plug: {Volt.DevServer, [root: ".", profile: :vue_style]}, port: port)
base = "http://127.0.0.1:#{port}"

get = fn path ->
  case Req.get(base <> path, retry: false, connect_options: [timeout: 5000]) do
    {:ok, %{status: s, body: b}} -> {s, IO.iodata_to_binary([b])}
    {:error, e} -> {:error, inspect(e)}
  end
end

line = fn -> IO.puts(String.duplicate("-", 72)) end

# ---- #10: Vue SFC <style> in dev -------------------------------------------
line.()
IO.puts("#10  GET /assets/src/vue_style/Widget.vue")
{s, body} = get.("/assets/src/vue_style/Widget.vue")
IO.puts("status: #{s}")
IO.puts(body)

style_ref? =
  Enum.any?(
    ["type=style", "?import", ".css", "insertStyle", "#639", "rebeccapurple"],
    &String.contains?(body, &1)
  )

IO.puts(">> served dev module references its style? #{style_ref?}  (expected: false = BUG)")

# ---- #7: .md ?raw in dev ----------------------------------------------------
line.()
IO.puts("#7   GET /assets/src/md_raw/note.md?raw")
{s, body} = get.("/assets/src/md_raw/note.md?raw")
IO.puts("status: #{s}")
IO.puts(String.slice(body, 0, 400))

raw_ok? =
  s == 200 and String.contains?(body, "export default") and String.contains?(body, "markdown")

IO.puts(">> served as a raw string module? #{raw_ok?}  (expected: false = BUG)")

# ---- #3: subpath directory package.json in dev ------------------------------
line.()
IO.puts("#3   GET /assets/src/dir_pkg/app.js  (see how 'dirlib/sub' is rewritten)")
{s, body} = get.("/assets/src/dir_pkg/app.js")
IO.puts("status: #{s}")
IO.puts(body)
vendor_ref = Regex.run(~r{/@vendor/[^\s"'`]*sub[^\s"'`]*}, body)
IO.puts(">> rewritten import: #{inspect(vendor_ref)}")

case vendor_ref do
  [v] ->
    {vs, vbody} = get.(v)
    IO.puts("     GET #{v} -> status #{vs}")
    IO.puts("     #{String.slice(vbody, 0, 200)}")

    IO.puts(
      ">> vendor module resolves to real dist/sub.js (has '42')? #{is_binary(vbody) and String.contains?(vbody, "42")}  (expected: false/error = BUG)"
    )

  _ ->
    IO.puts(">> no /@vendor rewrite found")
end

# ---- #2: bare CSS @import in dev --------------------------------------------
line.()
IO.puts("#2   GET /assets/src/css_import/styles.css")
{s, body} = get.("/assets/src/css_import/styles.css")
IO.puts("status: #{s}")
IO.puts(String.slice(body, 0, 500))
css_ok? = s == 200 and String.contains?(body, "from-node-module")

IO.puts(
  ">> bare @import resolved (contains '.from-node-module')? #{css_ok?}  (expected: false/error = BUG)"
)

line.()
System.halt(0)
