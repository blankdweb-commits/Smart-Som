import fs from 'node:fs';
import crypto from 'node:crypto';

export const LIVE_OPTION_KEYS = ['A','B','C','D'];
export const LIVE_SUBJECTS = new Set(['Anatomy & Physiology','Foundation of Nursing','Medical-Surgical Nursing']);

export function normText(s){ return String(s ?? '').replace(/\r\n/g,'\n').replace(/[ \t]+/g,' ').trim(); }
export function normKey(s){ return normText(s).toLowerCase().replace(/[^a-z0-9]+/g,' ').trim(); }
export function md5(s){ return crypto.createHash('md5').update(s).digest('hex'); }
export function sha256(s){ return crypto.createHash('sha256').update(s).digest('hex'); }
export function sha256File(p){ return crypto.createHash('sha256').update(fs.readFileSync(p)).digest('hex'); }

export function readJsonFile(file){
  const buf = fs.readFileSync(file);
  if(buf.length===0) return {ok:false, reason:'EMPTY_FILE', buf};
  if(buf.every(b=>b===0)) return {ok:false, reason:'ALL_ZERO_BYTES', buf};
  try{
    const text = buf.toString('utf8').replace(/^\uFEFF/,'');
    const json = JSON.parse(text);
    return {ok:true, json, buf};
  }catch(e){ return {ok:false, reason:'INVALID_JSON', err:String(e), buf}; }
}

export function detectTopArray(json){
  if(Array.isArray(json)) return {ok:true, rows:json};
  if(json && Array.isArray(json.questions)) return {ok:true, rows:json.questions};
  if(json && Array.isArray(json.data)) return {ok:true, rows:json.data};
  return {ok:false, reason:'UNSUPPORTED_TOP_LEVEL'};
}

function optionsToABCD(options){
  if(!options || typeof options!=='object' || Array.isArray(options)) return null;
  const out={};
  for(const k of LIVE_OPTION_KEYS){ const v=options[k]; if(typeof v!=='string' || !normText(v)) return null; out[k]=normText(v); }
  return out;
}

function findLetterForText(options, correctText){
  const target=normKey(correctText);
  if(!target) return null;
  const matches=[];
  for(const k of LIVE_OPTION_KEYS){ if(normKey(options[k])===target) matches.push(k); }
  return matches.length===1 ? matches[0] : null;
}

function normalizeExplanation(v){
  // Preserve live shape where possible; live existing rows use jsonb arrays.
  if(v==null) return null;
  if(Array.isArray(v)){
    const t=v.map(x=>normText(String(x))).filter(Boolean);
    return t.length ? t : null;
  }
  if(typeof v==='string'){ const t=normText(v); return t ? t : null; }
  if(typeof v==='object'){
    const t=v.map ? v : v; // no-op
    return v;
  }
  const t=normText(String(v)); return t||null;
}

export function adaptAnatRh(record, sourceFile){
  const options=optionsToABCD(record.options);
  const correct=options ? findLetterForText(options, record.correct_answer) : null;
  const question=normText(record.question);
  const explanation=normalizeExplanation(record.rationale);
  const diffRaw = normText(record.difficulty);
  const difficulty = diffRaw ? (diffRaw.toLowerCase()==='hard'?'Hard':diffRaw.toLowerCase()==='medium'?'Medium':diffRaw.toLowerCase()==='easy'?'Easy':diffRaw) : null;
  return {
    raw:record,
    subject: normText(record.course),
    topic: normText(record.topic) || null,
    question_text: question,
    options,
    correct_answer: correct,
    explanation,
    difficulty,
    cognitive_level: normText(record.cognitive_level) || null,
    category: null,
    source_file: sourceFile,
    source_id: record.id==null?null:String(record.id),
    verify_flag: record.verify_flag,
  };
}

export function adaptFon(record, sourceFile){
  const options=optionsToABCD(record.options);
  let correct=null;
  if(options){
    const letter=normText(record.correct).toUpperCase();
    if(LIVE_OPTION_KEYS.includes(letter)) correct=letter;
    else correct=findLetterForText(options, record.correct_text || record.correct);
    // FON has correct letter and correct_text; verify consistency if both present
    if(correct && normText(record.correct_text)){
      const byText=findLetterForText(options, record.correct_text);
      if(byText && byText!==correct) correct=null; // inconsistent
    }
  }
  const diffRaw = normText(record.difficulty);
  const difficulty = diffRaw ? (diffRaw.toLowerCase()==='hard'?'Hard':diffRaw.toLowerCase()==='medium'?'Medium':diffRaw.toLowerCase()==='easy'?'Easy':diffRaw) : null;
  return {
    raw:record,
    subject: 'Foundation of Nursing',
    topic: normText(record.topic) || null,
    question_text: normText(record.question),
    options,
    correct_answer: correct,
    explanation: normalizeExplanation(record.explanation),
    difficulty,
    cognitive_level: normText(record.cognitive_level) || null,
    category: normText(record.category) || null,
    source_file: sourceFile,
    source_id: record.number==null?null:String(record.number),
    verify_flag: record.verify_flag,
  };
}

function parseMedsurgCorrect(options, correctRaw){
  const raw=normText(correctRaw);
  const m=raw.match(/^([A-Da-d])s*[).:-]s*(.*)$/);
  if(m){
    const letter=m[1].toUpperCase();
    const rest=normText(m[2]);
    if(options && options[letter] && (!rest || normKey(options[letter])===normKey(rest))) return letter;
  }
  return findLetterForText(options, raw);
}
function parseMedsurgTopic(tag){
  const raw=normText(tag);
  if(!raw) return null;
  const parts=raw.split('·').map(p=>normText(p)).filter(Boolean);
  if(parts.length>=2) return parts[1];
  return parts[0]||null;
}
export function adaptMedsurg(record, sourceFile){
  const options=optionsToABCD(record.options);
  const correct=options ? parseMedsurgCorrect(options, record.correct) : null;
  return {
    raw:record,
    subject: 'Medical-Surgical Nursing',
    topic: parseMedsurgTopic(record.tag),
    question_text: normText(record.stem),
    options,
    correct_answer: correct,
    explanation: normalizeExplanation(record.rationale),
    difficulty: 'Hard',
    cognitive_level: null,
    category: null,
    source_file: sourceFile,
    source_id: record.number==null?null:String(record.number),
    verify_flag: record.verify_flag,
  };
}

export function detectPharmAdapter(json){
  const det=detectTopArray(json);
  if(!det.ok) return {ok:false, reason:det.reason};
  const first=det.rows[0] || {};
  const keys=Object.keys(first);
  const has = (...ks)=>ks.every(k=>keys.includes(k));
  if(has('id','course','topic','question','options','correct_answer','rationale')) return {ok:true, kind:'anatRh', rows:det.rows};
  if(has('number','question','options','correct','correct_text','explanation','subject')) return {ok:true, kind:'fon', rows:det.rows};
  if(has('number','stem','options','correct','rationale','tag')) return {ok:true, kind:'medsurg', rows:det.rows};
  return {ok:false, reason:'UNKNOWN_PHARM_SCHEMA', keys};
}

export function adaptByKind(kind, record, sourceFile){
  if(kind==='anatRh') return adaptAnatRh(record, sourceFile);
  if(kind==='fon') return adaptFon(record, sourceFile);
  if(kind==='medsurg') return adaptMedsurg(record, sourceFile);
  throw new Error('unknown kind '+kind);
}

export function isUnverified(v){
  if(v===undefined || v===null) return false;
  if(v===false || v===0) return false;
  if(typeof v==='string'){
    const t=v.trim().toLowerCase();
    if(!t) return false;
    if(['false','0','no','n','verified','ok','pass','true-verified'].includes(t)) return false;
    return true; // any other non-empty string treated as unverified unless proven otherwise
  }
  return !!v;
}

export function validateAdapted(a){
  const reasons=[];
  if(!a.question_text || a.question_text.length<8) reasons.push('QUESTION_TOO_SHORT_OR_EMPTY');
  if(!a.options) reasons.push('BAD_OPTIONS');
  if(!a.correct_answer || !LIVE_OPTION_KEYS.includes(a.correct_answer)) reasons.push('BAD_CORRECT_ANSWER');
  if(a.options && a.correct_answer && !a.options[a.correct_answer]) reasons.push('CORRECT_NOT_IN_OPTIONS');
  if(!a.explanation) reasons.push('MISSING_EXPLANATION');
  if(!a.subject) reasons.push('MISSING_SUBJECT');
  return {ok: reasons.length===0, reasons};
}

export function contentHash(a){
  // Live formula (scripts/seed-blitz-duel-questions.mjs):
  // sha256( question_text.trim().toLowerCase() + '|' + A|B|C|D trimmed-lowercased )
  const o=a.options||{};
  return sha256(
    normText(a.question_text).trim().toLowerCase() + '|' +
    LIVE_OPTION_KEYS.map(k=>normText(o[k] ?? '').trim().toLowerCase()).join('|')
  );
}
