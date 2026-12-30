#!/usr/bin/env bash
# Generates android/ with the installed Flutter, then applies DAWAAK's name and icon.
set -euo pipefail
cd "$(dirname "$0")/.."
had_widget_test=0; [ -f test/widget_test.dart ] && had_widget_test=1
flutter create --platforms=android --org com.dawaak --project-name dawaak .
[ "$had_widget_test" = 1 ] || rm -f test/widget_test.dart
python3 tool/patch_android.py
