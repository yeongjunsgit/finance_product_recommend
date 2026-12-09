"""Check documented JSON and condition references; does not test an API server."""
import json
import re
from decimal import Decimal
from pathlib import Path

docs = Path(__file__).resolve().parent.parent
summary = (docs / 'API_요약.md').read_text(encoding='utf-8')
detail = (docs / 'API_기초_설계.md').read_text(encoding='utf-8')
examples = [json.loads(s) for s in re.findall(r'```json\s*\n(.*?)\n```', summary, re.S)]
routes = lambda s: {(method, url.removeprefix('/api/v1')) for method, url in re.findall(r'(GET|POST|PATCH|DELETE) (/[^`\s]+)', s)}
assert routes(summary) == routes(detail), (routes(summary)-routes(detail), routes(detail)-routes(summary))
assert len(routes(summary)) == 24
items = []
prompts = []
def walk(value):
    if isinstance(value, dict):
        if 'product_snapshot' in value and 'condition_evaluations' in value:
            items.append(value)
        if 'answer_to_prompt' in value:
            prompts.append(value['answer_to_prompt'])
        if 'conditions' in value and 'information_gaps' in value:
            assert 'unconfirmed_conditions' not in value
        for child in value.values(): walk(child)
    elif isinstance(value, list):
        for child in value: walk(child)
for example in examples: walk(example)
assert items and prompts
for item in items:
    evaluations = {e['id']: e for e in item['condition_evaluations']}
    for condition in item['unconfirmed_conditions']:
        evaluation = evaluations[condition['evaluation_id']]
        assert condition['product_condition_id'] == evaluation['product_condition_id']
        assert condition['reason_code'] == evaluation['reason_code']
    for prompt in item['follow_up_prompts']:
        assert set(prompt['evaluation_ids']) <= evaluations.keys()
    rate = item['rate_breakdown']
    # This documented savings example has additive, compatible benefits only.
    applied = sum((Decimal(b['delta_percentage_points']) for b in rate['applied_benefits']), Decimal(0))
    potential = sum((Decimal(b['delta_percentage_points']) for b in rate['potential_benefits']), Decimal(0))
    assert applied == Decimal(rate['applied_bonus_percentage_points'])
    assert Decimal(rate['base_rate_percent']) + applied == Decimal(rate['current_rate_percent'])
    assert Decimal(rate['current_rate_percent']) + potential == Decimal(rate['potential_total_rate_percent'])
    for benefit in rate['applied_benefits']:
        e = evaluations[benefit['evaluation_id']]
        assert e['result'] == 'MET' and e['benefit_status'] == 'APPLIED'
    for benefit in rate['potential_benefits']:
        assert evaluations[benefit['evaluation_id']]['benefit_status'] == 'POTENTIAL'
for prompt in prompts:
    assert any(i['id'] == prompt['item_id'] and any(p['prompt_key'] == prompt['prompt_key'] for p in i['follow_up_prompts']) for i in items)
print(json.dumps({'json_examples': len(examples), 'external_routes': len(routes(summary)), 'condition_references_and_example_rates': 'PASS'}))
