# Third-party notices

Session Stack application code is licensed under [MIT](LICENSE).

## Visual reference

Vladimír Vilimovský's [Cyberpunk 2077 UI portfolio](https://www.behance.net/gallery/118663901/Cyberpunk-2077User-Interface-(Part-1))
is the art-direction reference. This package contains no portfolio images.
The interface is drawn with QML shapes and text. This does not establish
independent authorship of every shape or grant rights to third-party names
or artwork. Cyberpunk 2077 and Militech appear as an unaffiliated fan concept.

DejaVu Sans Mono is used from the system. Chakra Petch and Silkscreen (SIL Open
Font License 1.1) and Permanent Marker (Apache License 2.0) are bundled in
`quickshell/common/`, subset to Latin characters and converted to WOFF2.

Session Stack Mono (`sessionstackmono.woff2`) is a modified version of Share
Tech Mono by Carrois Type Design, subset to Latin characters and converted to
WOFF2. It is renamed because the SIL Open Font License reserves the name "Share"
for the original font, and it remains under that license.

License texts for all four fonts are in
[FONT-LICENSES.txt](quickshell/common/FONT-LICENSES.txt).

## QuickShell

The [upstream QuickShell source](https://git.outfoxxed.me/quickshell/quickshell)
is licensed under LGPL-3.0-only, separately from the MIT application.
The package recipe downloads unmodified QuickShell 0.3.2 source with a pinned
checksum. That release includes the session-lock output teardown repair from
upstream commit `897fcda`. No QuickShell binary or code patch is bundled.

The recipe derives from the official Arch Linux QuickShell recipe;
its upstream attribution is retained in the file.
