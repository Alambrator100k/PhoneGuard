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
SIDE_LIST=""
PERM_LIST=""
APP_LINE=""
if [ "$IS_ANDROID" -eq 1 ]; then
  hr "4) APPLICATIONS"
  ALL=$(pm list packages 2>/dev/null | sed 's/^package://' | grep -c .)
  THIRD=$(pm list packages -3 2>/dev/null | sed 's/^package://' | grep -c .)
  info "installed: $ALL | user-installed: $THIRD"
  row "التطبيقات" "$ALL إجمالي — $THIRD مثبتة من المستخدم" ""

  hr "5) SIDELOADED APPS (outside the store)"
  SIDE=0
  for p in $(pm list packages -3 2>/dev/null | sed 's/^package://'); do
    INST=$(dumpsys package "$p" 2>/dev/null | awk '/installerPackageName=/{print $1; exit}' | cut -d= -f2)
    case "$INST" in
      com.android.vending|com.google.android.packageinstaller|com.android.packageinstaller|com.sec.android.app.samsungapps|"") ;;
    esac
    if [ -z "$INST" ] || [ "$INST" = "null" ]; then
      SIDE=$((SIDE + 1))
      SIDE_LIST="$SIDE_LIST$p (source unknown), "
      info "$p : source unknown"
    elif [ "$INST" != "com.android.vending" ] && [ "$INST" != "com.google.android.packageinstaller" ] \
      && [ "$INST" != "com.android.packageinstaller" ] && [ "$INST" != "com.sec.android.app.samsungapps" ]; then
      SIDE=$((SIDE + 1))
      SIDE_LIST="$SIDE_LIST$p (from $INST), "
      info "$p : installed by $INST"
    fi
  done
  if [ "$SIDE" -eq 0 ]; then
    ok "all apps came from the store"
    card "كل التطبيقات من المتجر" "مفيش تطبيق اتثبت من برا المتجر أو من مصدر غير معروف." ok
  else
    warn "$SIDE app(s) outside the store"
    card "تطبيقات مش من المتجر" "$SIDE تطبيق: $SIDE_LIST — راجعهم واحد واحد، ولو مش عارف واحد منهم شيله." bad
  fi
  row "تطبيقات مش من المتجر" "$SIDE" "$([ "$SIDE" -gt 0 ] && echo bad || echo ok)"

  hr "6) DANGEROUS PERMISSIONS"
  for p in $(pm list packages -3 2>/dev/null | sed 's/^package://'); do
    D=$(dumpsys package "$p" 2>/dev/null | grep -E 'android.permission.(SEND_SMS|READ_SMS|RECEIVE_SMS|BIND_ACCESSIBILITY_SERVICE|SYSTEM_ALERT_WINDOW|REQUEST_INSTALL_PACKAGES|BIND_DEVICE_ADMIN|READ_CALL_LOG)' | sed 's/.*android.permission.//' | sort -u | tr '\n' ' ')
    [ -z "$D" ] && continue
    info "$p : $D"
    PERM_LIST="$PERM_LIST$p: $D; "
    case "$D" in
      *SEND_SMS*|*BIND_ACCESSIBILITY_SERVICE*|*BIND_DEVICE_ADMIN*)
        card "صلاحيات خطرة: $p" "$D — دي صلاحيات بتخلي التطبيق يقرا رسايلك أو يشوف كل حاجة على الشاشة أو يتحكم في الجهاز." bad ;;
      *)
        card "صلاحيات تحتاج مراجعة: $p" "$D" warn ;;
    esac
  done
  row "تطبيقات بصلاحيات خطرة" "$([ -n "$PERM_LIST" ] && echo "$PERM_LIST" || echo "مفيش")" "$([ -n "$PERM_LIST" ] && echo warn || echo ok)"

  hr "7) ROOT AND BOOT STATE"
  ROOT_FOUND=0
  if command -v su >/dev/null 2>&1 || [ -e /system/xbin/su ] || [ -e /system/bin/su ]; then ROOT_FOUND=1; fi
  VB=$(getprop ro.boot.verifiedbootstate 2>/dev/null || echo "-")
  BL=$(getprop ro.boot.flash.locked 2>/dev/null || echo "-")
  DEVOPTS=$(settings get global development_settings_enabled 2>/dev/null || echo "-")
  info "root: $ROOT_FOUND | verified boot: $VB | bootloader locked: $BL | dev options: $DEVOPTS"
  row "روت" "$([ "$ROOT_FOUND" -eq 1 ] && echo "موجود" || echo "مفيش آثار")" "$([ "$ROOT_FOUND" -eq 1 ] && echo bad || echo ok)"
  row "حالة التحقق من الإقلاع" "$VB" "$([ "$VB" = "green" ] && echo ok || echo warn)"
  row "البووت لودر" "$([ "$BL" = "1" ] && echo "مقفول" || echo "مفتوح أو غير معروف")" "$([ "$BL" = "1" ] && echo ok || echo warn)"
  if [ "$ROOT_FOUND" -eq 1 ]; then
    card "الجهاز عليه روت" "أي تطبيق ياخد صلاحيات روت بيقدر يقرا كل حاجة على الجهاز. روت معناه مسؤولية أكبر." bad
  fi
  if [ "$DEVOPTS" = "1" ]; then
    card "خيارات المطور مفتوحة" "خيارات المطور مفتوحة، وده معناه إن تصحيح USB ممكن يكون شغال. اقفلها لو مش بتستخدمها." warn
  fi

  hr "8) BACKGROUND PROCESSES"
  PN=$(dumpsys activity processes 2>/dev/null | grep -cE '^ *\* ProcessRecord')
  info "running process records: $PN"
  row "عمليات شغالة" "$PN" ""
  if [ "$QUICK" -eq 0 ]; then
    dumpsys activity processes 2>/dev/null | grep -E 'ProcessRecord\{.* (cached|svc)' | head -8 | sed 's/^ */          /'
  fi
else
  hr "4) APPLICATIONS"
  info "not Android: pm/dumpsys unavailable (this part runs in Termux only)"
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