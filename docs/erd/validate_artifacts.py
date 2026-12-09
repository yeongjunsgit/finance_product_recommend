"""Validate generated artifacts and links without third-party dependencies."""
import hashlib
import json
from pathlib import Path
import re
import struct
import xml.etree.ElementTree as ET

root=Path(__file__).resolve().parent
schema=json.loads((root/'schema.json').read_text(encoding='utf-8'))
expected_tables=len(schema)
expected_columns=sum(len(t['columns']) for t in schema)
expected_fk=sum(len(t['foreign_keys']) for t in schema)
report=json.loads((root/'validation-results.json').read_text(encoding='utf-8'))
assert report['status']=='PASS',report
assert report['table_count']==expected_tables==40
assert report['schema_sha256']==hashlib.sha256((root/'schema.sql').read_bytes()).hexdigest()
ns={'s':'http://www.w3.org/2000/svg'}
graph=ET.parse(root/'07-full-relations.svg')
nodes=graph.findall('.//s:g[@class="node"]',ns)
edges=graph.findall('.//s:g[@class="edge"]',ns)
assert len(nodes)==expected_tables,(len(nodes),expected_tables)
assert len(edges)==expected_fk,(len(edges),expected_fk)
assert expected_columns==382
missing=[]
for doc in [root/'README.md',root/'ERD_설계서.md',root/'OAuth_로그인_설계.md']:
    text=doc.read_text(encoding='utf-8')
    for link in re.findall(r'\]\((\.{1,2}/[^)]+)\)',text):
        if not (doc.parent/link.split('#')[0]).exists(): missing.append((doc.name,link))
    for block in text.split('\n\n'):
        if block.startswith('|'):
            counts=[line.count('|') for line in block.splitlines() if line.startswith('|')]
            assert len(set(counts))==1,(doc.name,counts)
assert not missing,missing
pngs=[]
for f in root.glob('*.png'):
    b=f.read_bytes()
    assert b[:8]==b'\x89PNG\r\n\x1a\n',f.name
    width,height=struct.unpack('>II',b[16:24])
    pngs.append({'file':f.name,'width':width,'height':height})
for f in root.glob('*.svg'): ET.parse(f)
assert len(pngs)==15,len(pngs)
print(json.dumps({'tables':expected_tables,'columns':expected_columns,'foreign_keys':expected_fk,
                  'ddl_checks':report['check_count'],'png_files':len(pngs),'links':'PASS','svg_xml':'PASS','sql_hash':'PASS'},ensure_ascii=False))
