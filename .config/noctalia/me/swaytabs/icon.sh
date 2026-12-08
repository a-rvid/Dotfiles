#!/bin/sh
# usage: icon.sh <app_id>  ->  prints an icon file path, or nothing
app="$1"
case "$app" in ""|*/*) exit 0 ;; esac

lower=$(printf %s "$app" | tr 'A-Z' 'a-z')
entry=""
for d in /usr/share/applications "$HOME/.local/share/applications" \
         /var/lib/flatpak/exports/share/applications \
         "$HOME/.local/share/flatpak/exports/share/applications"; do
  [ -d "$d" ] || continue
  for cand in "$d/$app.desktop" "$d/$lower.desktop"; do
    if [ -f "$cand" ]; then entry="$cand"; break 2; fi
  done
  m=$(grep -slixF "StartupWMClass=$app" "$d"/*.desktop 2>/dev/null | head -n1)
  if [ -n "$m" ]; then entry="$m"; break; fi
done

icon="$app"
if [ -n "$entry" ]; then
  i=$(grep -m1 '^Icon=' "$entry" | cut -d= -f2-)
  [ -n "$i" ] && icon="$i"
fi

case "$icon" in
  /*) [ -f "$icon" ] && printf %s "$icon"; exit 0 ;;
esac

roots="/usr/share/icons $HOME/.local/share/icons /usr/share/pixmaps"
png=$(find $roots -name "$icon.png" 2>/dev/null | sort -V | tail -n1)
if [ -n "$png" ]; then printf %s "$png"; exit 0; fi
svg=$(find $roots -name "$icon.svg" 2>/dev/null | head -n1)
[ -n "$svg" ] && printf %s "$svg"
exit 0