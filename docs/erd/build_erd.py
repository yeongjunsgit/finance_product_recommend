"""Generate a reviewable PostgreSQL schema, dictionary and table-style ERDs.

Standard library only. Schema metadata is the single source of truth.
Run from repository root: python docs/erd/build_erd.py
"""
from pathlib import Path
import html
import json
import textwrap
import unicodedata

ROOT = Path(__file__).resolve().parent
TABLES = []


def table(name, label, group, purpose, rows, *, unique=(), checks=(), indexes=(), notes=()):
    columns = []
    for row in rows.strip().splitlines():
        bits = [s.strip() for s in row.split('|')]
        if len(bits) != 6:
            raise ValueError((name, row))
        key, local, column, dtype, default, comment = bits
        nullable = key.endswith('?')
        key = key.rstrip('?')
        columns.append(dict(key=key, label=local, name=column, type=dtype,
                            nullable=nullable, default=default or None, comment=comment))
    value = dict(name=name, label=label, group=group, purpose=purpose, columns=columns,
                 unique=list(unique), checks=list(checks), indexes=list(indexes),
                 notes=list(notes), foreign_keys=[])
    TABLES.append(value)
    return value


def fk(t, columns, parent, target='id', delete='RESTRICT', deferred=False):
    t['foreign_keys'].append(dict(columns=columns.split(','), parent=parent,
                                  target=target.split(','), delete=delete, deferred=deferred))


def statuses(column, *values):
    return column + ' IN (' + ', '.join("'" + v + "'" for v in values) + ')'


def object_check(column):
    return "jsonb_typeof(" + column + ") = 'object'"


# Imported after helpers are defined; each file calls table/fk with explicit data.
namespace = globals()
for filename in ['schema_public.py', 'schema_ai.py', 'schema_private.py', 'schema_conditions.py']:
    exec(compile((ROOT / filename).read_text(encoding='utf-8'), filename, 'exec'), namespace)

for t in TABLES:
    for c in t['columns']:
        if c['type']=='CHAR(64)':
            t['checks'].append(c['name']+" ~ '^[0-9a-f]{64}$'")
        if c['name']=='product_type' and t['name']!='products':
            t['checks'].append(statuses('product_type','DEPOSIT','SAVING','MORTGAGE','JEONSE','CREDIT','BUSINESS_LOAN','PENSION'))


def check_metadata():
    names = {t['name']:t for t in TABLES}
    assert len(names) == len(TABLES)
    for t in TABLES:
        cols = {c['name'] for c in t['columns']}
        assert len(cols) == len(t['columns']), t['name']
        assert any('PK' in c['key'] for c in t['columns']), t['name']
        for rel in t['foreign_keys']:
            assert set(rel['columns']) <= cols, (t['name'],rel)
            assert rel['parent'] in names, rel
            assert set(rel['target']) <= {c['name'] for c in names[rel['parent']]['columns']}, rel
            assert len(rel['columns']) == len(rel['target']), rel


def sql_schema():
    out = ["-- PostgreSQL 19 reference design; not a deployed migration.",
           "-- Generated 2026-11-26. All application lifecycle requirements are in ERD_설계서.md.",
           "BEGIN;"]
    for t in TABLES:
        lines=[]
        pk=[c['name'] for c in t['columns'] if 'PK' in c['key']]
        for c in t['columns']:
            line=f"    {c['name']} {c['type']}"
            if c['default']=='IDENTITY': line+=' GENERATED ALWAYS AS IDENTITY'
            elif c['default'] is not None: line+=' DEFAULT '+c['default']
            if not c['nullable']: line+=' NOT NULL'
            lines.append(line)
        lines.append(f"    CONSTRAINT pk_{t['name']} PRIMARY KEY ({', '.join(pk)})")
        for i,u in enumerate(t['unique'],1):
            lines.append(f"    CONSTRAINT uq_{t['name']}_{i} UNIQUE ({u})")
        for i,ck in enumerate(t['checks'],1):
            lines.append(f"    CONSTRAINT ck_{t['name']}_{i} CHECK ({ck})")
        out.append(f"CREATE TABLE {t['name']} (\n"+',\n'.join(lines)+'\n);')
        escaped=t['purpose'].replace("'","''")
        out.append(f"COMMENT ON TABLE {t['name']} IS '{escaped}';")
        for c in t['columns']:
            escaped=(c['label']+'; '+c['comment']).replace("'","''")
            out.append(f"COMMENT ON COLUMN {t['name']}.{c['name']} IS '{escaped}';")
    for t in TABLES:
        for i,rel in enumerate(t['foreign_keys'],1):
            statement=(f"ALTER TABLE {t['name']} ADD CONSTRAINT fk_{t['name']}_{i} "
                f"FOREIGN KEY ({', '.join(rel['columns'])}) REFERENCES {rel['parent']} "
                f"({', '.join(rel['target'])}) ON DELETE {rel['delete']} ON UPDATE NO ACTION")
            if rel['deferred']: statement+=' DEFERRABLE INITIALLY DEFERRED'
            out.append(statement+';')
        for i,index in enumerate(t['indexes'],1):
            unique=index.startswith('UNIQUE ')
            expr=index[len('UNIQUE '):] if unique else index
            out.append(f"CREATE {'UNIQUE ' if unique else ''}INDEX ix_{t['name']}_{i} ON {t['name']} {expr};")
        # Composite references need indexes on child columns for joins/deletes.
        seen=set()
        pk=tuple(c['name'] for c in t['columns'] if 'PK' in c['key'])
        for i,rel in enumerate(t['foreign_keys'],1):
            columns=tuple(rel['columns'])
            if columns not in seen and pk[:len(columns)] != columns:
                out.append(f"CREATE INDEX ix_{t['name']}_fk{i} ON {t['name']} ({', '.join(columns)});")
            seen.add(columns)
    out.append('COMMIT;')
    return '\n\n'.join(out)+'\n'


GROUPS = [
    ('collection','01-collection','수집 실행과 페이지'),
    ('catalog','02-catalog','상품·버전·등재 상태'),
    ('terms','03-terms','상품군별 조건과 금리'),
    ('ai','04-ai-rag','AI 정제와 RAG 근거'),
    ('consultation','05-consultation','회원·OAuth·상담·조건·질문'),
    ('recommendation','06-recommendation','추천 실행·후보·설명 근거'),
]


def dictionary():
    intro=(ROOT/'design_intro.md').read_text(encoding='utf-8')
    out=[intro, '\n## 테이블 목록\n', '| 영역 | 테이블 | 한글명 | 역할 |', '|---|---|---|---|']
    for t in TABLES:
        group=next(g[2] for g in GROUPS if g[0]==t['group'])
        out.append(f"| {group} | `{t['name']}` | {t['label']} | {t['purpose']} |")
    for group,filename,label in GROUPS:
        out.extend([f'\n## {label}\n',f'![{label}](./{filename}.png)\n',f'[확대·편집용 표 SVG](./{filename}.svg) · [실제 FK 연결선 관계도](./{filename}.relations.svg)\n'])
        for t in [t for t in TABLES if t['group']==group]:
            out.extend([f"\n### {t['name']} — {t['label']}\n",t['purpose']+'\n',
                '| 키 | 한글명 | 컬럼 | 자료형 | NULL | 기본값 | 설명 |',
                '|---|---|---|---|---|---|---|'])
            for c in t['columns']:
                default=c['default'] or '없음'
                out.append(f"| {c['key'] or '—'} | {c['label']} | `{c['name']}` | `{c['type']}` | {'허용' if c['nullable'] else 'NOT NULL'} | `{default}` | {c['comment']} |")
            out.append('\n**테이블 제약·인덱스**\n')
            for u in t['unique']: out.append(f'- `UNIQUE ({u})`')
            for ck in t['checks']: out.append(f'- `CHECK ({ck})`')
            for rel in t['foreign_keys']:
                defer='; `DEFERRABLE INITIALLY DEFERRED`' if rel['deferred'] else ''
                out.append(f"- `FK ({', '.join(rel['columns'])}) → {rel['parent']} ({', '.join(rel['target'])}) ON DELETE {rel['delete']} ON UPDATE NO ACTION`{defer}")
            for idx in t['indexes']: out.append(f'- 조회/중복 제한 인덱스: `{idx}`')
            for note in t['notes']: out.append('- '+note)
            out.append('- FK 자식 컬럼에 필요한 조회 인덱스는 DDL에 함께 생성한다. PK·UNIQUE가 이미 제공하는 인덱스와 실제 실행 계획은 구현 시 조정한다.')
    out.extend(['\n## 전체 외래키와 삭제 정책\n',
                '| 자식 테이블 | 자식 컬럼 | 부모와 참조 컬럼 | 부모 삭제 시 | 지연 검사 |',
                '|---|---|---|---|---|'])
    for t in TABLES:
        for r in t['foreign_keys']:
            out.append(f"| `{t['name']}` | `{', '.join(r['columns'])}` | `{r['parent']} ({', '.join(r['target'])})` | {r['delete']} | {'트랜잭션 끝' if r['deferred'] else '즉시'} |")
    out.append('\n'+(ROOT/'design_rules.md').read_text(encoding='utf-8'))
    return '\n'.join(out)+'\n'


# SVG plus primitive render data. Native PowerShell renderer exports PNG without network.
class Drawing:
    def __init__(self): self.ops=[]
    def rect(self,x,y,w,h,fill,stroke='#444F61'): self.ops.append(dict(kind='rect',x=x,y=y,w=w,h=h,fill=fill,stroke=stroke))
    def text(self,x,y,w,h,text,size=17,color='#E5EAF2',bold=False): self.ops.append(dict(kind='text',x=x,y=y,w=w,h=h,text=text,size=size,color=color,bold=bold))
    def line(self,x1,y1,x2,y2,color='#61728A'): self.ops.append(dict(kind='line',x1=x1,y1=y1,x2=x2,y2=y2,color=color))
    def save(self,stem,width,height):
        (ROOT/(stem+'.draw.json')).write_text(json.dumps(dict(width=width,height=height,ops=self.ops),ensure_ascii=False),encoding='utf-8')
        svg=[f'<svg xmlns="http://www.w3.org/2000/svg" width="{width}" height="{height}" viewBox="0 0 {width} {height}">',
             '<rect width="100%" height="100%" fill="#151A23"/>',
             '<g font-family="Malgun Gothic, sans-serif">']
        for o in self.ops:
            if o['kind']=='rect': svg.append(f'<rect x="{o["x"]}" y="{o["y"]}" width="{o["w"]}" height="{o["h"]}" fill="{o["fill"]}" stroke="{o["stroke"]}"/>')
            elif o['kind']=='line': svg.append(f'<line x1="{o["x1"]}" y1="{o["y1"]}" x2="{o["x2"]}" y2="{o["y2"]}" stroke="{o["color"]}" stroke-width="2"/>')
            else:
                for i,line in enumerate(o['text'].split('\n')):
                    svg.append(f'<text x="{o["x"]}" y="{o["y"]+o["size"]+i*(o["size"]+5)}" font-size="{o["size"]}" font-weight="{"bold" if o["bold"] else "normal"}" fill="{o["color"]}">{html.escape(line)}</text>')
        svg.append('</g></svg>')
        (ROOT/(stem+'.svg')).write_text('\n'.join(svg),encoding='utf-8')


def wrap(text,width,size=17):
    max_units=max(1,int(width/(size*.56)))
    lines=[];line='';units=0
    for ch in text:
        step=2 if unicodedata.east_asian_width(ch) in 'WF' else 1
        if ch=='\n' or units+step>max_units:
            lines.append(line);line='';units=0
            if ch=='\n': continue
        line+=ch;units+=step
    lines.append(line)
    return '\n'.join(lines)


def detailed_diagrams():
    widths=[75,150,310,210,100,165,540]
    card_width=sum(widths)
    for group,stem,title in GROUPS:
        d=Drawing();y=175
        d.text(60,35,3200,70,'AI 금융상품 추천 | '+title,34,bold=True)
        d.text(62,99,3200,48,'PostgreSQL 19 기준 설계안 · PK 기본키 / FK 외래키 / UQ 유일 · 원문과 과거 추천 보존',20,'#A8B6CB')
        items=[t for t in TABLES if t['group']==group]
        for offset in range(0,len(items),2):
            heights=[]
            for j,t in enumerate(items[offset:offset+2]):
                x=60+j*(card_width+80);top=y
                d.rect(x,y,card_width,48,'#222B3A')
                d.text(x+12,y+7,card_width-24,40,t['name']+'  |  '+t['label'],23,bold=True)
                yy=y+48
                d.rect(x,yy,card_width,32,'#4B3828')
                xx=x
                for heading,w in zip(['키','한글명','컬럼','자료형','NULL','기본값','설명'],widths):
                    d.text(xx+7,yy+5,w-12,25,heading,16,'#FFDBA1',True);xx+=w
                yy+=32
                for index,c in enumerate(t['columns']):
                    shown_default='now()' if c['default']=='CURRENT_TIMESTAMP' else c['default'] or '—'
                    values=[c['key'] or '',c['label'],c['name'],c['type'],'NULL' if c['nullable'] else 'NOT NULL',shown_default,c['comment']]
                    values=[wrap(v,w-16) for v,w in zip(values,widths)]
                    h=max(v.count('\n')+1 for v in values)*22+12
                    d.rect(x,yy,card_width,h,'#20252E' if index%2==0 else '#292F3A')
                    xx=x
                    for k,(v,w) in enumerate(zip(values,widths)):
                        d.text(xx+7,yy+5,w-12,h-8,v,17,'#FFCF57' if k==0 else '#E5EAF2');d.line(xx,yy,xx,yy+h,'#3E4654');xx+=w
                    yy+=h
                footer=[]
                for u in t['unique']: footer.append('UQ ('+u+')')
                for rel in t['foreign_keys']:
                    footer.append('FK ('+', '.join(rel['columns'])+') → '+rel['parent']+' ('+', '.join(rel['target'])+') / DELETE '+rel['delete'])
                if t['checks']:footer.append('CHECK '+str(len(t['checks']))+'개: 전체 식은 설계서·DDL 참조')
                for idx in t['indexes']:
                    if idx.startswith('UNIQUE '):footer.append('부분/표현식 UQ: '+idx)
                body=wrap('\n'.join(footer) or 'PK 이외 제약은 설계서 참조',card_width-26,17)
                h=(body.count('\n')+1)*22+20
                d.rect(x,yy,card_width,h,'#172A31')
                d.text(x+12,yy+8,card_width-24,h-12,body,17,'#A2E1D7')
                heights.append(yy+h-top)
            y+=max(heights)+60
        d.text(60,y,3200,50,'표의 FK는 실제 관계입니다. 전체 관계·CASCADE 경로와 애플리케이션 검사 항목은 ERD_설계서.md에 정리했습니다.',20,'#A8B6CB')
        d.save(stem,card_width*2+200,y+90)


def overview():
    d=Drawing();w=2350;h=1500
    d.text(65,35,2200,70,'AI 금융상품 추천 서비스 | ERD 관계 개요',40,bold=True)
    d.text(67,109,2200,55,f'{len(TABLES)}개 테이블 · 주요 흐름 1:N · 모든 FK와 복합 제약은 상세 설계서·DDL 참조',23,'#A8B6CB')
    groups=[('collection',65,240,650,320),('catalog',860,240,650,430),('terms',1655,240,630,430),
            ('consultation',65,850,650,460),('recommendation',860,850,650,460),('ai',1655,850,630,400)]
    for g,x,y,cw,ch in groups:
        label=next(v[2] for v in GROUPS if v[0]==g)
        d.rect(x,y,cw,ch,'#202B3D','#61728A');d.text(x+18,y+13,cw-36,45,label,27,'#99C2FF',True)
        yy=y+70
        for t in [t for t in TABLES if t['group']==g]:
            d.text(x+20,yy,cw-40,37,t['name'],23);yy+=39
    for a in [(715,365,860,365),(1510,365,1655,365),(1185,670,1185,850),(715,1030,860,1030),(1655,1050,1510,1050),(1970,670,1970,850)]:
        d.line(*a,'#65BBAE')
        x1,y1,x2,y2=a
        if y1==y2:
            dx=1 if x2>x1 else -1;d.line(x2,y2,x2-12*dx,y2-8,'#65BBAE');d.line(x2,y2,x2-12*dx,y2+8,'#65BBAE')
        else:d.line(x2,y2,x2-8,y2-12,'#65BBAE');d.line(x2,y2,x2+8,y2-12,'#65BBAE')
    d.text(720,315,140,45,'관측·상태',19,'#A2E1D7');d.text(1515,315,140,45,'상세 조건',19,'#A2E1D7')
    d.text(1205,715,390,70,'상품·옵션 버전 참조',20,'#A2E1D7')
    d.text(90,660,580,100,'회원 삭제 → OAuth 연결·상담 CASCADE\n공통 제공자·공시·RAG 근거는 유지',22,'#A2E1D7')
    d.text(720,980,140,45,'조건·실행',19,'#A2E1D7');d.text(1518,990,135,45,'근거 참조',19,'#A2E1D7')
    d.text(65,1380,2200,80,'영역 간 화살표는 업무 관계 개요입니다. 테이블별 컬럼과 참조 방향은 6개 상세 ERD 및 외래키 목록에서 확인합니다.',23,'#A8B6CB')
    d.save('00-overview',w,h)


def user_preview():
    data=json.loads((ROOT/'05-consultation.draw.json').read_text(encoding='utf-8'))
    d=Drawing()
    d.text(60,32,1550,65,'users | 회원 테이블 예시',34,bold=True)
    d.text(62,102,1550,40,'모든 테이블은 같은 형식으로 정의했습니다. 상세 제약은 ERD_설계서.md를 참조하세요.',18,'#A8B6CB')
    cutoff=min(o['y'] for o in data['ops'] if o['kind']=='rect' and o['x']==60 and o['y']>175 and o['fill']=='#222B3A')
    for op in data['ops']:
        x=op.get('x',op.get('x1',99999)); y=op.get('y',op.get('y1',-1))
        if x<1650 and 175<=y<cutoff:
            d.ops.append(op)
    end=max(o.get('y',0)+o.get('h',0) for o in d.ops)
    d.save('08-user-example',1700,int(end+55))


if __name__=='__main__':
    check_metadata()
    (ROOT/'schema.json').write_text(json.dumps(TABLES,ensure_ascii=False,indent=2),encoding='utf-8')
    (ROOT/'schema.sql').write_text(sql_schema(),encoding='utf-8')
    (ROOT/'ERD_설계서.md').write_text(dictionary(),encoding='utf-8')
    detailed_diagrams();overview();user_preview()
    print(json.dumps({'tables':len(TABLES),'columns':sum(len(t['columns']) for t in TABLES),'foreign_keys':sum(len(t['foreign_keys']) for t in TABLES),'diagrams':7}))
