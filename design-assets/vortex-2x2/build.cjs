const fs = require('node:fs')
const path = require('node:path')
const graph = JSON.parse(fs.readFileSync(process.argv[2], 'utf8'))
const goal = graph.findIndex(([cells]) => cells.join() === '25,26,31,39,40,45,46')
if (goal < 0) throw Error('Missing target')
let turns = 0, edges = 0
for (const [cells, moves] of graph) {
  if (cells.some(v => [14,15,20,21].includes(v % 36))) throw Error('Wet resting cell')
  for (const [to, n] of Object.values(moves)) {
    if (!graph[to]) throw Error('Unknown destination')
    if (n) turns++
    edges++
  }
}
function distance(allowTurn) {
  const dist = new Map([[0,0]])
  for (const [i,d] of dist) {
    if (i === goal) return d
    for (const [to,n] of Object.values(graph[i][1]))
      if ((allowTurn || !n) && !dist.has(to)) dist.set(to,d+1)
  }
  return Infinity
}
if (distance(true) !== 4 || distance(false) !== Infinity) throw Error('Check route')
console.log({states: graph.length, edges, turns, minimum: distance(true)})
const read = (p, enc='utf8') => fs.readFileSync(path.join(__dirname,p),enc)
const html = read('template.html')
  .replace('GOALID', String(goal))
  .replace('WATERDATA', () => read('water.js'))
  .replace('GRAPHDATA', () => JSON.stringify(graph))
  .replace('FONTDATA', read('../../game/ui_pixel/fonts/fusion-pixel-12px-proportional-zh_hans.otf','base64'))
  .replace('BGDATA', read('../../game/themes/ocean.png','base64'))
fs.writeFileSync(path.join(__dirname,'play.html'),html+'\n<!--'+read('../../game/ui_pixel/fonts/OFL.txt')+'-->\n')
