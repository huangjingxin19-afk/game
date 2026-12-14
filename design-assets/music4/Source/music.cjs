// Node.js, no external samples. Run from the pack root: node Source/music.cjs
const fs=require('fs'),R=48000,TAU=Math.PI*2,dir='Masters/'
fs.mkdirSync(dir,{recursive:true})
let seed=5782,rand=()=>((seed=Math.imul(1664525,seed)+1013904223>>>0)/4294967296)
const hz=n=>440*2**((n-69)/12)
let L,H,N,b,unit,key,loop,events,cache=new Map
// attack, release, exponential decay, partials [ratio,level,extra decay]
const voices={
 felt:[.011,.42,1.55,[[1,1,0],[2.001,.39,1],[3.005,.15,2],[4.008,.14,4],[5.02,.052,6],[7.04,.03,11],[1.004,.23,.1]]],
 wood:[.004,.16,5.9,[[1,1,0],[2,.17,3],[3.98,.34,10],[6.23,.06,15],[1.004,.3,2]]],
 harp:[.008,.33,2.2,[[1,1,0],[2.002,.47,2],[3.001,.25,3],[4.002,.10,6],[5.01,.08,8],[6,.08,12]]],
 bell:[.017,.83,1.6,[[1,1,0],[2.003,.16,.8],[2.993,.11,1],[4.19,.063,5],[5.45,.035,6],[1.006,.28,.2]]],
 ep:[.028,.47,.94,[[1,1,0],[2,.14,1],[3,.29,2.2],[4.01,.055,4],[5,.071,4.4],[1.002,.32,.21]]],
 air:[.145,.45,.34,[[1,1,0],[2,.14,.45],[3,.065,.44],[4,.031,0],[1.005,.2,.24]]],
 pad:[.36,.68,.16,[[1,1,0],[1.004,.44,.03],[.997,.35,0],[2,.19,.12],[3,.087,.16]]],
 bass:[.022,.28,1.23,[[1,1,0],[2,.52,.38],[3,.25,1.1],[4,.08,2.9],[5,.08,4]]]
}
function tone(inst,p,len){
 let id=[inst,p,len.toFixed(2)].join(':')
 if(cache.has(id))return cache.get(id)
 let [atk,release,dec,partials]=voices[inst],f=hz(p),n=Math.ceil((len+release)*R),a=new Float32Array(n)
 for(let [mult,g,d] of partials){
  let z=2*Math.cos(TAU*f*mult/R),y=0,x=-Math.sin(TAU*f*mult/R),e=g,fall=Math.exp(-(dec+d)/R)
  for(let j=0;j<n;j++){let v=z*y-x;x=y;y=v;a[j]+=e*v;e*=fall}
 }
 for(let j=0;j<n;j++){
  let t=j/R,env=Math.min(1,t/atk,Math.max(0,(len+release-t)/release))
  a[j]*=env*env*(3-2*env)*(inst=="ep"? .9+.1*Math.cos(TAU*3.1*t):1)
 }
 // Gentle vibrato on sustained voices and a short, filtered finger attack on plucks.
 if(inst==='bow'||inst==='flute'){
  let src=a.slice(),speed=(inst=='flute'?4.8:4.25)+.24*Math.sin(p)
  for(let j=0;j<n;j++){
   let t=j/R,k=j+(inst==='flute'?3.7:2.5)*Math.sin(TAU*speed*t+p)*Math.min(1,t*2.3)
   let i=Math.floor(k)
   if(i>=0&&i<n-1)a[j]=(src[i]+(src[i+1]-src[i])*(k-i))*(.955+.045*Math.sin(TAU*speed*t+.3*p))
  }
 }
 if(inst==='nylon'||inst==='harp'||inst==='velvet'){
  let y=0,z=0
  for(let j=0;j<Math.min(n,4900);j++){
   let t=j/R,w=rand()-.5;y+=(w-y)*.27;z+=(w-z)*.055
   a[j]+=(y-z)*(inst==='nylon'?.41:.14)*Math.min(1,j/100)*Math.exp(-t*54)
  }
 }
 cache.set(id,a);return a
}
function note(at,k,len,vel,inst,pan=0){
 let scale=[0,2,4,5,7,9,11],v=k-1,p=key+12*Math.floor(v/7)+scale[(v%7+7)%7]
 let s=Math.round(at*unit*R),a=tone(inst,p,len*unit)
 vel*=.94+.12*rand()
 events.push([+at.toFixed(3),p,len,+vel.toFixed(3),inst,pan])
 let l=Math.sqrt(1-pan)*vel,r=Math.sqrt(1+pan)*vel
 for(let j=0;j<a.length;j++){
  let i=j+s
  if(i>=N){if(!loop)break;i-=N}
  L[i]+=l*a[j];H[i]+=r*a[j]
 }
}
function begin(seconds,k,pulse,isLoop=true){
 key=k;unit=pulse;N=Math.round(seconds*R);loop=isLoop;L=new Float32Array(N);H=new Float32Array(N);events=[];cache.clear()
}
function finish(name){
 // stereo pre-delay, diffusion and three quiet tempo taps, carrying tails through the loop
 let A=L.slice(),C=H.slice()
 for(let j=0;j<38;j++){
  let d=j<3?unit*[1.5,3,4.5][j]:.026+.011*j+rand()*.018+j*j*.00068
  let g=j<3?[.078,.047,.028][j]:.066*Math.exp(-d*2.4)*(j%3==0?-1:1)
  let n=Math.round(R*d),m=n+Math.round((rand()-.5)*.018*R)
  for(let i=0;i<N;i++){
   if(i>=n||loop)L[i]+=g*C[i<n?N+i-n:i-n]
   if(i>=m||loop)H[i]+=g*A[i<m?N+i-m:i-m]
  }
 }
 let power=0,peak=0
 for(let i=0;i<N;i++){
  let fade=loop?1:Math.min(1,(N-1-i)/(.55*R))
  L[i]*=fade;H[i]*=fade
  power+=L[i]**2+H[i]**2;peak=Math.max(peak,Math.abs(L[i]),Math.abs(H[i]))
 }
 let gain=Math.min(.80/peak,(loop?.079:.097)/Math.sqrt(power/(2*N)))
 let w=Buffer.alloc(44+N*4);w.write("RIFF");w.writeUInt32LE(w.length-8,4);w.write("WAVEfmt ",8);w.writeUInt32LE(16,16);w.writeUInt16LE(1,20);w.writeUInt16LE(2,22);w.writeUInt32LE(R,24);w.writeUInt32LE(R*4,28);w.writeUInt16LE(4,32);w.writeUInt16LE(16,34);w.write("data",36);w.writeUInt32LE(N*4,40)
 for(let i=0;i<N;i++){w.writeInt16LE(Math.round(L[i]*gain*32767),44+i*4);w.writeInt16LE(Math.round(H[i]*gain*32767),46+i*4)}
 fs.writeFileSync(dir+name+'.wav',w)
 fs.writeFileSync(dir+name+'.json',JSON.stringify({rate:R,samples:N,pulseSeconds:unit,loop,notes:events}))
 console.log(name,N/R,events.length)
}
// chord bass and upper voicings, diatonic degrees
const chords={
 I:[-6,1,3,5,9], E:[-4,1,3,5,8], F:[-3,1,4,6,8], G:[-2,0,2,5,9],
 a:[-1,1,3,5,10], d:[-5,2,4,6,8], e:[-4,0,3,5,7], S:[-2,2,4,5,8],
 T:[-6,3,5,8,10], B:[-7,2,5,7,9], J:[-3,1,3,6,8]
}

// New timbres. The upper partials of the nylon strings decay faster than the body.
// Tune the string chorus by register so long notes do not share an identical beat.
Object.assign(voices,{
 nylon:[.0035,.3,2.32,[[1,1,0],[2.0003,.54,1.6],[3.0016,.33,2.4],[4.004,.113,4],[5.008,.055,3],[6.014,.10,7],[7.022,.087,9],[9.05,.05,14],[1.003,.14,2]]],
 velvet:[.016,.53,1.31,[[1,1,0],[.998,.32,.04],[2.001,.36,1],[3.003,.18,1.1],[4.006,.07,2],[5.011,.042,5]]],
 tine:[.021,.67,1.10,[[1,1,0],[1.002,.25,.14],[2,.092,1],[3,.225,3.1],[4.01,.039,4],[5.01,.06,5]]],
 bow:[.29,.76,.17,[[1,.72,0],[.996,.35,0],[1.006,.31,.06],[2,.3,.13],[2.007,.17,.1],[2.99,.131,.2],[3.017,.084,.3],[4.004,.067,.17],[5.022,.055,.54],[6,.037,.5]]],
 flute:[.092,.29,.42,[[1,1,0],[2,.11,.63],[3,.039,.44],[1.005,.11,.21]]],
 mallet:[.006,.23,4.19,[[1,1,0],[1.002,.19,1],[2,.09,3],[3.994,.169,14],[6.15,.049,22]]]
})
// Diatonic scale, 1=tonic, 8=octave, a=third above octave. One character per eighth.
const rows=s=>s.trim().split(/\s+/)
const groves=rows(`
5.6.8..a ..9.7.5. 6..5.3.. ....2.3.
4.6..8.9 a..8..5. .6.4.2.. 5.......
..8.6..5 .7.5..3. 6.8.9.a. ..9.5...
4..6..8. 9.a..8.6 5..2.3.2 1.......
..a..8.6 5.3..... 4..6.8.. 7...5.7.
8.6..5.3 ....2.4. 6..8..9. 7.......
5..6.8.a 9..7.5.. .6.8..a. c...9...
8.6.4..6 5..3..5. 6.4.2..3 5.......
`)
const tide=rows(`
..5.68 a...9. 8.6..5 3.....
.4.68. 9..7.5 6...4. 5.....
a..c.a 9.78.. .6.5.. 3...2.
4.6.8. ..a..8 9.7..5 8.....
...... ...3.5 6..8.. 7...5.
.8.9.a c...a. 8.69.. 7.....
.6.8.a 5..3.. .4..6. 9.87..
8..a.c d..c.a .9..7. 5.....
..5.68 a.9..7 8..6.5 ...3..
4.6..8 5...3. 2..4.. 5.....
`)
const cloud=rows(`
8...ac ..b.9. a..8.. 6.....
..5.6. 8..9.. a..... 9...7.
6..8.a .c..a. 9..7.. 5.....
.4..6. 8...9. 5..3.. ......
3...5. 6..4.. 2...4. 5.....
..8..9 a..c.. d...c. a..8..
..6.8. 9...7. 8..a.. c.....
a..8.6 .5..3. 4..6.. 9...7.
8..... ..5..6 8..9.. 5.....
`)
const pages=rows(`
..3..5.. 6.....5. .4.3.2.. ........
..5.6..8 .7...5.. ..2..4.. 3.......
...8.6.. 5..3.... ..4.6..8 7.......
6..5..3. ....2.3. 4..6.2.. 5.......
..3..5.6 8...5... ..4..3.. 2.......
5.6.8... a..8..5. 4..2.... ........
`)
const route=rows(`
5.6.8..a ...9..7. 6...5..3 5.......
5.6..8.a 7..5..3. 6.8..a.. .9..7.5.
6..8.6.4 5.3..1.. .2.4.6.8 7...5...
5..6.8.. a...9..7 6...5.3. ..2..5..
6..8.9.. a....8.. 6.4.2... 5.......
8...a..c d...c... ..d.c..a 9.......
5.6.8..a c..a.8.. 9..6..4. 7...5...
6...8..9 a...8..5 4..6.9.7 8.......
`)
function play(id,root,tempo,meter,prog,score){
 const tick=30/tempo,total=score.length,final=id=='journey'
 prog=prog.replaceAll(' ','')
 if(total!=prog.length||score.some(s=>s.length!=meter))throw Error(id+' '+total+'/'+prog.length+score.filter(s=>s.length!=meter))
 begin(total*tick*meter+(final?3.4:0),root,tick,!final)
 for(let i=0;i<total;i++){
 let section=Math.floor(i/8), start=i*meter, q=chords[prog[i]], [low,a,c,e,g]=q
 let style=final?(i<4?'book':i<12?'forest':i<20?'ocean':i<28?'sky':'book'):id
 let tree=style=='forest',sea=style=='ocean',high=style=='sky',book=style=='book'
 let ebb=(!final&&((section==2&&i%8<4)||i>=total-2))||(final&&(i<3||i>=28))
 let power=(ebb?.78:1)*(final&&i>=20&&i<28?1.11:1)
 let put=(t,k,d,v,inst,pan=0)=>note(start+t,k,d,power*v,inst,pan)
 let bass=low>=-2?low-7:low
 const arp=(time,list,span,v,voice)=>list.forEach((k,j)=>put(time+.051*j,k,span,v*(1-.09*j),voice,-.39+.22*j))
 const pluck=(t,k,v,pan)=>put(t+.014*rand(),k,1.83,v,'nylon',pan)
 if(final&&i===31){
  arp(.05,[-13,-6,-2,3,5,9],7,.112,'velvet')
  arp(.27,[-6,-2,3,5],7.1,.053,'bow')
  put(.36,8,6,.184,'velvet',.11);put(2.4,12,3.8,.061,'harp',.43)
  put(4.64,8,4.3,.082,'nylon',-.3);continue
 }
 if(!book||i%2==0)put(0,bass,meter*.75,book?.068:.149,tree?'nylon':'bass',-.04)
 if(tree){
  pluck(0,a,.128,-.38)
  pluck(1.11,e,.104,.29)
  if(!ebb)arp(2.02,[c,e],1.32,.073,'nylon')
  if(i%2==0)pluck(3.13,g,.064,.41)
  if(i%4!=3){
   put(4,bass+4,2.34,.11,'nylon',-.25)
   pluck(5.12,c,.081,.32)
   if(!ebb)pluck(6.04,e,.093,-.32)
   if(i%2)pluck(7.14,a,.067,.29)
  }
  if(i%4==3)arp(4.1,[a,c,e],2.68,.062,'velvet')
  if(!ebb)for(let t of [2.08,6.07]){
   put(t,-5,.38,.087,'mallet',.22)
   for(let l=0;l<5400;l++){
    let idx=Math.floor((start+t)*tick*R)+l, r=(rand()-.5)*.064*Math.sin(Math.PI*l/5400)**2*Math.exp(-l*.00048)
    L[idx]+=.64*r; H[idx]+=r
   }
  }
 }else if(sea){
  let wave=meter/6
  arp(0,[a,c,e],4.6,.071,'tine')
  for(let [t,k] of [[.13,a],[1,c],[2,e],[3.07,g],[4,e],[5,c]]){
   if((ebb&&t>2)||(t==5&&i%3==0))continue
   put(t*wave,k,2.06,.082+(t==3.07?.014:0),'harp',Math.sin(i*.78+t*.61)*.55)
  }
  if(i%2==1&&!ebb)put(3*wave,bass+4,2.1,.091,'bass')
  if(i%4==3)put(4.32*wave,g,2.07,.053,'bell',.45)
 }else if(high){
  arp(.02,[a,c,e],meter*.89,.044,'bow')
  if(!ebb||i%2==0){
   put(.09,a,3.8,.106,'velvet',-.43)
   put(2.06,c,3,.088,'velvet',.21)
   put(3.14,e,2.63,.079,'harp',.42)
   if(i%3==1)put(4.23,g,2.95,.058,'bell',-.45)
  }
 }else{
  let ac=final?.082:.068
  put(.06,bass,4.5,ac*.88,'velvet',-.14)
  arp(.23,[a,c,e],3.5,ac,'velvet')
  if(i%2==0||i%4==3){
   pluck(4.09,c,.059,-.4)
   pluck(5.21,e,.048,.32)
   if(i%4!=3)put(6.18,g,2.2,.047,'harp',.4)
  }
 }
 if(!ebb&&(sea||tree&&section==1||final&&i>=24))arp(.02,[a,c,e],meter*.94,high?.035:.046,'pad')
 let lead=tree?(section%2?'velvet':'mallet'):sea?(section==2?'velvet':'tine'):high?'flute':'velvet'
 if(final&&i>=24)lead='velvet'
 let line=score[i]
 for(let j=0;j<meter;j++){
  if(line[j]=='.')continue
  let k=parseInt(line[j],16),n=j+1
  while(n<meter&&line[n]=='.')n++
  let d=Math.min(n-j,high?5.5:book?4:3.2)
  let vel=(tree?.19:sea?.174:high?.118:.148)*(k>=12?.78:1)*(j%2?.9:1)
  let offset=.012+.028*rand()+(tree&&j%2?.103:0)+(book?.046:0)
  put(j+offset,k,d*.89,vel,lead,.075)
  if(tree&&lead=='mallet')put(j+.054,k-7,1.9,.069,'velvet',-.17)
  if(sea&&j==0&&i%4==0)put(j+.065,k,2.8,.045,'bell',-.4)
  if(high&&i%2==0&&j==0)put(j+.035,k,3.21,.07,'velvet',-.28)
  if(final&&i>=20&&i<28)put(j+.02,k-7,d,.089,'bow',-.18)
 }
 if(!ebb&&i%4==3&&line.endsWith('...')&&i<total-1){
  put(meter-2.05,e,1.34,.085,sea?'tine':'harp',.42)
  put(meter-.96,c,1.39,.068,'nylon',-.36)
 }
 }
 finish(id)
}
play('forest',62,76,8,'IBae FEdG JeaG FadI aeFG Ja dG IBaG FEdS',groves)
play('ocean',60,70,6,'IEae FGdS TBaE JaGI FeaG JT dS aeFG ITdG IeaE JEdS',tide)
play('sky',60,64,6,'ISe a JI EG FadS JIEe aFdG ITe a FGTI ae dG IJIS',cloud)
play('book',60,60,8,'Ia dS IBdI FeJG ae dS IaFd IE dG',pages)
play('journey',60,74,8,'IEaG IeaG FEdG IEaG JEdS IGaG ITdG JaGT',route)


