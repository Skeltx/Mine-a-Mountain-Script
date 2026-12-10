# Vendored libraries

These files are bundled so a release never depends on a third-party repository
being online and unchanged at runtime.

## lib/WindUI.lua
- Upstream: https://github.com/Footagesus/WindUI (MIT)
- Version: 1.6.53, built `/releases/latest/download/main.lua` (2026-12)
- Local changes: the icon-pack module URL points at `lib/icons/Main.lua`
  instead of `https://raw.githubusercontent.com/Footagesus/Icons/main/Main-v2.lua`.
  Nothing else was modified.

## lib/icons/Main.lua
- Upstream: https://github.com/Footagesus/Icons (MIT), file `Main-v2.lua`
- Local changes: only the `lucide` pack is loaded (from `lib/icons/lucide.lua`);
  the other five packs (`solar`, `craft`, `geist`, `sfsymbols`, `gravity`) are
  replaced with empty tables because MaM never uses them.

## lib/icons/lucide.lua
- Upstream: https://github.com/Footagesus/Icons, `lucide/dist/Icons.lua`, unmodified.

To update: replace these files with the new upstream versions and re-apply the
two URL/table changes above (a `luau-compile --binary` run verifies the result).

## Licenses

Both upstream projects are MIT licensed:

```
MIT License

Copyright (c) Footagesus

Permission is hereby granted, free of charge, to any person obtaining a copy
of this software and associated documentation files (the "Software"), to deal
in the Software without restriction, including without limitation the rights
to use, copy, modify, merge, publish, distribute, sublicense, and/or sell
copies of the Software, and to permit persons to whom the Software is
furnished to do so, subject to the following conditions:

The above copyright notice and this permission notice shall be included in all
copies or substantial portions of the Software.

THE SOFTWARE IS PROVIDED "AS IS", WITHOUT WARRANTY OF ANY KIND, EXPRESS OR
IMPLIED, INCLUDING BUT NOT LIMITED TO THE WARRANTIES OF MERCHANTABILITY,
FITNESS FOR A PARTICULAR PURPOSE AND NONINFRINGEMENT. IN NO EVENT SHALL THE
AUTHORS OR COPYRIGHT HOLDERS BE LIABLE FOR ANY CLAIM, DAMAGES OR OTHER
LIABILITY, WHETHER IN AN ACTION OF CONTRACT, TORT OR OTHERWISE, ARISING FROM,
OUT OF OR IN CONNECTION WITH THE SOFTWARE OR THE USE OR OTHER DEALINGS IN THE
SOFTWARE.
```
