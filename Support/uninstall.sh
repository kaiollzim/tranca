#!/bin/zsh
# Remove o guardião e todos os bloqueios. Não fica no app de propósito: sair do Tranca tem que dar trabalho.
# Uso: sudo ./Support/uninstall.sh
set -euo pipefail
[[ $EUID -eq 0 ]] || { echo "rode com sudo" >&2; exit 1; }
LABEL=com.tranca.guardian
launchctl bootout system/$LABEL 2>/dev/null || true
rm -f /Library/LaunchDaemons/$LABEL.plist /Library/PrivilegedHelperTools/$LABEL /var/run/tranca.sock
# Tira a seção do Tranca do /etc/hosts.
/usr/bin/sed -i '' '/^# >>> Tranca/,/^# <<< Tranca <<</d' /etc/hosts
dscacheutil -flushcache; killall -HUP mDNSResponder 2>/dev/null || true
pfctl -a com.apple/250.Tranca -F all 2>/dev/null || true
ifconfig lo0 -alias 127.77.0.1 2>/dev/null || true
echo "Guardião removido. O histórico continua em /Library/Application Support/Tranca (apague se quiser)."
