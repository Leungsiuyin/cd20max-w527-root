#!/system/bin/sh
LOG=/data/local/tmp/netfix.log
echo "$(date) netfix v5: started (native mechanisms, narrowed wrong-network detection)" >> $LOG
until [ "$(getprop sys.boot_completed)" = "1" ]; do sleep 5; done
sleep 180
# Narrowed success criteria: PS-domain HOME registration on the home carrier (China Telecom)
good() {
  REG=$(dumpsys telephony.registry 2>/dev/null | grep -oE "regState=[A-Z_]+" | head -1)
  case "$REG" in
    *REG_HOME*|*REG_ROAMING*) return 0 ;;
    *) return 1 ;;
  esac
}
wrongnet() {
  # registered to a non-home carrier as emergency/limited (e.g. China Mobile cells seen by Telecom SIM)
  EM=$(dumpsys telephony.registry 2>/dev/null | grep -m1 -oE "mIsEmergencyOnly=(true|false)")
  OP=$(getprop gsm.operator.alpha)
  case "$EM" in *true*) return 0 ;; esac
  case "$OP" in *Telecom*|*"电信"*) return 1 ;; *) [ -n "$OP" ] && return 0 ;; esac
  return 1
}
toggle() {
  settings put global airplane_mode_on 1
  am broadcast -a android.intent.action.AIRPLANE_MODE_CHANGED --ez state true >/dev/null 2>&1
  sleep 25
  settings put global airplane_mode_on 0
  am broadcast -a android.intent.action.AIRPLANE_MODE_CHANGED --ez state false >/dev/null 2>&1
  sleep 35
}
i=0
while [ $i -lt 60 ]; do
  if good; then
    if wrongnet; then
      echo "$(date) netfix: registered on WRONG network ($OP), forcing re-search" >> $LOG
    else
      echo "$(date) netfix: home carrier registered (round $i), done" >> $LOG
      exit 0
    fi
  fi
  i=$((i+1))
  echo "$(date) netfix: round $i - state=$(getprop gsm.network.type)/$(getprop gsm.operator.alpha), nudging" >> $LOG
  if [ $((i % 10)) -eq 0 ]; then
    echo "$(date) netfix: escalation -> reboot" >> $LOG
    sync; reboot
  elif [ $((i % 5)) -eq 0 ]; then
    setprop ctl.restart vendor.ril-daemon
    sleep 60
  else
    toggle
  fi
done
echo "$(date) netfix: window exhausted" >> $LOG
