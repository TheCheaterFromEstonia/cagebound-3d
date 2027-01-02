const $=id=>document.getElementById(id)
const themeKey='cagebound.theme'
function applyTheme(mode){
  document.documentElement.dataset.theme=mode
  $('theme').textContent=mode==='dark'?'☀  Light mode':'☾  Dark mode'
}
let theme='dark'
try{if(localStorage.getItem(themeKey)==='light')theme='light'}catch{}
applyTheme(theme)
$('theme').onclick=()=>{
  theme=theme==='dark'?'light':'dark'
  applyTheme(theme)
  try{localStorage.setItem(themeKey,theme)}catch{}
}
let current,selected,signature='',latest=''
const proof=location.hash.match(/^#proof-([a-z0-9-]+)$/)?.[1]
let feedKey='',filter='All'
function renderFeed(){
  const items=[
    ...(current.updates||[]).map(x=>({...x,kind:'Work',text:x.task})),
    ...current.frames.map(x=>({...x,kind:'Godot',text:x.stage})),
    ...current.events.map(x=>({...x,kind:'Decisions',text:x.action+' · '+x.option,detail:x.title}))
  ].sort((a,b)=>Date.parse(b.at)-Date.parse(a.at))
  const key=filter+JSON.stringify(items)
  if(key===feedKey)return
  feedKey=key
  const feed=$('feed')
  const top=feed.scrollTop
  const height=feed.scrollHeight
  const visible=items.filter(x=>filter==='All'||filter===x.kind||(filter==='Pictures'&&x.id))
  feed.replaceChildren(...visible.map(item=>{
    const node=el('div','','story')
    const meta=el('div','','byline')
    meta.append(el('b',item.kind==='Work'?'Astra':item.kind),el('small',date(item.at)+(item.build?' · '+item.build:'')))
    node.append(meta,el('div',item.text))
    if(item.detail)node.append(el('small',item.detail))
    if(item.note)node.append(el('p',item.note))
    if(item.id){
      const link=el('a','')
      link.href='/'+item.id+'.png';link.target='_blank';link.rel='noopener'
      const img=el('img','')
      img.src=link.href;img.alt=item.text;img.loading='lazy'
      link.append(img);node.append(link)
    }
    return node
  }))
  if(!visible.length)feed.append(el('p','No updates in this category yet.'))
  if(top>5)feed.scrollTop=top+feed.scrollHeight-height
}
for(const btn of $('filters').children)btn.onclick=()=>{
  filter=btn.textContent
  for(const other of $('filters').children)other.setAttribute('aria-pressed',String(btn===other))
  $('feed').scrollTop=0
  renderFeed()
}
$('jump').onchange=e=>{
  if(e.target.value)$(e.target.value)?.scrollIntoView({block:'start'})
  e.target.value=''
}
function el(tag,txt,cls=''){
  const node=document.createElement(tag)
  node.className=cls
  node.textContent=txt
  return node
}
const date=t=>new Date(t).toLocaleString()
const age=t=>Date.now()-Date.parse(t)>3600000?' · stale (>1h)':''
function show(frame){
  if(!frame)return
  $('full').href='/'+frame.id+'.png'
  if($('hero').src!==$('full').href) $('hero').src=$('full').href
  $('meta').textContent=frame.stage+' · '+frame.build+' · '+date(frame.at)+age(frame.at)
}
function renderCard(c){
  const events=current.events.filter(e=>e.card===c.id)
  const last=events.at(-1)
  const article=el('article','')
  article.append(el('small',c.area+'   /   '+(last?last.action+' · '+last.option:'Awaiting decision')),el('h3',c.title))
  const grid=el('div','','options')
  c.options.forEach(([name,desc,metric,unit],i)=>{
    const label=el('label','')
    const radio=el('input','')
    radio.type='radio';radio.name=c.id;radio.value=name
    radio.checked=last?.option===name
    label.append(radio,el('b',name))
    const sample=el('div','','mock '+c.id+' v'+i+(c.id==='score-2'?' score-1':''))
    if(c.id==='guard-1')sample.append(el('b',i?'−2% chip':'0 HP lost'),el('span','Posture ↓'))
    if(['hud-1','type-1','camera-1','score-1'].includes(c.id)){
      const source=current.frames.find(f=>f.stage==='Opening guard')
      if(source){
        const img=el('img','');img.src='/'+source.id+'.png';img.alt=''
        sample.append(img)
      }
      if(c.id==='score-1'){
        const strip=el('strong','')
        strip.append(el('em','PLAYER'),el('b','1:00  R1'),el('em','VARGA'))
        if(i)strip.append(el('span','BANTAMWEIGHT'))
        sample.append(strip)
      }else if(c.id!=='camera-1')sample.append(el('strong',c.id==='hud-1'?'PLAYER   1:00   VARGA':'VARGA'))
    }
    if(c.id==='score-2'){
      const kits=el('div','','kits')
      kits.append(el('span',''),el('span',''))
      const strip=el('strong','')
      strip.append(el('em','PLAYER'),el('b','1:00  R1'),el('em','VARGA'),el('span','BANTAMWEIGHT'))
      sample.append(kits,strip)
    }
    if(c.id==='crowd-1')for(let j=0;j<33;j++)sample.append(el('i','',i||[3,4,8,13,14,15,27,28].includes(j)?'up':''))
    if(metric)sample.append(el('b',metric),el('span',unit))
    if(['mix-1','impact-1'].includes(c.id)){
      const audio=el('audio','')
      audio.controls=true;audio.preload='metadata'
      audio.src='/'+c.id+'-'+(i?'b':'a')+'.wav?v=2'
      audio.setAttribute('aria-label','Play '+name)
      audio.onplay=()=>document.querySelectorAll('audio').forEach(other=>{
        if(other!==audio){other.pause();other.currentTime=0}
      })
      const source=c.id==='mix-1'?'CROWD ONLY':'STRIKES ONLY'
      label.append(el('small',source+' · '+(i?'B':'A')+' · 5s'),audio,el('div',desc))
    }else label.append(sample,el('small',(metric?'Proposal ':'Mockup ')+(i?'B':'A')),el('div',desc))
    grid.append(label)
  })
  const note=el('textarea','')
  note.placeholder='Feedback for Astra · required for revisions'
  note.maxLength=1500;note.setAttribute('aria-label',c.title+' feedback')
  const row=el('div','','actions'),msg=el('small','')
  for(const action of ['Approve','Reject','Revise']){
    const button=el('button',action)
    button.onclick=async()=>{
      const option=grid.querySelector(':checked')?.value
      if(!option||action==='Revise'&&!note.value.trim()){msg.textContent='Choose an option and include a note for revisions.';return}
      button.disabled=true
      try{
        const r=await fetch('/decision',{method:'POST',headers:{'X-Panel':current.token,'Content-Type':'application/json'},
          body:JSON.stringify({card:c.id,option,action,note:note.value,revision:events.length})})
        if(!r.ok)throw Error('Refresh to check the latest decision.')
        note.value=''
        await refresh()
      }catch(e){msg.textContent='Save unconfirmed. '+e.message}
      finally{button.disabled=false}
    }
    row.append(button)
  }
  if(c.id==='impact-1')article.append(el('p','Jab → hook → body punch → kick. Same timing, different takes.'))
  if(c.supersedes)article.append(el('small','Revised proposal · previous feedback saved in the log'))
  article.append(grid,el('p','Astra recommends '+c.options[0][0]+' · '+c.why),note,row,msg)
  article.dataset.version=events.length
  article.id=c.id
  return article
}
// The sheet holds five Godot scorebug crops from one 1920 × 1080 camera.
function fontComparison(card,article,last,previous){
  const grid=article.querySelector('.options')
  const note=article.querySelector('textarea')
  const actions=article.querySelector('.actions'), message=actions.nextElementSibling
  const approve=actions.firstChild
  const labels=[...grid.children]
  const radios=labels.map(l=>l.querySelector('input'))
  const saved=last?.action==='Approve'?last.option:null
  const crop=i=>{
    const clip=el('span','','font-crop sample-'+i)
    const sheet=el('img','')
    sheet.alt=''
    sheet.src='/'+card.sheet+'.png'
    clip.append(sheet)
    return clip
  }
  const header=el('div','','font-header')
  header.append(el('h2','Choose a scorebug font'),el('small','GODOT   /   72% BACKGROUND OPACITY'))
  const status=el('div','','font-state')
  status.setAttribute('role','status')
  status.textContent=saved?'✓ Saved · '+saved:last?last.action+' · '+last.option:'Preview all five, then approve your favorite. The menu font stays separate.'
  const body=el('div','','font-layout')
  const preview=el('div','','font-preview'), detail=el('div','','font-detail')
  const field=el('div','','font-field'), arena=el('img','')
  arena.src='/art-fight.webp'
  arena.alt='Harbor Fight League with a translucent dark scorebug'
  const zoom=el('div','','font-zoom')
  const title=el('b',''), weight=el('small','')
  const caption=el('p','','font-copy')
  detail.append(title,weight)
  field.append(arena)
  note.placeholder='Optional feedback on lettering or transparency'
  if(previous)note.value=previous.querySelector('textarea').value
  preview.append(field,zoom,detail,caption,note,actions,message)
  const update=()=>{
    const i=radios.findIndex(r=>r.checked)
    const [name,desc,style]=card.options[i]
    field.replaceChildren(arena,crop(i))
    zoom.replaceChildren(crop(i))
    title.textContent=name
    weight.textContent=style+(i===1?'   ·   Astra’s pick':'')
    caption.textContent=desc
    approve.disabled=saved===name&&!note.value.trim()
    approve.textContent=saved===name?(approve.disabled?'✓ Approved':'Update feedback'):(saved?'Switch to ':'Approve ')+name
  }
  grid.setAttribute('role','radiogroup')
  grid.setAttribute('aria-label',card.title)
  labels.forEach((label,i)=>{
    const name=card.options[i][0]
    const row=el('span','','font-row')
    row.append(radios[i],el('b',name),el('small',name===saved?'✓ Saved':i===1?'Recommended':card.options[i][2]))
    label.replaceChildren(row,crop(i))
    radios[i].onchange=update
  })
  if(!last)radios[1].checked=true
  note.oninput=update
  article.className='font-picker'
  body.append(grid,preview)
  article.replaceChildren(header,status,body)
  update()
}

function formatAnswers(events){
  const latest=new Map()
  for(const entry of events)latest.set(entry.card,entry)
  if(!latest.size)return ''
  const sections=['CAGEBOUND — Design decisions']
  for(const entry of latest.values()){
    const title=entry.card==='menu-style-1'?'Menu style only · keep the dark broadcast fight HUD':entry.title
    const lines=[title,'- '+entry.action+' — '+entry.option]
    if(entry.note)lines.push('  '+entry.note.replaceAll('\n','\n  '))
    sections.push(lines.join('\n'))
  }
  return sections.join('\n\n')
}
let batch=null
function showBatch(){
  const ready=Number.isInteger(current.copied)
  const pending=ready?current.events.slice(current.copied):[]
  const count=new Set(pending.map(e=>e.card)).size
  batch=count?{end:current.events.length,at:pending.at(-1).at,text:formatAnswers(pending)}:null
  $('answer-text').value=batch?.text||''
  $('answer-preview').hidden=!batch
  $('copy-answers').disabled=!batch
  $('copy-answers').textContent=count?'Copy new answers ('+count+')':'Copy new answers'
  $('copy-message').textContent=!ready?'Waiting for the updated panel server.':
    count?'Only the latest answer per changed choice will be copied.':'No new answers. Previous decisions are saved below.'
}
async function rememberCopy(snapshot){
  try{
    const result=await fetch('/copied',{method:'POST',headers:{'X-Panel':current.token,'Content-Type':'application/json'},
      body:JSON.stringify({end:snapshot.end,at:snapshot.at})})
    if(!result.ok)throw Error()
    await refresh()
    if(!batch)$('copy-message').textContent='Copied. Paste into chat. No new answers left.'
  }catch{
    $('copy-message').textContent='Copied, but the panel could not save your place. The same answers may reappear.'
    $('copy-answers').disabled=!batch
  }
}
$('copy-answers').onclick=async()=>{
  const snapshot=batch
  if(!snapshot)return
  $('copy-answers').disabled=true
  try{
    await navigator.clipboard.writeText(snapshot.text)
  }catch{
    $('copy-answers').disabled=!batch
    $('answer-preview').open=true
    $('answer-text').focus()
    $('answer-text').select()
    $('copy-message').textContent='Press Ctrl+C to copy the selected answers.'
    return
  }
  await rememberCopy(snapshot)
}
$('answer-text').oncopy=e=>{
  const field=e.target
  if(!batch||field.selectionStart!==0||field.selectionEnd!==field.value.length||!e.clipboardData)return
  e.clipboardData.setData('text/plain',batch.text)
  e.preventDefault()
  rememberCopy(batch)
}
async function refresh(){
  try{
    current=await (await fetch(proof?'/proof-state':'/state',{signal:AbortSignal.timeout(6000)})).json()
    if(proof){
      const card=current.cards.find(c=>c.id===proof)
      current.events=[]
      if(card){
        document.body.className='proof'
        document.body.replaceChildren(renderCard(card))
      }
      return
    }
    $('sync').textContent='Checked '+new Date().toLocaleTimeString()
    renderFeed()
    $('error').textContent=''
    $('git').textContent='cagebound-godot / local '+current.head
    $('task').textContent=current.report.task
    $('status').textContent='Reported '+date(current.report.at)+age(current.report.at)
    const frames=current.frames
    if(frames[0]?.id!==latest){
      latest=frames[0]?.id;selected=null
      $('film').replaceChildren(...frames.map(f=>{
        const b=el('button',''),img=el('img','')
        img.src='/'+f.id+'.png';img.loading='lazy';img.alt=f.stage
        b.append(img,el('small',f.stage));b.onclick=()=>{selected=f;show(f)}
        return b
      }))
    }
    show(selected||frames[0])
    const approved=new Map(current.events.map(e=>[e.card,e.action==='Approve']))
    const key=JSON.stringify([current.events,current.cards,current.copied])
    if(key===signature)return
    // A style approval closes the question, but its comparison gallery stays available.
    const gallery=current.cards.find(c=>c.id==='menu-style-1')
    const fonts=current.cards.find(c=>c.id==='score-font-1')
    current.cards=current.cards.filter(c=>!approved.get(c.id))
    const total=current.cards.length
    current.cards=current.cards.filter(c=>c!==gallery && c!==fonts)
    const typeHost=$('type-choice')
    if(fonts){
      const events=current.events.filter(e=>e.card===fonts.id)
      const prev=typeHost.firstElementChild
      if(!prev || +prev.dataset.version!==events.length || prev.dataset.card!==JSON.stringify(fonts)){
        const article=renderCard(fonts)
        article.dataset.card=JSON.stringify(fonts)
        fontComparison(fonts,article,events.at(-1),prev)
        typeHost.replaceChildren(article)
      }
    }else typeHost.replaceChildren()
    if(gallery){
      const {mount}=await import('./looks.js')
      const host=$('showcase')
      const events=current.events.filter(e=>e.card===gallery.id)
      const previous=host.firstElementChild
      if(!previous || +previous.dataset.version!==events.length || previous.dataset.card!==JSON.stringify(gallery)){
        const article=renderCard(gallery)
        article.dataset.card=JSON.stringify(gallery)
        mount(host,gallery,events,article,previous,current.frames)
      }
    }else $('showcase').replaceChildren()
    // The saved menu gallery above the queue loads asynchronously.
    if(!signature && location.hash==='#count'){
      requestAnimationFrame(()=>$('count').scrollIntoView({block:'start'}))
    }
    signature=key
    showBatch()
    const history=current.events.slice().reverse()
    $('log').replaceChildren(...history.map(e=>{
      const item=el('article','')
      item.append(el('small',date(e.at)+' · '+e.build),el('h3',e.action+' / '+e.option),el('div',e.title),el('p',e.note))
      return item
    }))
    if(!history.length)$('log').append(el('p','No decisions recorded yet. Approvals and revisions stay here.'))
    $('jump').length=1
    for(const node of [...$('cards').children]){
      if(!current.cards.some(c=>c.id===node.id))node.remove()
    }
    current.cards.forEach(c=>{
      const prev=$(c.id),events=current.events.filter(e=>e.card===c.id)
      $('jump').add(new Option(c.area,c.id))
      if(!prev)$('cards').append(renderCard(c))
      else if(+prev.dataset.version!==events.length||prev.dataset.card!==JSON.stringify(c))prev.replaceWith(renderCard(c))
      $(c.id).dataset.card=JSON.stringify(c)
    })
    $('jump').hidden=current.cards.length===0
    $('count').textContent='Design choices · '+total+' open'
    if(!current.cards.length){
      const empty=el('article','')
      if(fonts){
        const link=el('a','Compare the five scorebug fonts ↑')
        link.href='#type-choice'
        empty.append(link)
      }
      if(gallery){
        const link=el('a',approved.get(gallery.id)?'View or change your saved style ↑':'Review the 10 menu and UI styles ↑')
        link.href='#showcase'
        empty.append(el('p',''),link)
      }else if(!fonts)empty.append(el('h3','All caught up'),el('p','No decisions waiting. Your saved answers are in the decision log.'))
      $('cards').replaceChildren(empty)
    }
  }catch(e){$('error').textContent='Offline · launch Swarm Board.cmd to reconnect. Displayed data may be stale.'}
}
refresh()
if(!proof)setInterval(refresh,8000)
