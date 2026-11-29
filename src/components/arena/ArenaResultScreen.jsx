import React, { useMemo, useState } from 'react';

const TOK = { page:'#0a1128', panel:'#111c3a', border:'#24376b', raised:'#16244a', text:'#eef3ff', muted:'#a3b4d8', win:'#3ee6a8', gold:'#ffd166', cyan:'#5cd6ff', loss:'#b9a7ff' };
const hide = (v) => v === undefined || v === null || v === '' || (Array.isArray(v) && v.length===0);

function Btn({ children, primary, onClick }) {
  return <button onClick={onClick} className="w-full rounded-xl font-black uppercase tracking-widest text-xs" style={{ minHeight: primary?54:44, background: primary?TOK.win:'transparent', color: primary?'#082014':TOK.text, border: primary?'none':`1px solid ${TOK.border}` }}>{children}</button>;
}
function Stat({ label, value }) { if (hide(value)) return null; return <div style={{background:TOK.raised,border:`1px solid ${TOK.border}`,borderRadius:12,padding:'10px 12px'}}><div style={{fontSize:11,color:TOK.muted,textTransform:'uppercase',letterSpacing:'.08em'}}>{label}</div><div style={{fontSize:20,fontWeight:800,color:TOK.text}}>{value}</div></div>; }

export default function ArenaResultScreen({ view={}, variant, onRematch, onRevenge, onNewOpponent, onChangeCourse, onBack, onReview, onRetryConfirm }) {
  const [showReview,setShowReview]=useState(false);
  const v = view || {};
  const kind = variant || v.outcome || 'loading';
  const isLoading = kind === 'loading';
  const isUnconfirmed = kind === 'unconfirmed';
  const isWin = kind === 'win' || kind === 'opponent-left';
  const isLoss = kind === 'loss' || kind === 'forfeit';
  const isDraw = kind === 'draw';
  const isPractice = kind === 'practice';
  const title = isLoading ? 'CONFIRMING YOUR SCORE' : isUnconfirmed ? 'SCORE UNCONFIRMED' : isWin ? (kind==='opponent-left'?'YOU WIN':'VICTORY') : isLoss ? 'SO CLOSE' : isDraw ? 'DEAD HEAT' : 'PRACTICE DONE';
  const sub = kind==='opponent-left' ? 'Opponent left the match' : v.reason || (isDraw ? 'Stakes returned' : isPractice ? 'Not ranked. No stakes moved.' : isUnconfirmed ? 'No winner or rewards applied yet.' : '');
  const canShare = typeof navigator !== 'undefined' && !!navigator.share;
  const share = async () => { try { await navigator.share({ title:'Arena result', text:`${v.myName||'Player One'} ${v.myScore??0} - ${v.oppScore??0} ${v.oppName||'Player Two'} on polynurse.com.ng` }); } catch {} };
  const course = v.serverCourse;
  const accuracy = !hide(v.accuracy) ? `${v.accuracy}%` : (Number(v.answered)>0 ? `${Math.round((Number(v.correct||0)/Number(v.answered))*100)}%` : null);
  const review = Array.isArray(v.review) ? v.review : [];

  return (
    <div style={{minHeight:'100dvh',background:TOK.page,color:TOK.text,padding:'16px 12px calc(16px + env(safe-area-inset-bottom))'}}>
      <style>{`@media (prefers-reduced-motion: reduce){.ar-anim{animation:none!important;transition:none!important}}`}</style>
      <div style={{maxWidth:480,margin:'0 auto'}}>
        <div className="ar-anim" style={{background:TOK.panel,border:`1px solid ${TOK.border}`,borderRadius:24,padding:20,boxShadow:'0 20px 60px rgba(0,0,0,.35)'}}>
          <div style={{display:'flex',justifyContent:'space-between',alignItems:'center',gap:8}}>
            <div style={{fontSize:11,color:TOK.muted,fontWeight:800,letterSpacing:'.12em'}}>1V1 ARENA</div>
            {!hide(course) && <div style={{fontSize:11,color:TOK.cyan,border:`1px solid ${TOK.border}`,padding:'4px 10px',borderRadius:999}}>{course}</div>}
          </div>
          <h1 style={{fontSize:34,lineHeight:1.05,margin:'14px 0 6px',fontWeight:900,color:isWin?TOK.win:isLoss?TOK.loss:TOK.gold}}>{title}</h1>
          {sub && <p style={{fontSize:13,color:TOK.muted,margin:'0 0 16px'}}>{sub}</p>}
          <div style={{display:'grid',gridTemplateColumns:'1fr auto 1fr',gap:8,alignItems:'center',background:TOK.raised,border:`1px solid ${TOK.border}`,borderRadius:18,padding:14}}>
            <div><div style={{fontSize:11,color:TOK.muted}}>YOU</div><div style={{fontSize:16,fontWeight:800}}>{v.myName||'You'}</div></div>
            <div style={{fontSize:30,fontWeight:900}}>{v.myScore??'-'}<span style={{color:TOK.muted}}> : </span>{v.oppScore??'-'}</div>
            <div style={{textAlign:'right'}}><div style={{fontSize:11,color:TOK.muted}}>OPPONENT</div><div style={{fontSize:16,fontWeight:800}}>{v.oppName||'Opponent'}</div></div>
          </div>
          {!hide(v.scDelta) && !isPractice && <div style={{marginTop:12,fontSize:13,color:v.scDelta>0?TOK.win:v.scDelta<0?TOK.loss:TOK.muted,fontWeight:700}}>SC change: {v.scDelta>0?'+':''}{v.scDelta}</div>}
          {isPractice && <div style={{marginTop:12,fontSize:12,color:TOK.muted}}>Practice mode: not ranked, no stakes, no SC, XP, or rank change.</div>}
          <div style={{display:'grid',gridTemplateColumns:'repeat(3,minmax(0,1fr))',gap:8,marginTop:14}}>
            <Stat label="Answered" value={v.answered} />
            <Stat label="Correct" value={v.correct} />
            <Stat label="Wrong" value={v.wrong} />
            <Stat label="Accuracy" value={accuracy} />
            <Stat label="Diff" value={!hide(v.myScore)&&!hide(v.oppScore)?Math.abs(Number(v.myScore)-Number(v.oppScore)):null} />
            <Stat label="Stake" value={!isPractice&&!hide(v.stake)?`${v.stake} SC`:null} />
          </div>
          {review.length>0 && (
            <div style={{marginTop:14}}>
              <button onClick={()=>setShowReview(s=>!s)} style={{minHeight:44,width:'100%',background:'transparent',border:`1px solid ${TOK.border}`,color:TOK.text,borderRadius:12,fontWeight:700}}>{showReview?'Hide':'Review'} missed questions ({review.length})</button>
              {showReview && <div style={{marginTop:8,display:'grid',gap:8}}>{review.map((r,i)=><div key={i} style={{background:TOK.raised,border:`1px solid ${TOK.border}`,borderRadius:12,padding:10,fontSize:12}}><div style={{fontWeight:700}}>{r.question||r.prompt||'Question'}</div>{!hide(r.selected)&&<div style={{color:TOK.loss}}>Your answer: {String(r.selected)}</div>}{!hide(r.correctAnswer)&&<div style={{color:TOK.win}}>Correct: {String(r.correctAnswer)}</div>}</div>)}</div>}
            </div>
          )}
        </div>
        <div style={{position:'sticky',bottom:0,marginTop:14,display:'grid',gap:8,paddingBottom:'env(safe-area-inset-bottom)'}}>
          {isUnconfirmed && <Btn primary onClick={onRetryConfirm}>Retry confirm</Btn>}
          {!isUnconfirmed && !isLoading && <Btn primary onClick={isLoss?onRevenge:onRematch}>{isLoss?'Revenge':'Rematch'}</Btn>}
          {isPractice && <Btn onClick={onNewOpponent}>Play ranked</Btn>}
          {!isLoading && !isUnconfirmed && <Btn onClick={onNewOpponent}>New opponent</Btn>}
          {!isLoading && !isUnconfirmed && <Btn onClick={onChangeCourse}>Change course</Btn>}
          {review.length>0 && !showReview && !isLoading && <Btn onClick={()=>{setShowReview(true); onReview?.();}}>Review answers</Btn>}
          {canShare && !isLoading && <Btn onClick={share}>Share</Btn>}
          <Btn onClick={onBack}>Back to Arena</Btn>
        </div>
      </div>
    </div>
  );
}
