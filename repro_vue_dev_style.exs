# Bug #10 (dev only) — a Vue SFC `<style>` is dropped by the dev server.
#
#     mix run --no-start repro_vue_dev_style.exs
#
# In dev, Volt serves a `.vue` module as `Vize.compile_sfc/2`'s `result.code`
# (see Volt.DevServer.code_for_request/4, the `css_import? = false` clause). That
# code carries the script + render function but has NO self-import of the style,
# so the browser never requests the style and the component renders unstyled.
# The style lives in `result.css`, which is only served on a separate style
# request that nothing triggers. Vite's Vue plugin appends a
# `import "...?vue&type=style"` to the module to avoid exactly this.
#
# (Production is unaffected: `mix volt.build vue_style` collects `result.css`
# into the entry's CSS file and lists it in the manifest's `css[]`.)

source = File.read!("src/vue_style/Widget.vue")
{:ok, result} = Vize.compile_sfc(source, filename: "Widget.vue", strip_types: true)

IO.puts("--- result.code (exactly what the dev server returns for ./Widget.vue) ---")
IO.puts(result.code)

IO.puts("--- result.css (the compiled <style>, held separately) ---")
IO.inspect(result.css)

references_style? =
  Enum.any?(["type=style", "?import", ".css", "insertStyle", "__vite__updateStyle"], fn marker ->
    String.contains?(result.code, marker)
  end)

has_style? = is_binary(result.css) and String.contains?(result.css, "my-widget")

IO.puts("\n--- verdict ---")
IO.puts("dev module self-imports its style?  #{references_style?}")
IO.puts("style was actually compiled?        #{has_style?}")

if has_style? and not references_style? do
  IO.puts("\nBUG REPRODUCED: the <style> was compiled but the dev module never")
  IO.puts("references it, so it is never served or injected in development.")
  System.halt(0)
else
  IO.puts("\nNot reproduced on this version.")
  System.halt(1)
end
