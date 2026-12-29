#!/usr/bin/env python3
"""Referenzregeln und Balancing-Simulation. Aufruf: python3 content/tool/sim.py [Läufe]"""
import json,random,sys,math
from pathlib import Path
DATA=Path(__file__).resolve().parent.parent/'data'
L=lambda n:json.loads((DATA/n).read_text())
R=L('rules.json');EN={e['id']:e for e in L('enemies.json')['enemies']};IT={i['id']:i for i in L('items.json')['items']}
# Trainingspartner wirken wie ein Teil, hier als 'partner:<gegner>:<stufe>'
for e in EN.values():
    if 'partner' in e:
        for n,v in enumerate(e['partner']['values'],1): IT[f"partner:{e['id']}:{n}"]={'slot':'partner','effects':[dict(e['partner'],value=v)]}
SETS=L('items.json')['sets'];STAGES=L('story_eschental.json')['stages']
for s in SETS:
    for b in s['bonuses']: IT[f"set:{s['id']}:{b['pieces']}"]={'slot':'set','effects':b['effects']}
LV=L('levels.json');AREA=L('area_eschental.json')

# ---- Referenzregeln (so soll die App rechnen) ----
def clamp(x,a,b): return max(a,min(b,x))
def grade(rom,sec,posture):
    g=R['grade'];w=g['weights'];t=clamp((sec-g['tempoZeroAtSec'])/(g['tempoFullAtSec']-g['tempoZeroAtSec']),0,1)
    return 100*(w['rangeOfMotion']*rom+w['tempo']*t+w['posture']*posture)
def share_of(rep_secs,measure):
    f=R['fitness'];return clamp(sum(min(s,R['damage']['maxCountedSec']) for s in rep_secs)/measure,f['minShare'],f['maxShare'])
def eff(gear,t): return sum(e['value'] for i in gear for e in IT[i]['effects'] if e['type']==t)
def with_sets(gear):
    return gear+[f"set:{s['id']}:{b['pieces']}" for s in SETS for b in s['bonuses'] if sum(IT[i].get('set')==s['id'] for i in gear)>=b['pieces']]
def equip_pct(gear,ex,g,sec=0):
    p=0
    for i in gear:
        for e in IT[i]['effects']:
            if e['type']=='damagePct' and e['exercise'] in('any',ex): p+=e['value']
            if e['type']=='damagePctMinGrade' and g>=e['minGrade']: p+=e['value']
            if e['type']=='damagePctMinSec' and sec>=e['minSec']: p+=e['value']
    return min(p,R['damage']['equipmentCapPct'])
def damage(sec,g,share,equipPct=0,comboPct=0,weak=False):
    d=R['damage']
    return d['base']*min(sec,d['maxCountedSec'])*g/100*(R['fitness']['referenceShare']/share)**R['fitness']['exponent']*(1+equipPct/100)*(1+comboPct/100)*(d['weaknessFactor'] if weak else 1)

# ---- Spielermodell: Ausdauer in Sekunden sauberer Bewegung je Übung ----
PROFILES={ # Kraftreserve Kniebeuge/Liegestütz (s), Sek. je Wdh., Umfang, Haltung, Schritte/Tag
 'Sehr schwach': dict(E=(18,12),sec=3.0,rom=.92,post=.92,steps=2500),
 'Einsteiger':   dict(E=(30,18),sec=3.2,rom=.94,post=.94,steps=5000),
 'Durchschnitt': dict(E=(50,30),sec=3.5,rom=.96,post=.95,steps=7000),
 'Stark':        dict(E=(90,60),sec=4.5,rom=.98,post=.97,steps=9000),
 'Sehr stark':   dict(E=(150,100),sec=5.5,rom=.98,post=.98,steps=12000)}
EX=('squat','pushup')
def person(p,rng):
    """keine zwei Menschen sind gleich: Ausdauer ±20 %, Tempo ±0,4 s, Ausführung ±4 Punkte"""
    return dict(p,E=tuple(e*math.exp(rng.gauss(0,.2)) for e in p['E']),sec=max(1,p['sec']+rng.gauss(0,.4*min(1,p['sec']/3))),rom=min(1,p['rom']+rng.gauss(0,.04)),post=min(1,p['post']+rng.gauss(0,.04)))
def rep(p,tired,rng):
    s=max(.8,rng.gauss(p['sec'],p['sec']*.1));r=clamp(rng.gauss(p['rom']-.08*tired,.05),.4,1);q=clamp(rng.gauss(p['post']-.08*tired,.05),.3,1)
    return s,grade(r,s,q)
def do_round(p,E,ex,T,rng):
    """liefert (Ende, Dauer, Note) je Wiederholung; wer leer ist, pausiert und macht dann weiter"""
    k=EX.index(ex);cap=p['E'][k];t=0;out=[]
    while t<T:
        if E[k]<p['sec']: t+=2;E[k]=min(cap,E[k]+.7);continue
        s,g=rep(p,1-E[k]/cap,rng);t+=s+.3;E[k]=max(0,E[k]-s);E[1-k]=max(0,E[1-k]-.25*s*p['E'][1-k]/cap);out.append((t,s,g))
    return out
def rest(p,E,sec):
    for k in(0,1): E[k]+=(p['E'][k]-E[k])*(1-math.exp(-sec/60))
def test(p,rng):
    res={}
    for k,ex in enumerate(EX):
        E=.85*p['E'][k];t=0;secs=[]
        while t<40 and E>=p['sec']:
            s,_=rep(p,0,rng);secs.append(s);t+=s+.3;E-=s
        res[ex]=share_of(secs,40)
    return res
def pace(p,ph,only):
    """wer die Anzeige liest, passt sein Tempo an die Phase an"""
    need=ph.get('slowSec',0) if ph['type'] in('armor','stone') or only else 0
    return dict(p,sec=max(p['sec'],need*1.15)) if p['sec']>=2.5 else p
def fight(p,shares,enemy,gear,level,rng,wound=None,only=None,hero=False,start=1.0,weakened=0,eased=False):
    gear=with_sets(gear);e=EN[enemy];Q=e.get('quirk',{});slowN=0;prev=None;delay=next((x for i in gear for x in IT[i]['effects'] if x['type']=='slowDelaySec'),None);hm=R['heroMode'];maxhp=e['life']*(hm['enemyLifeFactor'] if hero else 1);hp=maxhp if wound is None else wound
    life=R['player']['baseLife']+LV['levels'][level-1]['lifeBonus']+eff(gear,'lifeFlat');full=life
    every=e['attack']['everySec']*(1+eff(gear,'enemyAttackDelayPct')/100);C=R['combo'];combo=eff(gear,'comboStartSec');forg=eff(gear,'comboForgivePerFight')
    E=[c*start for c in p['E']];timer=0;grades=[];n=0;PH=e.get('phases',[]);begin=hp
    for ri,rd in enumerate(e['rounds']):
        ex=only or rd['weakTo'];T=rd['sec']+(hm['extraRoundSec'] if hero else 0);ev=[(t,1,s,g) for t,s,g in do_round(pace(p,PH[ri] if PH else Q,only) if PH or Q.get('type')=='stone' else p,E,ex,T,rng)]
        ph=PH[ri] if PH else {};weak=ri<weakened;floor=begin*(1-(ri+1)/len(PH)) if PH else -math.inf;streak=0;brisk=False
        aim=ph.get('weakDamageFactor',1) if weak else 1;hit=1+ph.get('weakHitPct',0)/100*weak
        nxt=every-timer;lastatk=-timer;last=-99;ev.sort()
        while ev or nxt<=T:
            if ev and (ev[0][0]<=nxt or nxt>T): t,kind,s,g=ev.pop(0)
            else: t,kind,s,g=nxt,0,0,0;nxt+=every
            if kind:
                n+=1;f=hit;wanted=False
                if ph.get('type')=='armor' and s<ph['weakSlowSec' if weak else 'slowSec']: f*=ph['bounceFactor']
                if ph.get('type')=='switch' and only:
                    if brisk: s=min(s,rng.uniform(2.2,2.9));g=grade(p['rom'],s,p['post']);f*=ph['briskFactor'];wanted=True;brisk=False
                    elif s<ph['slowSec']: f*=ph['wrongFactor']
                    else: brisk=True
                if ph.get('type')=='finale':
                    streak=streak+1 if g>=C['minGrade'] else 0;f=1+min(streak*ph['weakStreakPct' if weak else 'streakPct'],ph['maxPct'])/100
                if Q.get('type')=='stone' and s<Q['easedSlowSec' if eased else 'slowSec']: f*=Q['bounceFactor']
                if Q.get('type')=='guard' and prev==ex: f*=Q['easedRepeatFactor' if eased else 'repeatFactor']
                if delay and s>=delay['minSec']:
                    slowN+=1
                    if slowN%delay['every']==0: nxt+=delay['value'];lastatk+=delay['value']
                grades.append(g)
                hp-=min(hp-floor,f*damage(s,g,shares[ex],equip_pct(gear,ex,g,s),min(combo*C['pctPerControlledSec'],C['maxPct']),ex==rd['weakTo']))
                if g>=C['minGrade'] or wanted: combo+=min(s,6);last=t
                elif forg: forg-=1
                else: combo=min(combo,C['maxPct']/C['pctPerControlledSec'])*C['keepOnMistake']
                if hp<=0: return dict(win=True,rounds=ri+1,life=life/full,reps=n,g=sum(grades)/n)
            else:
                lastatk=t;b=R['block'];ok=t-last<=b['goodRepWithinSec'];life-=aim*e['attack']['damage']*(1+eff(gear,'damageTakenPct')/100)*(b['damageFactor']*(1+eff(gear,'blockedDamagePct')/100) if ok else 1)
                if ok: hp-=min(max(0,hp-floor),eff(gear,'blockReflect'))
                if hp<=0: return dict(win=True,rounds=ri+1,life=max(0,life)/full,reps=n,g=sum(grades)/max(n,1))
                if life<=0: return dict(win=False,ko=True,hp=hp,rounds=ri+1,life=0,reps=n,g=sum(grades)/max(n,1))
            if PH and hp<=floor+1e-6: timer=t-lastatk;break  # Phase geschafft, Runde endet
        else: timer=every-(nxt-T)
        prev=ex
        rest(p,E,rd['restAfterSec']);life=min(full,life+(eff(gear,'healBetweenRounds') if ri<2 else 0))
    return dict(win=False,ko=False,hp=hp,rounds=3,life=life/full,reps=n,g=sum(grades)/max(n,1))

# ---- ganze Reise ----
PATH=['grenzlager','birkenweiler','moosbruch','wolfsschlucht','brueckenwacht','nebelkapelle','brueckenwacht','grauhoehle','trollpass','hohlfeste']
WANT={'stone':'schneckentempo','frenzy':'tuersteher'}
def value(i,only=None):  # einfache Kaufentscheidung
    v=0
    for e in IT[i]['effects']: v+=e['value']*{'damagePct':1 if e.get('exercise') in('any',only) else 0 if only else .5,'comboStartSec':.6,'comboForgivePerFight':4,'enemyAttackDelayPct':.4,'lifeFlat':.4,'damageTakenPct':-.4,'stepPct':.5,'goldPct':.2,'healBetweenRounds':.4,'damagePctMinGrade':.5}[e['type']]
    return v
class Hero:
    def __init__(s,p,rng,only=None):
        p=person(p,rng);s.p=p;s.rng=rng;s.only=only;s.tested=test(p,rng);s.sh=dict(s.tested);s.xp=0;s.gold=LV['startGold'];s.own=set(LV['startItems']);s.dry=0;s.log=[];s.wound={};s.friend={};s.together={}
    @property
    def level(s): return max(l['level'] for l in LV['levels'] if l['totalXp']<=s.xp)
    @property
    def gear(s):
        b={}
        for i in sorted(s.own):
            it=IT[i]
            if it['minLevel']<=s.level and (it['slot'] not in b or value(i,s.only)>value(b[it['slot']],s.only)): b[it['slot']]=i
        return list(b.values())
    def gear_for(s,en,start):
        """das Set zur Macke des Gegners, wenn mindestens zwei Teile da sind; sonst das übliche"""
        q=EN[en].get('quirk',{}).get('type');w=WANT.get(q) or ('schneckentempo' if EN[en].get('boss') else None)
        fit=[i for i in s.own if IT[i].get('set')==w and IT[i]['minLevel']<=s.level]
        if len(fit)<2: return start
        slots={IT[i]['slot'] for i in fit};return fit+[i for i in start if IT[i]['slot'] not in slots]
    def offer(s,pool):
        o=[i for i in pool if i not in s.own and not (s.only=='squat' and i=='jagdspeer')];s.rng.shuffle(o)
        if not o: return
        started={IT[i].get('set') for i in s.own}-{None};f=next((i for i in o if IT[i].get('set') in started),None)
        if f: o.remove(f);o.insert(0,f)
        n=lambda i:sum(IT[k].get('set')==IT[i].get('set') for k in s.own) if IT[i].get('set') else 0
        s.own.add(max(o[:R['loot']['choices']],key=lambda i:(n(i),value(i,s.only))))
    def partner(s):
        """bester Schadenspartner, sonst mehr Leben, sonst mehr Erfahrung"""
        for m in ('moosling','beinhard','steintroll','knochenwaechter'):
            if s.friend.get(m,0)>=R['friendship']['movesInAt'] and (m!='moosling' or s.only!='squat'): return m
    def buy(s,shop):
        while True:
            cur={IT[i]['slot']:value(i,s.only) for i in s.gear};c=[i for i in AREA['shops'][shop] if i not in s.own and IT[i]['price']<=s.gold and IT[i]['minLevel']<=s.level and value(i,s.only)>cur.get(IT[i]['slot'],0)]
            if not c: return
            i=max(c,key=lambda x:value(x,s.only));s.own.add(i);s.gold-=IT[i]['price']
    def fight(s,key,en,start):
        e=EN[en];m=s.partner();gear=s.gear_for(en,s.gear)
        if m: n=s.together.get(m,0);gear=gear+[f"partner:{m}:{sum(x<=n for x in R['partner']['levelAtFights'])}"];s.together[m]=n+1
        s.lost=getattr(s,'lost',{});eased=s.lost.get(key,0)>=R['easeAfterLosses']
        r=fight(s.p,s.sh,en,gear,s.level,s.rng,s.wound.get(key),s.only,start=start*clamp(s.rng.gauss(1,.1),.7,1.2),eased=eased)
        if not r['win']: s.lost[key]=s.lost.get(key,0)+1
        first=key not in s.wound;s.log.append((en,first,r,s.level))
        if r['win']:
            s.wound.pop(key,None);s.xp+=round(e['xp']*(1+eff(gear,'xpPct')/100));F=R['friendship'];s.friend[en]=s.friend.get(en,0)+(F['perCleanWin'] if round(r['g'])>=F['cleanGradeAtLeast'] else F['perWin']);s.gold+=round(s.rng.randint(*e['gold'])*(1+eff(s.gear,'goldPct')/100))
            if e.get('firstWinItem'): s.own.add(e['firstWinItem'])
            c={k:v for k,v in e['itemWeights'].items() if k not in s.own}
            if c and (s.rng.random()*100<e['itemChancePct'] or s.dry>=R['loot']['guaranteedAfterWinsWithoutItem']): s.own.add(s.rng.choices(list(c),list(c.values()))[0]);s.dry=0
            elif c: s.dry+=1
            return True
        d=R['defeat'];s.xp+=round(e['xp']*d['xpFactor']*(1+eff(gear,'xpPct')/100));s.wound[key]=min(r['hp'],e['life']*d['maxStartLifePct']/100)
        f=R['fitness']['afterDefeat']
        if r['g']>=f['onlyIfAvgGradeAtLeast']:
            for ex in {s.only or x['weakTo'] for x in e['rounds']}: s.sh[ex]=max(s.sh[ex]*f['shareFactor'],s.tested[ex]*f['floorOfTestedShare'],R['fitness']['minShare'])
        return False
def journey(p,rng,only=None):
    h=Hero(p,rng,only);places={x['id']:x for x in AREA['places']};legs=[]
    for a,b in zip(PATH,PATH[1:]):
        r=next(r for r in AREA['routes'] if {r['from'],r['to']}=={a,b});done=any(l[0] is r for l in legs);legs.append((r,b,done))
    todo=[]
    for r,b,done in legs: # (Schritte, Ereignis); Rückwege haben keine festen Ereignisse
        pos=0
        for ev in ([] if done else sorted(r['events'],key=lambda e:e['atPct'])): todo+=[('walk',r['steps']*(ev['atPct']-pos)/100),(ev['type'],ev)];pos=ev['atPct']
        todo.append(('walk',r['steps']*(100-pos)/100));pl=places[b]
        if not done:
            if 'gate' in pl: todo.append(('fight',{'enemy':pl['gate']}))
            if 'chest' in pl: todo.append(('chest',{'chest':pl['chest']}))
        if not done:
            for st in STAGES:
                if b in st['places']: todo+=[('chest',{'chest':c}) for c in st['chests']]
        if 'shop' in pl: todo.append(('merchant',{'shop':pl['shop']}))
    day=0;bank=0;i=0;left=0
    while i<len(todo) and day<200:
        day+=1;s=max(0,rng.gauss(p['steps'],p['steps']*.25));c=R['steps']['fullValueUntilPerDay'];bank+=min(s,c)+max(0,s-c)*R['steps']['factorAbove'];fights=0
        while i<len(todo):
            k,v=todo[i]
            if k=='walk':
                need=v-left;sp=1+eff(h.gear,'stepPct')/100
                if bank*sp<need: left+=bank*sp;bank=0;break
                bank-=need/sp;left=0
            elif k=='fight':
                if fights>=R['fightsPerDay']: break
                fights+=1
                if not h.fight(i,v['enemy'],[1,.92,.85,.8][fights-1]): continue
            elif k=='chest':
                c=AREA['chests'][v['chest']];h.gold+=rng.randint(*c['gold'])
                if 'item' in c: h.own.add(c['item'])
                if 'choices' in c: h.offer(c['choices'])
            else: h.buy(v['shop'])
            i+=1
    return h,day
def stats(name,p,N,only=None):
    agg={e:[0]*7 for e in EN};days=[];lvl=[];mx=[];own=[]
    for k in range(N):
        h,d=journey(p,random.Random(k*7+1),only);days.append(d);cnt=0
        for en,first,r,l in h.log:
            a=agg[en]
            if first: a[0]+=1;a[1]+=r['win']
            a[2]+=1;a[3]+=r['win'];a[4]+=r['rounds'];a[5]+=r.get('ko',False);a[6]+=r['life']
            if en=='hohlkoenig': cnt+=1;
            if en=='hohlkoenig' and first: lvl.append(l)
        mx.append(cnt);own.append(len(h.own))
    print(f"{name:22}"+''.join(f"{100*a[1]/max(a[0],1):5.0f}% {a[2]/max(a[3],1):4.2f}" for a in agg.values())+f" | {sum(days)/N:5.1f} Tage  Level {sum(lvl)/max(len(lvl),1):.1f}  Boss max {max(mx)} Vers.  {sum(own)/N:.1f} Teile  Restleben {"/".join(f"{100*a[6]/max(a[2],1):.0f}" for a in agg.values())}  KO {sum(a[5] for a in agg.values())/N:.2f}")
    return agg
if __name__=='__main__':
    N=int(sys.argv[1]) if len(sys.argv)>1 else 1000
    print('Sieg im ersten Versuch / Versuche je Sieg'.ljust(22));print(' '*22+''.join(f"{e[:10]:>11}" for e in EN))
    for n,p in PROFILES.items(): stats(n,p,N)
    print('-- nur Kniebeugen (falls Liegestütze aus der Erkennung fallen)')
    for n in('Sehr schwach','Durchschnitt','Sehr stark'): stats(n,PROFILES[n],N,'squat')
    print('-- gleicher Körper wie Durchschnitt, anderer Stil')
    d=PROFILES['Durchschnitt']
    stats('langsam und sauber',dict(d,sec=5.5),N);stats('zügig (2 s)',dict(d,sec=2.0),N);stats('schnell (1,1 s)',dict(d,sec=1.1),N);stats('schnell und flach',dict(d,sec=1.2,rom=.7,post=.7),N)
    print('-- schwach und unsauber: hilft die Regel nach dem Rückzug?');stats('Sehr schwach unsauber',dict(PROFILES['Sehr schwach'],rom=.8,post=.8),N)
    print('-- Ergebnis des Einstiegstests (Anteil der 40 s in Bewegung)')
    for n,p in PROFILES.items():
        t=[test(p,random.Random(i)) for i in range(200)];print(f"{n:22} Einstufung Kniebeuge {sum(x['squat'] for x in t)/200:.2f}  Liegestütz {sum(x['pushup'] for x in t)/200:.2f}")
    print('-- Boss, erster Versuch mit typischer Ausrüstung, nach abgeschwächten Phasen 0/1/2/3 (beide Übungen | nur Kniebeugen)')
    for n,p in PROFILES.items():
        o=[]
        for only in(None,'squat'):
            for w in range(4):
                wins=0
                for i in range(N): rng=random.Random(i);q=person(p,rng);wins+=fight(q,test(q,rng),'hohlkoenig',['hammer_der_tiefe','plattenpanzer','metronom'],8,rng,only=only,weakened=w)['win']
                o.append(f"{100*wins/N:4.0f}%")
        print(f"{n:22}",' '.join(o[:4]),' | ',' '.join(o[4:]))
    print('-- Macken: erster Versuch mit beiden Sets und mit üblicher Ausrüstung')
    KIT={'Türsteher':['absperrkeule','breitschulterplatte','gaesteliste'],'Schneckentempo':['schneckenhammer','kriechpanzer','sanduhr'],'Üblich':['hammer_der_tiefe','plattenpanzer','metronom']}
    for n,p in PROFILES.items():
        o=[]
        for e,l in(('dornwolf',4),('steintroll',7),('hohlkoenig',8)):
            rs=[]
            for k in KIT.values():
                w=0
                for i in range(N): rng=random.Random(i);q=person(p,rng);w+=fight(q,test(q,rng),e,k,l,rng)['win']
                rs.append(f"{100*w/N:.0f}")
            o.append(f"{e} {'/'.join(rs)} %")
        print(f"{n:22}",'  '.join(o),'  ('+'/'.join(KIT)+')')
    print('-- Heldenmodus, erster Versuch, typische Ausrüstung')
    G={'moosling':(1,['knueppel']),'beinhard':(1,['knueppel']),'muskelkater':(2,['jagdspeer','lederwams']),'plankenstein':(3,['jagdspeer','lederwams']),'dornwolf':(3,['jagdspeer','lederwams']),'knochenwaechter':(5,['klinge_des_schwurs','kettenhemd']),'steintroll':(7,['hammer_der_tiefe','plattenpanzer','metronom']),'hohlkoenig':(8,['hammer_der_tiefe','plattenpanzer','metronom'])}
    for n in('Stark','Sehr stark'):
        p=PROFILES[n];o=[]
        for e,(l,g) in G.items():
            rs=[]
            for i in range(N): rng=random.Random(i);q=person(p,rng);rs.append(fight(q,test(q,rng),e,g,l,rng,hero=True)['win'])
            o.append(f"{e} {100*sum(rs)/N:.0f}%")
        print(f"{n:22}",'  '.join(o))
