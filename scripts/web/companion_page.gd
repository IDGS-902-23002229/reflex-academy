extends RefCounted
## v1.5: página de la PANTALLA PARA TABLET (la sirve scripts/autoload/companion.gd).
## Está aquí como texto para que vaya dentro del ejecutable sin configurar nada en la exportación.
## Estilo iPadOS en modo oscuro con los colores del juego; se adapta a tablet horizontal/vertical,
## celular y la Alexa con pantalla. Pide /state ~3 veces por segundo.

const HTML := r"""<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1,viewport-fit=cover">
<meta name="apple-mobile-web-app-capable" content="yes">
<meta name="mobile-web-app-capable" content="yes">
<meta name="apple-mobile-web-app-status-bar-style" content="black-translucent">
<meta name="apple-mobile-web-app-title" content="Reflex">
<meta name="theme-color" content="#0b1022">
<link rel="apple-touch-icon" href="/icon.png">
<link rel="manifest" href="/manifest.json">
<link rel="icon" href="/icon.png">
<title>Reflex Academy · En vivo</title>
<style>
:root{
  --bg:#0b1022; --bg2:#111733; --glass:rgba(255,255,255,.065); --glass2:rgba(255,255,255,.1);
  --line:rgba(255,255,255,.09); --text:#f3f5ff; --sub:#a3abd0; --dim:#6f789f;
  --energy:#5fe8ff; --rank:#ff6b14; --ok:#30d158; --bad:#ff453a; --gold:#ffd60a; --violet:#bf5af2;
  --r-xl:28px; --r-l:22px; --r-m:16px; --pad:clamp(14px,2vw,26px);
  --safe-t:env(safe-area-inset-top,0px); --safe-b:env(safe-area-inset-bottom,0px);
  --action:0;
}
*{box-sizing:border-box;min-width:0;-webkit-tap-highlight-color:transparent}
html,body{margin:0;height:100%}
body{background:var(--bg);color:var(--text);font:400 16px/1.4 -apple-system,BlinkMacSystemFont,"SF Pro Text","Segoe UI",Roboto,"Helvetica Neue",Arial,sans-serif;
  -webkit-font-smoothing:antialiased;overflow-x:hidden;font-feature-settings:"tnum" 1;}
.num{font-variant-numeric:tabular-nums}
/* cielo: un brillo que crece con la acción del juego */
#sky{position:fixed;inset:0;z-index:0;pointer-events:none;
  background:
   radial-gradient(60% 50% at 78% -5%, color-mix(in srgb,var(--energy) calc(14% + 22% * var(--action)),transparent), transparent 70%),
   radial-gradient(50% 45% at 0% 100%, color-mix(in srgb,var(--rank) 14%,transparent), transparent 70%),
   linear-gradient(180deg,#0d1330 0%,var(--bg) 60%);
  transition:background 1.2s}
#stars{position:fixed;inset:0;z-index:0;opacity:.55;pointer-events:none}
.app{position:relative;z-index:1;max-width:1400px;margin:0 auto;padding:calc(var(--pad) + var(--safe-t)) var(--pad) calc(var(--pad) + var(--safe-b))}
header{display:flex;align-items:flex-end;justify-content:space-between;gap:16px;margin-bottom:clamp(14px,2vw,22px)}
.eyebrow{color:var(--sub);font-size:15px;font-weight:500}
h1{margin:2px 0 0;font:700 clamp(28px,3.4vw,40px)/1.05 -apple-system,BlinkMacSystemFont,"SF Pro Display","Segoe UI",Roboto,sans-serif;letter-spacing:-.02em}
.pill{display:inline-flex;align-items:center;gap:8px;padding:8px 14px;border-radius:999px;background:var(--glass);
  border:1px solid var(--line);font-size:14px;font-weight:600;white-space:nowrap;backdrop-filter:blur(20px);-webkit-backdrop-filter:blur(20px)}
.tools{display:flex;gap:10px;align-items:center;flex-wrap:wrap;justify-content:flex-end}
.btn{color:var(--text);font:600 14px -apple-system,system-ui,sans-serif;cursor:pointer;min-height:40px}
.btn:active{transform:scale(.97)}
.btn:focus-visible{outline:3px solid var(--energy);outline-offset:2px}
:fullscreen .btn#fs, .standalone .btn#fs{opacity:.55}
.dot{width:9px;height:9px;border-radius:50%;background:var(--ok);box-shadow:0 0 0 0 rgba(48,209,88,.6);animation:beat 2s infinite}
.pill.off .dot{background:var(--bad);animation:none}
@keyframes beat{0%{box-shadow:0 0 0 0 rgba(48,209,88,.55)}70%{box-shadow:0 0 0 9px rgba(48,209,88,0)}100%{box-shadow:0 0 0 0 rgba(48,209,88,0)}}
.grid{display:grid;gap:clamp(12px,1.5vw,18px);grid-template-columns:minmax(0,1fr) minmax(0,1.55fr) minmax(0,1fr);grid-template-areas:"agent live feed" "rank rank rank" "rec rec session"}
.card{background:var(--glass);border:1px solid var(--line);border-radius:var(--r-xl);padding:clamp(16px,1.8vw,22px);
  backdrop-filter:blur(30px) saturate(140%);-webkit-backdrop-filter:blur(30px) saturate(140%);position:relative;overflow:hidden}
.card h2{margin:0 0 12px;font-size:13px;font-weight:600;color:var(--sub);letter-spacing:.01em}
.agent{grid-area:agent;display:flex;flex-direction:column;gap:16px}
.live{grid-area:live;display:flex;flex-direction:column}
.feed{grid-area:feed;display:flex;flex-direction:column;min-height:0}
.rec{grid-area:rec}
.rank{grid-area:rank}
.rankhead{display:flex;justify-content:space-between;align-items:baseline;gap:10px;margin-bottom:12px}
.rankhead h2{margin:0}
.rankhead span{font-size:12.5px;color:var(--sub)}
.rklist{list-style:none;margin:0;padding:0;display:grid;grid-template-columns:repeat(2,minmax(0,1fr));grid-template-rows:repeat(5,auto);grid-auto-flow:column;gap:8px 14px}
.rk{display:grid;grid-template-columns:34px minmax(0,1fr) auto;align-items:center;gap:10px;padding:9px 12px;border-radius:var(--r-m);background:var(--glass);border:1px solid var(--line)}
.rk .p{font:700 20px/1 -apple-system,"SF Pro Display",system-ui,sans-serif;color:var(--sub);text-align:center}
.rk .n{font-weight:600;font-size:15.5px;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.rk .m{font-size:12px;color:var(--sub);white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.rk .sc{font:700 18px/1 -apple-system,"SF Pro Display",system-ui,sans-serif;font-variant-numeric:tabular-nums}
.rk.p1{background:linear-gradient(90deg,rgba(255,214,10,.2),rgba(255,214,10,.04));border-color:rgba(255,214,10,.45)}.rk.p1 .p,.rk.p1 .sc{color:var(--gold)}
.rk.p2{background:linear-gradient(90deg,rgba(220,226,240,.15),rgba(220,226,240,.03))}.rk.p2 .p{color:#dfe5f2}
.rk.p3{background:linear-gradient(90deg,rgba(232,149,90,.18),rgba(232,149,90,.03))}.rk.p3 .p{color:#f0a36c}
.rk.hot{box-shadow:0 0 0 2px var(--energy)}
.session{grid-area:session}
/* agente */
.who{display:flex;align-items:center;gap:16px}
.lvl{position:relative;width:96px;height:96px;flex:none}
.lvl svg{width:100%;height:100%;transform:rotate(-90deg)}
.lvl b{position:absolute;inset:0;display:grid;place-items:center;font:700 32px/1 -apple-system,"SF Pro Display",system-ui,sans-serif}
.lvl small{position:absolute;bottom:17px;left:0;right:0;text-align:center;font-size:10px;font-weight:600;color:var(--sub)}
.rankname{font:700 26px/1.1 -apple-system,"SF Pro Display",system-ui,sans-serif;color:var(--rank);letter-spacing:-.01em}
.xp{color:var(--sub);font-size:14px;margin-top:4px}
.credits{display:flex;align-items:baseline;gap:8px;font-size:15px;color:var(--sub)}
.credits b{font-size:24px;color:var(--gold);font-weight:700}
.weapon{background:var(--glass);border-radius:var(--r-l);padding:14px 16px;border:1px solid var(--line)}
.weapon .row{display:flex;justify-content:space-between;align-items:baseline;gap:10px}
.weapon .name{font-weight:600;font-size:17px}
.weapon .lv{color:var(--sub);font-size:13px;white-space:nowrap}
.ammo{display:flex;align-items:center;gap:10px;margin-top:10px}
.bar{flex:1;height:8px;border-radius:99px;background:rgba(255,255,255,.08);overflow:hidden}
.bar i{display:block;height:100%;width:0;border-radius:99px;background:var(--energy);transition:width .25s ease,background .3s}
.ammo span{font-size:14px;color:var(--sub);min-width:64px;text-align:right}
.meta{display:flex;flex-wrap:wrap;gap:8px}
.chip{font-size:12.5px;font-weight:600;padding:6px 10px;border-radius:999px;background:var(--glass2);color:var(--sub)}
/* en vivo */
.livehead{display:flex;justify-content:space-between;align-items:center;gap:10px;margin-bottom:4px}
.livehead h2{margin:0}
.state{font-size:13px;font-weight:700;padding:6px 11px;border-radius:999px;background:var(--glass2);color:var(--sub);white-space:nowrap}
.state.run{background:color-mix(in srgb,var(--ok) 22%,transparent);color:#7ff0a2}
.state.warn{background:color-mix(in srgb,var(--gold) 20%,transparent);color:var(--gold)}
.state.bad{background:color-mix(in srgb,var(--bad) 22%,transparent);color:#ff8a82}
.livebody{flex:1;display:grid;grid-template-columns:minmax(0,.82fr) minmax(0,1.18fr);gap:clamp(14px,2vw,28px);align-items:center;padding:6px 0}
.ring{position:relative;width:100%;max-width:270px;justify-self:center;aspect-ratio:1}
.ring svg{width:100%;height:100%;transform:rotate(-90deg);overflow:visible}
.ring circle{fill:none;stroke-linecap:round}
.ring .track{stroke:rgba(255,255,255,.08)}
.ring .a{stroke:var(--energy);transition:stroke-dashoffset .5s cubic-bezier(.3,.7,.2,1),stroke .4s;filter:drop-shadow(0 0 10px color-mix(in srgb,var(--energy) 55%,transparent))}
.ring .b{stroke:var(--rank);transition:stroke-dashoffset .6s cubic-bezier(.3,.7,.2,1)}
.ring .center{position:absolute;inset:0;display:grid;place-content:center;text-align:center}
.big{font:700 clamp(40px,4.6vw,70px)/1 -apple-system,"SF Pro Display",system-ui,sans-serif;letter-spacing:-.03em}
.ring .lab{font-size:14px;color:var(--sub);font-weight:500;margin-top:6px}
.stats{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px}
.stat{background:var(--glass);border:1px solid var(--line);border-radius:var(--r-m);padding:12px 14px}
.stat .k{font-size:12.5px;color:var(--sub);font-weight:500}
.stat .v{font:700 clamp(20px,2vw,28px)/1.15 -apple-system,"SF Pro Display",system-ui,sans-serif;margin-top:2px}
.stat.wide{grid-column:1/-1}
.goal{font:500 14px/1.35 -apple-system,system-ui,sans-serif;color:var(--text);text-transform:lowercase}
.goal::first-letter{text-transform:uppercase}
.starlab{font:500 12px/1.2 -apple-system,system-ui,sans-serif;color:var(--sub);margin:8px 0 8px}
.stars{display:flex;gap:6px;align-items:center;margin-top:8px}
.stars .track2{position:relative;flex:1;height:8px;border-radius:99px;background:rgba(255,255,255,.08)}
.stars .fill{position:absolute;left:0;top:0;bottom:0;border-radius:99px;background:linear-gradient(90deg,var(--energy),var(--gold));width:0;transition:width .4s}
.stars .tick{position:absolute;top:-6px;width:2px;height:20px;background:rgba(255,255,255,.35);border-radius:2px}
.stars .tl{position:absolute;top:16px;font-size:11px;color:var(--sub);transform:translateX(-50%);white-space:nowrap}
.lives{display:flex;gap:6px}
.lives i{width:22px;height:9px;border-radius:5px;background:var(--energy);transition:background .3s,opacity .3s}
.lives i.off{background:rgba(255,255,255,.12)}
.combo{display:inline-flex;align-items:center;gap:6px;font-weight:700;color:var(--gold)}
.boss{margin-top:4px}
.boss .bar i{background:linear-gradient(90deg,var(--bad),#ff9f0a)}
.idlemsg{font:600 clamp(17px,1.6vw,20px)/1.35 -apple-system,system-ui,sans-serif;color:var(--text)}
.idlesub{font:500 13px/1.3 -apple-system,system-ui,sans-serif;color:var(--sub);margin-bottom:6px}
.idlehint{font:400 13px/1.35 -apple-system,system-ui,sans-serif;color:var(--sub);margin-top:10px}
/* actividad */
.aria{display:flex;gap:10px;align-items:flex-start;margin-bottom:12px}
.aria .av{flex:none;width:34px;height:34px;border-radius:50%;background:radial-gradient(circle at 35% 30%,#bff7ff,var(--energy) 45%,#1b5f7a);box-shadow:0 0 18px color-mix(in srgb,var(--energy) 50%,transparent)}
.bubble{background:#2c2f45;border-radius:20px 20px 20px 6px;padding:10px 14px;font-size:14.5px;line-height:1.35;max-width:100%}
.bubble small{display:block;font-size:11.5px;color:var(--sub);font-weight:600;margin-bottom:2px}
.list{display:flex;flex-direction:column;gap:8px;overflow:hidden;flex:1;
  -webkit-mask-image:linear-gradient(#000 80%,transparent);mask-image:linear-gradient(#000 80%,transparent)}
.ev{display:flex;gap:12px;align-items:center;padding:10px 12px;border-radius:var(--r-m);background:var(--glass);border:1px solid var(--line)}
.ev.new{animation:drop .45s cubic-bezier(.2,.9,.25,1.2)}
@keyframes drop{from{opacity:0;transform:translateY(-14px) scale(.97)}}
.ev .ic{flex:none;width:34px;height:34px;border-radius:10px;display:grid;place-items:center;background:var(--glass2)}
.ev .ic svg{width:19px;height:19px}
.ev .tt{font-weight:600;font-size:14.5px;line-height:1.25}
.ev .dd{font-size:12.5px;color:var(--sub);margin-top:1px}
.ev .tm{margin-left:auto;font-size:11.5px;color:var(--dim);white-space:nowrap;align-self:flex-start}
.empty{color:var(--dim);font-size:14px;padding:6px 2px}
/* récords */
.recrow{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:12px}
.rc{background:var(--glass);border:1px solid var(--line);border-radius:var(--r-l);padding:14px 16px}
.rc .n{font-size:13px;color:var(--sub);font-weight:600}
.rc .s{font:700 24px/1.2 -apple-system,"SF Pro Display",system-ui,sans-serif;margin-top:4px}
.rc .st{color:var(--gold);letter-spacing:2px;font-size:15px;margin-top:2px}
.rc .st .no{color:rgba(255,255,255,.18)}
.rc .a{font-size:12.5px;color:var(--sub)}
.rc.cur{border-color:color-mix(in srgb,var(--energy) 60%,transparent);box-shadow:inset 0 0 0 1px color-mix(in srgb,var(--energy) 30%,transparent)}
.sessgrid{display:grid;grid-template-columns:repeat(2,minmax(0,1fr));gap:12px}
/* sin conexión */
#offline{position:fixed;inset:0;z-index:5;display:none;place-items:center;padding:24px;background:rgba(8,11,25,.72);backdrop-filter:blur(14px);-webkit-backdrop-filter:blur(14px)}
#offline.show{display:grid}
.sheet{max-width:440px;text-align:center;background:#161b34;border:1px solid var(--line);border-radius:var(--r-xl);padding:28px 26px}
.spin{width:44px;height:44px;margin:0 auto 14px;border-radius:50%;border:4px solid rgba(255,255,255,.12);border-top-color:var(--energy);animation:sp 1s linear infinite}
@keyframes sp{to{transform:rotate(360deg)}}
.sheet h3{margin:0 0 8px;font-size:21px}
.sheet p{margin:0;color:var(--sub);font-size:15px;line-height:1.45}
.flash{animation:fl .7s}
@keyframes fl{0%{color:var(--gold)}100%{}}
.paused{position:absolute;inset:0;display:none;place-items:center;background:rgba(11,16,34,.72);border-radius:inherit;backdrop-filter:blur(10px);-webkit-backdrop-filter:blur(10px)}
.paused span{display:inline-flex;align-items:center;gap:10px;padding:12px 20px;border-radius:999px;background:var(--glass2);border:1px solid var(--line);font-weight:600;font-size:17px;color:var(--text)}
.paused span::before{content:"";width:12px;height:14px;border-left:4px solid currentColor;border-right:4px solid currentColor;box-sizing:border-box}
.live.is-paused .paused{display:grid}
@media (max-width:1050px){
  .grid{grid-template-columns:minmax(0,1fr) minmax(0,1fr);grid-template-areas:"live live" "agent feed" "rank rank" "rec rec" "session session"}
  .recrow{grid-template-columns:repeat(2,minmax(0,1fr))}
  .sessgrid{grid-template-columns:repeat(4,minmax(0,1fr))}
}
@media (max-width:640px){
  .grid{grid-template-columns:minmax(0,1fr);grid-template-areas:"live" "agent" "feed" "rank" "rec" "session"}
  .rklist{grid-template-columns:minmax(0,1fr)!important;grid-auto-flow:row!important}
  .livebody{grid-template-columns:1fr;justify-items:center}
  .stats{width:100%}
  .sessgrid{grid-template-columns:repeat(2,minmax(0,1fr))}
  header{align-items:flex-start;flex-direction:column}
}
@media (prefers-reduced-motion:reduce){*{animation:none!important;transition:none!important}}
</style>
</head>
<body>
<div id="sky"></div><canvas id="stars"></canvas>
<div class="app">
  <header>
    <div>
      <div class="eyebrow" id="scene">Conectando…</div>
      <h1>Reflex Academy</h1>
    </div>
    <div class="tools">
      <button class="pill btn" id="fs" type="button" aria-label="Pantalla completa">
        <svg viewBox="0 0 24 24" width="18" height="18"><path id="fsicon" d="M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5" stroke="currentColor" stroke-width="2.2" fill="none" stroke-linecap="round" stroke-linejoin="round"/></svg>
        <span id="fstxt">Pantalla completa</span>
      </button>
      <div class="pill" id="live"><span class="dot"></span><span id="livetxt">En vivo</span></div>
    </div>
  </header>

  <main class="grid">
    <section class="card agent" aria-label="Agente">
      <h2>Agente</h2>
      <div class="who">
        <div class="lvl">
          <svg viewBox="0 0 100 100"><circle cx="50" cy="50" r="44" stroke="rgba(255,255,255,.08)" stroke-width="9" fill="none"/>
            <circle id="xpring" cx="50" cy="50" r="44" stroke="var(--rank)" stroke-width="9" fill="none" stroke-linecap="round" stroke-dasharray="276.5" stroke-dashoffset="276.5" style="transition:stroke-dashoffset .8s cubic-bezier(.3,.7,.2,1)"/></svg>
          <b class="num" id="level">1</b><small>NIVEL</small>
        </div>
        <div>
          <div class="rankname" id="rank">Recluta</div>
          <div class="xp num" id="xp">0 / 0 XP</div>
        </div>
      </div>
      <div class="credits"><b class="num" id="credits">0</b> créditos</div>
      <div class="weapon" id="weaponbox">
        <div class="row"><span class="name" id="wname">—</span><span class="lv" id="wlv"></span></div>
        <div class="ammo"><div class="bar"><i id="ammobar"></i></div><span class="num" id="ammo">—</span></div>
      </div>
      <div class="meta" id="meta"></div>
    </section>

    <section class="card live" id="livecard" aria-label="En vivo">
      <div class="livehead"><h2 id="livetitle">En vivo</h2><span class="state" id="state">—</span></div>
      <div class="livebody">
        <div class="ring">
          <svg viewBox="0 0 120 120">
            <circle class="track" cx="60" cy="60" r="52" stroke-width="10"/>
            <circle class="a" id="ringA" cx="60" cy="60" r="52" stroke-width="10" stroke-dasharray="326.7" stroke-dashoffset="326.7"/>
            <circle class="track" cx="60" cy="60" r="38" stroke-width="7"/>
            <circle class="b" id="ringB" cx="60" cy="60" r="38" stroke-width="7" stroke-dasharray="238.8" stroke-dashoffset="238.8"/>
          </svg>
          <div class="center"><div class="big num" id="bignum">—</div><div class="lab" id="biglab"></div></div>
        </div>
        <div class="stats" id="stats"></div>
      </div>
      <div class="paused"><span>Juego en pausa</span></div>
    </section>

    <section class="card feed" aria-label="Actividad">
      <h2>Actividad</h2>
      <div class="aria" id="aria" style="display:none"><div class="av"></div><div class="bubble"><small>ARIA</small><span id="ariatxt"></span></div></div>
      <div class="list" id="events"><div class="empty">Aquí aparecen las pruebas, oleadas y rangos en cuanto pasen.</div></div>
    </section>

    <section class="card rank" aria-label="Ranking de Omega">
      <div class="rankhead"><h2>Ranking · Simulación Omega</h2><span id="rkinfo"></span></div>
      <ol class="rklist" id="rklist"></ol>
      <div class="empty" id="rkempty">Aún no hay puntajes. Al terminar Omega, cada jugador escribe su nombre y aparece aquí.</div>
    </section>

    <section class="card rec" aria-label="Récords">
      <h2>Récords</h2>
      <div class="recrow" id="records"></div>
    </section>

    <section class="card session" aria-label="Esta sesión">
      <h2>Esta sesión</h2>
      <div class="sessgrid">
        <div class="stat"><div class="k">Disparos</div><div class="v num" id="s_shots">0</div></div>
        <div class="stat"><div class="k">Precisión</div><div class="v num" id="s_acc">—</div></div>
        <div class="stat"><div class="k">Eliminaciones</div><div class="v num" id="s_kills">0</div></div>
        <div class="stat"><div class="k">Tiempo jugando</div><div class="v num" id="s_time">0:00</div></div>
      </div>
    </section>
  </main>
</div>

<div id="offline"><div class="sheet"><div class="spin"></div><h3>Buscando el juego</h3>
<p>Abre Reflex Academy en la computadora. La tablet y la compu deben estar en la misma red (el mismo Wi‑Fi o el hotspot del celular). La dirección está en el menú de pausa.</p></div></div>

<script>
(()=>{
const $=id=>document.getElementById(id);
const fmt=n=>Math.round(n).toLocaleString('es-MX');
const pct=x=>Math.round(x*100)+'%';
const mmss=s=>{s=Math.max(0,Math.ceil(s));return Math.floor(s/60)+':'+String(s%60).padStart(2,'0')};
const ICONS={
 rank:'<path d="M12 2l2.9 6.1 6.6.8-4.9 4.6 1.3 6.5L12 16.9 6.1 20l1.3-6.5L2.5 8.9l6.6-.8z" fill="currentColor"/>',
 level:'<path d="M12 4l7 8h-4v8H9v-8H5z" fill="currentColor"/>',
 start:'<path d="M8 5v14l11-7z" fill="currentColor"/>',
 pass:'<path d="M5 12.5l4.2 4.2L19 7" stroke="currentColor" stroke-width="2.6" fill="none" stroke-linecap="round" stroke-linejoin="round"/>',
 fail:'<path d="M7 7l10 10M17 7L7 17" stroke="currentColor" stroke-width="2.6" stroke-linecap="round"/>',
 wave:'<path d="M3 14c3 0 3-4 6-4s3 4 6 4 3-4 6-4" stroke="currentColor" stroke-width="2.4" fill="none" stroke-linecap="round"/>',
 wave_clear:'<path d="M5 12.5l4.2 4.2L19 7" stroke="currentColor" stroke-width="2.6" fill="none" stroke-linecap="round" stroke-linejoin="round"/>',
 boss:'<path d="M12 3a8 8 0 00-8 8v3l2 2v3h3v-2h2v2h2v-2h2v2h3v-3l2-2v-3a8 8 0 00-8-8zm-3 9a1.6 1.6 0 110-3.2A1.6 1.6 0 019 12zm6 0a1.6 1.6 0 110-3.2 1.6 1.6 0 010 3.2z" fill="currentColor"/>',
 boss_down:'<path d="M12 2l2.9 6.1 6.6.8-4.9 4.6 1.3 6.5L12 16.9 6.1 20l1.3-6.5L2.5 8.9l6.6-.8z" fill="currentColor"/>',
 victory:'<path d="M7 4h10v3a5 5 0 01-10 0zM5 5H3v1a4 4 0 004 4M19 5h2v1a4 4 0 01-4 4M10 13h4v4h3v3H7v-3h3z" fill="currentColor"/>',
 end:'<path d="M6 4h12v16H6z" stroke="currentColor" stroke-width="2.2" fill="none"/><path d="M9 9h6M9 13h6" stroke="currentColor" stroke-width="2.2" stroke-linecap="round"/>'
};
const TINT={rank:'var(--rank)',level:'var(--energy)',start:'var(--energy)',pass:'var(--ok)',fail:'var(--bad)',wave:'var(--violet)',
 wave_clear:'var(--ok)',boss:'var(--bad)',boss_down:'var(--gold)',victory:'var(--gold)',end:'var(--sub)'};

/* números que cuentan hacia su valor (solo para los grandes) */
const tw=new Map();
function roll(el,to,f=fmt){
  const st=tw.get(el)||{v:to,to:to};st.to=to;tw.set(el,st);
  if(!st.raf){const step=()=>{const d=st.to-st.v;st.v+=Math.abs(d)<.5?d:d*.22;el.textContent=f(st.v);
    if(st.v!==st.to)st.raf=requestAnimationFrame(step);else st.raf=0};st.raf=requestAnimationFrame(step)}
}
function setRing(el,frac,len){el.style.strokeDashoffset=String(len*(1-Math.max(0,Math.min(1,frac))))}
function stat(k,v,cls){return {k,v,cls}}
function renderStats(list){
  const box=$('stats');
  while(box.children.length>list.length)box.lastChild.remove();
  list.forEach((s,i)=>{
    let el=box.children[i];
    if(!el){el=document.createElement('div');el.innerHTML='<div class="k"></div><div class="v num"></div>';box.appendChild(el)}
    el.className='stat'+(s.cls?' '+s.cls:'');
    el.firstChild.textContent=s.k;
    const v=el.lastChild;
    if(s.node){v.replaceChildren(s.node)}else if(v.textContent!==String(s.v)){v.textContent=s.v}
  });
}
function livesNode(n,max){const d=document.createElement('div');d.className='lives';
  for(let i=0;i<max;i++){const b=document.createElement('i');if(i>=n)b.className='off';d.appendChild(b)}return d}
function starsNode(score,s2,s3){
  const max=Math.max(s3*1.15,1);const w=document.createElement('div');w.className='stars';
  const t=document.createElement('div');t.className='track2';
  const f=document.createElement('div');f.className='fill';f.style.width=Math.min(100,score/max*100)+'%';t.appendChild(f);
  [s2,s3].forEach(v=>{const k=document.createElement('div');k.className='tick';k.style.left=(v/max*100)+'%';t.appendChild(k)});
  w.appendChild(t);
  const box=document.createElement('div');box.appendChild(w);
  const lab=document.createElement('div');lab.className='starlab';lab.textContent='★★ '+fmt(s2)+'   ·   ★★★ '+fmt(s3);box.appendChild(lab);
  return box}
function bar(frac){const d=document.createElement('div');d.className='bar';const i=document.createElement('i');i.style.width=(Math.max(0,Math.min(1,frac))*100)+'%';d.appendChild(i);return d}

let lastState=null, seenEvents=new Set(), firstFeed=true, failCount=0;

function render(s){
  lastState=s;
  const p=s.player||{};
  const root=document.documentElement.style;
  root.setProperty('--energy',p.energy||'#5fe8ff');
  root.setProperty('--rank',p.rank_color||'#ff6b14');
  root.setProperty('--action',String(s.action||0));
  $('scene').textContent=s.scene_title||'En el juego';
  // agente
  $('level').textContent=p.level??1;
  $('rank').textContent=p.rank||'';
  $('xp').textContent=(p.level>=p.max_level)?'Nivel máximo':fmt(p.xp||0)+' / '+fmt(p.xp_next||0)+' XP';
  setRing($('xpring'),(p.level>=p.max_level)?1:(p.xp||0)/Math.max(1,p.xp_next||1),276.5);
  if(p.infinite_credits)$('credits').textContent='∞';else roll($('credits'),p.credits||0);
  const w=p.weapon;
  $('weaponbox').style.display=w?'':'none';
  if(w){
    $('wname').textContent=w.name;$('wlv').textContent='Nivel '+w.level;
    const inf=w.melee||w.infinite;
    $('ammo').textContent=w.reloading?'Recargando':(inf?'∞':w.ammo+' / '+w.mag);
    const fr=inf?1:w.ammo/Math.max(1,w.mag);
    $('ammobar').style.width=(fr*100)+'%';
    $('ammobar').style.background=fr<=.25&&!inf?'var(--bad)':'';
  }
  const meta=[];
  if(p.difficulty)meta.push('Dificultad '+p.difficulty.toLowerCase());
  if(p.weapons_total)meta.push(p.weapons_owned+' de '+p.weapons_total+' armas');
  if(p.first_person!==undefined)meta.push(p.first_person?'1ª persona':'3ª persona');
  const mb=$('meta');mb.replaceChildren(...meta.map(t=>{const c=document.createElement('span');c.className='chip';c.textContent=t;return c}));
  // en vivo
  $('livecard').classList.toggle('is-paused',!!s.paused);
  const stEl=$('state');stEl.className='state';
  if(s.scene==='room'&&s.room)renderRoom(s.room,stEl);
  else if(s.scene==='omega'&&s.omega)renderOmega(s.omega,stEl);
  else renderIdle(s,p,stEl);
  // actividad
  const a=s.aria||{};
  if(a.text){$('aria').style.display='';$('ariatxt').textContent=a.text}
  renderEvents(s.events||[]);
  // récords y sesión
  renderRecords(s.records||[],s.scene==='room'&&s.room?s.room.id:(s.scene==='omega'?'omega':''));
  renderRanking(s.ranking||{});
  const se=s.session||{};
  roll($('s_shots'),se.shots||0);
  $('s_acc').textContent=se.shots?pct(se.accuracy):'—';
  roll($('s_kills'),se.kills||0);
  const secs=se.seconds||0;$('s_time').textContent=secs>=3600?Math.floor(secs/3600)+' h '+String(Math.floor(secs/60)%60).padStart(2,'0'):mmss(secs);
}

function renderRoom(r,stEl){
  $('livetitle').textContent={precision:'Prueba de precisión',tracking:'Prueba de tracking',reflejos:'Prueba de reflejos'}[r.mode]||'Prueba';
  const label={ready:'Lista',countdown:'Cuenta regresiva',running:'En curso',results:'Terminada'}[r.state]||'';
  stEl.textContent=label;
  if(r.state==='running')stEl.classList.add(r.time_left<=10?'warn':'run');
  if(r.state==='running'||r.state==='countdown'){
    $('bignum').textContent=mmss(r.time_left);$('biglab').textContent='restantes';
  }else if(r.state==='results'){
    roll($('bignum'),r.score);$('biglab').textContent='puntos';
  }else{$('bignum').textContent=mmss(r.duration);$('biglab').textContent='de prueba'}
  setRing($('ringA'),r.state==='ready'?1:r.time_left/Math.max(1,r.duration),326.7);
  setRing($('ringB'),r.score/Math.max(1,r.star3),238.8);
  const st=[
    stat('Puntos',fmt(r.score)),
    stat('Precisión',r.shots?pct(r.accuracy):'—'),
    stat(r.streak?'Combo · '+r.streak+' seguidos':'Combo','x'+r.multiplier),
    stat('Récord',r.best?fmt(r.best):'—'),
  ];
  const sn=starsNode(r.score,r.star2,r.star3);
  const g=document.createElement('div');g.className='goal';g.textContent=r.goal||'';
  const wrap=document.createElement('div');wrap.appendChild(sn);wrap.appendChild(g);
  st.push({k:'Meta',node:wrap,cls:'wide'});
  if(r.max_lives>0&&r.state==='running')st.push({k:'Escudo',node:livesNode(r.lives,r.max_lives),cls:'wide'});
  renderStats(st);
}

function renderOmega(o,stEl){
  $('livetitle').textContent='Simulación Omega';
  const label={ready:'Lista',pick:'Eligiendo cartas',countdown:'Cuenta regresiva',running:o.boss?'¡Jefe!':'Oleada en curso',break:'Descanso',results:'Terminada'}[o.state]||'';
  stEl.textContent=label;
  if(o.state==='running')stEl.classList.add(o.boss?'bad':'run');
  $('bignum').textContent=o.state==='results'?fmt(o.score):o.sector+'·'+(o.boss?'J':o.wave);
  $('biglab').textContent=o.state==='results'?'puntos':(o.boss?'sector · jefe':'sector · oleada');
  const total=o.sectors*(o.waves_per_sector+1);
  const done=(o.sector-1)*(o.waves_per_sector+1)+(o.boss?o.waves_per_sector:o.wave-1);
  setRing($('ringA'),done/Math.max(1,total),326.7);
  setRing($('ringB'),o.max_lives?o.lives/o.max_lives:0,238.8);
  const st=[
    stat('Puntos',fmt(o.score)),
    stat('Eliminados',fmt(o.kills)),
    stat('Enemigos en pie',String(o.alive+o.queued)),
    stat('Mejor oleada',o.best_wave?String(o.best_wave):'—'),
    {k:'Vidas',node:livesNode(o.lives,o.max_lives),cls:'wide'},
  ];
  if(o.boss){const b=document.createElement('div');b.className='boss';b.appendChild(bar(o.boss_hp));st.push({k:'Jefe · vida',node:b,cls:'wide'})}
  if(o.heat)st.push(stat('Calor',String(o.heat)));
  renderStats(st);
}

function renderIdle(s,p,stEl){
  const menu=s.scene==='menu';
  $('livetitle').textContent=menu?'En el menú':'Explorando el patio';
  stEl.textContent=menu?'Esperando':'Libre';
  $('bignum').textContent=String(p.level||1);$('biglab').textContent=p.rank||'';
  setRing($('ringA'),(p.level>=p.max_level)?1:(p.xp||0)/Math.max(1,p.xp_next||1),326.7);
  const passed=(s.records||[]).filter(r=>r.passed).length;
  setRing($('ringB'),passed/3,238.8);
  const box=document.createElement('div');
  const sub=document.createElement('div');sub.className='idlesub';sub.textContent='Siguiente objetivo';
  const m=document.createElement('div');m.className='idlemsg';m.textContent=s.objective||'Listo para entrenar.';
  box.appendChild(sub);box.appendChild(m);
  if(menu){const h=document.createElement('div');h.className='idlehint';h.textContent='En la compu elige Continuar o Nueva partida.';box.appendChild(h)}
  renderStats([{k:'',node:box,cls:'wide'},stat('Pruebas superadas',passed+'/3'),stat('Créditos',p.infinite_credits?'∞':fmt(p.credits||0))]);
}

function ago(t){const d=Math.max(0,Date.now()/1000-t);if(d<10)return 'ahora';if(d<60)return Math.floor(d)+' s';if(d<3600)return Math.floor(d/60)+' min';return Math.floor(d/3600)+' h'}
function makeEvent(ev,animate){
  const el=document.createElement('div');el.className='ev'+(animate?' new':'');el.dataset.id=ev.id;
  if(animate)el.addEventListener('animationend',()=>el.classList.remove('new'),{once:true});
  const ic=document.createElement('div');ic.className='ic';ic.style.color=TINT[ev.kind]||'var(--sub)';
  ic.innerHTML='<svg viewBox="0 0 24 24">'+(ICONS[ev.kind]||ICONS.level)+'</svg>';
  const tx=document.createElement('div');
  const tt=document.createElement('div');tt.className='tt';tt.textContent=ev.title;
  const dd=document.createElement('div');dd.className='dd';dd.textContent=ev.detail||'';
  tx.appendChild(tt);tx.appendChild(dd);
  const tm=document.createElement('div');tm.className='tm';
  el.appendChild(ic);el.appendChild(tx);el.appendChild(tm);
  return el;
}
/* Antes se volvía a armar la lista en cada actualización y la animación de entrada se repetía
   (parpadeo). Ahora solo se agregan arriba los eventos nuevos, se quitan los viejos y lo demás
   se queda quieto; solo se actualiza el "hace X min". */
function renderEvents(list){
  const box=$('events');
  list=list.slice(0,10);
  if(!list.length){
    if(!box.querySelector('.empty')){box.replaceChildren();const e=document.createElement('div');e.className='empty';e.textContent='Aquí aparecen las pruebas, oleadas y rangos en cuanto pasen.';box.appendChild(e)}
    return;
  }
  const empty=box.querySelector('.empty');if(empty)empty.remove();
  const want=new Set(list.map(ev=>String(ev.id)));
  for(const el of [...box.children]){if(!want.has(el.dataset.id))el.remove()}
  for(let i=list.length-1;i>=0;i--){
    const ev=list[i];
    let el=box.querySelector('[data-id="'+ev.id+'"]');
    if(!el){el=makeEvent(ev,!firstFeed);box.insertBefore(el,box.firstChild)}
    const txt=ago(ev.t);if(el.lastChild.textContent!==txt)el.lastChild.textContent=txt;
  }
  firstFeed=false;
}

let rkHot=null,rkHotUntil=0,rkFirst=true;
function renderRanking(d){
  const top=d.top||[];const box=$('rklist');
  $('rkempty').style.display=top.length?'none':'';box.style.display=top.length?'':'none';
  if(d.new_id&&d.new_id!==rkHot){if(!rkFirst)rkHotUntil=Date.now()+12000;rkHot=d.new_id}
  rkFirst=false;
  const peers=d.peers||[];
  $('rkinfo').textContent=(d.total?d.total+(d.total===1?' partida':' partidas'):'')+(peers.length?' · compartido con '+peers.join(', '):'');
  box.replaceChildren(...top.map(e=>{
    const li=document.createElement('li');li.className='rk'+(e.place<=3?' p'+e.place:'')+(e.id===rkHot&&Date.now()<rkHotUntil?' hot':'');
    const p=document.createElement('div');p.className='p';p.textContent=e.place;
    const mid=document.createElement('div');
    const n=document.createElement('div');n.className='n';n.textContent=e.name;
    const m=document.createElement('div');m.className='m';m.textContent='Oleada '+e.wave+' · '+e.kills+' bajas'+(e.won?' · venció a Prime':'');
    mid.append(n,m);
    const sc=document.createElement('div');sc.className='sc num';sc.textContent=fmt(e.score);
    li.append(p,mid,sc);return li;
  }));
}

function renderRecords(list,current){
  const box=$('records');
  box.replaceChildren(...list.map(r=>{
    const c=document.createElement('div');c.className='rc'+(r.id===current?' cur':'');
    const n=document.createElement('div');n.className='n';n.textContent=r.name;c.appendChild(n);
    const s=document.createElement('div');s.className='s num';
    if(r.id==='omega'){
      s.textContent=r.wave?'Oleada '+r.wave:'—';c.appendChild(s);
      const a=document.createElement('div');a.className='a';a.textContent=r.won?('Ganada '+r.won+(r.won===1?' vez':' veces')):'Sin victorias aún';c.appendChild(a);
    }else{
      s.textContent=r.score?fmt(r.score):'—';c.appendChild(s);
      const st=document.createElement('div');st.className='st';
      for(let i=0;i<3;i++){const x=document.createElement('span');x.textContent='★';if(i>=r.stars)x.className='no';st.appendChild(x)}
      c.appendChild(st);
      const a=document.createElement('div');a.className='a';a.textContent=r.score?pct(r.accuracy)+' de precisión':(r.passed?'Aprobada':'Sin intentar');c.appendChild(a);
    }
    return c;
  }));
}

function setOnline(on){
  $('live').classList.toggle('off',!on);
  $('livetxt').textContent=on?'En vivo':'Sin conexión';
  $('offline').classList.toggle('show',!on&&!lastState);
  if(!on&&lastState)$('scene').textContent='Reconectando…';
}

async function poll(){
  const ctl=new AbortController();const to=setTimeout(()=>ctl.abort(),2500);
  try{
    const r=await fetch('/state',{cache:'no-store',signal:ctl.signal});
    const s=await r.json();
    failCount=0;setOnline(true);render(s);
  }catch(e){failCount++;if(failCount>=2)setOnline(false)}
  finally{clearTimeout(to);setTimeout(poll,failCount?1200:330)}
}
poll();

/* estrellas de fondo (pocas, lentas) */
const cv=$('stars'),cx=cv.getContext('2d');let W,H,pts=[];
function size(){const d=window.devicePixelRatio||1;W=cv.width=innerWidth*d;H=cv.height=innerHeight*d;cv.style.width=innerWidth+'px';cv.style.height=innerHeight+'px';
  pts=Array.from({length:110},()=>({x:Math.random()*W,y:Math.random()*H,r:(Math.random()*1.2+.3)*d,p:Math.random()*6,v:(Math.random()*.06+.02)*d}))}
size();addEventListener('resize',size);
const reduce=matchMedia('(prefers-reduced-motion: reduce)').matches;
function draw(t){cx.clearRect(0,0,W,H);for(const s of pts){s.x-=s.v;if(s.x<0)s.x=W;cx.globalAlpha=.35+.5*Math.abs(Math.sin(t/1800+s.p));cx.fillStyle='#e9f3ff';cx.beginPath();cx.arc(s.x,s.y,s.r,0,7);cx.fill()}
  if(!reduce)requestAnimationFrame(draw)}
requestAnimationFrame(draw);
/* pantalla completa: oculta la barra del navegador (Android Chrome, iPad, PC) */
const fsBtn=$('fs');
const fsEl=()=>document.fullscreenElement||document.webkitFullscreenElement;
const canFs=!!(document.documentElement.requestFullscreen||document.documentElement.webkitRequestFullscreen);
function fsUpdate(){
  const on=!!fsEl();
  $('fstxt').textContent=on?'Salir':'Pantalla completa';
  $('fsicon').setAttribute('d',on?'M9 4v5H4M15 4v5h5M9 20v-5H4M15 20v-5h5':'M4 9V4h5M20 9V4h-5M4 15v5h5M20 15v5h-5');
}
if(!canFs||matchMedia('(display-mode: standalone), (display-mode: fullscreen)').matches)fsBtn.style.display='none';
fsBtn.addEventListener('click',async()=>{
  try{
    if(fsEl()){(document.exitFullscreen||document.webkitExitFullscreen).call(document)}
    else{const d=document.documentElement;await (d.requestFullscreen?d.requestFullscreen({navigationUI:'hide'}):d.webkitRequestFullscreen());
      try{await screen.orientation.lock('landscape')}catch(e){}}
  }catch(e){}
});
document.addEventListener('fullscreenchange',fsUpdate);document.addEventListener('webkitfullscreenchange',fsUpdate);
/* que la pantalla no se apague (solo funciona en algunos navegadores) */
async function wake(){try{if('wakeLock' in navigator)await navigator.wakeLock.request('screen')}catch(e){}}
wake();document.addEventListener('visibilitychange',()=>{if(document.visibilityState==='visible')wake()});
})();
</script>
</body>
</html>
"""
