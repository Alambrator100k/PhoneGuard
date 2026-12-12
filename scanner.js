(function(){
var $=function(s){return document.querySelector(s)};
function esc(s){return String(s==null?'':s).replace(/[&<>"']/g,function(c){return{'&':'&amp;','<':'&lt;','>':'&gt;','"':'&quot;',"'":'&#39;'}[c]})}
function box(l,t,s){return '<div class="v '+l+'">'+esc(t)+'<span style="font-size:.75rem;opacity:.7">'+s+'/100</span></div><div class="m"><i style="width:'+Math.min(100,s)+'%"></i></div>'}
function list(a){return a.length?'<ul class="f">'+a.map(function(f){return '<li><b>'+esc(f[0])+'</b><span>'+esc(f[1])+'</span></li>'}).join('')+'</ul>':'<p class="h" style="margin-top:10px">مفيش علامات.</p>'}
var GOOD=['google.com','youtube.com','wikipedia.org','github.com','facebook.com','instagram.com','whatsapp.com','telegram.org','microsoft.com','apple.com','amazon.com','netflix.com','x.com','tiktok.com','openai.com','f-droid.org','gov.eg','edu.eg','binance.com','paypal.com','vodafone.com.eg','instapay.com.eg','cibeg.com'];
var BRANDS=[['whatsapp','whatsapp.com'],['facebook','facebook.com'],['instagram','instagram.com'],['telegram','telegram.org'],['google','google.com'],['apple','apple.com'],['microsoft','microsoft.com'],['paypal','paypal.com'],['binance','binance.com'],['metamask','metamask.io'],['vodafone','vodafone.com.eg'],['instapay','instapay.com.eg'],['netflix','netflix.com'],['tiktok','tiktok.com'],['roblox','roblox.com'],['freefire','freefiremobile.com'],['pubg','pubgmobile.com'],['cib','cibeg.com'],['banquemisr','banquemisr.com'],['fawry','fawry.com'],['steam','steampowered.com'],['snapchat','snapchat.com'],['icloud','icloud.com'],['outlook','outlook.com']];
var TLDS={zip:14,mov:14,tk:16,ml:16,ga:16,cf:16,gq:16,top:12,xyz:8,click:12,icu:12,cyou:12,buzz:10,cfd:14,sbs:12,rest:10,work:10,lol:8,pw:14,su:12,vip:10,ws:10,cc:8};
var EXT={apk:26,exe:30,scr:30,msi:24,bat:26,cmd:26,hta:30,vbs:28,jse:24,jar:20,ps1:24,lnk:20,pif:26,dll:22,xapk:18,apks:18,zip:8,rar:10,'7z':10,iso:16};
var WORDS=['login','signin','verify','secure','update','account','confirm','password','wallet','seed','otp','kyc','unlock','billing','invoice','refund','gift','bonus','winner','prize','free','crypto','airdrop','claim','support','parcel','delivery','customs','salary'];
var AR=['شحن','شدات','جواهر','هدية','جائزة','مسابقة','اربح','مجانا','مجاناً','كود','اكواد','أكواد','ببلاش','اختراق','تحويل','رصيد','فلوس','مكافأة','تعويض','استرجاع','تفعيل'];
var RED=['url','redirect','redirect_uri','next','continue','target','dest','destination','return','goto','out','link'];
var SUF=['co.uk','com.eg','org.eg','net.eg','edu.eg','gov.eg','com.sa','com.au','co.in','com.br'];
var SHORT=['bit.ly','tinyurl.com','goo.gl','t.co','is.gd','cutt.ly','rb.gy','shorturl.at','t.ly','ow.ly','trib.al'];
var FREE=['000webhostapp.com','blogspot.com','weebly.com','wixsite.com','duckdns.org','ngrok.io','herokuapp.com','vercel.app','netlify.app','glitch.me','repl.co','github.io','pages.dev','workers.dev','grabify.link','iplogger.org','2no.co','loca.lt'];
function reg(h){var p=h.split('.');if(p.length<=2)return h;var l2=p.slice(-2).join('.');return SUF.indexOf(l2)>=0&&p.length>=3?p.slice(-3).join('.'):l2}
function lev(a,b){if(a===b)return 0;var m=a.length,n=b.length,i,j,p=[],c=[];for(j=0;j<=n;j++)p[j]=j;for(i=1;i<=m;i++){c[0]=i;for(j=1;j<=n;j++)c[j]=Math.min(p[j]+1,c[j-1]+1,p[j-1]+(a[i-1]===b[j-1]?0:1));p=c.slice()}return p[n]}
function dg(c){return c>=48&&c<=57?c-22:c>=65&&c<=90?c-65:c>=97&&c<=122?c-97:36}
function ad(d,n,f){d=f?Math.floor(d/700):d>>1;d+=Math.floor(d/n);var k=0;while(d>((36-1)*26)>>1){d=Math.floor(d/35);k+=36}return Math.floor(k+(36)*d/(d+38))}
function puny(s){var o=[],n=128,b=72,i=0,j,k,c,d,t,oi,w,out;var bs=s.lastIndexOf('-');if(bs<0)bs=0;for(j=0;j<bs;j++)o.push(s.charCodeAt(j));var idx=bs>0?bs+1:0;while(idx<s.length){oi=i;w=1;for(k=36;;k+=36){if(idx>=s.length)throw 0;c=s.charCodeAt(idx++);d=dg(c);if(d>=36)throw 0;i+=d*w;t=k<=b?1:(k>=b+26?26:k-b);if(d<t)break;w*=36-t}out=o.length+1;b=ad(i-oi,out,oi===0);n+=Math.floor(i/out);i=i%out;o.splice(i,0,n);i++}return String.fromCodePoint.apply(null,o)}
function dec(h){return h.split('.').map(function(l){if(l.indexOf('xn--')!==0)return l;try{return puny(l.slice(4))}catch(e){return l}}).join('.')}
function sc(ch){var c=ch.codePointAt(0);if((c>=65&&c<=90)||(c>=97&&c<=122))return 'l';if(c>=1024&&c<=1279)return 'cy';if(c>=880&&c<=1023)return 'gr';if(c>=1536&&c<=1791)return 'ar';if(c>=1424&&c<=1535)return 'he';return null}
function run(){
var raw=$('#u').value.trim();var out=$('#ur');if(!raw){out.innerHTML='<p class="h">اكتب رابط.</p>';return}
if(/^(javascript|data|vbscript|file):/i.test(raw)){out.innerHTML=box('dg','رابط بيشغّل كود — متفتحوش',40);return}
if(!/^[a-z][a-z0-9+.-]*:\/\//i.test(raw))raw='http://'+raw;
var u;try{u=new URL(raw)}catch(e){out.innerHTML='<p class="h">الرابط مش صحيح.</p>';return}
var host=u.hostname.toLowerCase(),uni=dec(host),r=reg(uni),path=(u.pathname+u.search).toLowerCase(),F=[],sc0=0;
function add(t,d,w){F.push([t,d]);sc0+=w}
if(u.protocol==='http:')add('الرابط مش مؤمّن (http)','الاتصال مش مشفّر، أي حاجة بتكتبها ممكن تتقرا.',12);
if(u.username||u.password)add('فيه يوزر وباسورد جوه اللينك','حيلة بتخلي المتصفح يبان رايح لموقع وهو رايح لحاجة تانية.',30);
if(/^\d{1,3}(\.\d{1,3}){3}$/.test(host))add('رايح لعنوان IP مش اسم موقع','المواقع الحقيقية نادرًا بتستخدم IP.',18);
if(host.indexOf('xn--')>=0)add('اسم الموقع فيه حروف مخفية','بعد فك التشفير: '+uni,26);
var s={},hasL=0;Array.from(uni).forEach(function(c){var k=sc(c);if(k){s[k]=1;if(k==='l')hasL=1}});
var other=Object.keys(s).filter(function(k){return k!=='l'});
if(other.length&&hasL)add('اسم الموقع بيخلط حروف من لغتين','حروف شكلها إنجليزي وهي من أبجدية تانية ('+other.join(',')+') — أشهر أسلوب تقليد.',34);
if(/[\u202a-\u202e\u2066-\u2069\u200b-\u200f]/.test(raw))add('فيه حروف مش باينة','علامات تحكم مخفية بتقلب ترتيب الحروف.',28);
var tld=uni.split('.').pop();if(TLDS[tld])add('امتداد .'+tld+' مشهور في النصب','امتدادات رخيصة بتتستخدم في صفحات تصيّد مؤقتة.',TLDS[tld]);
if(SHORT.indexOf(r)>=0)add('رابط مختصر','بيخبي الموقع الحقيقي — لازم يتفك الأول.',12);
if(FREE.some(function(h){return uni===h||uni.slice(-(h.length+1))==='.'+h}))add('مستضاف على استضافة مجانية','النصب كتير على الخدمات دي.',14);
var hit=null;
BRANDS.forEach(function(b){if(hit)return;if(uni.indexOf(b[0])<0)return;if(r===b[1]||uni===b[1]||uni.slice(-(b[1].length+1))==='.'+b[1])return;hit=b});
if(hit)add('بيقلّد موقع '+hit[0],'الاسم الحقيقي هو '+hit[1]+' مش '+r+'.',30);
else{BRANDS.forEach(function(b){if(hit||r===b[1])return;var rl=b[1].split('.')[0],lb=r.split('.')[0];if(Math.abs(lb.length-rl.length)>2)return;var d=lev(lb,rl);if(d>0&&d<=2)hit=[b[0],b[1],lb]});
if(hit)add('اسم قريب من '+hit[1]+' بس مش هو','النطاق '+hit[2]+' مش '+hit[1]+' — الفرق حرف أو اتنين.',32)}
var ws=WORDS.filter(function(w){return path.indexOf(w)>=0});
if(ws.length>=2)add('كلمات تصيّد متراكمة','('+ws.slice(0,5).join(', ')+')',Math.min(22,8+ws.length*4));
var ah=AR.filter(function(w){try{return decodeURIComponent(path).indexOf(w)>=0}catch(e){return false}});
if(ah.length)add('كلمات إغراء بالعربي: '+ah.slice(0,4).join('، '),'الشحن المجاني والهدايا مش بتيجي من لينك واتساب.',14);
var ex=(path.match(/\.([a-z0-9]{2,5})(?:$|[?#&])/g)||[]).map(function(m){return m.replace(/[^a-z0-9]/g,'')});
var worst=0,we='';ex.forEach(function(e){if(EXT[e]&&EXT[e]>worst){worst=EXT[e];we=e}});
if(worst)add('بيحمّل ملف .'+we,'ملف تنفيذي أو أرشيف — متفتحوش غير من مصدر انت طلبته.',worst);
if(ex.length>=2)add('امتدادين في نفس الملف','زي invoice.pdf.apk — الأخير هو اللي بيتنفذ.',26);
if(/%00|%2e%2e|%2f%2f|%5c/i.test(raw))add('ترميز مخفي في اللينك','بيخفي النقطة والسلاش عشان يخدع الفلاتر.',14);
var rd=null;u.searchParams.forEach(function(v,k){if(!rd&&RED.indexOf(k.toLowerCase())>=0&&/^https?:\/\//i.test(v))rd=[k,v]});
if(rd)add('اللينك بيودّي لموقع تاني','الباراميتر '+rd[0]+' بيحوّلك لـ '+rd[1].slice(0,60),16);
if(raw.length>130)add('اللينك طويل ('+raw.length+' حرف)','اللينكات الطويلة بتخبي الجزء المهم في آخرها.',6);
if(GOOD.some(function(d){return r===d||uni.slice(-(d.length+1))==='.'+d}))sc0-=12;
sc0=Math.max(0,Math.min(100,Math.round(sc0)));
var lv=sc0>=55?'dg':sc0>=25?'wn':'ok',lb=sc0>=55?'خطر':sc0>=25?'مشبوه':'مفيهوش علامات خطر';
out.innerHTML=box(lv,lb,sc0)+'<dl class="k"><dt>النطاق</dt><dd>'+esc(r)+'</dd><dt>الاسم</dt><dd>'+esc(uni)+'</dd><dt>البروتوكول</dt><dd>'+esc(u.protocol.replace(':',''))+'</dd></dl>'+list(F)+'<div class="r"><button class="g" id="rd">فحص عمر النطاق</button></div><div id="rb"></div>';
$('#rd').onclick=function(){$('#rb').innerHTML='<p class="h">بيسأل سجل النطاقات...</p>';
fetch('https://rdap.org/domain/'+encodeURIComponent(r)).then(function(x){return x.json()}).then(function(j){
var c=null;(j.events||[]).forEach(function(e){if((e.eventAction||'')==='registration')c=e.eventDate});
if(!c){$('#rb').innerHTML='<p class="h">مفيش تاريخ تسجيل متاح.</p>';return}
var d=Math.floor((Date.now()-Date.parse(c))/86400000);
$('#rb').innerHTML='<dl class="k"><dt>تاريخ التسجيل</dt><dd>'+esc(c)+'</dd><dt>العمر</dt><dd>'+d+' يوم</dd></dl>'+(d<60?'<ul class="f"><li><b>نطاق جديد جدًا</b><span>ده أكتر حاجة بتتستخدم في حملات التصيّد.</span></li></ul>':d<365?'<ul class="f"><li><b>عمره أقل من سنة</b><span>يستاهل حذر.</span></li></ul>':'')
}).catch(function(){$('#rb').innerHTML='<p class="h">تعذّر الاتصال بسجل النطاقات.</p>'})}
}
document.addEventListener('DOMContentLoaded',function(){
$('#ub').onclick=run;
$('#u').addEventListener('keydown',function(e){if(e.key==='Enter'&&(e.ctrlKey||e.metaKey))run()});
$('#cb').onclick=function(){navigator.clipboard.writeText($('#tc').textContent).then(function(){$('#cb').textContent='اتنسخ'})};
});
})();
