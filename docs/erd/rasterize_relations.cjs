const fs=require('node:fs');
const path=require('node:path');
const {Resvg}=require(path.join(process.argv[2],'@resvg/resvg-js'));
const root=__dirname;
const files=fs.readdirSync(root).filter(f=>f.endsWith('.relations.svg')||f==='07-full-relations.svg');
for(const name of files){
  const svg=fs.readFileSync(path.join(root,name),'utf8');
  const renderer=new Resvg(svg,{fitTo:{mode:'width',value:name.startsWith('07-')?5200:3800},
    font:{fontFiles:['C:/Windows/Fonts/arial.ttf'],loadSystemFonts:false,defaultFontFamily:'Arial'}});
  const rendered=renderer.render();
  const target=name.replace(/\.svg$/,'.png');
  fs.writeFileSync(path.join(root,target),rendered.asPng());
  console.log(JSON.stringify({file:target,width:rendered.width,height:rendered.height}));
}
