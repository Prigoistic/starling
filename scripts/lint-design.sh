#!/bin/sh
cd "$(dirname "$0")/.."
hits="$(grep -rnE '\.system\(size|weight: \.(semibold|bold|heavy|black)|[ (]\.(white|orange|green|red|yellow|purple|blue|pink)\b|LinearGradient\(colors|\.spring\(|\.bounce' \
  Sources/Starling/Notch Sources/Starling/Agents Sources/Starling/Ambient | grep -v '^Sources/Starling/Notch/Theme.swift:')"
[ -z "$hits" ] && exit 0
echo "$hits" >&2
echo "Design tokens live in Sources/Starling/Notch/Theme.swift: use Palette colours, Font.text/.figures/.icon, and Motion curves instead of raw colours, weights, gradients or springs." >&2
exit 1
