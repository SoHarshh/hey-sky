#!/bin/sh
# Checks the widget's figures, words, placement and drawing without showing it.
# Uses a pretend Codex with made-up figures, and pretend signature checks. The
# real Codex is never looked for, checked or run.
#     sh tests/test_widget.sh [folder for pictures]
set -eu
cd "$(dirname "$0")/.."
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
for name in plus pro names-itself unnamed other-limit listed-elsewhere short-only two-weeks old \
    bool bool-reset fraction text provider provider-week signed-out signed-out-data error \
    garbled ends deaf not-runnable; do
  cp tests/widget/fake_codex.py "$work/$name"; chmod +x "$work/$name"
done
chmod -x "$work/not-runnable"
# A tiny real program, signed by nobody in particular. The real signature check
# must refuse it. It only waits for its input to close.
mkdir "$work/real"
printf '#include <unistd.h>\nint main(void) { char c; while (read(0, &c, 1) > 0) {} return 0; }\n' > "$work/tiny.c"
cc -o "$work/real/tiny" "$work/tiny.c"
codesign --force --sign - "$work/real/tiny" 2>/dev/null
pictures=${1:-$work}
mkdir -p "$pictures"
swiftc -target "$(uname -m)-apple-macos26.0" \
  widget/Usage.swift widget/Launcher.swift widget/Listener.swift widget/UsageWidget.swift tests/widget/main.swift -o "$work/check"
"$work/check" "$work" "$pictures" widget
