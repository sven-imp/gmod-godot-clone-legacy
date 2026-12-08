#!/bin/sh
printf '\033c\033]0;%s\a' GMod Godot
base_path="$(dirname "$(realpath "$0")")"
"$base_path/GMod Godot.x86_64" "$@"
