// 60 x 60, two cells per side. Turn progress is a clockwise quarter-turn.
const pool=document.createElement('canvas'),water=pool.getContext('2d')
pool.width=pool.height=60
let flow=0,lastWaterTime=0
function paintWater(g,clock,spin,pull){
 const pi=Math.PI,s=Math.sin,c=Math.cos
 function px(x,y,w,h,color){g.fillStyle=color;g.fillRect(30+Math.round(x),30+Math.round(y),w,h)}
 function dot(x,y,r,color){
  for(let j=-r;j<=r;j++){let d=Math.round(Math.sqrt(r*r-j*j)*.95);px(x-d,y+j,d*2+1,1,color)}
 }
 for(let i=0;i<4;i++)px((i%2-1)*30,((i>>1)-1)*30,30,30,i==0||i==3?'#cee5df':'#bedbdf')
 for(let l=0;l<10;l++){
  let r=28-l*2.35
  for(let y=-Math.floor(r);y<=r;y++){
   let d=Math.round(Math.sqrt(r*r-y*y)*.97),x=.82*s(.37*y+.66*l+clock)
   px(x-d,y,2*d+1,1,l<5?'#38999c30':'#28758e39')
  }
 }
 for(let k=0;k<4;k++){
  let base=spin+k*pi/2+.11*s(k*7+clock*.7)
  for(let j=0;j<86;j++){
   let f=j/86,a=base+f*3.72+.08*s(f*10+clock+k),r=26-23*f+1.1*s(f*7+3*k+clock)-pull*3*s(pi*f)
   let w=Math.round(2*s(f*pi)),x=c(a),y=s(a)
   dot(x*r,y*r,w,['#84c5c3','#70b6b9','#5ba5b0','#4b95a8'][Math.floor(f*4)])
  }
  for(let j=0;j<70;j++){
   let f=j/86,a=base+f*3.72+.08*s(f*10+clock+k),r=26-23*f+1.1*s(f*7+3*k+clock)-pull*3*s(pi*f)+2*s(f*pi)
   let x=c(a)*r,y=s(a)*r
   if(j<58)px(x,y,1,1,'#a9ded6')
   if(s(j*.24-clock*1.45+k)>.25)px(x,y,j<33?2:1,1,j<39?'#fffbed':'#c2e9df')
  }
 }
 dot(-.5,-.5,5,'#458a9d');dot(-.5,-.5,3,'#336f84')
 for(let j=0;j<36;j++){let a=spin+j*.145,r=4.6-j*.1;px(c(a)*r-.5,s(a)*r-.5,1,1,j<18?'#87caca':'#c8efe2')}
 px(-30,0,60,1,'#366d7d38');px(0,-30,1,60,'#366d7d38')
 for(let i=0;i<4;i++){
  g.save();g.translate(30,30);g.rotate(i*pi/2);g.translate(-30,-30)
  px(-29,-29,7,1,'#80bec2');px(-29,-28,1,6,'#80bec2')
  px(-28,-28,5,1,'#fffdf0');px(-28,-27,1,4,'#fffdf0')
  let a=spin+.43,r=26-9*pull+1.5*s(i+clock*1.3)
  px(c(a)*r-1,s(a)*r-1,2,2,'#f7fff2');px(c(a+.14)*r,s(a+.14)*r,1,1,'#f7fff2')
  g.restore()
 }
}
function vortex(t,u){
 let pull=Math.sin(Math.PI*u)
 flow+=Math.min(50,t-lastWaterTime)*(.00046+.005*pull)
 lastWaterTime=t
 paintWater(water,t*.001,flow,pull)
 C.imageSmoothingEnabled=false
 C.drawImage(pool,240,240,240,240)
}
