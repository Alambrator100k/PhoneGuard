#!/usr/bin/env bash
# PhoneGuard device scan — Termux on Android, or any Linux.
# Terminal output is English only: Termux terminals do not shape Arabic script
# and do not do bidi, so Arabic labels come out disconnected and reversed.
# A full Arabic report is written as a self-contained HTML file and opened in
# the browser, where Arabic renders correctly.
#
# Usage:  bash guard.sh              full scan
#         bash guard.sh --quick      fast scan
#         bash guard.sh --no-open    do not try to open the report

set -u

QUICK=0
OPEN_REPORT=1
for a in "$@"; do
  case "$a" in
    --quick) QUICK=1 ;;
    --no-open) OPEN_REPORT=0 ;;
    -h|--help) sed -n '2,12p' "$0"; exit 0 ;;
  esac
done

IS_ANDROID=0
if [ -d /data/data ] && command -v pm >/dev/null 2>&1; then IS_ANDROID=1; fi

NOW=$(date '+%Y-%m-%d %H:%M')
STAMP=$(date '+%Y%m%d-%H%M')
OUT="${HOME:-/tmp}/phoneguard-report-$STAMP.html"

# ---------- collectors -------------------------------------------------
ROWS=""      # html table rows: label | value | state(ok/warn/bad)
CARDS=""     # html finding cards
N_BAD=0
N_WARN=0

hr() { printf '\n== %s\n' "$1"; }
ok() { printf '   [ok]   %s\n' "$1"; }
warn() { printf '   [warn] %s\n' "$1"; N_WARN=$((N_WARN + 1)); }
bad() { printf '   [BAD]  %s\n' "$1"; N_BAD=$((N_BAD + 1)); }
info() { printf '          %s\n' "$1"; }

h() { printf '%s' "$1" | sed 's/&/\&amp;/g; s/</\&lt;/g; s/>/\&gt;/g'; }

row() { # label_ar value_ar state
  ROWS="${ROWS}<tr class=\"$3\"><th>$(h "$1")</th><td dir="auto">$(h "$2")</td></tr>"
}
card() { # title_ar detail_ar state
  CARDS="${CARDS}<div class=\"card $3\"><b>$(h "$1")</b><p>$(h "$2")</p></div>"
}

printf 'PhoneGuard scan - %s\n' "$NOW"
printf 'A full Arabic report will be written to:\n  %s\n' "$OUT"

# ---------- 1) device --------------------------------------------------
hr "1) DEVICE"
MODEL=$(getprop ro.product.model 2>/dev/null || echo "-")
BRAND=$(getprop ro.product.brand 2>/dev/null || echo "-")
ANDROID=$(getprop ro.build.version.release 2>/dev/null || echo "-")
SDK=$(getprop ro.build.version.sdk 2>/dev/null || echo "-")
PATCH=$(getprop ro.build.version.security_patch 2>/dev/null || echo "-")
info "model: $BRAND $MODEL | android: $ANDROID (API $SDK) | patch: $PATCH"
row "الموديل" "$BRAND $MODEL" ""
row "إصدار أندرويد" "$ANDROID (API $SDK)" ""
row "آخر تحديث أمني" "$PATCH" ""
if [ "$PATCH" != "-" ]; then
  PTS=$(date -d "$PATCH" +%s 2>/dev/null || echo 0)
  if [ "$PTS" -gt 0 ]; then
    AGE=$(( ($(date +%s) - PTS) / 86400 ))
    info "patch age: $AGE days"
    if [ "$AGE" -gt 365 ]; then
      bad "security patch older than 1 year ($AGE days)"
      card "التحديث الأمني قديم" "آخر تحديث أمني على الجهاز عمره $AGE يوم. الأجهزة اللي مش بتتحدث بتفضل مكشوفة لثغرات معروفة ومشروحة على النت." bad
    elif [ "$AGE" -gt 120 ]; then
      warn "security patch age: $AGE days"
      card "التحديث الأمني متأخر" "عمر التحديث $AGE يوم. حدّث الجهاز لو التحديث متاح." warn
    else
      ok "security patch age: $AGE days"
    fi
  fi
fi

# ---------- 2) memory --------------------------------------------------
hr "2) MEMORY"
if [ -r /proc/meminfo ]; then
  MT=$(awk '/MemTotal/{print $2}' /proc/meminfo)
  MA=$(awk '/MemAvailable/{print $2}' /proc/meminfo)
  MT_MB=$((MT / 1024)); MA_MB=$((MA / 1024)); USED=$(( (MT - MA) * 100 / MT ))
  info "total: ${MT_MB}MB | available: ${MA_MB}MB | used: ${USED}%"
  row "الرام (إجمالي)" "${MT_MB} MB" ""
  row "الرام (متاح)" "${MA_MB} MB" ""
  row "الرام (مستخدم)" "${USED}%" "$([ "$USED" -ge 90 ] && echo bad || { [ "$USED" -ge 75 ] && echo warn || echo ok; })"
  if [ "$USED" -ge 90 ]; then
    bad "RAM usage ${USED}%"
    card "الرام مضغوطة جدًا" "المستخدم ${USED}% من الرام. ده أكتر سبب مباشر لتقل الفون وتقطيع التطبيقات." bad
  elif [ "$USED" -ge 75 ]; then
    warn "RAM usage ${USED}%"
    card "الرام مش مرتاحة" "المستخدم ${USED}% من الرام. فيه تطبيقات كتير شغالة في الخلفية." warn
  else
    ok "RAM usage ${USED}%"
  fi
fi
if [ -r /proc/pressure/memory ]; then
  PSI=$(head -1 /proc/pressure/memory)
  info "pressure: $PSI"
  row "ضغط الرام" "$PSI" ""
fi

hr "3) TOP CPU PROCESSES"
if command -v top >/dev/null 2>&1; then
  TOPOUT=$(top -b -n 1 -m 10 -o %CPU 2>/dev/null | tail -n +4 | head -8 | awk '{printf "%-8s %-24s %5s%%\n", $1, $9, $10}')
  [ -z "$TOPOUT" ] && TOPOUT=$(ps -eo pid,comm,%cpu 2>/dev/null | sort -k3 -nr | head -8)
else
  TOPOUT=$(ps -eo pid,comm,%cpu 2>/dev/null | sort -k3 -nr | head -8 | tail -n +2)
fi
printf '%s\n' "$TOPOUT"
TOPLIST=$(printf '%s' "$TOPOUT" | awk '{print $2}' | head -6 | paste -sd ', ' -)
row "أعلى العمليات استهلاكًا" "$TOPLIST" ""

# ---------- 4) apps ----------------------------------------------------
APP_STATE="unavailable"
APP_NOTE_AR="فحص التطبيقات ما اشتغلش على الجهاز ده."
if [ "$IS_ANDROID" -eq 1 ]; then
  hr "4) APPLICATIONS"
  PM_RAW=$(pm list packages 2>/tmp/pg_pm_err.$$); PM_RC=$?
  PM_ERRTXT=$(head -2 /tmp/pg_pm_err.$$ 2>/dev/null | tr '\n' ' ')
  rm -f /tmp/pg_pm_err.$$
  ALL=$(printf '%s\n' "$PM_RAW" | sed 's/^package://' | grep -c . )
  THIRD_RAW=$(pm list packages -3 2>/dev/null); THIRD_RC=$?
  THIRD=$(printf '%s\n' "$THIRD_RAW" | sed 's/^package://' | grep -c . )
  THIRD_LIST=$(printf '%s\n' "$THIRD_RAW" | sed 's/^package://' | grep . )

  if [ "$PM_RC" -ne 0 ] || [ "$ALL" -eq 0 ]; then
    APP_STATE="unavailable"
    warn "package list UNAVAILABLE (pm exit $PM_RC, entries $ALL) ${PM_ERRTXT:+| pm said: $PM_ERRTXT}"
    info "this check did NOT run: no conclusion about installed apps"
    row "قراءة قائمة التطبيقات" "فشلت (كود $PM_RC)" bad
    card "فحص التطبيقات ما اشتغلش" "أمر قراءة التطبيقات فشل أو رجّع قائمة فاضية. معناه إن الجزء ده مش متغطي في الفحص ده — مش معناه إن الجهاز سليم." warn
    APP_NOTE_AR="فحص التطبيقات ما اشتغلش، فمفيش أي استنتاج عن التطبيقات المثبتة."
  else
    APP_STATE="ok"
    if [ "$THIRD_RC" -ne 0 ]; then
      APP_STATE="partial"
      warn "user-app list UNAVAILABLE (pm -3 exit $THIRD_RC)"
      card "قائمة تطبيقات المستخدم ما اتقرأتش" "اتقرأ إجمالي التطبيقات ($ALL) بس قائمة تطبيقات المستخدم فشلت، فالتطبيقات من برا المتجر مش متغطية." warn
      APP_NOTE_AR="الفحص غطّى جزء من التطبيقات بس: قائمة تطبيقات المستخدم ما اتقرأتش."
    fi
    info "installed: $ALL | user-installed: $THIRD"
    row "التطبيقات" "$ALL إجمالي — $THIRD مثبتة من المستخدم" ""

    hr "5) INSTALL SOURCE (sideload check)"
    STORE=0; GENERIC=0; UNKNOWN=0; NOINFO=0
    STORE_LIST=""; GENERIC_LIST=""; UNKNOWN_LIST=""; NOINFO_LIST=""
    for p in $THIRD_LIST; do
      DET=$(dumpsys package "$p" 2>/dev/null); DRC=$?
      if [ "$DRC" -ne 0 ] || [ -z "$DET" ]; then
        NOINFO=$((NOINFO + 1)); NOINFO_LIST="$NOINFO_LIST$p "
        info "$p : details unavailable"
        continue
      fi
      INST=$(printf '%s' "$DET" | awk '/installerPackageName=/{print $1; exit}' | cut -d= -f2)
      case "$INST" in
        com.android.vending|com.sec.android.app.samsungapps|com.huawei.appmarket|com.amazon.venezia|com.xiaomi.mipicks)
          STORE=$((STORE + 1)); STORE_LIST="$STORE_LIST$p " ;;
        com.android.packageinstaller|com.google.android.packageinstaller|com.miui.packageinstaller|com.samsung.android.packageinstaller|com.sec.android.app.packageinstaller)
          GENERIC=$((GENERIC + 1)); GENERIC_LIST="$GENERIC_LIST$p "
          info "$p : generic system installer (origin not recorded)" ;;
        ""|null|undefined)
          UNKNOWN=$((UNKNOWN + 1)); UNKNOWN_LIST="$UNKNOWN_LIST$p "
          info "$p : no installer recorded" ;;
        *)
          UNKNOWN=$((UNKNOWN + 1)); UNKNOWN_LIST="$UNKNOWN_LIST$p($INST) "
          info "$p : installed by $INST" ;;
      esac
    done
    info "store: $STORE | generic installer: $GENERIC | unknown: $UNKNOWN | details unavailable: $NOINFO"
    row "مصدر التثبيت" "متجر: $STORE — مثبت نظام عام: $GENERIC — غير معروف: $UNKNOWN — مفيش تفاصيل: $NOINFO" \
      "$([ $((UNKNOWN + NOINFO)) -gt 0 ] && echo warn || { [ "$GENERIC" -gt 0 ] && echo warn || echo ok; })"

    if [ "$UNKNOWN" -gt 0 ]; then
      card "تطبيقات مصدرها مش معروف ($UNKNOWN)" "$UNKNOWN_LIST — مفيش سجل لمين ثبت التطبيقات دي. راجعها بنفسك." warn
    fi
    if [ "$GENERIC" -gt 0 ]; then
      card "اتثبتت ببرنامج تثبيت النظام ($GENERIC)" "$GENERIC_LIST — ده مش معناه إنها خطرة، ومش معناه إنها من المتجر. أندرويد بيسجل مثبت النظام العام لما المصدر مش معروف، فمصدرها الحقيقي مش ظاهر في الفحص ده." warn
    fi
    if [ "$NOINFO" -gt 0 ]; then
      APP_STATE="partial"
      card "مفيش تفاصيل لـ($NOINFO) تطبيق" "$NOINFO_LIST — قراءة تفاصيل التطبيق فشلت، فمش عارفين مصدره. مش متغطي." warn
    fi
    if [ "$UNKNOWN" -eq 0 ] && [ "$GENERIC" -eq 0 ] && [ "$NOINFO" -eq 0 ] && [ "$THIRD" -gt 0 ]; then
      ok "no suspicious install source detected among the apps visible to this check"
      card "مفيش مصدر مشبوه في التطبيقات اللي الفحص شافها" "الفحص شاف $THIRD تطبيق مثبت من المستخدم وكلهم مصدرهم متجر معروف. ده مش حكم على الجهاز كله: أندرويد بيحدّ من رؤية التطبيقات لبعضها، وغياب الدليل مش دليل على عدم الوجود." ok
    fi

    hr "6) DANGEROUS PERMISSIONS"
    PERM_LIST=""
    PERM_UNAVAILABLE=0
    for p in $THIRD_LIST; do
      DET=$(dumpsys package "$p" 2>/dev/null)
      if [ -z "$DET" ]; then PERM_UNAVAILABLE=$((PERM_UNAVAILABLE + 1)); continue; fi
      D=$(printf '%s' "$DET" | grep -E 'android.permission.(SEND_SMS|READ_SMS|RECEIVE_SMS|BIND_ACCESSIBILITY_SERVICE|SYSTEM_ALERT_WINDOW|REQUEST_INSTALL_PACKAGES|BIND_DEVICE_ADMIN|READ_CALL_LOG)' | sed 's/.*android.permission.//' | sort -u | tr '\n' ' ')
      [ -z "$D" ] && continue
      info "$p : $D"
      PERM_LIST="$PERM_LIST$p: $D; "
      case "$D" in
        *SEND_SMS*|*BIND_ACCESSIBILITY_SERVICE*|*BIND_DEVICE_ADMIN*)
          card "صلاحيات خطرة: $p" "$D — صلاحيات بتخلي التطبيق يقرا رسايلك أو يشوف كل حاجة على الشاشة أو يتحكم في الجهاز." bad ;;
        *)
          card "صلاحيات تحتاج مراجعة: $p" "$D" warn ;;
      esac
    done
    if [ "$PERM_UNAVAILABLE" -gt 0 ]; then
      info "permission details unavailable for $PERM_UNAVAILABLE app(s)"
      card "صلاحيات $PERM_UNAVAILABLE تطبيق ما اتقرأتش" "قراءة صلاحيات التطبيقات دي فشلت، فمش داخلة في نتيجة الصلاحيات." warn
      APP_STATE="partial"
    fi
    row "تطبيقات بصلاحيات خطرة" "$([ -n "$PERM_LIST" ] && echo "$PERM_LIST" || echo "مفيش في اللي اتقرأ")" \
      "$([ -n "$PERM_LIST" ] && echo warn || echo ok)"
    if [ "$APP_STATE" = "ok" ]; then
      APP_NOTE_AR="فحص التطبيقات اشتغل على $THIRD تطبيق مثبت من المستخدم واتقرأ كله. أندرويد بيحدّ من رؤية التطبيقات لبعضها، فالنتيجة دي عن اللي الفحص شافه بس."
    else
      APP_NOTE_AR="فحص التطبيقات ناقص: جزء من التطبيقات أو صلاحياتها ما اتقرأش. النتيجة دي عن الجزء اللي اتقرأ بس."
    fi

    hr "7) ROOT AND BOOT STATE"
    ROOT_FOUND=0
    if command -v su >/dev/null 2>&1 || [ -e /system/xbin/su ] || [ -e /system/bin/su ]; then ROOT_FOUND=1; fi
    VB=$(getprop ro.boot.verifiedbootstate 2>/dev/null || echo "-")
    BL=$(getprop ro.boot.flash.locked 2>/dev/null || echo "-")
    DEVOPTS=$(settings get global development_settings_enabled 2>/dev/null || echo "-")
    info "root: $ROOT_FOUND | verified boot: $VB | bootloader locked: $BL | dev options: $DEVOPTS"
    row "روت" "$([ "$ROOT_FOUND" -eq 1 ] && echo "مؤشرات روت موجودة" || echo "مفيش مؤشرات روت ظاهرة")" "$([ "$ROOT_FOUND" -eq 1 ] && echo bad || echo ok)"
    row "حالة التحقق من الإقلاع" "$VB" "$([ "$VB" = "green" ] && echo ok || echo warn)"
    row "البووت لودر" "$([ "$BL" = "1" ] && echo "مقفول" || echo "مفتوح أو غير معروف")" "$([ "$BL" = "1" ] && echo ok || echo warn)"
    if [ "$ROOT_FOUND" -eq 1 ]; then
      card "مؤشرات روت على الجهاز" "أي تطبيق ياخد صلاحيات روت بيقدر يقرا كل حاجة. ده مؤشر على مستوى الجهاز، مش على تطبيق معين." bad
    fi
    if [ "$DEVOPTS" = "1" ]; then
      card "خيارات المطور مفتوحة" "خيارات المطور مفتوحة، وده معناه إن تصحيح USB ممكن يكون شغال. اقفلها لو مش بتستخدمها." warn
    fi

    hr "8) BACKGROUND PROCESSES"
    PROCS=$(dumpsys activity processes 2>/dev/null)
    if [ -z "$PROCS" ]; then
      warn "process list unavailable"
      card "قائمة العمليات ما اتقرأتش" "مش عارفين نقيس التطبيقات الشغالة في الخلفية في الفحص ده." warn
    else
      PN=$(printf '%s' "$PROCS" | grep -cE '^ *\* ProcessRecord')
      info "running process records: $PN"
      row "عمليات شغالة" "$PN" ""
      if [ "$QUICK" -eq 0 ]; then
        printf '%s' "$PROCS" | grep -E 'ProcessRecord\{.* (cached|svc)' | head -8 | sed 's/^ */          /'
      fi
    fi
  fi
else
  hr "4) APPLICATIONS"
  info "not Android: pm/dumpsys unavailable (this part runs in Termux only)"
  APP_NOTE_AR="الجهاز ده مش أندرويد، ففحص التطبيقات مش بيشتغل عليه."
fi


# ---------- 12) special access ----------
if [ "$IS_ANDROID" -eq 1 ]; then
  hr "12) SPECIAL ACCESS (what can watch you)"
  ACC_RAW=$(settings get secure enabled_accessibility_services 2>/dev/null); ACC_RC=$?
  if [ "$ACC_RC" -ne 0 ]; then
    warn "accessibility list unavailable"
    card "خدمات إمكانية الوصول: ما اتقرأتش" "أمر قراءة الخدمات المفعلة فشل، فمش عارفين إذا كان فيه تطبيق بيشوف الشاشة. الجزء ده مش متغطي." warn
  elif [ -z "$ACC_RAW" ] || [ "$ACC_RAW" = "null" ]; then
    ok "no accessibility service enabled (as reported)"
    card "مفيش خدمة إمكانية وصول مفعّلة" "الجهاز بيقول إن مفيش خدمة مفعّلة. ده عن اللي النظام بيرجّعه بس." ok
  else
    ACC_LIST=$(printf '%s' "$ACC_RAW" | tr ':' '\n' | grep . )
    ACC_N=$(printf '%s' "$ACC_LIST" | grep -c .)
    info "accessibility services enabled: $ACC_N"
    printf '%s\n' "$ACC_LIST" | sed 's/^/          /'
    row "خدمات إمكانية الوصول" "$ACC_N مفعّلة" warn
    card "خدمة إمكانية وصول مفعّلة ($ACC_N)" "$(printf '%s' "$ACC_LIST" | tr '\n' ' ') — الخدمة دي بتقدر تشوف كل حاجة على الشاشة وتضغط بدالك. لو مش انت اللي فعّلتها، اقفلها." warn
  fi

  NL_RAW=$(settings get secure enabled_notification_listeners 2>/dev/null)
  if [ -z "$NL_RAW" ] || [ "$NL_RAW" = "null" ]; then
    ok "no notification listener (as reported)"
  else
    NL_N=$(printf '%s' "$NL_RAW" | tr ':' '\n' | grep -c .)
    warn "notification listeners: $NL_N"
    printf '%s' "$NL_RAW" | tr ':' '\n' | grep . | sed 's/^/          /'
    card "قارئ إشعارات مفعّل ($NL_N)" "$NL_RAW — قارئ الإشعارات بيشوف كل الإشعارات، ومنها أكواد التحقق." warn
  fi

  ADM=$(dumpsys device_policy 2>/dev/null | grep -iE 'admin=' | head -6)
  if [ -z "$ADM" ]; then
    info "device admin list: empty or unavailable"
  else
    info "device admins:"; printf '%s\n' "$ADM" | sed 's/^ */          /'
    card "مدير جهاز مفعّل" "$(printf '%s' "$ADM" | tr '\n' ' ' | cut -c1-200) — مدير الجهاز بيقدر يقفل الجهاز أو يمسح بياناته. راجعه." warn
  fi

  OVER=$(dumpsys appops 2>/dev/null | grep -A2 'SYSTEM_ALERT_WINDOW' | grep -c 'allowed=true')
  if [ "${OVER:-0}" -gt 0 ]; then
    warn "apps allowed to draw over other apps: $OVER"
    row "تطبيقات بترسم فوق غيرها" "$OVER" warn
  else
    ok "no app draws over others (as reported)"
  fi
fi

# ---------- 13) device security settings ----------
if [ "$IS_ANDROID" -eq 1 ]; then
  hr "13) DEVICE SECURITY SETTINGS"
  VERIFIER=$(settings get global package_verifier_enable 2>/dev/null)
  if [ "$VERIFIER" = "0" ]; then
    warn "app verification (Play Protect) is OFF"
    card "التحقق من التطبيقات مقفول" "التحقق من التطبيقات مقفول، يعني التطبيقات اللي بتتثبت من برا المتجر مش بتتفحص. ده مش خطأ في الجهاز، ده اختيار أمني ضعيف." bad
  elif [ "$VERIFIER" = "1" ]; then
    ok "app verification is ON"
  else
    info "app verification state: unknown ($VERIFIER)"
  fi
  PROXY=$(settings get global http_proxy 2>/dev/null)
  case "$PROXY" in
    ""|null|:0) ok "no global HTTP proxy" ;;
    *) warn "global proxy set: $PROXY"
       card "فيه بروكسي على الجهاز" "$PROXY — أي اتصال بيمر من البروكسي ده. لو مش انت ظابطه، شيله." bad ;;
  esac
  ADBW=$(settings get global adb_wifi_enabled 2>/dev/null)
  if [ "$ADBW" = "1" ]; then
    card "تصحيح USB عن طريق الواي فاي مفعّل" "أي حد على نفس الشبكة ممكن يحاول يوصل للجهاز. اقفله لو مش بتستخدمه." warn
  fi
  SX=$(getprop ro.crypto.state 2>/dev/null || echo "-")
  row "تشفير التخزين" "$([ "$SX" = "encrypted" ] && echo "مشفّر" || echo "$SX")" "$([ "$SX" = "encrypted" ] && echo ok || echo warn)"
  SL=$(getenforce 2>/dev/null || echo "-")
  row "SELinux" "$SL" "$([ "$SL" = "Enforcing" ] && echo ok || echo warn)"
fi

# ---------- 14) load and heat ----------
if [ "$IS_ANDROID" -eq 1 ]; then
  hr "14) LOAD AND HEAT"
  UP=$(uptime 2>/dev/null | sed 's/^ *//')
  [ -n "${UP:-}" ] && info "$UP"
  if [ -r /proc/loadavg ]; then
    LA=$(cut -d' ' -f1-3 /proc/loadavg)
    CORES=$(grep -c ^processor /proc/cpuinfo 2>/dev/null || echo 1)
    info "load average: $LA (cores: $CORES)"
    row "حمل المعالج" "$LA على $CORES نواة" ""
  fi
  TH=$(dumpsys thermalservice 2>/dev/null | grep -m1 -i 'Thermal Status' | sed 's/^ *//')
  if [ -n "${TH:-}" ]; then
    info "$TH"
    row "حالة الحرارة" "$TH" ""
  fi
  BAT=$(dumpsys battery 2>/dev/null | grep -E 'level|temperature|health' | head -3 | tr '\n' ' ')
  [ -n "${BAT:-}" ] && info "$BAT"
fi

# ---------- 9) downloads ----------------------------------------------
hr "9) SUSPICIOUS FILES IN DOWNLOADS"
DL=""
for d in "$HOME/storage/downloads" /sdcard/Download /sdcard/Downloads "$HOME/Downloads" /tmp; do
  [ -d "$d" ] && DL="$d" && break
done
if [ -n "$DL" ]; then
  info "folder: $DL"
  FOUND=$(find "$DL" -maxdepth 2 -type f \( -name '*.apk' -o -name '*.exe' -o -name '*.scr' -o -name '*.zip' -o -name '*.xapk' \) 2>/dev/null | head -20)
  if [ -n "$FOUND" ]; then
    printf '%s\n' "$FOUND" | sed 's/^/          /'
    FLIST=$(printf '%s\n' "$FOUND" | while read -r f; do printf '%s (%sKB), ' "$(basename "$f")" "$(( $(wc -c < "$f" 2>/dev/null || echo 0) / 1024 ))"; done | sed 's/, $//')
    warn "$(printf '%s\n' "$FOUND" | grep -c .) installer/archive file(s) in downloads"
    row "ملفات تنفيذية في التنزيلات" "$FLIST" warn
    card "ملفات تنفيذية في مجلد التنزيلات" "الملفات دي: $FLIST — أي ملف APK مش عارف مصدره متثبتوش." warn
  else
    ok "no installer files in downloads"
    row "ملفات تنفيذية في التنزيلات" "مفيش" ok
  fi
  NEWF=$(find "$DL" -maxdepth 2 -type f -newermt '-2 days' 2>/dev/null | wc -l | tr -d ' ')
  info "files added in the last 2 days: $NEWF"
  row "ملفات اتضافت في آخر يومين" "$NEWF" ""
else
  info "no downloads folder found"
fi

# ---------- 10) storage ------------------------------------------------
hr "10) STORAGE"
DF=$(df -h /data "$HOME" 2>/dev/null | head -4)
printf '%s\n' "$DF" | sed 's/^/          /'
FREE=$(df -h /data 2>/dev/null | awk 'NR==2{print $4" free of "$2}')
[ -n "${FREE:-}" ] && row "المساحة" "$FREE" ""

# ---------- 11) network ------------------------------------------------
hr "11) NETWORK"
if [ -r /proc/net/tcp ]; then
  EST=$(awk 'NR>1 && $4=="01"' /proc/net/tcp 2>/dev/null | wc -l | tr -d ' ')
  info "established TCP connections: $EST"
  row "اتصالات TCP مفتوحة" "$EST" ""
fi

printf '\n== SUMMARY\n'
printf '   warnings: %s | problems: %s\n' "$N_WARN" "$N_BAD"
printf '   app check: %s\n' "$APP_STATE"
printf '   note: Android limits app visibility between apps; a quiet result is not a clean-device verdict.\n' 
if [ "$N_BAD" -eq 0 ] && [ "$N_WARN" -eq 0 ]; then
  printf '   nothing flagged.\n'
fi

# ---------- Arabic HTML report ----------------------------------------
STATE_AR="مفيش حاجة اتلقت تستاهل القلق"
if [ "$N_BAD" -gt 0 ]; then STATE_AR="فيه $N_BAD مشكلة محتاجة تصرف"; elif [ "$N_WARN" -gt 0 ]; then STATE_AR="فيه $N_WARN حاجة تستاهل المراجعة"; fi

cat > "$OUT" <<HTML
<!DOCTYPE html>
<html lang="ar" dir="rtl">
<head>
<meta charset="UTF-8">
<meta name="viewport" content="width=device-width, initial-scale=1">
<meta name="color-scheme" content="light dark">
<title>PhoneGuard — تقرير الفحص</title>
<style>
:root{--bg:#f5f6f8;--card:#fff;--ink:#12161d;--muted:#5d6775;--line:#e2e6ec;--ok:#1c7c4a;--warn:#b8770a;--bad:#c0392b}
@media(prefers-color-scheme:dark){:root{--bg:#0d1117;--card:#151b23;--ink:#e7ecf3;--muted:#9aa6b5;--line:#232c37;--ok:#3fb950;--warn:#e3b341;--bad:#ff7b72}}
*{box-sizing:border-box}
body{margin:0;background:var(--bg);color:var(--ink);font:16px/1.7 "Segoe UI","Noto Kufi Arabic",Tahoma,system-ui,sans-serif}
.w{max-width:760px;margin:0 auto;padding:18px 14px 48px}
h1{font-size:1.3rem;margin:6px 0 2px}
.s{color:var(--muted);font-size:.85rem;margin:0 0 16px}
.sum{background:var(--card);border:1px solid var(--line);border-radius:14px;padding:14px 16px;margin:0 0 14px;font-weight:700}
table{width:100%;border-collapse:collapse;background:var(--card);border:1px solid var(--line);border-radius:14px;overflow:hidden;font-size:.9rem}
th,td{text-align:right;padding:9px 12px;border-bottom:1px solid var(--line);vertical-align:top}
th{color:var(--muted);font-weight:600;width:42%}
tr:last-child th,tr:last-child td{border-bottom:0}
tr.bad td{color:var(--bad);font-weight:600}
tr.warn td{color:var(--warn)}
tr.ok td{color:var(--ok)}
h2{font-size:1rem;margin:22px 0 10px}
.card{background:var(--card);border:1px solid var(--line);border-radius:12px;padding:12px 14px;margin:0 0 10px}
.card b{display:block;margin-bottom:4px}
.card p{margin:0;color:var(--muted);font-size:.88rem}
.card.bad{border-right:4px solid var(--bad)}
.card.warn{border-right:4px solid var(--warn)}
.card.ok{border-right:4px solid var(--ok)}
footer{color:var(--muted);font-size:.8rem;margin-top:26px;text-align:center}
</style>
</head>
<body>
<div class="w">
<h1>تقرير فحص الجهاز</h1>
<p class="s"><span dir="ltr">$NOW</span> — نفس البيانات اللي ظهرت في الترمنال، بس بالعربي ومقروءة.</p>
<div class="sum">$STATE_AR</div>
<p class="s">$APP_NOTE_AR</p>
<table>$ROWS</table>
<h2>التفاصيل والملاحظات</h2>
$CARDS
<footer>PhoneGuard — الفحص اتعمل على الجهاز نفسه، ومفيش أي بيانات خرجت منه.</footer>
</div>
</body>
</html>
HTML

printf '\nArabic report written to:\n  %s\n' "$OUT"
if [ "$OPEN_REPORT" -eq 1 ]; then
  if command -v termux-open >/dev/null 2>&1; then
    termux-open "$OUT" >/dev/null 2>&1 && printf 'Opened in your browser.\n'
  elif command -v xdg-open >/dev/null 2>&1; then
    xdg-open "$OUT" >/dev/null 2>&1 && printf 'Opened in your browser.\n'
  else
    printf 'Open it manually in a browser to read the Arabic report.\n'
  fi
fi