#!/data/data/com.termux/files/usr/bin/bash
# PhoneGuard — فحص الفون من جوه (Termux على أندرويد، أو أي لينكس)
# الاستخدام:  bash guard.sh            فحص كامل
#             bash guard.sh --quick    فحص سريع
#             bash guard.sh --json     مخرجات JSON
# مفيش أي بيانات بتتبعت لأي سيرفر. كل حاجة بتتقرا من جهازك.

set -u
QUICK=0
JSON=0
for a in "$@"; do
  case "$a" in
    --quick) QUICK=1 ;;
    --json) JSON=1 ;;
    -h|--help) sed -n '2,8p' "$0"; exit 0 ;;
  esac
done

IS_ANDROID=0
if [ -d /data/data ] && command -v pm >/dev/null 2>&1; then IS_ANDROID=1; fi

if [ "$JSON" -eq 1 ]; then
  B() { printf '%s' "$1" | sed 's/\\/\\\\/g; s/"/\\"/g'; }
  echo "{"
  FIRST=1
  emit() { if [ "$FIRST" -eq 1 ]; then FIRST=0; else echo ","; fi; printf '"%s":%s' "$1" "$2"; }
fi

hr() { [ "$JSON" -eq 0 ] && printf '\n\033[1m%s\033[0m\n' "$1"; }
say() { [ "$JSON" -eq 0 ] && printf '%s\n' "$1"; }
warn() { [ "$JSON" -eq 0 ] && printf '\033[33m%s\033[0m\n' "$1"; }
bad() { [ "$JSON" -eq 0 ] && printf '\033[31m%s\033[0m\n' "$1"; }
good() { [ "$JSON" -eq 0 ] && printf '\033[32m%s\033[0m\n' "$1"; }

[ "$JSON" -eq 0 ] && {
  printf '\033[1mPhoneGuard\033[0m — فحص الجهاز من جوه\n'
  printf 'التاريخ: %s\n' "$(date '+%Y-%m-%d %H:%M')"
}

# ---------------------------------------------------------------- الجهاز
hr "1) الجهاز والنظام"
DEV_MODEL=$(getprop ro.product.model 2>/dev/null || echo unknown)
DEV_BRAND=$(getprop ro.product.brand 2>/dev/null || echo unknown)
DEV_ANDROID=$(getprop ro.build.version.release 2>/dev/null || echo "-")
DEV_SDK=$(getprop ro.build.version.sdk 2>/dev/null || echo "-")
DEV_PATCH=$(getprop ro.build.version.security_patch 2>/dev/null || echo "-")
say "الموديل: $DEV_BRAND $DEV_MODEL — أندرويد $DEV_ANDROID (API $DEV_SDK)"
say "آخر تحديث أمني: $DEV_PATCH"
if [ "$DEV_PATCH" != "-" ]; then
  PATCH_TS=$(date -d "$DEV_PATCH" +%s 2>/dev/null || echo 0)
  NOW_TS=$(date +%s)
  if [ "$PATCH_TS" -gt 0 ]; then
    AGE_D=$(( (NOW_TS - PATCH_TS) / 86400 ))
    if [ "$AGE_D" -gt 365 ]; then bad "التحديث الأمني أقدم من سنة ($AGE_D يوم) — الجهاز مكشوف لثغرات معروفة"
    elif [ "$AGE_D" -gt 120 ]; then warn "التحديث الأمني عمره $AGE_D يوم — حدّث لو ينفع"
    else good "التحديث الأمني حديث ($AGE_D يوم)"; fi
  fi
fi

# ---------------------------------------------------------------- الرام
hr "2) الرام والضغط"
if [ -r /proc/meminfo ]; then
  MEM_TOTAL=$(awk '/MemTotal/{print $2}' /proc/meminfo)
  MEM_AVAIL=$(awk '/MemAvailable/{print $2}' /proc/meminfo)
  MEM_TOTAL_MB=$((MEM_TOTAL / 1024)); MEM_AVAIL_MB=$((MEM_AVAIL / 1024))
  USED_PCT=$(( (MEM_TOTAL - MEM_AVAIL) * 100 / MEM_TOTAL ))
  say "إجمالي: ${MEM_TOTAL_MB}MB — متاح: ${MEM_AVAIL_MB}MB — مستخدم: ${USED_PCT}%"
  if [ "$USED_PCT" -ge 90 ]; then bad "الرام مضغوطة جدًا — ده سبب مباشر لتقل الفون"
  elif [ "$USED_PCT" -ge 75 ]; then warn "الرام مش مرتاحة — فيه تطبيقات كتير شغالة في الخلفية"
  else good "الرام في وضع كويس"; fi
fi
if [ -r /proc/pressure/memory ]; then
  say "ضغط الرام: $(head -1 /proc/pressure/memory)"
fi

hr "3) أعلى 10 عمليات سحبًا للمعالج"
if command -v top >/dev/null 2>&1; then
  OUT=$(top -b -n 1 -m 10 -o %CPU 2>/dev/null | tail -n +4 | head -10 | awk '{printf "%-8s %-22s %5s%%\n", $1, $9, $10}')
  if [ -z "$OUT" ]; then OUT=$(ps -eo pid,comm,%cpu 2>/dev/null | sort -k3 -nr | head -10); fi
  printf '%s\n' "$OUT"
fi

# ---------------------------------------------------------------- التطبيقات
hr "4) التطبيقات"
if [ "$IS_ANDROID" -eq 1 ]; then
  ALL_PKGS=$(pm list packages 2>/dev/null | sed 's/^package://')
  THIRD_PKGS=$(pm list packages -3 2>/dev/null | sed 's/^package://')
  SYSTEM_COUNT=$(printf '%s\n' "$ALL_PKGS" | grep -c . )
  THIRD_COUNT=$(printf '%s\n' "$THIRD_PKGS" | grep -c . )
  say "إجمالي التطبيقات: $SYSTEM_COUNT — المثبتة من المستخدم: $THIRD_COUNT"

  hr "5) تطبيقات مثبتة من برا المتجر (sideload)"
  SIDE=0
  for p in $THIRD_PKGS; do
    INST=$(dumpsys package "$p" 2>/dev/null | grep -m1 -E 'installerPackageName|PackageInstaller' )
    INSTALLER=$(dumpsys package "$p" 2>/dev/null | awk '/installerPackageName=/{print $1}' | head -1 | cut -d= -f2)
    if [ -z "$INSTALLER" ] || [ "$INSTALLER" = "null" ]; then
      if [ "$QUICK" -eq 0 ]; then
        APKPATH=$(pm path "$p" 2>/dev/null | head -1 | sed 's/package://')
        APPNAME=$(dumpsys package "$p" 2>/dev/null | grep -m1 'versionName=' | cut -d= -f2)
        warn "  $p (إصدار $APPNAME) — مش معروف مصدره: ${APKPATH:-غير معروف}"
        SIDE=$((SIDE + 1))
      fi
    elif [ "$INSTALLER" != "com.android.vending" ] && [ "$INSTALLER" != "com.google.android.packageinstaller" ] && [ "$INSTALLER" != "com.android.packageinstaller" ] && [ "$INSTALLER" != "com.sec.android.app.samsungapps" ]; then
      warn "  $p — اتثبت من: $INSTALLER"
      SIDE=$((SIDE + 1))
    fi
  done
  [ "$SIDE" -eq 0 ] && good "كل التطبيقات جاية من المتجر" || warn "العدد: $SIDE — راجعهم واحد واحد"

  hr "6) تطبيقات بصلاحيات خطرة"
  for p in $THIRD_PKGS; do
    D=$(dumpsys package "$p" 2>/dev/null | grep -E 'android.permission.(SEND_SMS|READ_SMS|RECEIVE_SMS|BIND_ACCESSIBILITY_SERVICE|SYSTEM_ALERT_WINDOW|REQUEST_INSTALL_PACKAGES|BIND_DEVICE_ADMIN|READ_CALL_LOG)' | sed 's/.*android.permission.//' | sort -u | tr '\n' ' ')
    if [ -n "$D" ]; then
      case "$D" in
        *SEND_SMS*|*BIND_ACCESSIBILITY_SERVICE*|*BIND_DEVICE_ADMIN*) bad "  $p → $D" ;;
        *) warn "  $p → $D" ;;
      esac
    fi
  done

  hr "7) الروت وحالة الحماية"
  if command -v su >/dev/null 2>&1 || [ -e /system/xbin/su ] || [ -e /system/bin/su ]; then
    warn "الجهاز عليه روت — أي تطبيق بصلاحيات روت بيقدر يقرا كل حاجة"
  else good "مفيش آثار روت ظاهرة"; fi
  [ "$(getprop ro.boot.verifiedbootstate 2>/dev/null)" = "green" ] && good "التحقق من الإقلاع سليم" || warn "حالة التحقق من الإقلاع: $(getprop ro.boot.verifiedbootstate 2>/dev/null)"
  [ "$(getprop ro.boot.flash.locked 2>/dev/null)" = "1" ] && good "البووت لودر مقفول" || warn "البووت لودر مفتوح أو غير معروف"
  [ "$(settings get global development_settings_enabled 2>/dev/null)" = "1" ] && warn "خيارات المطور مفتوحة (USB debugging)"

  hr "8) التطبيقات اللي شغالة في الخلفية"
  if command -v dumpsys >/dev/null 2>&1; then
    PROC_N=$(dumpsys activity processes 2>/dev/null | grep -cE '^\s+\* ProcessRecord')
    say "عدد العمليات الشغالة: $PROC_N"
    if [ "$QUICK" -eq 0 ]; then
      dumpsys activity processes 2>/dev/null | grep -E 'ProcessRecord\{.* (cached|svc)' | head -12 | sed 's/^ */  /'
    fi
  fi
else
  hr "4) التطبيقات (مش أندرويد)"
  say "مفيش pm/dumpsys هنا — الجزء ده بيشتغل على أندرويد من Termux بس."
  say "على اللينكس بنفحص الملفات والعمليات والشبكة بدل كده."
fi

# ---------------------------------------------------------------- الملفات
hr "9) ملفات مشبوهة في مجلد التنزيلات"
DL=""
for d in "$HOME/storage/downloads" /sdcard/Download /sdcard/Downloads "$HOME/Downloads" /tmp; do
  [ -d "$d" ] && DL="$d" && break
done
if [ -n "$DL" ]; then
  say "المجلد: $DL"
  find "$DL" -maxdepth 2 -type f \( -name '*.apk' -o -name '*.exe' -o -name '*.scr' -o -name '*.apk.txt' -o -name '*.zip' \) 2>/dev/null | head -20 | while read -r f; do
    SZ=$(wc -c < "$f" 2>/dev/null | tr -d ' ')
    warn "  $(basename "$f") — $((SZ / 1024))KB — $(dirname "$f")"
  done
  NEWF=$(find "$DL" -maxdepth 2 -type f -newermt '-2 days' 2>/dev/null | wc -l)
  say "ملفات اتضافت في آخر يومين: $NEWF"
else
  say "مفيش مجلد تنزيلات متاح"
fi

hr "10) المساحة والبيانات"
df -h /data "$HOME" 2>/dev/null | head -4
du -sh "$HOME" 2>/dev/null | sed 's/^/  التخزين الخاص بالـTermux: /'

hr "11) الشبكة"
if [ -r /proc/net/tcp ]; then
  EST=$(awk 'NR>1 && $4=="01"' /proc/net/tcp 2>/dev/null | wc -l)
  say "اتصالات TCP مفتوحة: $EST"
fi
[ "$IS_ANDROID" -eq 1 ] && say "الواي فاي: $(dumpsys wifi 2>/dev/null | grep -m1 'mNetworkInfo' | cut -c1-120)"

if [ "$JSON" -eq 1 ]; then
  echo ""
  echo "}"
fi

[ "$JSON" -eq 0 ] && {
  printf '\n'
  printf '\033[1mخلص الفحص.\033[0m لو فيه تطبيق مش عارفه ومش من المتجر، شيله.\n'
  printf 'الفحص ده مش بديل عن مضاد فيروسات، بس بيوريك الحاجات اللي بتتخفي عادة.\n'
}
