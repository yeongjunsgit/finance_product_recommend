// Requires @viz-js/viz in an external temporary node_modules, not a project dependency.
const fs=require('node:fs');
const path=require('node:path');
const {pathToFileURL}=require('node:url');
const root=__dirname;
const schema=JSON.parse(fs.readFileSync(path.join(root,'schema.json'),'utf8'));
const esc=x=>String(x).replaceAll('&','&amp;').replaceAll('<','&lt;').replaceAll('>','&gt;').replaceAll('"','&quot;');
const groups=[['collection','01-collection'],['catalog','02-catalog'],['terms','03-terms'],['ai','04-ai-rag'],['consultation','05-consultation'],['recommendation','06-recommendation']];
function node(table,stub=false){
  let rows=`<TR><TD COLSPAN="5" BGCOLOR="${stub?'#414754':'#26394E'}"><FONT COLOR="#FFFFFF"><B>${esc(table.name)}</B>${stub?'<BR/>EXTERNAL REFERENCE':''}</FONT></TD></TR>`;
  const referenced=new Set(schema.flatMap(t=>t.foreign_keys.filter(r=>r.parent===table.name).flatMap(r=>r.target)));
  const cols=stub?table.columns.filter(c=>c.key.includes('PK')||referenced.has(c.name)):table.columns;
  for(const c of cols){
    const defaultValue=c.default==='CURRENT_TIMESTAMP'?'now()':c.default||'-';
    rows+=`<TR><TD PORT="in_${esc(c.name)}" BGCOLOR="#3D3327"><FONT COLOR="#FFCF57">${esc(c.key||' ')}</FONT></TD><TD ALIGN="LEFT">${esc(c.name)}</TD><TD ALIGN="LEFT">${esc(c.type)}</TD><TD>${c.nullable?'NULL':'NN'}</TD><TD PORT="out_${esc(c.name)}">${esc(defaultValue)}</TD></TR>`;
  }
  return `"${table.name}" [label=<<TABLE BORDER="1" COLOR="#66778B" CELLBORDER="1" CELLSPACING="0" CELLPADDING="6" BGCOLOR="#202833">${rows}</TABLE>>];`;
}
function build(group=null){
  const included=new Set(schema.filter(t=>!group||t.group===group).map(t=>t.name));
  const relations=[];const stubs=new Set();
  for(const t of schema){
    if(!included.has(t.name))continue;
    for(const fk of t.foreign_keys){
      if(!included.has(fk.parent))stubs.add(fk.parent);
      relations.push({t,fk});
    }
  }
  const dot=['digraph erd {','graph [rankdir=LR, bgcolor="#151A23", pad=0.4, nodesep=0.5, ranksep=1.4, splines=polyline, fontname="Helvetica", fontsize=20, fontcolor="#D7E2EF", label="PK / FK / NN | Parent -> Child | Green: CASCADE / Gray: RESTRICT / Orange: deferred NO ACTION"];',
    'node [shape=plain, fontname="Helvetica", fontsize=12, fontcolor="#E4ECF6"];',
    'edge [fontname="Helvetica", fontsize=10, fontcolor="#B9C8D9", arrowsize=0.6];'];
  for(const t of schema) if(included.has(t.name))dot.push(node(t));
  for(const name of stubs)dot.push(node(schema.find(t=>t.name===name),true));
  for(const {t,fk} of relations){
    const oneGroups=[t.columns.filter(c=>c.key.includes('PK')).map(c=>c.name),...t.unique.map(u=>u.split(',').map(s=>s.trim()))];
    const unique=oneGroups.some(g=>g.every(c=>fk.columns.includes(c)));
    const optional=fk.columns.some(n=>t.columns.find(c=>c.name===n).nullable);
    const color=fk.delete==='CASCADE'?'#5CD5B1':fk.delete==='RESTRICT'?'#91A5BC':'#E6AD63';
    const parentPort=fk.target[0];
    dot.push(`"${fk.parent}":out_${parentPort}:e -> "${t.name}":in_${fk.columns[0]}:w [color="${color}", label="${fk.delete}", taillabel="${optional?'0..1':'1'}", headlabel="${unique?'0..1':'0..N'}", labeldistance=2.0${fk.deferred?',style=dashed':''}];`);
  }
  dot.push('}');return dot.join('\n');
}
(async()=>{
  const {instance}=await import(pathToFileURL(path.join(process.argv[2],'@viz-js/viz/dist/viz.js')).href);
  const viz=await instance();
  const out=[];
  for(const [group,stem] of [[null,'07-full-relations'],...groups]){
    const dot=build(group);const filename=stem+(group?'.relations':'');
    fs.writeFileSync(path.join(root,filename+'.dot'),dot);
    const result=viz.render(dot,{format:'svg',engine:'dot'});
    if(result.status!=='success')throw new Error(JSON.stringify(result.errors));
    fs.writeFileSync(path.join(root,filename+'.svg'),result.output);
    out.push({file:filename+'.svg',warnings:result.errors});
  }
  console.log(JSON.stringify(out,null,2));
})().catch(e=>{console.error(e);process.exitCode=1;});
