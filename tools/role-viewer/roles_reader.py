"""Fixed, read-only cloud queries. Never query memories or provider secrets."""
import argparse,json,re,subprocess,sys

p=argparse.ArgumentParser()
p.add_argument('operation',choices=['list','role'])
p.add_argument('--id')
a=p.parse_args()
if a.operation=='list':
    sql="""SELECT JSON_OBJECT('id',a.id,'name',a.agent_name,
    'language',COALESCE(NULLIF(a.lang_code,''),NULLIF(a.language,''),a.tts_language,''),
    'prompt_length',CHAR_LENGTH(COALESCE(a.system_prompt,'')),
    'devices',(SELECT COUNT(*) FROM ai_device d WHERE d.agent_id=a.id))
    FROM ai_agent a ORDER BY a.agent_name,a.id"""
else:
    if not a.id or not re.fullmatch(r'[A-Za-z0-9_-]{1,32}',a.id):
        raise SystemExit('Invalid role id')
    sql="""SELECT JSON_OBJECT('id',id,'name',agent_name,
    'language',COALESCE(NULLIF(lang_code,''),NULLIF(language,''),tts_language,''),
    'prompt',COALESCE(system_prompt,''),'voice',tts_voice_id,'asr',asr_model_id,
    'llm',llm_model_id,'tts',tts_model_id,'memory_model',mem_model_id)
    FROM ai_agent WHERE id='%s'""" % a.id
command=['sudo','-n','docker','exec','xiaozhi-esp32-server-db','sh','-c',
    'MYSQL_PWD="$MYSQL_ROOT_PASSWORD" exec mysql -uroot -N -B --raw --default-character-set=utf8mb4 xiaozhi_esp32_server -e "$1"','sh',sql]
r=subprocess.run(command,capture_output=True,text=True,encoding='utf-8',timeout=12)
if r.returncode:
    print(json.dumps({'ok':False,'error':'Read-only cloud query failed'}));raise SystemExit(1)
rows=[json.loads(line) for line in r.stdout.splitlines() if line.strip()]
result=rows if a.operation=='list' else (rows[0] if rows else None)
print(json.dumps({'ok':True,'result':result},ensure_ascii=True))
