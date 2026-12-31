const express = require("express");
const webpush = require("web-push");
const fs = require("fs");
const path = require("path");

const app = express();
app.use(express.json({ limit: "2mb" }));

const PORT = process.env.PORT || 10000;
const SEND_TOKEN = process.env.SEND_TOKEN || "ugphone-secret-2026";
const SUBS_FILE = path.join(__dirname, "subs.json");
const QUEUE_FILE = path.join(__dirname, "queue.json");

/* ==== VAPID ==== */
let vapidPublic = process.env.VAPID_PUBLIC;
let vapidPrivate = process.env.VAPID_PRIVATE;
if(!vapidPublic || !vapidPrivate){
  const keys = webpush.generateVAPIDKeys();
  vapidPublic = keys.publicKey;
  vapidPrivate = keys.privateKey;
  console.log("⚠ Chưa có VAPID trong env — sinh tạm");
}
webpush.setVapidDetails("mailto:admin@example.com", vapidPublic, vapidPrivate);

/* ==== STORAGE HELPERS ==== */
function loadSubs(){ try{ return JSON.parse(fs.readFileSync(SUBS_FILE, "utf8")); }catch(e){ return []; } }
function saveSubs(s){ fs.writeFileSync(SUBS_FILE, JSON.stringify(s, null, 2)); }
function loadQueue(){ try{ return JSON.parse(fs.readFileSync(QUEUE_FILE, "utf8")); }catch(e){ return []; } }
function saveQueue(q){ fs.writeFileSync(QUEUE_FILE, JSON.stringify(q, null, 2)); }

/* ==== ROUTES ==== */
app.get("/", (req, res) => {
  res.json({ ok: true, service: "ugphone-notice" });
});

app.get("/health", (req, res) => {
  res.json({ ok: true, subs: loadSubs().length, queued: loadQueue().length, time: new Date().toISOString() });
});

app.get("/vapid-public", (req, res) => res.json({ publicKey: vapidPublic }));

app.post("/subscribe", (req, res) => {
  const sub = req.body;
  if(!sub || !sub.endpoint || !sub.keys) return res.status(400).json({ ok: false, error: "invalid" });
  const subs = loadSubs();
  if(!subs.find(x => x.endpoint === sub.endpoint)){ subs.push(sub); saveSubs(subs); }
  res.json({ ok: true, count: subs.length });
});

app.post("/unsubscribe", (req, res) => {
  const ep = (req.body || {}).endpoint;
  if(!ep) return res.status(400).json({ ok: false });
  const subs = loadSubs().filter(x => x.endpoint !== ep);
  saveSubs(subs);
  res.json({ ok: true, count: subs.length });
});

/* ==== /send (web push) ==== */
app.post("/send", async (req, res) => {
  const token = req.headers["x-token"] || req.query.token || "";
  if(token !== SEND_TOKEN) return res.status(401).json({ ok: false, error: "unauthorized" });
  const { title = "UgPhone", body = "Có thông báo mới", url = "/" } = req.body || {};
  const payload = JSON.stringify({ title, body, url });
  const subs = loadSubs();
  if(!subs.length) return res.status(400).json({ ok: false, error: "no subscribers" });

  let sent = 0, failed = 0;
  const alive = [];
  for(const sub of subs){
    try{ await webpush.sendNotification(sub, payload); sent++; alive.push(sub); }
    catch(e){
      failed++;
      if(!(e.statusCode === 404 || e.statusCode === 410)) alive.push(sub);
    }
  }
  saveSubs(alive);
  res.json({ ok: true, sent, failed, total_subs: alive.length });
});

/* ==== /push + /pending (Termux queue) ==== */
app.post("/push", (req, res) => {
  const token = req.headers["x-token"] || req.query.token || "";
  if(token !== SEND_TOKEN) return res.status(401).json({ ok: false, error: "unauthorized" });
  const { title = "UgPhone", body = "Có thông báo mới", url = "" } = req.body || {};
  const q = loadQueue();
  q.push({ id: Date.now() + "-" + Math.random().toString(36).slice(2, 8), title, body, url, time: new Date().toISOString() });
  if(q.length > 100) q.shift();
  saveQueue(q);
  res.json({ ok: true, queued: q.length });
});

app.get("/pending", (req, res) => {
  const token = req.headers["x-token"] || req.query.token || "";
  if(token !== SEND_TOKEN) return res.status(401).json({ ok: false, error: "unauthorized" });
  const q = loadQueue();
  saveQueue([]);
  res.json({ ok: true, items: q });
});

/* ==== /ui PWA ==== */
app.get("/ui", (req, res) => {
  res.send(`<!doctype html>
<html lang="vi"><head><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<title>UgPhone Notice</title><link rel="manifest" href="/manifest.json"><meta name="theme-color" content="#0f1218">
<style>body{background:#0b0f14;color:#e9eefc;font-family:system-ui;padding:20px;text-align:center}h1{color:#ffd27a}
button{width:100%;padding:14px;margin:8px 0;border:none;border-radius:10px;font-weight:800;font-size:14px;cursor:pointer}
.b1{background:#2563eb;color:#fff}.b2{background:#182130;color:#8ceac4;border:2px solid #314358}
#log{margin-top:12px;font:11px monospace;color:#a9b7d4;text-align:left;white-space:pre-wrap;background:#0e1520;padding:8px;border-radius:8px}</style></head>
<body><h1>🔔 UgPhone Notice</h1>
<button class="b1" id="enable">Bật thông báo</button>
<button class="b2" id="test">Gửi test</button>
<div id="log"></div>
<script>
const log=m=>document.getElementById("log").textContent=m+"\\n"+document.getElementById("log").textContent;
function b64ToU8(s){const p="=".repeat((4-s.length%4)%4);const b=(s+p).replace(/-/g,"+").replace(/_/g,"/");const r=atob(b);return Uint8Array.from([...r].map(c=>c.charCodeAt(0)))}
async function init(){if(!("serviceWorker" in navigator))return;await navigator.serviceWorker.register("/sw.js");await navigator.serviceWorker.ready;log("SW ready");}
document.getElementById("enable").onclick=async()=>{try{const reg=await navigator.serviceWorker.ready;const perm=await Notification.requestPermission();if(perm!=="granted"){log("Từ chối quyền");return}const ex=await reg.pushManager.getSubscription();if(ex)await ex.unsubscribe();const r=await fetch("/vapid-public");const j=await r.json();const sub=await reg.pushManager.subscribe({userVisibleOnly:true,applicationServerKey:b64ToU8(j.publicKey)});const rs=await fetch("/subscribe",{method:"POST",headers:{"Content-Type":"application/json"},body:JSON.stringify(sub)});log("Subscribe: "+JSON.stringify(await rs.json()));}catch(e){log("Lỗi: "+e.message)}};
document.getElementById("test").onclick=async()=>{const token=prompt("Token SEND_TOKEN:","ugphone-secret-2026")||"";const r=await fetch("/send",{method:"POST",headers:{"Content-Type":"application/json","X-Token":token},body:JSON.stringify({title:"UgPhone test",body:"Hello "+new Date().toLocaleTimeString(),url:"/"})});log("Test: "+JSON.stringify(await r.json()));};
init();
</script></body></html>`);
});

app.get("/manifest.json", (req, res) => {
  res.json({ name: "UgPhone Notice", short_name: "UgNotice", start_url: "/ui", display: "standalone", background_color: "#0b0f14", theme_color: "#0f1218", icons: [{ src: "/icon.png", sizes: "192x192", type: "image/png" }] });
});

app.get("/sw.js", (req, res) => {
  res.set("Content-Type", "application/javascript");
  res.set("Service-Worker-Allowed", "/");
  res.send(`self.addEventListener("install",e=>self.skipWaiting());
self.addEventListener("activate",e=>e.waitUntil(self.clients.claim()));
self.addEventListener("push",e=>{let d={};try{d=e.data?e.data.json():{}}catch(x){d={title:"UgPhone",body:e.data?e.data.text():"Thông báo mới"}}
e.waitUntil(self.registration.showNotification(d.title||"UgPhone",{body:d.body||"Có thông báo mới",icon:"/icon.png",vibrate:[200,100,200],data:{url:d.url||"/"}}));});
self.addEventListener("notificationclick",e=>{e.notification.close();const u=(e.notification.data&&e.notification.data.url)||"/";e.waitUntil(self.clients.openWindow(u));});`);
});

app.get("/icon.png", (req, res) => {
  res.set("Content-Type", "image/png");
  res.send(Buffer.from("iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+A8AAQUBAScY42YAAAAASUVORK5CYII=", "base64"));
});

/* ================================================================
   KINGDEV WATCHER — check UGPhone mỗi 30s, chỉ báo khi trạng thái đổi
   ================================================================ */
const KINGDEV_API_KEY = process.env.KINGDEV_API_KEY || "";
const KINGDEV_INTERVAL = parseInt(process.env.KINGDEV_CHECK_INTERVAL || "30", 10);
const KINGDEV_ONLY_ID = process.env.KINGDEV_ONLY_ID || "";
const KINGDEV_STATE_FILE = path.join(__dirname, "kingdev_state.json");

function loadKdState(){
  try{ return JSON.parse(fs.readFileSync(KINGDEV_STATE_FILE, "utf8")); }
  catch(e){ return { sig: "", time: 0, lastNotifyTime: 0 }; }
}
function saveKdState(s){ fs.writeFileSync(KINGDEV_STATE_FILE, JSON.stringify(s, null, 2)); }

function kdNotify(title, body){
  const q = loadQueue();
  q.push({ id: Date.now() + "-" + Math.random().toString(36).slice(2, 8), title, body, url: "", time: new Date().toISOString() });
  if(q.length > 100) q.shift();
  saveQueue(q);
  console.log("[KD-NOTIFY]", title, "—", body);
}

async function checkKingDevOnce(){
  if(!KINGDEV_API_KEY) return;
  let resp;
  let rawText = "";
  try{
    const url = `https://kingdev.shop/api/products.php?api_key=${encodeURIComponent(KINGDEV_API_KEY)}`;
    const r = await fetch(url, {
      signal: AbortSignal.timeout(20000),
      headers: {
        "User-Agent": "Mozilla/5.0 (Windows NT 10.0; Win64; x64) AppleWebKit/537.36 (KHTML, like Gecko) Chrome/120.0.0.0 Safari/537.36",
        "Accept": "application/json, text/plain, */*",
        "Accept-Language": "vi-VN,vi;q=0.9,en;q=0.8",
        "Referer": "https://kingdev.shop/"
      }
    });
    rawText = await r.text();
    try{
      resp = JSON.parse(rawText);
    } catch(parseErr){
      console.log("[KD] non-JSON response (status", r.status, "):", rawText.slice(0, 200).replace(/\s+/g, " "));
      return;
    }
  } catch(e){
    console.log("[KD] fetch error:", e.message);
    return;
  }

  if(!resp || resp.status !== "success" || !Array.isArray(resp.categories)){
    console.log("[KD] invalid response:", JSON.stringify(resp).slice(0, 200));
    return;
  }

  let items = [];
  if(KINGDEV_ONLY_ID){
    for(const c of resp.categories){
      for(const p of (c.products || [])){
        if(String(p.id) === String(KINGDEV_ONLY_ID)){
          items.push({ id: p.id, name: p.name, price: p.price, amount: p.amount || 0, category: c.name });
        }
      }
    }
  } else {
    for(const c of resp.categories){
      const catHasUg = /ugphone/i.test(c.name || "");
      for(const p of (c.products || [])){
        if(catHasUg || /ugphone/i.test(p.name || "")){
          items.push({ id: p.id, name: p.name, price: p.price, amount: p.amount || 0, category: c.name });
        }
      }
    }
  }

  const inStock = items.filter(x => x.amount > 0);
  const state = loadKdState();
  const now = Date.now();

  let newSig, title, body;

  if(items.length === 0){
    newSig = "none";
    title = "❌ Không có UGPhone";
    body = "KingDev hiện không có sản phẩm UGPhone nào";
  } else if(inStock.length > 0){
    const sig = JSON.stringify(inStock.map(x => `${x.id}:${x.amount}:${x.price}`));
    newSig = "has:" + sig;
    const first = inStock[0];
    title = "✅ CÓ HÀNG UGPhone!";
    body = `Có ${inStock.length} SP: ${first.name} — ${first.price}đ — còn ${first.amount}`;
  } else {
    const sig = JSON.stringify(items.map(x => `${x.id}:${x.price}`));
    newSig = "empty:" + sig;
    const first = items[0];
    title = "⏳ UGPhone hết hàng";
    body = `${first.name} — ${first.price}đ (hết)`;
  }

  if(newSig === state.sig){
    console.log("[KD] unchanged:", newSig.slice(0, 60));
    return;
  }

  const COOLDOWN = 60 * 1000;
  if(now - (state.lastNotifyTime || 0) < COOLDOWN){
    console.log("[KD] cooldown — state đổi nhưng chưa báo");
    state.sig = newSig;
    state.time = now;
    saveKdState(state);
    return;
  }

  kdNotify(title, body);
  state.sig = newSig;
  state.time = now;
  state.lastNotifyTime = now;
  saveKdState(state);
}

if(KINGDEV_API_KEY){
  console.log("👁️  KingDev watcher ON — mỗi", KINGDEV_INTERVAL, "s");
  if(KINGDEV_ONLY_ID) console.log("   Chỉ check ID:", KINGDEV_ONLY_ID);
  checkKingDevOnce();
  setInterval(checkKingDevOnce, KINGDEV_INTERVAL * 1000);
} else {
  console.log("⚠️  KINGDEV_API_KEY chưa set — watcher tắt");
}

/* ==== START ==== */
app.listen(PORT, () => console.log("🚀 UgPhone Notice server chạy port", PORT));
