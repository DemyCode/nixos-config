#!@shell@
export PATH=@path@:$PATH
set -u
cfgdir="$HOME/.config/kdeconnect"
[ -d "$cfgdir" ] || exit 0
[ -f "$cfgdir/config" ] && sed -i '/^customDevices=/d' "$cfgdir/config"
cmds='@commands@'
n=0
for d in "$cfgdir"/*/; do
  id=$(basename "$d")
  case "$id" in
    *[!0-9a-f]* | "") continue ;;
  esac
  mkdir -p "$d/kdeconnect_runcommand"
  printf '[Plugins]\nkdeconnect_runcommandEnabled=true\n' > "$d/config"
  esc=$(printf '%s' "$cmds" | sed 's/"/\\"/g')
  printf '[General]\ncommands="@ByteArray(%s)"\n' "$esc" > "$d/kdeconnect_runcommand/config"
  echo "configured device $id"
  n=$((n+1))
done
echo "$n device(s) configured"
pkill -u "$(id -un)" -f kdeconnectd || true
for _ in $(seq 1 30); do
  pgrep -u "$(id -un)" -f kdeconnectd >/dev/null || break
  sleep 1
done
kdeconnect-cli -l --refresh >/dev/null 2>&1 || true
echo "kdeconnect daemon restarted so it re-reads the commands"
