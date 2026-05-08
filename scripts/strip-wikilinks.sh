#!/bin/bash
# Strip Obsidian wikilinks from markdown content
# Usage: echo "content" | bash strip-wikilinks.sh
#    or: bash strip-wikilinks.sh < file.md
#
# Conversions:
#   [[X|Y]]       → Y  (display alias)
#   [[X#heading]] → X  (strip heading anchor)
#   [[X]]         → X  (plain link)
#   ![[embed]]    → embed (strip embed syntax)

perl -pe '
  s/!\[\[([^\]|#]+)(?:#[^\]|]*)?\|([^\]]+)\]\]/$2/g;
  s/!\[\[([^\]|#]+)(?:#[^\]|]*)?\]\]/$1/g;
  s/\[\[([^\]|#]+)(?:#[^\]|]*)?\|([^\]]+)\]\]/$2/g;
  s/\[\[([^\]|#]+)(?:#[^\]|]*)?\]\]/$1/g;
'
