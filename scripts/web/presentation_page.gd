extends RefCounted
## v1.5: PRESENTACIÓN CON RANKING EN VIVO (la sirve scripts/autoload/companion.gd en /presentacion).
## Es la misma presentación de 11 diapositivas, con el ranking de la Simulación Omega a la derecha.
## Lee /ranking cada 1.5 s; cuando alguien entra, lo anuncia en grande unos segundos.
## Abrir en la compu del juego: http://localhost:8765/presentacion  (F11 o el botón "Pantalla completa").
## Generada desde la presentación original; si se cambia, regenerar con el mismo contenido.

const HTML := r"""<!DOCTYPE html>
<html lang="es">
<head>
<meta charset="utf-8">
<meta name="viewport" content="width=device-width,initial-scale=1">
<title>Reflex Academy · Presentación</title>
<link rel="preconnect" href="https://fonts.googleapis.com">
<link href="https://fonts.googleapis.com/css2?family=Big+Shoulders+Display:wght@600;800;900&family=Rubik:wght@400;500;700&display=swap" rel="stylesheet">
<style>
/* v1.5 (servida por el juego): misma presentación + panel de RANKING DE OMEGA en vivo a la derecha.
   VOICE: academia de tiro espacial; cada diapositiva es una sala que el jugador supera
   IDEA: el HUD de un campo de tiro: mira, objetivos amarillos, contador de sala
   PICTURE: una mira grande que vuela al centro de cada sala y dispara al cambiar (el único momento de movimiento fuerte)
   COLOUR and TYPE: índigo nocturno, objetivo amarillo, cian de señal, nebulosa violeta; Big Shoulders Display + Rubik
   LAYOUT: pantalla completa 16:9, composición distinta por sala, alineado a la izquierda, contador de sala abajo a la derecha */
:root{--night:#140f33;--deep:#0d0a24;--star:#f3efe6;--dim:#b3abd6;--target:#ffd23f;--signal:#5ee6ff;--neb:#6b3fd1;--alarm:#ff4f6d}
*{box-sizing:border-box;min-width:0}
html,body{margin:0;height:100%;overflow:hidden;background:radial-gradient(120% 90% at 85% 10%,#2a1a6b 0%,var(--night) 45%,var(--deep) 100%);color:var(--star);font:400 clamp(16px,1.45cqw,28px)/1.5 Rubik,system-ui,sans-serif}
#sky{position:fixed;inset:0;width:100%;height:100%}
.s{position:absolute;inset:0;padding:7cqh 7cqw 11cqh;display:grid;align-content:center;opacity:0;visibility:hidden;transition:opacity .7s,visibility 0s .7s}
.s.on{opacity:1;visibility:visible;transition:opacity .7s .25s}
h1,h2,.disp{font-family:"Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;font-weight:900;line-height:.92;margin:0;text-wrap:balance}
h1{font-size:clamp(70px,13cqw,250px);letter-spacing:-.01em}
h2{font-size:clamp(44px,6.2cqw,120px);margin-bottom:.35em}
p{margin:.4em 0;max-width:44ch;color:var(--dim)}
.lead{font-size:1.2em;color:var(--star);max-width:38ch}
.wrap{display:grid;grid-template-columns:minmax(0,1.05fr) minmax(0,1fr);gap:5cqw;align-items:center}
svg text{font-family:Rubik,sans-serif}
.who{display:flex;gap:3em;margin-top:2.2em;flex-wrap:wrap}
.who b{display:block;font-weight:500;font-size:1.05em}.who span{color:var(--dim);font-size:.8em}
.skills{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:4cqw;margin-top:1.4em}
.skills svg{width:100%;max-width:13em;aspect-ratio:1}
.skills h3{font:800 1.6em "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;margin:.4em 0 .1em}
.skills p{font-size:.88em}
.trail{list-style:none;padding:0;margin:1.6em 0 0;display:grid;grid-template-columns:repeat(5,minmax(0,1fr));position:relative}
.trail:before{content:"";position:absolute;left:0;right:0;top:1.05em;border-top:3px dashed rgba(243,239,230,.3)}
.trail li{position:relative;padding-right:1em}
.trail i{display:grid;place-items:center;width:2.1em;height:2.1em;border-radius:50%;background:var(--night);border:3px solid var(--target);font:800 1em "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;font-style:normal;color:var(--target);position:relative}
.trail li:last-child i{border-color:var(--signal);color:var(--signal)}
.trail b{display:block;font:800 1.35em "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;margin-top:.5em}
.trail p{font-size:.82em;margin:.2em 0}
.keys{display:grid;grid-template-columns:auto 1fr;gap:.9em 1.2em;align-items:center;margin-top:1em}
.kc{display:flex;gap:.3em}
kbd{font:700 .9em Rubik,"Segoe UI",system-ui,sans-serif;min-width:2.2em;padding:.35em .55em;text-align:center;border-radius:.4em;background:var(--star);color:var(--night);box-shadow:0 .25em 0 #8e86b8}
.kd{color:var(--star)}
.cam{display:grid;grid-template-columns:1fr 1fr;gap:1.5cqw}
.cam figure{margin:0}.cam figcaption{margin-top:.5em;font-size:.85em;color:var(--dim)}.cam figcaption b{color:var(--star);font-weight:500;display:block}
.cam svg{width:100%;aspect-ratio:4/3;border-radius:.6em;background:#0a0720;border:2px solid rgba(94,230,208,.25)}
.shop{display:grid;grid-template-columns:repeat(4,minmax(0,1fr));gap:1.6cqw;margin-top:1.2em}
.item{border-top:4px solid var(--target);padding-top:.7em}
.item b{font:800 1.5em "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;display:block}
.item p{font-size:.82em}
.ladder{display:flex;gap:.6cqw;align-items:flex-end;height:22cqh;margin-top:3cqh}
.ladder div{flex:1;background:linear-gradient(to top,rgba(94,230,255,.08),rgba(94,230,255,.55));border-top:3px solid var(--signal);position:relative}
.ladder div:last-child{background:linear-gradient(to top,rgba(255,210,63,.08),rgba(255,210,63,.6));border-color:var(--target)}
.ladder span{position:absolute;bottom:.5em;left:.6em;font:800 1.1em "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif}
#s7{background:radial-gradient(80% 80% at 70% 50%,rgba(255,79,109,.28),transparent 70%)}
.waves{font:900 clamp(120px,22cqw,420px)/.8 "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;color:transparent;-webkit-text-stroke:3px var(--alarm);opacity:.9}
.tree{font-size:.92em;line-height:1.25;margin-top:.6em}
.tree ul{list-style:none;margin:0;padding-left:1.4em;border-left:2px solid rgba(243,239,230,.2)}
.tree>ul{border:0;padding:0}
.tree li{position:relative;padding:.32em 0 .32em .8em}
.tree ul ul li:before{content:"";position:absolute;left:-1.4em;top:1em;width:1.8em;border-top:2px solid rgba(243,239,230,.2)}
.tree b{font-weight:500}.tree em{font-style:normal;color:var(--signal);font-size:.8em;margin-left:.5em}
.note{font-size:.72em;color:var(--dim);margin-top:1em}
table{border-collapse:collapse;width:100%;margin-top:.8em;font-size:.95em}
th{font:800 1.2em "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;text-align:left;padding:.3em .8em .5em 0;color:var(--target)}
th:last-child{color:var(--signal)}
td{padding:.7em .8em .7em 0;border-top:1px solid rgba(243,239,230,.18);vertical-align:top}
td:first-child{color:var(--dim);width:42%}
.facts{display:grid;grid-template-columns:repeat(3,minmax(0,1fr));gap:3cqw;margin-top:1.4em}
.facts .disp{font-size:clamp(40px,5cqw,96px);color:var(--target)}
.facts p{font-size:.88em}
.end{text-align:center;justify-items:center}
.end h1{font-size:clamp(64px,11cqw,220px)}
.end p{max-width:none}
.room{position:absolute;right:3cqw;bottom:3.5cqh;font:800 1.1em "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;color:var(--dim);z-index:5;letter-spacing:.04em}
.room b{color:var(--target);font-size:1.4em}
.ctl{position:absolute;left:3cqw;bottom:3cqh;display:flex;gap:.5em;z-index:5;opacity:0;transition:opacity .4s}
body.awake .ctl{opacity:1}
.ctl button{font:500 .7em Rubik,"Segoe UI",system-ui,sans-serif;color:var(--star);background:rgba(20,15,51,.8);border:1px solid rgba(243,239,230,.3);border-radius:.4em;padding:.5em .9em;cursor:pointer;min-height:36px}
.ctl button:focus-visible{outline:3px solid var(--signal);outline-offset:2px}
#ret{position:absolute;left:0;top:0;width:clamp(90px,11cqw,200px);height:auto;margin:calc(clamp(90px,11cqw,200px)/-2);z-index:4;pointer-events:none;transition:transform 1.1s cubic-bezier(.7,0,.2,1)}
.flash{position:absolute;inset:0;background:var(--star);opacity:0;pointer-events:none;z-index:6}
.flash.go{animation:fl .45s}
@keyframes fl{10%{opacity:.18}100%{opacity:0}}
.burst{position:absolute;width:20px;height:20px;margin:-10px;border-radius:50%;border:4px solid var(--target);z-index:4;pointer-events:none;animation:bu .7s forwards}
@keyframes bu{to{transform:scale(9);opacity:0}}
@media(max-width:800px){.wrap,.skills,.shop,.facts{grid-template-columns:1fr}.trail{grid-template-columns:1fr;gap:1em}.trail:before{display:none}}
@media(prefers-reduced-motion:reduce){#ret{transition:none}.flash.go,.burst{animation:none;display:none}}

/* ---------- escenario + ranking (v1.5) ---------- */
:root{--rankw:clamp(300px,27vw,520px);--gold:#ffd23f;--silver:#d6deef;--bronze:#e8955a}
#stage{position:fixed;top:0;bottom:0;left:0;right:var(--rankw);container-type:size;overflow:hidden;font-size:clamp(14px,1.45cqw,26px)}
#rank{position:fixed;top:0;right:0;bottom:0;width:var(--rankw);z-index:7;display:flex;flex-direction:column;
  padding:clamp(18px,2.2vh,32px) clamp(16px,1.4vw,28px);gap:clamp(8px,1.2vh,14px);
  background:linear-gradient(180deg,rgba(26,18,70,.86),rgba(11,8,30,.92));border-left:1px solid rgba(94,230,255,.22);
  box-shadow:-30px 0 60px rgba(5,3,18,.55);backdrop-filter:blur(10px);font-size:clamp(14px,1vw,20px)}
#rank:before{content:"";position:absolute;left:-1px;top:0;bottom:0;width:3px;background:linear-gradient(180deg,transparent,var(--target) 20%,var(--signal) 80%,transparent);opacity:.75}
.rk-head{display:flex;justify-content:space-between;align-items:flex-start;gap:10px}
.rk-title{font:900 clamp(40px,3.6vw,74px)/.86 "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;letter-spacing:.01em}
.rk-title small{display:block;font:500 .26em Rubik,sans-serif;color:var(--dim);letter-spacing:0;margin-top:.55em}
.rk-live{display:flex;align-items:center;gap:.45em;font:600 .78em Rubik,"Segoe UI",system-ui,sans-serif;color:var(--dim);white-space:nowrap;margin-top:.3em}
.rk-live i{width:.62em;height:.62em;border-radius:50%;background:#30d158;box-shadow:0 0 0 0 rgba(48,209,88,.6);animation:rkp 2s infinite}
.rk-live.off i{background:var(--alarm);animation:none}
@keyframes rkp{70%{box-shadow:0 0 0 .5em rgba(48,209,88,0)}}
.rk-list{list-style:none;margin:0;padding:0;display:flex;flex-direction:column;gap:clamp(5px,.8vh,9px);flex:1;min-height:0}
.rk-row{display:grid;grid-template-columns:2.1em minmax(0,1fr) auto;align-items:center;gap:.7em;padding:.55em .8em;border-radius:.7em;
  background:rgba(243,239,230,.045);border:1px solid rgba(243,239,230,.07);position:relative;transition:transform .5s cubic-bezier(.2,.9,.25,1.1),background .4s}
.rk-pos{font:900 1.45em/1 "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;color:var(--dim);text-align:center}
.rk-name{font:800 1.28em/1.05 "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;letter-spacing:.02em;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.rk-meta{font-size:.72em;color:var(--dim);margin-top:.15em;white-space:nowrap;overflow:hidden;text-overflow:ellipsis}
.rk-score{font:800 1.35em/1 "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;font-variant-numeric:tabular-nums;text-align:right}
.rk-score small{display:block;font:500 .5em Rubik,"Segoe UI",system-ui,sans-serif;color:var(--dim);text-align:right;margin-top:.2em}
/* podio */
.rk-row.p1,.rk-row.p2,.rk-row.p3{padding:.75em .9em}
.rk-row.p1{background:linear-gradient(90deg,rgba(255,210,63,.24),rgba(255,210,63,.05));border-color:rgba(255,210,63,.55)}
.rk-row.p2{background:linear-gradient(90deg,rgba(214,222,239,.17),rgba(214,222,239,.03));border-color:rgba(214,222,239,.38)}
.rk-row.p3{background:linear-gradient(90deg,rgba(232,149,90,.2),rgba(232,149,90,.04));border-color:rgba(232,149,90,.45)}
.rk-row.p1 .rk-pos{color:var(--gold);font-size:2.3em}.rk-row.p2 .rk-pos{color:var(--silver);font-size:1.95em}.rk-row.p3 .rk-pos{color:var(--bronze);font-size:1.8em}
.rk-row.p1 .rk-name{font-size:1.75em}.rk-row.p2 .rk-name,.rk-row.p3 .rk-name{font-size:1.5em}
.rk-row.p1 .rk-score{font-size:1.8em;color:var(--gold)}.rk-row.p2 .rk-score,.rk-row.p3 .rk-score{font-size:1.55em}
.rk-row.new{animation:rkn 1.1s cubic-bezier(.2,.9,.25,1.2)}
.rk-row.hot{box-shadow:0 0 0 2px var(--signal),0 0 26px rgba(94,230,255,.45)}
.rk-row.hot:after{content:"NUEVO";position:absolute;top:-.6em;right:.8em;font:800 .62em Rubik,"Segoe UI",system-ui,sans-serif;letter-spacing:.06em;background:var(--signal);color:#0d0a24;padding:.15em .55em;border-radius:99px}
@keyframes rkn{0%{transform:translateX(110%);opacity:0}60%{transform:translateX(-4%);opacity:1}100%{transform:none}}
.rk-empty{flex:1;display:grid;place-content:center;text-align:center;gap:.6em;color:var(--dim);padding:1em}
.rk-empty svg{width:42%;margin:0 auto .4em}
.rk-empty b{font:800 1.7em/1 "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;color:var(--star)}
.rk-foot{border-top:1px solid rgba(243,239,230,.12);padding-top:.8em;display:flex;flex-direction:column;gap:.35em}
.rk-cta{font:800 1.2em/1.1 "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;color:var(--target)}
.rk-small{font-size:.74em;color:var(--dim)}
/* celebración sobre el escenario */
#cele{position:absolute;inset:0;z-index:8;display:grid;place-items:center;pointer-events:none;opacity:0;transition:opacity .35s;background:radial-gradient(70% 70% at 50% 50%,rgba(13,10,36,.9),rgba(13,10,36,.78));backdrop-filter:blur(8px)}
#cele.show{opacity:1}
#cele .box{text-align:center;transform:scale(.9);transition:transform .5s cubic-bezier(.2,.9,.25,1.3);
  padding:6cqh 8cqw}
#cele.show .box{transform:none}
#cele .k{font:800 clamp(18px,2.2cqw,40px) "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;color:var(--signal);letter-spacing:.06em}
#cele .who{display:block;margin:.1em 0 0;font:900 clamp(60px,10cqw,200px)/.9 "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;color:var(--star)}
#cele .pl{font:900 clamp(40px,6cqw,120px)/1 "Big Shoulders Display","Bahnschrift SemiBold Condensed","Bahnschrift","Arial Narrow",Impact,sans-serif;color:var(--target)}
#cele .sc{font:500 clamp(16px,1.6cqw,30px) Rubik,"Segoe UI",system-ui,sans-serif;color:var(--dim);margin-top:.4em}
@media(max-width:900px){:root{--rankw:100vw}#stage{display:none}}
</style><canvas id="sky"></canvas>
<div id="stage">
</head>
<body>

<section class="s" data-aim="78,50">
  <div class="wrap">
    <div>
      <h1>Reflex<br>Academy</h1>
      <p class="lead">Un entrenador de puntería en primera persona, hecho en Godot, con historia, progresión y un nivel secreto.</p>
      <div class="who">
        <div><b>Oziel Alejandro Pavón Gabriel</b><span>Matrícula 23002229</span></div>
        <div><b>Ángel Santoyo</b><span>Compañero de equipo</span></div>
        <div><b>IDGS-1002</b><span>Creación de Videojuegos, UTL</span></div>
      </div>
    </div>
    <div></div>
  </div>
</section>

<section class="s" data-aim="18,60">
  <h2>Los reflejos también se entrenan</h2>
  <p class="lead">Un aim trainer convierte la puntería en práctica medible. Nosotros le dimos historia para que entrenar se sienta como avanzar.</p>
  <div class="skills">
    <div><svg viewBox="-50 -50 100 100"><circle r="44" fill="none" stroke="#ffd23f" stroke-width="4"/><circle r="26" fill="none" stroke="#ffd23f" stroke-width="4"/><circle r="9" fill="#ffd23f"/></svg><h3>Precisión</h3><p>Acertar al centro del objetivo, no solo tocarlo.</p></div>
    <div><svg viewBox="-50 -50 100 100"><circle r="44" fill="none" stroke="#5ee6ff" stroke-width="4" stroke-dasharray="6 8"/><circle r="9" fill="#5ee6ff"><animate attributeName="r" values="4;14;4" dur="1.2s" repeatCount="indefinite"/></circle></svg><h3>Reacción</h3><p>Disparar en cuanto el objetivo aparece.</p></div>
    <div><svg viewBox="-50 -50 100 100"><path d="M-40 20 Q-10 -40 20 0 T44 -20" fill="none" stroke="#b3abd6" stroke-width="3" stroke-dasharray="5 6"/><circle cx="20" cy="0" r="10" fill="#f3efe6"><animateMotion dur="3s" repeatCount="indefinite" path="M-60 20 Q-30 -40 0 0 T24 -20"/></circle></svg><h3>Seguimiento</h3><p>Mantener la mira sobre un blanco en movimiento.</p></div>
  </div>
</section>

<section class="s" data-aim="86,22">
  <h2>La historia: de recluta a leyenda</h2>
  <p class="lead">El jugador entra a una academia en el espacio y tiene que ganarse cada sala.</p>
  <ol class="trail">
    <li><i>1</i><b>Llegada</b><p>Aprendes los controles en la primera sala.</p></li>
    <li><i>2</i><b>Salas de prueba</b><p>Cada sala es una escena con su propio reto.</p></li>
    <li><i>3</i><b>El patio</b><p>Zona libre con la tienda y el campo abierto.</p></li>
    <li><i>4</i><b>Salas difíciles</b><p>Solo se superan con mejoras compradas.</p></li>
    <li><i>5</i><b>El secreto</b><p>Un nivel oculto al llegar al máximo.</p></li>
  </ol>
</section>

<section class="s" data-aim="72,52">
  <div class="wrap">
    <div>
      <h2>El ciclo que te hace volver</h2>
      <p class="lead">Cada partida alimenta a la siguiente. Es el mismo ciclo de los juegos tipo tycoon de Roblox, aplicado a la puntería.</p>
      <p>Jugar da puntos, los puntos compran mejoras y las mejoras abren salas más difíciles, que dan más puntos.</p>
    </div>
    <svg viewBox="-160 -160 320 320" style="width:100%;max-height:68vh">
      <defs><marker id="ar" viewBox="0 0 10 10" refX="5" refY="5" markerWidth="5" markerHeight="5" orient="auto"><path d="M0 0L10 5L0 10z" fill="#ffd23f"/></marker></defs>
      <circle r="105" fill="none" stroke="rgba(243,239,230,.15)" stroke-width="2"/>
      <g fill="none" stroke="#ffd23f" stroke-width="4" marker-end="url(#ar)">
        <path d="M30 -100 A105 105 0 0 1 100 -32"/><path d="M102 30 A105 105 0 0 1 35 99"/><path d="M-35 99 A105 105 0 0 1 -102 30"/><path d="M-100 -32 A105 105 0 0 1 -30 -100"/>
      </g>
      <g font-size="17" font-weight="500" fill="#f3efe6" text-anchor="middle">
        <circle cy="-105" r="9" fill="#5ee6ff"/><text y="-125">Jugar una sala</text>
        <circle cx="105" r="9" fill="#5ee6ff"/><text x="105" y="-18">Ganar puntos</text>
        <circle cy="105" r="9" fill="#5ee6ff"/><text y="136">Comprar en la tienda</text>
        <circle cx="-105" r="9" fill="#5ee6ff"/><text x="-105" y="-18">Abrir sala difícil</text>
      </g>
      <text text-anchor="middle" y="8" font-size="22" fill="#ffd23f" font-weight="700">más rango</text>
    </svg>
  </div>
</section>

<section class="s" data-aim="92,20">
  <div class="wrap">
    <div>
      <h2>Cómo se juega</h2>
      <div class="keys">
        <div class="kc"><kbd>W</kbd><kbd>A</kbd><kbd>S</kbd><kbd>D</kbd></div><span class="kd">Moverse por la sala</span>
        <div class="kc"><kbd>Mouse</kbd></div><span class="kd">Apuntar con la mira</span>
        <div class="kc"><kbd>Clic</kbd></div><span class="kd">Disparar</span>
        <div class="kc"><kbd>Espacio</kbd></div><span class="kd">Saltar</span>
      </div>
      <p style="margin-top:1.4em">En práctica libre la munición es infinita, para entrenar sin presión.</p>
    </div>
    <div class="cam">
      <figure><svg viewBox="0 0 160 120"><rect x="10" y="20" width="140" height="70" fill="#1d1650"/><circle cx="60" cy="50" r="9" fill="none" stroke="#ffd23f" stroke-width="3"/><circle cx="60" cy="50" r="3" fill="#ffd23f"/><circle cx="115" cy="62" r="7" fill="none" stroke="#ffd23f" stroke-width="3"/><path d="M80 55v10M75 60h10" stroke="#f3efe6" stroke-width="2"/><path d="M95 120l12-38h22l8 38z" fill="#5a4fa0"/></svg><figcaption><b>Primera persona</b>La vista principal, para apuntar con precisión.</figcaption></figure>
      <figure><svg viewBox="0 0 160 120"><rect x="10" y="20" width="140" height="70" fill="#1d1650"/><circle cx="110" cy="45" r="8" fill="none" stroke="#ffd23f" stroke-width="3"/><circle cx="110" cy="45" r="3" fill="#ffd23f"/><circle cx="62" cy="70" r="10" fill="#5ee6ff"/><rect x="54" y="80" width="16" height="30" rx="5" fill="#5ee6ff"/><path d="M80 55v10M75 60h10" stroke="#f3efe6" stroke-width="2"/></svg><figcaption><b>Tercera persona</b>Un extra para ver al personaje sin estorbar al apuntar.</figcaption></figure>
    </div>
  </div>
</section>

<section class="s" data-aim="84,74">
  <h2>La tienda del patio</h2>
  <p class="lead">Los puntos que ganas se gastan aquí. Cada compra cambia cómo juegas.</p>
  <div class="shop">
    <div class="item"><b>Armas</b><p>Nuevas armas y mejoras de daño y cadencia.</p></div>
    <div class="item"><b>Cargador</b><p>Más munición por cada mejora.</p></div>
    <div class="item"><b>Jetpack</b><p>Movilidad vertical para salas más grandes.</p></div>
    <div class="item"><b>Skins</b><p>Personaliza tu equipo.</p></div>
  </div>
  <div class="ladder">
    <div style="height:22%"><span>Recluta</span></div><div style="height:40%"><span>Cadete</span></div><div style="height:58%"><span>Agente</span></div><div style="height:78%"><span>Élite</span></div><div style="height:100%"><span>Leyenda</span></div>
  </div>
</section>

<section class="s" id="s7" data-aim="72,46">
  <div class="wrap">
    <div>
      <h2>El nivel que nadie ve</h2>
      <p class="lead">Cuando llegas al máximo de mejoras, se abre un modo de enemigos por rondas.</p>
      <p>Inspirado en los zombies clásicos de Call of Duty: cada ronda llega con más enemigos y hay que aguantar el mayor tiempo posible.</p>
    </div>
    <div class="waves" aria-hidden="true">R∞</div>
  </div>
</section>

<section class="s" data-aim="90,78">
  <div class="wrap">
    <div>
      <h2>Por dentro, en Godot</h2>
      <p class="lead">Todo el juego se arma con escenas que se reutilizan, como piezas de Lego.</p>
      <p>Aplicamos lo de la materia: entorno de trabajo, nodos 3D, CharacterBody3D, mapa de entrada de teclado y mouse, y movimiento en 3D.</p>
    </div>
    <div class="tree">
      <ul><li><b>Juego principal</b><em>Node3D</em>
        <ul>
          <li><b>Jugador</b><em>CharacterBody3D</em>
            <ul><li>Colisión<em>CollisionShape3D</em></li><li>Cámara<em>Camera3D</em></li><li>Arma<em>escena propia</em></li></ul></li>
          <li><b>Salas de prueba</b><em>una escena por sala</em></li>
          <li><b>Patio y tienda</b><em>escena</em></li>
          <li><b>Cielo espacial</b><em>WorldEnvironment</em></li>
          <li><b>Interfaz</b><em>CanvasLayer</em></li>
        </ul></li></ul>
      <p class="note">Estructura simplificada para explicar el proyecto.</p>
    </div>
  </div>
</section>

<section class="s" data-aim="90,16">
  <h2>Lo que cambió el playtest</h2>
  <p class="lead">Un amigo lo jugó sin ayuda. Sus quejas se convirtieron en la lista de trabajo.</p>
  <table>
    <tr><th>Lo que nos dijo</th><th>Lo que hicimos</th></tr>
    <tr><td>Está muy difícil</td><td>Práctica libre con munición infinita para aprender antes de las salas</td></tr>
    <tr><td>Los sonidos de las armas no convencen</td><td>Sonidos estilo bláster y sable de luz</td></tr>
    <tr><td>Las animaciones se sienten pobres</td><td>Inspección del arma al estilo Counter-Strike</td></tr>
    <tr><td>Se acaba la munición muy rápido</td><td>Más balas en cada mejora del cargador</td></tr>
  </table>
</section>

<section class="s" data-aim="76,24">
  <h2>Cómo lo construimos</h2>
  <p class="lead">Empezó como proyecto de uno y creció a proyecto de equipo.</p>
  <div class="facts">
    <div><div class="disp">2</div><p>Integrantes trabajando sobre el mismo repositorio de GitHub, cada quien en su parte.</p></div>
    <div><div class="disp">5</div><p>Temas de la materia aplicados: entorno, nodos 3D, personaje, entradas y movimiento.</p></div>
    <div><div class="disp">1</div><p>Regla de alcance: hacer lo que el tiempo y lo aprendido permiten, y hacerlo bien.</p></div>
  </div>
</section>

<section class="s end" data-aim="82,26">
  <h1>Tu turno</h1>
  <p class="lead" style="text-align:center">Pasa a jugar la Simulación Omega, escribe tu nombre al terminar y aparece en el ranking de la derecha.</p>
  <div class="who" style="justify-content:center"><div><b>Oziel Pavón</b></div><div><b>Ángel Santoyo</b></div></div>
</section>

<svg id="ret" viewBox="-100 -100 200 200" aria-hidden="true">
  <circle r="86" fill="none" stroke="#5ee6ff" stroke-width="3" opacity=".5"/>
  <circle r="58" fill="none" stroke="#5ee6ff" stroke-width="4" stroke-dasharray="20 14"><animateTransform attributeName="transform" type="rotate" from="0" to="360" dur="16s" repeatCount="indefinite"/></circle>
  <circle r="6" fill="#ffd23f"/>
  <path d="M0-98V-66M0 66V98M-98 0H-66M66 0H98" stroke="#f3efe6" stroke-width="5" stroke-linecap="round"/>
</svg>
<div class="flash" id="flash"></div>
<div class="room">Sala <b id="n">1</b> / <span id="tot"></span></div>
<div class="ctl"><button id="prev">Anterior</button><button id="play">Pausar</button><button id="next">Siguiente</button><button id="fs">Pantalla completa</button></div>
<div id="cele"><div class="box"><div class="k" id="ck">NUEVO EN EL RANKING</div><b class="who" id="cw"></b><div class="pl" id="cp"></div><div class="sc" id="cs"></div></div></div>
</div>

<aside id="rank" aria-label="Ranking de la Simulación Omega">
  <div class="rk-head">
    <div class="rk-title">Ranking<small>Simulación Omega · hoy</small></div>
    <div class="rk-live" id="rklive"><i></i><span>En vivo</span></div>
  </div>
  <ol class="rk-list" id="rklist"></ol>
  <div class="rk-empty" id="rkempty">
    <svg viewBox="-50 -50 100 100" aria-hidden="true"><circle r="44" fill="none" stroke="#ffd23f" stroke-width="4"/><circle r="28" fill="none" stroke="#ffd23f" stroke-width="4"/><circle r="11" fill="#ffd23f"><animate attributeName="r" values="9;13;9" dur="1.4s" repeatCount="indefinite"/></circle></svg>
    <b>Nadie todavía</b><span>Juega la Simulación Omega y sé el primero en la lista.</span>
  </div>
  <div class="rk-foot">
    <div class="rk-cta">Juega, escribe tu nombre y sube aquí</div>
    <div class="rk-small" id="rkstat">Conectando con el juego…</div>
  </div>
</aside>
<script>
{
const DUR=25000,S=[...document.querySelectorAll('.s')],ret=document.getElementById('ret'),fl=document.getElementById('flash'),nEl=document.getElementById('n');
document.getElementById('tot').textContent=S.length;
const reduce=matchMedia('(prefers-reduced-motion: reduce)').matches;
let cur=-1,timer=null,playing=true;
const stage=document.getElementById("stage");
const aim=s=>{const [x,y]=s.dataset.aim.split(',').map(Number);return [x/100*stage.clientWidth,y/100*stage.clientHeight];};
const show=i=>{
  i=(i+S.length)%S.length;
  if(cur>=0&&!reduce){const [x,y]=aim(S[cur]);const b=document.createElement('div');b.className='burst';b.style.left=x+'px';b.style.top=y+'px';stage.appendChild(b);setTimeout(()=>b.remove(),800);fl.classList.remove('go');void fl.offsetWidth;fl.classList.add('go');}
  cur=i;S.forEach((s,j)=>s.classList.toggle('on',j===i));nEl.textContent=i+1;
  const [x,y]=aim(S[i]);ret.style.transform=`translate(${x}px,${y}px)`;
  clearTimeout(timer);if(playing)timer=setTimeout(()=>show(cur+1),DUR);
};
const toggle=()=>{playing=!playing;document.getElementById('play').textContent=playing?'Pausar':'Reanudar';clearTimeout(timer);if(playing)timer=setTimeout(()=>show(cur+1),DUR);};
document.getElementById('next').onclick=()=>show(cur+1);
document.getElementById('prev').onclick=()=>show(cur-1);
document.getElementById('play').onclick=toggle;
document.getElementById('fs').onclick=()=>{try{document.fullscreenElement?document.exitFullscreen():document.documentElement.requestFullscreen()}catch(e){}};
addEventListener('keydown',e=>{if(['ArrowRight','PageDown'].includes(e.key))show(cur+1);else if(['ArrowLeft','PageUp'].includes(e.key))show(cur-1);else if(e.key===' '){e.preventDefault();toggle();}});
let idle;addEventListener('mousemove',()=>{document.body.classList.add('awake');clearTimeout(idle);idle=setTimeout(()=>document.body.classList.remove('awake'),2500);});
addEventListener('resize',()=>{const [x,y]=aim(S[cur]);ret.style.transform=`translate(${x}px,${y}px)`;});
show(0);
const c=document.getElementById('sky'),g=c.getContext('2d');let W,H,st;
const size=()=>{const d=devicePixelRatio||1;W=c.width=innerWidth*d;H=c.height=innerHeight*d;st=Array.from({length:220},()=>({x:Math.random()*W,y:Math.random()*H,r:(Math.random()*1.6+.3)*d,v:Math.random()*.25+.05,p:Math.random()*6}));};
size();addEventListener('resize',size);
const shoots=[],rocks=[];
const newShoot=()=>{const d=devicePixelRatio||1;shoots.push({x:Math.random()*W*.9+W*.1,y:Math.random()*H*.4,vx:-(14+Math.random()*8)*d,vy:(6+Math.random()*4)*d,life:1});};
const newRock=()=>{const d=devicePixelRatio||1,r=(30+Math.random()*45)*d,n=9,pts=[];for(let i=0;i<n;i++)pts.push(.72+Math.random()*.32);rocks.push({x:W+r*2,y:Math.random()*H*.8+H*.1,r,pts,vx:-(.6+Math.random()*.9)*d,vy:(Math.random()-.5)*.3*d,a:0,va:(Math.random()-.5)*.01});};
setInterval(()=>{if(Math.random()<.55)newShoot();},2600);
setInterval(()=>{if(rocks.length<3&&Math.random()<.6)newRock();},7000);
newRock();
const draw=t=>{g.clearRect(0,0,W,H);
 for(const s of st){s.x-=s.v*2.2;if(s.x<0)s.x=W;g.globalAlpha=.35+.65*Math.abs(Math.sin(t/1400+s.p));g.fillStyle=s.r>1.6?'#5ee6ff':'#f3efe6';g.beginPath();g.arc(s.x,s.y,s.r,0,7);g.fill();}
 g.globalAlpha=1;
 for(let i=rocks.length-1;i>=0;i--){const k=rocks[i];k.x+=k.vx;k.y+=k.vy;k.a+=k.va;if(k.x<-k.r*3){rocks.splice(i,1);continue;}
  g.save();g.translate(k.x,k.y);g.rotate(k.a);g.beginPath();k.pts.forEach((m,j)=>{const an=j/k.pts.length*Math.PI*2;g[j?'lineTo':'moveTo'](Math.cos(an)*k.r*m,Math.sin(an)*k.r*m);});g.closePath();
  const gr=g.createLinearGradient(-k.r,-k.r,k.r,k.r);gr.addColorStop(0,'#6d6596');gr.addColorStop(1,'#241d4d');g.fillStyle=gr;g.fill();g.strokeStyle='rgba(243,239,230,.25)';g.lineWidth=1.5;g.stroke();
  g.fillStyle='rgba(13,10,36,.45)';g.beginPath();g.arc(k.r*.25,-k.r*.15,k.r*.18,0,7);g.arc(-k.r*.3,k.r*.25,k.r*.12,0,7);g.fill();g.restore();}
 for(let i=shoots.length-1;i>=0;i--){const s=shoots[i];s.x+=s.vx;s.y+=s.vy;s.life-=.018;if(s.life<=0){shoots.splice(i,1);continue;}
  const gr=g.createLinearGradient(s.x,s.y,s.x-s.vx*9,s.y-s.vy*9);gr.addColorStop(0,`rgba(243,239,230,${s.life})`);gr.addColorStop(1,'rgba(94,230,255,0)');
  g.strokeStyle=gr;g.lineWidth=3.2*(devicePixelRatio||1);g.lineCap='round';g.beginPath();g.moveTo(s.x,s.y);g.lineTo(s.x-s.vx*9,s.y-s.vy*9);g.stroke();}
 if(!reduce)requestAnimationFrame(draw);};
requestAnimationFrame(draw);

/* ---------- RANKING EN VIVO (lo da el juego en /ranking) ---------- */
const list=document.getElementById('rklist'),empty=document.getElementById('rkempty'),stat=document.getElementById('rkstat'),live=document.getElementById('rklive');
const cele=document.getElementById('cele');
const fmt=n=>Math.round(n).toLocaleString('es-MX');
let lastNew=null,firstLoad=true,celeT=null,fails=0,hotUntil=0;
function row(e){
  const li=document.createElement('li');li.dataset.id=e.id;
  const pos=document.createElement('div');pos.className='rk-pos';
  const mid=document.createElement('div');
  const nm=document.createElement('div');nm.className='rk-name';
  const mt=document.createElement('div');mt.className='rk-meta';
  mid.append(nm,mt);
  const sc=document.createElement('div');sc.className='rk-score';
  li.append(pos,mid,sc);return li;
}
function fill(li,e){
  li.className='rk-row'+(e.place<=3?' p'+e.place:'')+(li.classList.contains('new')?' new':'')+(e.id===lastNew&&Date.now()<hotUntil?' hot':'');
  li.children[0].textContent=e.place;
  li.children[1].children[0].textContent=e.name;
  const meta=['Oleada '+e.wave, e.kills+' bajas'];if(e.won)meta.push('venció a Prime');
  li.children[1].children[1].textContent=meta.join(' · ');
  li.children[2].textContent=fmt(e.score);
  const sm=document.createElement('small');sm.textContent='pts';li.children[2].appendChild(sm);
}
function celebrate(e){
  if(reduce)return;
  document.getElementById('ck').textContent=e.place===1?'¡NUEVO PRIMER LUGAR!':'NUEVO EN EL RANKING';
  document.getElementById('cw').textContent=e.name;
  document.getElementById('cp').textContent='#'+e.place;
  document.getElementById('cs').textContent=fmt(e.score)+' puntos · oleada '+e.wave;
  cele.classList.add('show');fl.classList.remove('go');void fl.offsetWidth;fl.classList.add('go');
  for(let i=0;i<5;i++)setTimeout(()=>{const b=document.createElement('div');b.className='burst';b.style.left=(25+Math.random()*50)+'%';b.style.top=(25+Math.random()*50)+'%';stage.appendChild(b);setTimeout(()=>b.remove(),800)},i*180);
  clearTimeout(celeT);celeT=setTimeout(()=>cele.classList.remove('show'),5200);
}
function render(d){
  const top=d.top||[];
  empty.style.display=top.length?'none':'';list.style.display=top.length?'':'none';
  const want=new Set(top.map(e=>e.id));
  for(const li of [...list.children])if(!want.has(li.dataset.id))li.remove();
  const newId=d.new_id||null;
  top.forEach((e,i)=>{
    let li=list.querySelector('[data-id="'+CSS.escape(e.id)+'"]');
    const isNew=!li;
    if(isNew){li=row(e);if(!firstLoad){li.classList.add('new');li.addEventListener('animationend',()=>li.classList.remove('new'),{once:true})}}
    if(list.children[i]!==li)list.insertBefore(li,list.children[i]||null);
    fill(li,e);
  });
  if(newId&&newId!==lastNew){
    const e=top.find(x=>x.id===newId);
    lastNew=newId;
    if(!firstLoad&&e){hotUntil=Date.now()+12000;celebrate(e);top.forEach(x=>{const li=list.querySelector('[data-id="'+CSS.escape(x.id)+'"]');if(li)fill(li,x)});
}
  }
  const peers=d.peers||[];
  stat.textContent=(d.total?d.total+(d.total===1?' partida':' partidas')+' · ':'')+(peers.length?'Compartido con '+peers.join(', '):'Ranking de '+(d.pc||'esta compu'));
  firstLoad=false;
}
async function poll(){
  try{const r=await fetch('/ranking',{cache:'no-store'});render(await r.json());fails=0;live.classList.remove('off');live.lastChild.textContent='En vivo'}
  catch(e){if(++fails>=2){live.classList.add('off');live.lastChild.textContent='Sin conexión'}}
  setTimeout(poll,fails?3000:1500);
}
poll();
}</script>
</body>
</html>
"""
