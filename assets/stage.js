(function(){
var stage=document.querySelector('.nx-stage');
if(!stage){return;}
var mark=stage.querySelector('.nx-mark'),img=mark.querySelector('img');
var cv=stage.querySelector('canvas'),ctx=cv.getContext('2d');
var still=window.matchMedia('(prefers-reduced-motion: reduce)').matches;
var AMBER='#D58425',UMBER='#31200D',N=66;
var dots=[],rip=[],W=0,H=0,ox=0,oy=0,S=0;
var px=-999,py=-999,pvx=0,pvy=0,on=true,raf=0,last=0,auto=0;
function sample(){
  var c=document.createElement('canvas');
  c.width=c.height=N;
  var g=c.getContext('2d');
  g.drawImage(img,88,84,1025,1025,0,0,N,N);
  var d=g.getImageData(0,0,N,N).data;
  for(var y=0;y<N;y++){for(var x=0;x<N;x++){
    var i=(y*N+x)*4;
    if(d[i+3]>128){dots.push({u:(x+.5)/N,v:(y+.5)/N,c:d[i]<128?UMBER:AMBER,x:0,y:0,vx:0,vy:0});}
  }}
}
function dot(x,y,r){ctx.moveTo(x+r,y);ctx.arc(x,y,r,0,6.3);}
function trails(t){
  var cx=ox+S/2,cy=oy+S/2;
  ctx.fillStyle=UMBER;
  [[0,-1],[1,0],[-1,0]].forEach(function(a){
    for(var d=S*.56;d<Math.max(W,H);d+=12){
      var x=cx+a[0]*d,y=cy+a[1]*d;
      if(x<0||x>W||y<0||y>H){break;}
      var w=Math.max(0,Math.sin(d/38-t/420));
      ctx.globalAlpha=.2+w*.18;
      ctx.beginPath();dot(x,y,1.2+w*1.3);ctx.fill();
    }
  });
  ctx.globalAlpha=1;
}
function draw(t){
  ctx.clearRect(0,0,W,H);
  trails(t);
  var r=S/N*.46;
  [AMBER,UMBER].forEach(function(col){
    ctx.fillStyle=col;ctx.beginPath();
    dots.forEach(function(p){
      if(p.c!==col){return;}
      var s=still?1:1+.14*Math.sin(t/380-Math.hypot(p.u-.5,p.v-.5)*14);
      dot(ox+p.u*S+p.x,oy+p.v*S+p.y,r*s);
    });
    ctx.fill();
  });
}
function ripple(x,y,a){
  rip.push({x:x,y:y,t:performance.now(),a:a});
  if(rip.length>6){rip.shift();}
}
function step(t){
  var dt=Math.min((t-last)/16.7,2.5)||1;
  last=t;
  if(t>auto){ripple(ox+S/2,oy+S/2,.7);auto=t+7000;}
  pvx*=.9;pvy*=.9;
  rip=rip.filter(function(r){return t-r.t<3500;});
  var R=S*.42,w=S*.13,k=Math.pow(.92,dt);
  dots.forEach(function(p){
    var bx=ox+p.u*S,by=oy+p.v*S,dx,dy,d,f;
    if(px>-900){
      dx=bx+p.x-px;dy=by+p.y-py;d=Math.hypot(dx,dy)||1;
      if(d<R){f=1-d/R;f*=f;p.vx+=(dx/d*1.2+pvx*.06)*f*dt;p.vy+=(dy/d*1.2+pvy*.06)*f*dt;}
    }
    rip.forEach(function(r){
      var age=(t-r.t)/1000,ring=age*S*1.3;
      dx=bx-r.x;dy=by-r.y;d=Math.hypot(dx,dy)||1;
      if(Math.abs(d-ring)<w){
        f=Math.cos((d-ring)/w*1.57)*r.a*Math.exp(-age*1.5);
        p.vx+=dx/d*f*1.5*dt;p.vy+=dy/d*f*1.5*dt;
      }
    });
    p.vx=(p.vx-p.x*.028*dt)*k;p.vy=(p.vy-p.y*.028*dt)*k;
    p.x+=p.vx*dt;p.y+=p.vy*dt;
  });
  draw(t);
  raf=on?requestAnimationFrame(step):0;
}
function run(){if(!still&&on&&!raf){last=performance.now();raf=requestAnimationFrame(step);}}
function size(){
  var r=stage.getBoundingClientRect(),m=mark.getBoundingClientRect(),q=Math.min(window.devicePixelRatio||1,2);
  W=r.width;H=r.height;ox=m.left-r.left;oy=m.top-r.top;S=m.width;
  cv.width=W*q;cv.height=H*q;
  ctx.setTransform(q,0,0,q,0,0);
  draw(0);
}
function at(e){
  var r=stage.getBoundingClientRect(),nx=e.clientX-r.left,ny=e.clientY-r.top;
  if(px>-900){pvx=Math.max(-40,Math.min(40,nx-px));pvy=Math.max(-40,Math.min(40,ny-py));}
  px=nx;py=ny;
}
stage.addEventListener('pointermove',at);
stage.addEventListener('pointerdown',function(e){at(e);ripple(px,py,1);});
['pointerup','pointercancel','pointerleave'].forEach(function(n){
  stage.addEventListener(n,function(){px=py=-999;});
});
function start(){
  try{sample();}catch(e){return;}
  stage.classList.add('nx-ready');
  new ResizeObserver(size).observe(stage);
  new IntersectionObserver(function(en){on=en[0].isIntersecting;run();}).observe(stage);
}
if(img.complete&&img.naturalWidth){start();}else{img.addEventListener('load',start);}
})();
