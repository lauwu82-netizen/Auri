// Sincroniza legal/*.md con Supabase (tabla legal_docs). Uso: SUPABASE_ACCESS_TOKEN=... node scripts/legal-sync.js [--dry]
// El estado del archivo solo pisa al de la base si cambió el estado en el archivo (así lo que marcas en la pantalla no se pierde).
const fs = require('fs'), path = require('path');
const dir = path.join(__dirname, '..', 'legal'), REF = 'gnhhxvqjtvchjmtizzua';
const q = s => { s = String(s ?? ''); if (s.includes('$q$')) throw new Error('El texto contiene $q$'); return '$q$' + s + '$q$'; };
const date = s => s ? q(s) + '::date' : 'null';
const docs = [];
for (const f of fs.readdirSync(dir).filter(x => x.endsWith('.md') && x !== 'README.md')) {
  const t = fs.readFileSync(path.join(dir, f), 'utf8').replace(/\r/g, '');
  const m = t.match(/^---\n([\s\S]*?)\n---\n([\s\S]*)$/); if (!m) throw new Error('Sin encabezado: ' + f);
  const fm = {}; m[1].split('\n').forEach(l => { const i = l.indexOf(':'); if (i > 0) fm[l.slice(0, i).trim()] = l.slice(i + 1).trim(); });
  const sec = {}; let cur = null;
  m[2].split('\n').forEach(l => { const h = l.match(/^## @(\w+)\s*$/); if (h) { cur = h[1]; sec[cur] = []; } else if (cur) sec[cur].push(l); });
  Object.keys(sec).forEach(k => { sec[k] = sec[k].join('\n').trim(); });
  if (!fm.slug || fm.slug !== f.replace(/\.md$/, '')) throw new Error('slug distinto al nombre: ' + f);
  docs.push({ fm, sec });
}
const sql = docs.map(({ fm, sec }) => `insert into public.legal_docs (slug,title,cat,grp,status,file_status,version,ord,jur,jur_pending,sent_at,reviewer,approved_at,approved_by,summary,body,app_body,obs,changes_req,changes_done,gaps,log,synced_at) values (${q(fm.slug)},${q(fm.title)},${q(fm.cat)},${q(fm.grp)},${q(fm.status)},${q(fm.status)},${q(fm.version)},${+fm.order || 0},${q(fm.jur)},${q(fm.jur_pending)},${date(fm.sent_at)},${q(fm.reviewer)},${date(fm.approved_at)},${q(fm.approved_by)},${q(sec.summary)},${q(sec.body)},${q(sec.app)},${q(sec.obs)},${q(sec.changes_req)},${q(sec.changes_done)},${q(sec.gaps)},${q(sec.log)},now())
on conflict (slug) do update set title=excluded.title,cat=excluded.cat,grp=excluded.grp,version=excluded.version,ord=excluded.ord,jur=excluded.jur,jur_pending=excluded.jur_pending,sent_at=excluded.sent_at,reviewer=excluded.reviewer,summary=excluded.summary,body=excluded.body,app_body=excluded.app_body,obs=excluded.obs,changes_req=excluded.changes_req,changes_done=excluded.changes_done,gaps=excluded.gaps,log=excluded.log,synced_at=now(),
 status=case when public.legal_docs.file_status is distinct from excluded.file_status then excluded.status else public.legal_docs.status end,
 approved_at=case when public.legal_docs.file_status is distinct from excluded.file_status then excluded.approved_at else public.legal_docs.approved_at end,
 approved_by=case when public.legal_docs.file_status is distinct from excluded.file_status then excluded.approved_by else public.legal_docs.approved_by end,
 grp=excluded.grp, file_status=excluded.file_status;`).join('\n');
(async () => {
  console.log(docs.length + ' documentos leídos');
  if (process.argv.includes('--dry')) { fs.writeFileSync(process.env.OUT || '/dev/stdout', sql); return; }
  const tok = process.env.SUPABASE_ACCESS_TOKEN; if (!tok) { console.error('Falta SUPABASE_ACCESS_TOKEN'); process.exit(1); }
  const r = await fetch(`https://api.supabase.com/v1/projects/${REF}/database/query`, { method: 'POST', headers: { Authorization: 'Bearer ' + tok, 'Content-Type': 'application/json' }, body: JSON.stringify({ query: sql }) });
  const x = await r.text(); if (!r.ok) { console.error('Error ' + r.status + ': ' + x.slice(0, 500)); process.exit(1); } console.log('Sincronizado');
})();
