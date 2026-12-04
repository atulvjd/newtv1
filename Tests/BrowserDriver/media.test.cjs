const assert = require('node:assert/strict');
const fs = require('node:fs');
const vm = require('node:vm');
const {randomUUID} = require('node:crypto');

(async () => {
  let receive, posted, plays = 0, pauses = 0, clicks = 0;
  const documentID = randomUUID();
  const player = {paused:false, ended:false, duration:120, currentTime:12,
    play() { plays++; this.paused=false; }, pause() { pauses++; this.paused=true; }};
  const context = vm.createContext({
    crypto:{randomUUID}, Date, setTimeout:()=>1, clearTimeout:()=>{},
    location:{hostname:'www.youtube.com'},
    document:{title:'A video', querySelectorAll:()=>[player], querySelector:()=>({click(){clicks++;}})},
    __newtDriver:{snapshot:session=>({session,document:documentID})},
    chrome:{scripting:{executeScript:async ({func,args=[]})=>func ? [{result:await func(...args)}] : []},
      runtime:{id:'test',onMessage:{addListener(){}},connectNative:()=>({
        onDisconnect:{addListener(){}}, onMessage:{addListener(fn){receive=fn;}},
        postMessage(value){posted=value;}, disconnect(){}
      })}, tabs:{onRemoved:{addListener(){}}}}
  });
  vm.runInContext(fs.readFileSync('browser-extension/background.js','utf8'), context);
  await vm.runInContext('connect(7)',context);
  assert.equal(posted.media.title,'A video');
  assert.equal(posted.media.position,12);
  assert.equal(posted.media.playing,true);
  assert.match(posted.media.updatedAt, /T\d{2}:\d{2}:\d{2}Z$/);
  const command = operation => ({mediaCommand:{session:posted.session,document:documentID,operation,expiresAt:new Date(Date.now()+4000).toISOString()}});
  await receive(command('toggle')); assert.equal(pauses,1);
  await receive(command('toggle')); assert.equal(plays,1);
  const seek = command('seek'); seek.mediaCommand.position=999;
  await receive(seek); assert.equal(player.currentTime,120);
  await receive(command('next')); assert.equal(clicks,1);
  const stale = command('toggle'); stale.mediaCommand.document=randomUUID();
  await receive(stale); assert.equal(pauses,1);
  const expired = command('toggle'); expired.mediaCommand.expiresAt=new Date(0).toISOString();
  await receive(expired); assert.equal(pauses,1);
  context.location.hostname='example.com';
  await receive(command('next')); assert.equal(clicks,1);
  await receive(command('pause')); assert.equal(pauses,2);
  await receive(command('play')); assert.equal(plays,2);
  console.log('PASS browser media metadata, playback, seek bounds, YouTube and stale command rejection');
})().catch(error=>{console.error(error);process.exitCode=1;});
