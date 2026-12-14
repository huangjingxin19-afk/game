const fs=require('fs')
const tracks=fs.readFileSync('曲目与检测.csv','utf8').trim().split(/\r?\n/).slice(1).map(x=>x.split(','))
let page=`<!doctype html><html lang="zh-CN"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1"><title>纸间折影 · 后半程</title><style>
body{background:#fff4dd radial-gradient(#eadfc8 1px,transparent 1px) 0 0/22px 22px;color:#504237;font:16px/1.5 system-ui;margin:auto;max-width:780px;padding:26px 18px 70px}header,article{background:#fffdf1;border:2px solid #584c42;box-shadow:0 4px #ad9b83;padding:16px 20px;margin:16px 0}h1{font-size:26px;letter-spacing:3px;margin:6px 0}h2{font-size:19px;margin:0}small{color:#675443}header{background:#c5e2cd}audio{width:100%;margin:12px 0 2px;height:40px}button{background:#faf0d3;color:inherit;border:1px solid #685846;padding:7px 13px;cursor:pointer;float:right;margin:0 0 6px 8px;font:inherit;font-size:14px}button:hover{background:#d2e8df}article{border-left:8px solid var(--ink)}@media(max-width:500px){button{float:none;margin:0 0 8px}article{padding:13px}}
</style><small>纸间折影　 /　原声试听　04</small><h1>林间、潮声与云端</h1>
<header><h2>五首连听 · 01:21</h2>每 15 秒换一首，最后一段保留终曲的收尾。<audio controls preload="none" src="data:audio/mpeg;base64,${fs.readFileSync('Listen/五首连听.mp3').toString('base64')}"></audio></header>
<p>前四首自动循环。点击「听循环接缝」从末尾 6 秒开始听，留意回到开头时的衔接。</p>`
tracks.forEach(([file,name,scene,style,loop,d],i)=>{
let dur=Math.round(+d)
page+='<article style="--ink:'+['#7d9a68','#71a5ae','#afa3c2','#c9a577','#dc956e'][i]+'">'+(i<4?'<button>听循环接缝</button>':'')+'<h2>0'+(i+1)+'　'+name+'</h2><small>'+scene+'　·　'+style+'　·　1:'+String(dur-60).padStart(2,'0')+'</small><audio controls preload="none" '+(i<4?'loop':'')+' src="data:audio/ogg;base64,'+fs.readFileSync(file).toString('base64')+'"></audio></article>'})
fs.writeFileSync('试听.html',page+`<script>
document.addEventListener('play',e=>document.querySelectorAll('audio').forEach(a=>{if(a!==e.target)a.pause()}),true)
for(const b of document.querySelectorAll('button'))b.onclick=()=>{const a=b.parentElement.querySelector('audio');function seek(){a.currentTime=a.duration-6}if(a.readyState)seek();else a.addEventListener('loadedmetadata',seek,{once:true});a.play().catch(()=>b.textContent='请用支持 OGG 的浏览器打开')}
</script></html>`)
