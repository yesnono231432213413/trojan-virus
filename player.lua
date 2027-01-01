-- Concatenate songs.lua before this file. No network or mouse calls.
local TAB = 'Piano Hub'
local state, selected, page = 'idle', 1, 1
local position, speed, index = 0, 1, 1
local events, held, logical, previous = {}, {}, {}, {}
local shiftDown, alive, pending = false, true, nil
local countdown, search = 0, ''
local status = 'F7 to choose a song'
local function releaseAll()
    for k in pairs(held) do pcall(keyrelease,k) end
    held = {}
    if shiftDown then pcall(keyrelease,16); shiftDown=false end
end
local function press(k,shift)
    if held[k] ~= nil then keyrelease(k); held[k]=nil end
    if shift then shiftDown=true; keypress(16) end
    held[k]=shift
    keypress(k)
    if shift then keyrelease(16); shiftDown=false end
end
local function stop(reason)
    releaseAll(); logical={}; state='idle'; position=0; index=1; countdown=0
    status=reason or 'Stopped'
end
local function formatTime(t)
    t=math.max(0,math.floor(t)); return string.format('%d:%02d',math.floor(t/60),t%60)
end
local function filtered()
    local list={}; local q=string.lower(search)
    for i,s in ipairs(SONGS) do
        if q=='' or string.find(string.lower(s.name..' '..s.artist),q,1,true) then list[#list+1]=i end
    end
    return list
end
local function menu()
    if state=='playing' or state=='countdown' or state=='paused' then return end
    state='selecting'; status='Choose a song (Num 1-9)'
    local list=filtered(); print('Piano Hub | Page '..page..' / '..math.max(1,math.ceil(#list/9)))
    for j=1,9 do local i=list[(page-1)*9+j]; if i then print('Num '..j..': '..SONGS[i].name..' - '..SONGS[i].artist) end end
end
local function begin(i)
    if not SONGS[i] then return end
    releaseAll(); logical={}; selected=i; events={}; index=1; position=0
    for t,on,k,sh in string.gmatch(SONGS[i].data,'([%d%.]+),([01]),(%d+),([01])') do
        events[#events+1]={tonumber(t),tonumber(on),tonumber(k),sh=='1'}
    end
    countdown=3; state='countdown'; status='Focus the piano now'; print('Playing '..SONGS[i].name..' in 3 seconds. F8 stops.')
end
local function togglePause()
    if state=='playing' then releaseAll(); state='paused'; status='Paused'
    elseif state=='paused' then countdown=3; state='countdown'; status='Resuming - focus piano'
    elseif state=='idle' or state=='selecting' then begin(selected)
    end
end
local function isActive() return type(isrbxactive)~='function' or isrbxactive() end
local function edge(k)
    local down=iskeypressed(k)==true; local hit=down and not previous[k]; previous[k]=down; return hit
end
local function queue(kind,arg) pending={kind,arg} end
local function dispatch(kind,arg)
    if kind=='stop' then stop()
    elseif kind=='close' then stop(); alive=false
    elseif kind=='menu' then if state=='selecting' then state='idle'; status='Ready' else menu() end
    elseif kind=='play' then togglePause()
    elseif kind=='select' then if state=='selecting' or state=='idle' then begin(arg) end
    elseif kind=='restart' then begin(selected)
    elseif kind=='next' then begin(selected%#SONGS+1)
    elseif kind=='prev' then begin((selected-2)%#SONGS+1)
    elseif kind=='speed' then speed=math.max(.5,math.min(2,arg))
    elseif kind=='search' then search=arg or ''; page=1
    elseif kind=='page' and state=='selecting' then page=math.max(1,math.min(math.max(1,math.ceil(#filtered()/9)),page+arg)); menu()
    end
end
-- Custom Drawing overlay; no synthesized mouse input or external libraries.
local objects, cursor, hits = {}, 0, {}
local shown, ox, oy = true, 70, 75
local mouseWas, dragX, dragY = false, nil, nil
local nextPaint = 0
local C = {bg=Color3.fromRGB(20,22,28), panel=Color3.fromRGB(31,34,42), accent=Color3.fromRGB(104,140,255), text=Color3.fromRGB(239,242,250), muted=Color3.fromRGB(155,162,180), border=Color3.fromRGB(62,68,84)}
local function primitive(kind)
    cursor=cursor+1
    local slot=objects[cursor]
    if slot and slot.kind~=kind then slot.obj:Remove(); slot=nil end
    if not slot then slot={kind=kind,obj=Drawing.new(kind)}; objects[cursor]=slot end
    local d=slot.obj; d.Visible=true; d.Transparency=1; d.ZIndex=cursor+100
    return d
end
local function rect(x,y,w,h,color)
    local d=primitive('Square'); d.Position=Vector2.new(ox+x,oy+y); d.Size=Vector2.new(w,h); d.Filled=true; d.Color=color
end
local function label(x,y,value,size,color)
    local d=primitive('Text'); d.Position=Vector2.new(ox+x,oy+y); d.Text=value; d.FontSize=size; d.Color=color or C.text; d.Center=false; d.Outline=false
end
local function button(x,y,w,h,value,fn,active)
    rect(x,y,w,h,active and C.accent or C.panel); label(x+8,y+5,value,14,C.text)
    hits[#hits+1]={x,y,w,h,fn}
end
local function hideDrawing()
    for _,slot in ipairs(objects) do slot.obj.Visible=false end
end
local function removeDrawing()
    for _,slot in ipairs(objects) do pcall(function() slot.obj:Remove() end) end
    objects={}
end
local function paint()
    cursor=0; hits={}
    if not shown then hideDrawing(); return end
    rect(0,0,530,486,C.border); rect(1,1,528,484,C.bg)
    rect(1,1,528,38,C.panel); rect(1,38,528,2,C.accent)
    label(14,9,'PIANO HUB  /  V2.1',19); label(310,13,'F7 hide / show',13,C.muted)
    button(439,6,36,27,'-',function() shown=false; if state=='selecting' then state='idle' end; hideDrawing() end)
    rect(481,6,38,27,Color3.fromRGB(150,42,49)); label(494,11,'X',14,C.text)
    hits[#hits+1]={481,6,38,27,function() pending=nil; stop('Closed'); alive=false; shown=false; hideDrawing() end}
    label(14,50,'SONG LIBRARY',15,C.muted)
    label(320,50,'NOW PLAYING',15,C.muted)
    local list=filtered(); local pages=math.max(1,math.ceil(#list/9))
    for j=1,9 do
        local i=list[(page-1)*9+j]
        if i then
            local s=SONGS[i]; local y=75+(j-1)*34
            button(14,y,290,30,tostring(j)..'  '..s.name,function() if state=='playing' or state=='countdown' or state=='paused' then stop() end; begin(i) end,i==selected)
        end
    end
    button(14,386,82,28,'< Page',function() page=math.max(1,page-1) end)
    label(113,393,tostring(page)..' / '..tostring(pages),14,C.muted)
    button(204,386,100,28,'Page >',function() page=math.min(pages,page+1) end)
    local s=SONGS[selected]
    label(320,80,s.name,17); label(320,105,s.artist,13,C.muted)
    label(320,137,state=='countdown' and ('Starting in '..math.ceil(countdown)..'s') or status,13,C.muted)
    rect(320,166,194,6,C.panel); rect(320,166,math.max(1,194*math.min(1,position/math.max(s.duration,.01))),6,C.accent)
    label(320,180,formatTime(position)..' / '..formatTime(s.duration),14,C.muted)
    button(320,215,194,32,state=='playing' and 'Pause   [F9]' or 'Play / Resume   [F9]',function() togglePause() end,true)
    button(320,253,94,30,'Stop [F8]',function() stop() end)
    button(420,253,94,30,'Restart',function() begin(selected) end)
    button(320,289,94,30,'Previous',function() begin((selected-2)%#SONGS+1) end)
    button(420,289,94,30,'Next',function() begin(selected%#SONGS+1) end)
    label(320,336,'Speed: '..string.format('%.2fx',speed),15)
    button(320,360,94,30,'- 0.25x',function() speed=math.max(.5,speed-.25) end)
    button(420,360,94,30,'+ 0.25x',function() speed=math.min(2,speed+.25) end)
    button(320,396,194,28,'Unload hub',function() stop(); alive=false end)
    rect(14,438,500,1,C.border)
    label(14,449,'F7 menu   |   F8 stop   |   F9 pause / resume',13,C.muted)
    label(14,467,'Num 1-9 selects only in selection mode. Drag title to move.',12,C.muted)
    for n=cursor+1,#objects do objects[n].obj.Visible=false end
end
local function overlayTick(now)
    local down=ismouse1pressed()
    if not shown then mouseWas=down; dragX=nil; return end
    local m=game:GetService('Players').LocalPlayer:GetMouse()
    local mx,my=m.X,m.Y
    if down and not mouseWas then
        local used=false
        for _,h in ipairs(hits) do
            if mx>=ox+h[1] and mx<ox+h[1]+h[3] and my>=oy+h[2] and my<oy+h[2]+h[4] then h[5](); used=true; nextPaint=0; break end
        end
        if not used and mx>=ox and mx<ox+530 and my>=oy and my<oy+38 then dragX,dragY=mx-ox,my-oy end
    end
    if down and dragX then ox=math.max(0,mx-dragX); oy=math.max(0,my-dragY); nextPaint=0 elseif not down then dragX=nil end
    mouseWas=down
    if not alive then return end
    if now>=nextPaint then paint(); nextPaint=now+.05 end
end
local function run()
    assert(type(keypress)=='function' and type(keyrelease)=='function' and type(iskeypressed)=='function','Matcha input API unavailable')
    local last=os.clock()
    while alive do
        local now=os.clock(); local dt=math.max(0,now-last); last=now
        local openHit, stopHit, pauseHit=edge(0x76),edge(0x77),edge(0x78)
        local num={}; for j=0,9 do num[j]=edge(0x60+j) end
        local plus,minus=edge(0x6B),edge(0x6D)
        if stopHit then pending=nil; stop('Emergency stop')
        else
            if pending then local cmd=pending; pending=nil; dispatch(cmd[1],cmd[2]) end
            if openHit then
                shown=not shown; nextPaint=0
                if shown then if state=='idle' then menu() end else hideDrawing(); if state=='selecting' then state='idle' end end
            end
            if pauseHit then togglePause() end
            if state=='selecting' then
                if plus then dispatch('page',1) elseif minus then dispatch('page',-1) end
                local list=filtered(); for j=1,9 do if num[j] then local i=list[(page-1)*9+j]; if i then begin(i) end; break end end
            end
        end
        if state=='countdown' then
            countdown=countdown-dt
            if countdown<=0 then
                if not isActive() then state='paused'; status='Focus Roblox and resume'
                else
                    state='playing'; status='Playing'
                    for k,sh in pairs(logical) do press(k,sh) end
                end
            end
        elseif state=='playing' then
            if not isActive() then releaseAll(); state='paused'; status='Paused: Roblox lost focus'
            else
                position=position+dt*speed
                local budget=64
                while index<=#events and events[index][1]<=position and budget>0 do
                    local e=events[index]; local on,k,sh=e[2],e[3],e[4]
                    if on==1 then logical[k]=sh; press(k,sh)
                    elseif logical[k]==sh then logical[k]=nil; if held[k]~=nil then keyrelease(k); held[k]=nil end end
                    index=index+1; budget=budget-1
                end
                if index>#events then releaseAll(); logical={}; state='idle'; position=SONGS[selected].duration; status='Finished' end
            end
        end
        overlayTick(now)
        if not alive then break end
        task.wait(0.01)
    end
end
print('Piano Hub V2.1 overlay ready. F7 shows/hides; F8 stops; F9 pauses.')
menu()
local ok,err=pcall(run)
releaseAll()
removeDrawing()
if not ok then print('Piano Hub error: '..tostring(err)) end
