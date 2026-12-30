const express = require("express");
const webpush = require("web-push");
const fs = require("fs");
const path = require("path");

const app = express();
app.use(express.json({ limit: "2mb" }));

const PORT = process.env.PORT || 10000;
const SEND_TOKEN = process.env.SEND_TOKEN || "ugphone-secret-2026";
const SUBS_FILE = path.join(__dirname, "subs.json");

let vapidPublic = process.env.VAPID_PUBLIC;
let vapidPrivate = process.env.VAPID_PRIVATE;

if(!vapidPublic || !vapidPrivate){
  const keys = webpush.generateVAPIDKeys();
  vapidPublic = keys.publicKey;
  vapidPrivate = keys.privateKey;
  console.log("⚠ Chưa có VAPID trong env — sinh tạm:");
  console.log("VAPID_PUBLIC=" + vapidPublic);
  console.log("VAPID_PRIVATE=" + vapidPrivate);
}
webpush.setVapidDetails("mailto:admin@example.com", vapidPublic, vapidPrivate);

function loadSubs(){
  try{ return JSON.parse(fs.readFileSync(SUBS_FILE, "utf8")); }
  catch(e){ return []; }
}
function saveSubs(s){ fs.writeFileSync(SUBS_FILE, JSON.stringify(s, null, 2)); }

app.get("/", (req, res) => {
  res.json({ ok: true, service: "ugphone-notice", endpoints: ["/vapid-public","/subscribe","/unsubscribe","/health","/send","/ui"] });
});

app.get("/vapid-public", (req, res) => {
  res.json({ publicKey: vapidPublic });
});

app.post("/subscribe", (req, res) => {
  const sub = req.body;
  if(!sub || !sub.endpoint || !sub.keys) return res.status(400).json({ ok: false, error: "invalid" });
  const subs = loadSubs();
  if(!subs.find(x => x.endpoint === sub.endpoint)){
    subs.push(sub);
    saveSubs(subs);
  }
  res.json({ ok: true, count: subs.length });
});

app.post("/unsubscribe", (req, res) => {
  const ep = (req.body || {}).endpoint;
  if(!ep) return res.status(400).json({ ok: false });
  const subs = loadSubs().filter(x => x.endpoint !== ep);
  saveSubs(subs);
  res.json({ ok: true, count: subs.length });
});

app.get("/health", (req, res) => {
  res.json({ ok: true, subs: loadSubs().length, time: new Date().toISOString() });
});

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
    try{
      await webpush.sendNotification(sub, payload);
      sent++; alive.push(sub);
    } catch(e){
      failed++;
      console.log("push fail:", e.statusCode || e.message);
      if(!(e.statusCode === 404 || e.statusCode === 410)) alive.push(sub);
    }
  }
  saveSubs(alive);
  res.json({ ok: true, sent, failed, total_subs: alive.length });
});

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
  res.json({
    name: "UgPhone Notice",
    short_name: "UgNotice",
    start_url: "/ui",
    display: "standalone",
    background_color: "#0b0f14",
    theme_color: "#0f1218",
    icons: [{ src: "/icon.png", sizes: "192x192", type: "image/png" }]
  });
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

const QUEUE_FILE = path.join(__dirname, "queue.json");
function loadQueue(){ try{ return JSON.parse(fs.readFileSync(QUEUE_FILE, "utf8")); }catch(e){ return []; } }
function saveQueue(q){ fs.writeFileSync(QUEUE_FILE, JSON.stringify(q, null, 2)); }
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
app.listen(PORT, () => console.log("🚀 UgPhone Notice server chạy port", PORT));
