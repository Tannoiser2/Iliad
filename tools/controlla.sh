#!/bin/bash
# Controlla che tutti gli script si carichino senza errori. Uso: tools/controlla.sh [comando godot]
cd "$(dirname "$0")/.."
GODOT=${1:-godot}
timeout 120 $GODOT --headless --path . --import 2>&1 | grep -E "ERROR|Parse Error" | sort -u | head -30
