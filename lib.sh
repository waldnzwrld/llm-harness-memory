# lib.sh — shell helpers shared by uninstall.sh and upgrade.sh. Sourced, not executed.

# remove_file <path>
remove_file() {
  if [ -e "$1" ]; then
    rm -f "$1" && echo "✔ removed        $1"
  else
    echo "• not present    $1"
  fi
}

# remove_skill <skill-dir>: remove the installer's SKILL.md, then the directory if now empty.
remove_skill() {
  remove_file "$1/SKILL.md"
  rmdir "$1" 2>/dev/null || true
}

# strip_memory_section <file>: drop the installer's "## Persistent memory" section; delete
# the file when nothing but installer content remains.
strip_memory_section() {
  local file="$1"
  if ! [ -f "$file" ] || ! command -v python3 >/dev/null 2>&1; then
    echo "• $(basename "$file") -> not found or python3 missing; skipped section removal ($file)"
    return
  fi
  MEMFILE="$file" TEMPLATE="${MEMORY_TEMPLATE_SRC:-${SRC:-}/MEMORY_TEMPLATE.md}" python3 - <<'PY'
import os, re

path = os.environ['MEMFILE']
label = os.path.basename(path)
with open(path) as f:
    lines = f.read().splitlines(keepends=True)

start = None
for i, l in enumerate(lines):
    if re.match(r'^##\s+Persistent memory\s*$', l.rstrip('\n')):
        start = i
        break
if start is None:
    print("• %s -> no '## Persistent memory' section; left as-is (%s)" % (label, path))
    raise SystemExit

# The section runs until the next top-level (# or ##) heading, or end of file.
end = len(lines)
for j in range(start + 1, len(lines)):
    if re.match(r'^#{1,2}\s+', lines[j]):
        end = j
        break

remaining = ''.join(lines[:start]) + ''.join(lines[end:])
remaining = re.sub(r'\n{3,}', '\n\n', remaining).rstrip()
stripped = remaining.strip()

# Delete the file only if NOTHING but installer content remains: either empty, or EXACTLY
# the template's intro (everything before "## Persistent memory"). A user who added their own
# text to an installer-created file still STARTS WITH that intro but is not equal to it, so an
# equality test — not startswith — keeps their content.
tmpl_intro = ''
try:
    with open(os.environ.get('TEMPLATE', '')) as tf:
        tlines = tf.read().splitlines(keepends=True)
    tend = next((k for k, tl in enumerate(tlines)
                 if re.match(r'^##\s+Persistent memory\s*$', tl.rstrip('\n'))), len(tlines))
    tmpl_intro = ''.join(tlines[:tend]).strip()
except OSError:
    pass
if stripped == '' or (tmpl_intro and stripped == tmpl_intro):
    os.remove(path)
    print("✔ %s -> only installer-added memory content remained; file removed (%s)" % (label, path))
else:
    with open(path, 'w') as f:
        f.write(remaining + '\n')
    print("✔ %s -> stripped the '## Persistent memory' section (%s)" % (label, path))
PY
}
