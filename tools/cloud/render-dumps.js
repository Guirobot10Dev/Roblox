// Draws scene dumps from tools/play.luau with three.js and HTML. An approximation for spotting layout
// mistakes, NOT a Roblox screenshot. Usage: node render-dumps.js <dump folder> <.tools folder>
const { chromium } = require("playwright"),
  fs = require("fs"),
  D = process.argv[2];
const three = fs.readFileSync(process.argv[3] + "/node_modules/three/build/three.module.min.js", "utf8");
const page_ = `<body style="margin:0;overflow:hidden;font-family:Montserrat,Arial,sans-serif"><script type=module>
import * as T from '/three.js';
window.draw=(d)=>{const [W,H]=d.viewport;const r=new T.WebGLRenderer({antialias:true,preserveDrawingBuffer:true});r.setSize(W,H);r.setPixelRatio(devicePixelRatio);r.shadowMap.enabled=true;r.shadowMap.type=T.PCFSoftShadowMap;document.body.append(r.domElement);r.domElement.style.cssText+='position:absolute;left:0;top:0';
const s=new T.Scene();s.background=new T.Color(.42,.5,.6);s.fog=new T.Fog(new T.Color(.2,.21,.24),180,520);s.add(new T.HemisphereLight(0xffffff,0x888888,1.8));const l=new T.DirectionalLight(0xffffff,2.2);
const m=c=>new T.Matrix4().set(c[3],c[4],c[5],c[0],c[6],c[7],c[8],c[1],c[9],c[10],c[11],c[2],0,0,0,1);
const cam=new T.PerspectiveCamera(d.fov,W/H,.1,3000);cam.matrixAutoUpdate=false;cam.matrix.copy(m(d.camera));cam.updateMatrixWorld(true);
const f=new T.Vector3(0,0,-20).applyMatrix4(cam.matrix);l.position.copy(f).add(new T.Vector3(20,50,25));l.target.position.copy(f);s.add(l,l.target);l.castShadow=true;l.shadow.mapSize.set(2048,2048);Object.assign(l.shadow.camera,{left:-25,right:25,top:25,bottom:-25,far:200});l.shadow.bias=-.0005;
for(const p of d.parts){let g=p.shape=='Cylinder'?new T.CylinderGeometry(p.size[1]/2,p.size[1]/2,p.size[0],24).rotateZ(Math.PI/2):p.shape=='Ball'?new T.SphereGeometry(p.size[0]/2,16,12):new T.BoxGeometry(...p.size);const c=new T.Color().setRGB(...p.color,T.SRGBColorSpace);
const M=p.neon?new T.MeshBasicMaterial({color:c}):new T.MeshStandardMaterial({color:c,roughness:.7});if(p.transparency){M.transparent=true;M.opacity=1-p.transparency}const o=new T.Mesh(g,M);o.matrixAutoUpdate=false;o.matrix.copy(m(p.cframe));o.castShadow=!p.transparency&&p.size[1]>.05;o.receiveShadow=true;s.add(o)}
r.render(s,cam);
const col=c=>'rgba('+c.slice(0,3).map(x=>Math.round(x*255)).join()+','+c[3]+')';
const ax=(a)=>'calc('+a[0]*100+'% + '+a[1]+'px)',ay=a=>'calc('+a[2]*100+'% + '+a[3]+'px)';
function el(n,flow){if(!Array.isArray(n.children))n.children=[];for(const c of n.children)if(!Array.isArray(c.children))c.children=[];if(n.visible===false)return null;const e=document.createElement('div');const st=e.style;st.boxSizing='border-box';
if(n.position){st.width=ax(n.size);st.height=ay(n.size);if(flow){st.position='relative';st.flexShrink=0;if(flow.cell){st.width=ax(flow.cell);st.height=ay(flow.cell)}}else{st.position='absolute';st.left=ax(n.position);st.top=ay(n.position);st.transform='translate('+-n.anchor[0]*100+'%,'+-n.anchor[1]*100+'%)'}st.background=col(n.background);st.zIndex=n.z}
let host=e;const L=n.children.find(c=>c.class=='UIListLayout'||c.class=='UIGridLayout'),P=n.children.find(c=>c.class=='UIPadding'),C=n.children.find(c=>c.class=='UICorner'),X=n.children.find(c=>c.class=='UISizeConstraint'),K=n.children.find(c=>c.class=='UIStroke');
if(C)st.borderRadius=C.radius+'px';if(X){st.maxWidth=X.max[0]+'px';st.maxHeight=X.max[1]+'px'}if(K)st.outline=K.thickness+'px solid #f1ece2';
if(P){host=document.createElement('div');host.style.cssText='position:absolute;inset:'+P.pad+'px';e.append(host)}
if(n.text){const t=document.createElement('div');t.textContent=n.text;const b=n.class=='TextButton'?'center':{Left:'flex-start',Center:'center'}[n.alignX];t.style.cssText='position:absolute;inset:0;display:flex;align-items:'+(n.alignY=='Top'?'flex-start':'center')+';justify-content:'+b+';text-align:'+(b=='center'?'center':'left')+';white-space:'+(n.wrapped?'pre-wrap':'pre')+';color:'+col(n.color)+';font-size:'+n.textSize*.92+'px;line-height:'+1.2*n.lineHeight+';font-weight:'+(n.bold?700:500);e.append(t)}
if(L){host.style.display='flex';if(L.class=='UIListLayout'){host.style.gap=L.gap+'px';host.style.alignItems='center';host.style.justifyContent=L.align=='Right'?'flex-end':'center'}else{host.style.flexWrap='wrap';host.style.gap=L.cellPad[1]+'px';host.style.alignContent='flex-start'}}
const k=n.children.filter(c=>c.position);if(L)k.sort((a,b)=>a.order-b.order);for(const c of k){const x=el(c,L);if(x)host.append(x)}return e}
for(const g of d.gui.children){if(!Array.isArray(g.children))g.children=[];if(g.enabled===false)continue;const w=document.createElement('div');w.style.cssText='position:absolute;left:0;width:100%;top:'+(g.fullscreen?0:d.inset)+'px;bottom:0';for(const c of g.children.filter(c=>c.position)){const x=el(c);if(x)w.append(x)}document.body.append(w)}
}</script>`;
(async () => {
  const b = await chromium.launch({ args: ["--use-gl=swiftshader", "--enable-unsafe-swiftshader"] });
  for (const f of fs.readdirSync(D).filter((f) => f.endsWith(".json"))) {
    const d = JSON.parse(fs.readFileSync(D + "/" + f));
    const p = await b.newPage({ viewport: { width: d.viewport[0], height: d.viewport[1] } });
    p.on("pageerror", (e) => console.log(e.message));
    await p.route("http://x/**", (r) =>
      r.fulfill(
        r.request().url().endsWith(".js")
          ? { contentType: "text/javascript", body: three }
          : { contentType: "text/html", body: page_ },
      ),
    );
    await p.goto("http://x/");
    await p.waitForFunction("window.draw");
    await p.evaluate((d) => draw(d), d);
    await p.screenshot({ path: D + "/" + f.replace(".json", ".png") });
    await p.close();
  }
  await b.close();
})();
