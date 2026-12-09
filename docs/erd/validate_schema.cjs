// Usage: node docs/erd/validate_schema.cjs <temporary node_modules directory>
// In-memory only: does not connect to or change any user database.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const crypto = require('node:crypto');
const {PGlite} = require(path.join(process.argv[2], '@electric-sql/pglite'));

async function main() {
  const db = new PGlite();
  const checks=[];
  const report={checked_date_kst:'2026-12-07', engine:'PGlite in-memory PostgreSQL',
    schema_sha256:crypto.createHash('sha256').update(fs.readFileSync(path.join(__dirname,'schema.sql'))).digest('hex'),
    pglite_version:require(path.join(process.argv[2],'@electric-sql/pglite/package.json')).version,
    checks, limitations:['Not deployed to a standalone PostgreSQL 19 server.',
      'No actual OAuth login, token validation, authenticated Finlife ingestion, application authorization, concurrency or AI accuracy tested.']};
  async function test(name,fn) {await fn();checks.push({name,status:'PASS'});}
  async function bad(name,sql,code) {
    await test(name, async()=>{
      let caught;
      try {await db.exec('BEGIN; '+sql+'; COMMIT;');} catch(error) {caught=error;await db.exec('ROLLBACK');}
      assert(caught, 'Expected database rejection: '+name);
      assert.equal(caught.code,code,name+': '+caught.message);
    });
  }
  try {
    report.postgresql_version=(await db.query('SELECT version() AS version')).rows[0].version;
    await test('Create all tables, foreign keys, indexes and comments from schema.sql',async()=>{
      await db.exec(fs.readFileSync(path.join(__dirname,'schema.sql'),'utf8'));
      const count=await db.query("SELECT count(*)::int AS n FROM information_schema.tables WHERE table_schema='public' AND table_type='BASE TABLE'");
      report.table_count=count.rows[0].n;
      assert.equal(report.table_count,40);
    });
    const a='a'.repeat(64), b='b'.repeat(64), c='c'.repeat(64);
    await test('Insert connected public, private, RAG and recommendation sample graph',async()=>{
      await db.exec(`
      BEGIN;
      INSERT INTO collection_scopes(scope_key,source_key,product_type,region_key,period_key) VALUES ('saving-banks','FINLIFE','SAVING','020000','CURRENT');
      INSERT INTO collection_runs(scope_id,status,publication_status,parser_version,finished_at,published_at) VALUES (1,'SUCCEEDED','PUBLISHED','v1',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP);
      INSERT INTO collection_pages(run_id,page_no,status,raw_payload) VALUES (1,1,'VALID','{}');
      INSERT INTO institutions(source_key,external_code,name,identity_status) VALUES ('FINLIFE','001','은행 A','VERIFIED');
      INSERT INTO products(institution_id,source_key,product_type,external_key,identity_status) VALUES (1,'FINLIFE','SAVING','A','VERIFIED');
      INSERT INTO product_versions(product_id,version_no,content_hash,parser_version,name,base_payload) VALUES (1,1,'${a}','v1','예금 A','{}'),(1,2,'${b}','v1','예금 A 변경','{}');
      INSERT INTO product_options(product_version_id,option_key,option_kind,raw_payload) VALUES (1,'12-S','SAVINGS','{}'),(2,'12-S','SAVINGS','{}');
      INSERT INTO savings_product_terms(product_version_id,join_member_text) VALUES (1,'개인'),(2,'개인');
      INSERT INTO savings_option_terms(option_id,term_months,interest_type_code,reserve_type_code,base_rate_pct) VALUES (1,12,'S','N/A',3.1),(2,12,'S','N/A',3.2);
      INSERT INTO collection_observations(run_id,product_id,product_version_id,page_id) VALUES(1,1,1,1);
      INSERT INTO scope_product_states(scope_id,product_id,product_version_id,last_seen_run_id,evaluated_run_id,listing_status,last_seen_at,evaluated_at) VALUES(1,1,1,1,1,'PRESENT',CURRENT_TIMESTAMP,CURRENT_TIMESTAMP);
      INSERT INTO normalization_results(input_hash,input_payload,policy_version,schema_version,model_key,status,structure_status,semantic_status,output_json,completed_at) VALUES('${c}','{}','v1','v1','model-test','COMPLETED','PASSED','APPROVED','{}',CURRENT_TIMESTAMP);
      INSERT INTO product_normalizations(product_version_id,field_group,normalization_id,is_current) VALUES(1,'TERMS_ALL',1,true);
      INSERT INTO rag_documents(product_version_id,document_key,source_kind,source_locator,content_hash,content_text,verification_status,index_status) VALUES(1,'terms','FINLIFE','official-source','${a}','12개월 조건','VERIFIED','READY'),(2,'terms','FINLIFE','official-source','${b}','변경 조건','VERIFIED','READY');
      INSERT INTO rag_chunks(document_id,product_version_id,chunk_no,chunker_version,chunk_text,content_hash) VALUES(1,1,1,'v1','12개월 조건','${a}'),(2,2,1,'v1','변경 조건','${b}');
      INSERT INTO users(email,nickname) VALUES('same@example.test','회원1'),('same@example.test','회원2');
      INSERT INTO oauth_providers(provider_key,display_name,protocol,issuer) VALUES('test_oidc','테스트 OIDC','OIDC','https://oidc.example.test'),('test_oauth','테스트 OAuth2','OAUTH2',NULL);
      INSERT INTO oauth_accounts(user_id,provider_id,subject,provider_email,email_verified) VALUES(1,1,'external-a','same@example.test',true),(2,1,'external-b','same@example.test',true),(1,2,'external-a',NULL,NULL);
      INSERT INTO consultations(user_id) VALUES(1),(2);
      INSERT INTO consultation_messages(consultation_id,sequence_no,speaker,content) VALUES(1,1,'USER','월 50만원 12개월'),(2,1,'USER','다른 상담');
      INSERT INTO condition_versions(consultation_id,version_no,schema_version,product_type,monthly_amount_won,term_months,source_message_id,application_method) VALUES(1,1,'v1','SAVING',500000,12,1,'EXPLICIT_REQUEST'),(2,1,'v1','SAVING',300000,12,2,'EXPLICIT_REQUEST');
      UPDATE consultations SET current_condition_id=id;
      INSERT INTO condition_bank_rules(condition_version_id,institution_id,rule_type) VALUES(1,1,'PREFER');
      INSERT INTO condition_proposals(consultation_id,base_condition_id,request_message_id,schema_version,proposed_patch) VALUES(1,1,1,'v1','{}');
      INSERT INTO consultation_messages(consultation_id,sequence_no,speaker,content,message_type) VALUES(1,2,'ASSISTANT','기간 확인','QUESTION'),(1,3,'USER','12개월','TEXT');
      INSERT INTO clarification_questions(consultation_id,proposal_id,question_message_id,status,answer_message_id,answered_at) VALUES(1,1,3,'ANSWERED',4,CURRENT_TIMESTAMP);
      INSERT INTO recommendations(consultation_id,condition_version_id,status,input_snapshot,algorithm_version,prompt_version,candidate_count,completed_at) VALUES(1,1,'COMPLETED','{}','v1','v1',1,CURRENT_TIMESTAMP),(2,2,'NO_MATCH','{}','v1','v1',0,CURRENT_TIMESTAMP);
      INSERT INTO recommendation_sources(recommendation_id,scope_id,run_id) VALUES(1,1,1),(2,1,1);
      INSERT INTO recommendation_items(recommendation_id,collection_run_id,product_id,product_version_id,option_id,normalization_id,rank_no,product_snapshot,calculation_json,assumptions_json,rule_evidence_json,candidate_group,presentation_version,presentation_snapshot) VALUES(1,1,1,1,1,1,1,'{}','{}','{}','{}','NEEDS_CONFIRMATION','v1','{"rate_breakdown":{"current_rate_percent":"3.1"},"unconfirmed_conditions":[],"follow_up_prompts":[]}');
      INSERT INTO product_normalizations(product_version_id,field_group,normalization_id,is_current) VALUES(2,'TERMS_ALL',1,true);
      INSERT INTO product_conditions(product_version_id,normalization_id,condition_key,condition_role,timing,support_status,source_text,source_locator,schema_version,definition_json,unresolved_reasons) VALUES
      (1,1,'salary','BENEFIT','AFTER_JOIN','UNSUPPORTED','급여 이체 우대','spcl_cnd','v1','{}','["UNSUPPORTED_RULE"]'),
      (1,1,'other','BENEFIT','CURRENT','SUPPORTED','다른 조건','spcl_cnd','v1','{}','[]'),
      (2,1,'salary','BENEFIT','AFTER_JOIN','SUPPORTED','변경 조건','spcl_cnd','v1','{}','[]');
      INSERT INTO product_condition_reviews(product_condition_id,product_version_id,reviewer_kind,status,reviewer_version,completed_at) VALUES(1,1,'AI','PASSED','test-v1',CURRENT_TIMESTAMP),(2,1,'RULE','PASSED','test-v1',CURRENT_TIMESTAMP);
      INSERT INTO recommendation_condition_evaluations(recommendation_id,item_id,product_version_id,product_condition_id,review_id,result,benefit_status,evaluator_kind,evaluator_version,reason_code,evaluation_snapshot,display_text) VALUES(1,1,1,1,1,'FUTURE','POTENTIAL','AI_ASSISTED','test-v1','FUTURE_ACTION','{}','급여 이체 실적 추가 확인');
      INSERT INTO retrieval_evidence(recommendation_id,item_id,product_version_id,chunk_id,retrieval_rank,text_snapshot) VALUES(1,1,1,1,1,'12개월 조건');
      INSERT INTO recommendation_claims(recommendation_id,item_id,claim_no,claim_type,claim_text) VALUES(1,1,1,'DOCUMENT','12개월 조건과 일치');
      INSERT INTO claim_evidence(claim_id,evidence_id,recommendation_id,item_id) VALUES(1,1,1,1);
      COMMIT;`);
    });
    await test('Email is optional and shared email does not merge users',async()=>{
      assert.equal((await db.query("SELECT count(*)::int n FROM users WHERE email='same@example.test'")).rows[0].n,2);
      await db.exec("BEGIN; INSERT INTO users(nickname) VALUES('이메일 없는 회원'); ROLLBACK;");
    });
    await bad('External account cannot be linked to two users',"INSERT INTO oauth_accounts(user_id,provider_id,subject) VALUES(2,2,'external-a')",'23505');
    await bad('One account per provider per user',"INSERT INTO oauth_accounts(user_id,provider_id,subject) VALUES(1,1,'external-c')",'23505');
    await bad('Unknown OAuth member is rejected',"INSERT INTO oauth_accounts(user_id,provider_id,subject) VALUES(999,1,'missing-user')",'23503');
    await bad('Unknown OAuth provider is rejected',"INSERT INTO oauth_accounts(user_id,provider_id,subject) VALUES(2,999,'missing-provider')",'23503');
    await bad('OIDC provider requires issuer',"INSERT INTO oauth_providers(provider_key,display_name,protocol) VALUES('invalid','테스트','OIDC')",'23514');
    await bad('One provider configuration per OIDC issuer',"INSERT INTO oauth_providers(provider_key,display_name,protocol,issuer) VALUES('duplicate','중복','OIDC','https://oidc.example.test')",'23505');
    await bad('Referenced provider deletion is restricted',"DELETE FROM oauth_providers WHERE id=1",'23001');
    await test('Subjects are case sensitive and scoped to the provider',async()=>{
      assert.equal((await db.query("SELECT count(*)::int n FROM oauth_accounts WHERE subject='external-a'")).rows[0].n,2);
      await db.exec("BEGIN; INSERT INTO users(nickname) VALUES('대소문자 확인'); INSERT INTO oauth_accounts(user_id,provider_id,subject) SELECT id,1,'EXTERNAL-A' FROM users WHERE nickname='대소문자 확인'; ROLLBACK;");
    });
    await bad('Negative condition amount rejected',"INSERT INTO condition_versions(consultation_id,version_no,schema_version,monthly_amount_won,application_method) VALUES(1,2,'v1',-1,'EXPLICIT_REQUEST')",'23514');
    await bad('Product identity composite uniqueness',"INSERT INTO products(institution_id,source_key,product_type,external_key) VALUES(1,'FINLIFE','SAVING','A')",'23505');
    await bad('Same-scope page attempt uniqueness',"INSERT INTO collection_pages(run_id,page_no,status) VALUES(1,1,'FAILED')",'23505');
    await test('A retried page can be stored with a different attempt number',async()=>{
      await db.exec("INSERT INTO collection_pages(run_id,page_no,attempt_no,status,error_summary) VALUES(1,1,2,'FAILED','timeout');");
    });
    await bad('Another consultation condition cannot become current',"UPDATE consultations SET current_condition_id=2 WHERE id=1",'23503');
    await bad('Recommendation cannot use another consultation condition',"INSERT INTO recommendations(consultation_id,condition_version_id,input_snapshot,algorithm_version,prompt_version) VALUES(1,2,'{}','v1','v1')",'23503');
    await bad('Only one pending proposal per consultation',"INSERT INTO condition_proposals(consultation_id,request_message_id,schema_version,proposed_patch) VALUES(1,1,'v1','{}')",'23505');
    await bad('Candidate cannot reference option from another product version',"UPDATE recommendation_items SET option_id=2 WHERE id=1",'23503');
    await bad('Retrieval evidence cannot use chunk from another product version',"INSERT INTO retrieval_evidence(recommendation_id,item_id,product_version_id,chunk_id,retrieval_rank,text_snapshot) VALUES(1,1,1,2,2,'bad')",'23503');
    await bad('Claim cannot cite evidence from another recommendation',"UPDATE claim_evidence SET recommendation_id=2 WHERE claim_id=1 AND evidence_id=1",'23503');
    await bad('Source history protected by RESTRICT',"DELETE FROM product_versions WHERE id=1",'23001');
    await test('Source absence preserves historical recommendation and options',async()=>{
      await db.exec("UPDATE scope_product_states SET listing_status='ABSENT',evaluated_at=CURRENT_TIMESTAMP WHERE product_id=1;");
      assert.equal((await db.query('SELECT count(*)::int n FROM recommendation_items WHERE id=1')).rows[0].n,1);
      assert.equal((await db.query('SELECT count(*)::int n FROM product_options WHERE id=1')).rows[0].n,1);
    });
    await bad('Evaluation condition must belong to candidate product version',"UPDATE recommendation_condition_evaluations SET product_condition_id=3,review_id=NULL,evaluator_kind='RULE' WHERE id=1",'23503');
    await bad('Review must belong to evaluated condition',"UPDATE recommendation_condition_evaluations SET review_id=2 WHERE id=1",'23503');
    await bad('Future benefit cannot be applied as achieved',"UPDATE recommendation_condition_evaluations SET benefit_status='APPLIED' WHERE id=1",'23514');
    await bad('AI assisted evaluation must reference review',"UPDATE recommendation_condition_evaluations SET review_id=NULL WHERE id=1",'23514');
    await bad('Benefit preferences must be an array',"UPDATE condition_versions SET benefit_preferences='{}' WHERE id=1",'23514');
    await bad('Historical presentation must include required fields',"UPDATE recommendation_items SET presentation_snapshot='{}' WHERE id=1",'23514');
    await bad('Historical prompts must be an array',`UPDATE recommendation_items SET presentation_snapshot='{"rate_breakdown":{},"unconfirmed_conditions":[],"follow_up_prompts":{}}' WHERE id=1`,'23514');
    await bad('Rule update must identify rule version',"UPDATE product_condition_reviews SET status='RULE_UPDATED' WHERE id=1",'23514');
    await bad('Unsupported condition must preserve reason',"UPDATE product_conditions SET unresolved_reasons='[]' WHERE id=1",'23514');
    await test('Later public review does not replace historical evaluation or presentation',async()=>{
      const before=(await db.query('SELECT presentation_snapshot FROM recommendation_items WHERE id=1')).rows[0];
      await db.exec("INSERT INTO product_condition_reviews(product_condition_id,product_version_id,reviewer_kind,status,reviewer_version,resolved_rule_version,completed_at) VALUES(1,1,'RULE','RULE_UPDATED','test-v2','v2',CURRENT_TIMESTAMP)");
      assert.deepEqual((await db.query('SELECT presentation_snapshot FROM recommendation_items WHERE id=1')).rows[0],before);
      assert.equal((await db.query('SELECT review_id FROM recommendation_condition_evaluations WHERE id=1')).rows[0].review_id,1);
    });
    await test('Pending clarification keeps current conditions and existing presentation',async()=>{
      const before=(await db.query('SELECT presentation_snapshot FROM recommendation_items WHERE id=1')).rows[0];
      await db.exec(`UPDATE condition_proposals SET proposed_patch='{"needs_scope_confirmation":true}' WHERE id=1`);
      assert.equal((await db.query('SELECT current_condition_id FROM consultations WHERE id=1')).rows[0].current_condition_id,1);
      assert.deepEqual((await db.query('SELECT presentation_snapshot FROM recommendation_items WHERE id=1')).rows[0],before);
    });
    await test('Member deletion cascades private graph but preserves public and other-member data',async()=>{
      await db.exec('BEGIN; DELETE FROM users WHERE id=1; COMMIT;');
      assert.equal((await db.query('SELECT count(*)::int n FROM oauth_accounts WHERE user_id=1')).rows[0].n,0);
      assert.equal((await db.query('SELECT count(*)::int n FROM oauth_accounts WHERE user_id=2')).rows[0].n,1);
      assert.equal((await db.query('SELECT count(*)::int n FROM oauth_providers')).rows[0].n,2);
      for(const table of ['recommendation_condition_evaluations','recommendation_items','retrieval_evidence','recommendation_claims','claim_evidence','condition_bank_rules','clarification_questions','condition_proposals']) {
        assert.equal((await db.query(`SELECT count(*)::int n FROM ${table}`)).rows[0].n,0,table);
      }
      assert.equal((await db.query('SELECT count(*)::int n FROM condition_versions WHERE consultation_id=1')).rows[0].n,0);
      assert.equal((await db.query('SELECT count(*)::int n FROM consultation_messages WHERE consultation_id=1')).rows[0].n,0);
      assert.equal((await db.query('SELECT count(*)::int n FROM recommendations WHERE consultation_id=1')).rows[0].n,0);
      for(const table of ['users','consultations','recommendations']) assert.equal((await db.query(`SELECT count(*)::int n FROM ${table}`)).rows[0].n,1,table);
      for(const [table,count] of [['product_conditions',3],['product_condition_reviews',3],['products',1],['product_versions',2],['rag_documents',2],['rag_chunks',2],['normalization_results',1]]) {
        assert.equal((await db.query(`SELECT count(*)::int n FROM ${table}`)).rows[0].n,count,table);
      }
    });
    report.status='PASS';report.check_count=checks.length;
  }catch(error){report.status='FAIL';report.error={message:error.message,code:error.code};throw error;}
  finally{fs.writeFileSync(path.join(__dirname,'validation-results.json'),JSON.stringify(report,null,2));await db.close();console.log(JSON.stringify(report,null,2));}
}
main().catch(error=>{console.error(error.message);process.exitCode=1;});
