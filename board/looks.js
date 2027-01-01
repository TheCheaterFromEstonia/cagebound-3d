// Match every proposal to the same local game renders. No game state is changed.
const css=document.createElement('link')
css.rel='stylesheet'
css.href='/looks.css'
document.head.append(css)
const screens=['Main menu','Exhibition','Career','Settings','Credits','Fight HUD']
const num=i=>String(i+1).padStart(2,'0')
const art=name=>'<img alt="" draggable="false" class="pic '+name+'" src="/art-'+name+'.webp">'
const blue=art('blue'), red=art('red')
const faceoff=blue+red
const crest='<span class="crest">CB</span>'
const brand='<div class="brand">Cagebound</div>'
const league='Harbor Fight League'
const prompt='<div class="prompt">Enter &nbsp; Select &nbsp; &nbsp; ↑ ↓ &nbsp; Navigate</div>'
const menu='<div class="modes">'+['Exhibition','Career Mode','Settings','Credits'].map((m,i)=>
  '<span data-screen="'+(i+1)+'"><u>'+num(i)+'</u><b>'+m+'</b></span>').join('')+'</div>'
const heading='<div class="league">'+league+'</div>'
const event='<div class="event">Bantamweight <b>Player &nbsp; / &nbsp; Varga</b></div>'
const home=[
  brand+heading+'<div class="slash"></div>'+red+menu+prompt,
  crest+brand+heading+menu+faceoff,
  brand+heading+blue+menu+'<div class="serial">CB—01 &nbsp; / &nbsp; MMA</div>',
  '<div class="oct"></div>'+faceoff+brand+heading+menu,
  heading+brand+'<div class="issue">No. 01 &nbsp; ★ &nbsp; Fight edition</div>'+red+menu+'<div class="ticket">Admit one</div>',
  brand+heading+'<div class="scope"></div>'+red+menu+'<div class="readout">RED &nbsp; / &nbsp; 135 LB<br>VARGA &nbsp; &nbsp; +</div>',
  brand+menu+heading+'<div class="feature">Exhibition</div>'+event+prompt,
  blue+brand+menu+'<div class="serial">CB &nbsp; // &nbsp; 01</div>',
  brand+heading+menu+faceoff,
  '<div class="sun"></div><div class="floor"></div>'+brand+menu+'<div class="serial">Press enter</div>'
]
const data=[
  null,
  '<div class="duel">'+faceoff+'<div class="match"><b>Player</b><em>VS</em><b>Varga</b></div></div><div class="bout">Bantamweight &nbsp; / &nbsp; 3 rounds</div><div class="go" data-screen="5">Start fight &nbsp; →</div>',
  blue+'<div class="career-meta"><strong>Player</strong><div>1 – 0 – 0 &nbsp; / &nbsp; Bantamweight</div></div><div class="sheet"><div>Next fight <b>Leo Varga</b></div><div>Balance <b>$430</b></div><div>Conditioning <b>2 / 10</b></div><div>Shorts <b>Cobalt</b></div><div class="go" data-screen="1">View bout &nbsp; →</div></div>',
  '<div class="prefs"><div class="subnav"><b>Audio</b><span>Display</span><span>Controls</span></div><div class="sheet"><div>Master volume <meter min="0" max="100" value="90"></meter>90</div><div>Arena crowd <meter min="0" max="100" value="64"></meter>64</div><div>Strike effects <meter min="0" max="100" value="82"></meter>82</div><div>Announcer <meter min="0" max="100" value="70"></meter>70</div></div></div><div class="go" data-screen="0">Apply &nbsp; ↵</div>',
  '<div class="roll">'+crest+'<strong>Cagebound</strong><div>Game direction &nbsp; / &nbsp; Valter</div><div>Engine &nbsp; / &nbsp; Godot</div><div>Character tools &nbsp; / &nbsp; Blender</div></div>',
  art('fight')
]
function preview(id,screen,frames){
  const stage=screen===5?'Broadcast scorebug':id===8?'Clubhouse · '+screens[screen]:null
  const shot=stage && frames.find(f=>f.stage===stage)
  if(shot){
    const img=make('img','cb')
    img.alt=stage+' · Godot capture'
    img.src='/'+shot.id+'.png'
    return img
  }
  const node=document.createElement('div')
  node.className='cb m'+id+' p'+screen
  node.innerHTML='<div class="canvas">'+(screen===0?home[id]:screen===5?data[5]:
    '<div class="back" data-screen="0">← &nbsp; Cagebound</div><div class="page">'+(screen===2?'Career mode':screens[screen])+'</div>'+heading+data[screen])+'</div>'
  return node
}
function make(tag,cls,text=''){
  const node=document.createElement(tag)
  node.className=cls
  node.textContent=text
  return node
}
export function mount(host,card,events,article,previous,frames){
  const options=card.options, last=events.at(-1)
  const lastIndex=options.findIndex(o=>o[0]===last?.option)
  const saved=last?.action==='Approve'?lastIndex:-1
  // Refresh binds a new revision to the form. Keep the same comparison on screen.
  const view=previous?.view
  let pick=view?.pick??Math.max(0,lastIndex), screen=view?.screen??0, pinned=view?.pinned??null
  const grid=article.querySelector('.options')
  const radios=[...grid.querySelectorAll('input')]
  const note=article.querySelector('textarea'), actions=article.querySelector('.actions')
  const message=actions.nextElementSibling
  const approve=actions.firstChild
  // Keep the existing revision checks, feedback field and local decision queue.
  grid.hidden=true
  article.className='looks'
  article.replaceChildren()
  const head=make('div','choose-title')
  head.append(make('h2','', 'Choose a menu style'),make('small','','10 menu concepts  /  Independent fight HUD'))
  const list=make('div','look-list')
  list.setAttribute('aria-label','Menu and UI styles')
  const right=make('div','look-right'), viewer=make('div','viewer'), tabs=make('div','screen-tabs')
  const stages=make('div','stages'), toolbar=make('div','controls')
  const detail=make('div','look-detail'), desc=make('div','description')
  const pin=make('button','pin'), enlarge=make('button','enlarge','Expand ↗')
  const dialog=make('dialog','look-dialog')
  dialog.setAttribute('aria-label','Compare UI concepts')
  const prev=make('button','','←'), next=make('button','','→')
  prev.setAttribute('aria-label','Previous style')
  next.setAttribute('aria-label','Next style')
  const name=make('b','style-name')
  toolbar.append(prev,next,name,pin,enlarge)
  viewer.append(tabs,stages,toolbar)
  note.rows=2
  note.placeholder='Optional feedback · for a revision, tell Astra what you would change'
  const status=make('div','style-status')
  status.setAttribute('role','status')
  if(last){
    status.textContent=saved>=0?'✓ Saved for menus · '+last.option:
      (last.action==='Reject'?'Rejected':'Revision requested')+' · '+last.option
  }
  if(previous)note.value=previous.querySelector('textarea').value
  right.append(viewer,detail,desc,status,grid,note,actions,message)
  const split=make('div','look-split')
  split.append(list,right)
  const help=make('div','help','Your choice covers the five menu screens. The fight HUD keeps its dark broadcast scorebug across every style.')
  article.append(head,help,split,dialog)
  host.replaceChildren(article)
  const buttons=options.map(([label],i)=>{
    const b=make('button','tile')
    b.setAttribute('aria-label','Preview '+label)
    const cap=make('span','tile-cap')
    cap.append(make('small','',num(i)),make('b','',label))
    const sample=preview(i,0,frames)
    sample.setAttribute('aria-hidden','true')
    if(i===saved){
      b.setAttribute('aria-label','Preview '+label+', saved style')
      sample.append(make('span','saved-tag','✓ Saved'))
    }
    if(i===8)cap.append(make('span','star','★'))
    b.append(sample,cap)
    b.onclick=()=>choose(i)
    list.append(b)
    return b
  })
  const tabButtons=screens.map((text,i)=>{
    const b=make('button','',text)
    b.onclick=()=>changeScreen(i)
    tabs.append(b)
    return b
  })
  function changeScreen(i){screen=i; draw()}
  function choose(i){
    pick=(i+options.length)%options.length
    if(pick===pinned)pinned=null
    draw()
  }
  function updateApproval(){
    const same=pick===saved
    approve.disabled=same&&!note.value.trim()
    approve.textContent=same?(approve.disabled?'✓ Approved':'Update feedback'):
      (saved>=0?'Switch to ':'Approve ')+options[pick][0]
  }
  note.oninput=updateApproval
  function draw(){
    article.view={pick,screen,pinned}
    const [label,copy,fonts]=options[pick]
    radios[pick].checked=true
    buttons.forEach((b,i)=>{
      b.setAttribute('aria-pressed',String(i===pick))
      b.classList.toggle('pinned',i===pinned)
    })
    tabButtons.forEach((b,i)=>b.setAttribute('aria-pressed',String(i===screen)))
    name.textContent=num(pick)+'  /  '+label
    updateApproval()
    pin.textContent=pinned===null?'Pin to compare':'Unpin'
    pin.setAttribute('aria-pressed',String(pinned!==null))
    detail.replaceChildren(make('b','',fonts),make('small','',pick===8?'★ In game':''))
    desc.textContent=copy+(pick===8?' '+card.why:'')
    const fight=screen===5
    actions.hidden=note.hidden=message.hidden=pin.hidden=prev.hidden=next.hidden=fight
    if(fight){
      name.textContent='Fight HUD  /  Fixed'
      detail.replaceChildren(make('b','','Dark broadcast scorebug'),make('small','','Godot render'))
      desc.textContent='Shorts colors on the ends, a white clock and a gold round marker. The division stays below.'
    }
    const ids=fight||pinned===null?[pick]:[pinned,pick]
    stages.replaceChildren(...ids.map(i=>{
      const cell=make('div','stage-cell')
      if(ids.length===2)cell.append(make('small','',(i===pinned?'Pinned · ':'Selected · ')+options[i][0]))
      cell.append(preview(i,screen,frames))
      return cell
    }))
  }
  pin.onclick=()=>{
    if(pinned===null){pinned=pick;choose(pick+1)}
    else {pinned=null; draw()}
  }
  prev.onclick=()=>choose(pick-(pinned===(pick+9)%10?2:1))
  next.onclick=()=>choose(pick+(pinned===(pick+1)%10?2:1))
  stages.onclick=e=>{
    const jump=e.target.closest('[data-screen]')
    if(jump)changeScreen(Number(jump.dataset.screen))
    else if(!dialog.open)enlarge.click()
  }
  enlarge.onclick=()=>{
    if(dialog.open)return dialog.close()
    dialog.append(viewer)
    enlarge.textContent='Done'
    dialog.showModal()
  }
  dialog.onclose=()=>{right.prepend(viewer);enlarge.textContent='Expand ↗';enlarge.focus({preventScroll:true})}
  dialog.onkeydown=e=>{
    if(e.key==='ArrowLeft')prev.click()
    if(e.key==='ArrowRight')next.click()
  }
  draw()
}
