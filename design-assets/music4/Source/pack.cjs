const fs=require('fs'),run=require('child_process').execFileSync,ff=process.env.FFMPEG||'ffmpeg'
const tracks=[
['forest','林间午后','森林 06–10','拨弦与木琴',0],
['ocean','远方的潮声','海洋 16–20','电钢琴与竖琴',8*180/70],
['sky','云的彼端','天空 26–30','弦乐、气声与轻钟',0],
['book','纸页收藏室','图鉴','弱音钢琴与轻拨弦',16],
['journey','折影旅程','最终通关后','三章主题回顾',86]]
const args=[],parts=[],seq=[]
const csv=['文件,曲名,场景,音色,循环,秒,解码采样帧,循环边界相邻差,最大相邻差,响度LUFS,真峰值dBTP']
for(let [i,[id,name,scene,style,off]] of tracks.entries()){
 let loop=i<4,infile='Masters/'+id+'.wav',game='Game/'+(loop?'bgm_':'')+id+(i<3?'_b':'')+'.ogg',out='Listen/'+name+'.mp3'
 let tag=['-metadata','title='+name,'-metadata','album=纸间折影 · 第四批','-metadata','track='+(i+1)]
 run(ff,['-v','error','-y','-i',infile,'-c:a','libvorbis','-q:a','6',...tag,game,'-b:a','224k',...tag,out])
 let raw=run(ff,['-v','error','-i',game,'-f','f32le','-'],{maxBuffer:64000000}),f=new Float32Array(raw.buffer,raw.byteOffset,raw.length/4)
 let max=0,seam=Math.max(Math.abs(f[0]-f.at(-2)),Math.abs(f[1]-f.at(-1)))
 for(let j=2;j<f.length;j++)max=Math.max(max,Math.abs(f[j]-f[j-2]))
 let log=require('child_process').spawnSync(ff,['-hide_banner','-nostats','-i',game,'-af','ebur128=peak=true:framelog=verbose','-f','null','-'],{encoding:'utf8'}).stderr
 let info={input_i:log.match(/I:\s+([-\d.]+) LUFS/)[1],input_tp:log.match(/Peak:\s+([-\d.]+) dBFS/)[1]}
 let original=require('../Masters/'+id+'.json')
 if(original.samples!==f.length/2||!max||seam>max)throw Error(id+' length '+f.length/2+' '+original.samples)
 let row=[game,name,scene,style,loop?'是':'否',(f.length/96000).toFixed(3),f.length/2,loop?seam.toFixed(6):'',max.toFixed(5),info.input_i,info.input_tp]
 console.log(row.join(' '));csv.push(row.join(','))
 args.push('-ss',''+off,'-t',loop?'15': '23','-i',infile)
 parts.push('['+i+']afade=t=in:d='+(i===0?.06:.8)+(loop?',afade=t=out:st=13.8:d=1.2':'')+'[a'+i+']')
 seq.push('[a'+i+']')
}
fs.writeFileSync('曲目与检测.csv','\ufeff'+csv.join('\r\n'))
run(ff,['-v','error','-y',...args,'-filter_complex',parts.join(';')+';'+seq.join('')+'concat=n=5:v=0:a=1','-b:a','224k','Listen/五首连听.mp3'])
fs.writeFileSync('Source/list.json',JSON.stringify(tracks))
