import React, { useMemo, useState } from 'react';
import { DEMO_QUESTIONS } from '../../data/demoQuestions';

function shuffle(arr){ const a=[...arr]; for(let i=a.length-1;i>0;i--){ const j=Math.floor(Math.random()*(i+1)); [a[i],a[j]]=[a[j],a[i]]; } return a; }
function buildDemo(){ return shuffle(DEMO_QUESTIONS).slice(0,5).map(q=>({ ...q, options: shuffle(q.options) })); }

export default function ArenaLanding({ onSignIn, onCreateAccount }) {
  const [demo, setDemo] = useState(null);
  const [idx, setIdx] = useState(0);
  const [score, setScore] = useState(0);
  const [picked, setPicked] = useState(null);
  const done = demo && idx >= demo.length;
  const q = demo && !done ? demo[idx] : null;
  const start = () => { setDemo(buildDemo()); setIdx(0); setScore(0); setPicked(null); };
  const choose = (opt) => {
    if (!q || picked) return;
    setPicked(opt);
    if (opt === q.answer) setScore(s=>s+1);
    setTimeout(()=>{ setIdx(i=>i+1); setPicked(null); }, 650);
  };
  return (
    <div className="max-w-xl mx-auto px-4 py-10 space-y-6">
      <div className="rounded-3xl border border-white/10 bg-white/5 p-6 space-y-4">
        <p className="text-[10px] font-black uppercase tracking-[0.25em] text-amber-300">1v1 Arena</p>
        <h1 className="text-3xl font-black tracking-tight text-white">Challenge a scholar. Win with knowledge.</h1>
        <p className="text-sm text-white/65">Sign in to play ranked duels, or try a free demo first.</p>
        <div className="flex flex-wrap gap-3">
          <button onClick={onSignIn} className="min-h-[44px] px-5 rounded-xl bg-amber-400 text-slate-950 font-black uppercase tracking-widest text-xs">Sign in</button>
          <button onClick={onCreateAccount} className="min-h-[44px] px-5 rounded-xl border border-white/15 text-white font-black uppercase tracking-widest text-xs">Create account</button>
          <button onClick={start} className="min-h-[44px] px-5 rounded-xl border border-amber-400/40 text-amber-200 font-black uppercase tracking-widest text-xs">Try a free demo</button>
        </div>
      </div>
      {demo && !done && q && (
        <div className="rounded-3xl border border-white/10 bg-slate-950/60 p-6 space-y-4">
          <div className="flex justify-between text-[11px] font-bold text-white/50"><span>Demo</span><span>{idx+1}/{demo.length}</span></div>
          <p className="text-lg font-bold text-white">{q.question}</p>
          <div className="space-y-2">
            {q.options.map((opt) => {
              const state = picked ? (opt===q.answer ? 'correct' : opt===picked ? 'wrong' : 'idle') : 'idle';
              const cls = state==='correct' ? 'border-emerald-400/60 bg-emerald-400/10' : state==='wrong' ? 'border-rose-400/60 bg-rose-400/10' : 'border-white/10 bg-white/5 hover:bg-white/10';
              return <button key={opt} onClick={()=>choose(opt)} disabled={!!picked} className={`w-full text-left min-h-[44px] px-4 py-3 rounded-xl border text-sm font-medium text-white ${cls}`}>{opt}</button>;
            })}
          </div>
        </div>
      )}
      {done && (
        <div className="rounded-3xl border border-emerald-400/20 bg-emerald-400/10 p-6 space-y-3 text-center">
          <p className="text-2xl font-black text-white">{score}/{demo.length}</p>
          <p className="text-sm text-white/70">Demo complete. Sign in to play real 1v1 duels, earn rewards, and challenge scholars.</p>
          <div className="flex justify-center gap-3">
            <button onClick={onSignIn} className="min-h-[44px] px-5 rounded-xl bg-amber-400 text-slate-950 font-black uppercase tracking-widest text-xs">Sign in</button>
            <button onClick={start} className="min-h-[44px] px-5 rounded-xl border border-white/15 text-white font-black uppercase tracking-widest text-xs">Play demo again</button>
          </div>
        </div>
      )}
    </div>
  );
}
