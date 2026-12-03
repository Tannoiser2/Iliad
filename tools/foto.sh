#!/bin/bash
# Fotografa l'interfaccia a varie risoluzioni (TV, iPad, telefono in orizzontale). Uso: tools/foto.sh godot cartella
cd "$(dirname "$0")/.."
for d in ${3:-1920x1080 2048x1536 2340x1080 1280x720}; do
  timeout 300 xvfb-run -a -s "-screen 0 2400x1600x24" $1 --path . --rendering-driver opengl3 --resolution $d -s tests/foto.gd -- $d $2 2>&1 | grep -E "SCRIPT ERROR|   at: .*gd" | sort | uniq -c | head
done
