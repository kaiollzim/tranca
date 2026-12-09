#!/bin/zsh
# Instala ou atualiza o guardião. Roda como root (o app chama com a senha de administrador).
# Uso: install.sh <pasta com trancad>
set -euo pipefail
SRC="${1:?pasta de origem}"
LABEL=com.tranca.guardian

install -d -o root -g wheel -m 755 /Library/PrivilegedHelperTools
install -d -o root -g wheel -m 755 "/Library/Application Support/Tranca"
install -d -o root -g wheel -m 755 /Library/Logs/Tranca

launchctl bootout system/$LABEL 2>/dev/null || true
install -o root -g wheel -m 755 "$SRC/trancad" /Library/PrivilegedHelperTools/$LABEL
/Library/PrivilegedHelperTools/$LABEL --print-plist > /Library/LaunchDaemons/$LABEL.plist
chown root:wheel /Library/LaunchDaemons/$LABEL.plist
chmod 644 /Library/LaunchDaemons/$LABEL.plist
launchctl enable system/$LABEL
launchctl bootstrap system /Library/LaunchDaemons/$LABEL.plist

# Espera o socket aparecer.
for i in {1..30}; do
  [[ -S /var/run/tranca.sock ]] && exit 0
  sleep 0.2
done
echo "o guardião não subiu; veja /Library/Logs/Tranca/guardian.log" >&2
exit 1
