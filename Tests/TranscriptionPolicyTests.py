"""Exercise the real transcription script without model/network or media decoding."""
import hashlib,json,runpy,sys,tempfile,types
from pathlib import Path
from unittest.mock import patch
script=Path(__file__).resolve().parents[1]/'Resources/transcribe.py'
with tempfile.TemporaryDirectory() as tmp:
 home=Path(tmp);media=home/'test.mkv';media.write_bytes(b'test');output=home/'result.json'
 calls=[]
 def transcribe(*args,**kw):
  calls.append(kw)
  return {'language':'es','segments':[{'start':0,'end':1,'text':'Hola','words':[{'word':'Hola','start':0,'end':1}]}]}
 fake=types.SimpleNamespace(transcribe=transcribe)
 stat=media.stat();old=hashlib.sha256(f'{media}|{stat.st_size}|{stat.st_mtime_ns}|es|0|mlx-community/whisper-small-mlx'.encode()).hexdigest()
 oldcache=home/'Library/Caches/CineCaption/Transcription'/old;oldcache.mkdir(parents=True);(oldcache/'0.json').write_text('{"segments":[]}')
 with patch.object(Path,'home',return_value=home),patch.dict(sys.modules,{'mlx_whisper':fake}),patch('subprocess.check_output',return_value=json.dumps({'streams':[{'codec_type':'audio'}],'format':{'duration':1}}).encode()),patch('subprocess.run') as media_run:
  def run(fresh=False,large=False):
   with patch.object(sys,'argv',[str(script),str(media),str(output),'es','0']+(['--fresh'] if fresh else [])+(['--model-large'] if large else [])):runpy.run_path(str(script),run_name='__main__')
  run();assert len(calls)==1
  info=json.loads(output.read_text())['recognition']
  assert info['task']=='transcribe' and info['requestedLanguage']=='es' and info['detectedLanguages']==['es'] and info['audioTrack']==0
  assert calls[0]['condition_on_previous_text'] is False and calls[0]['task']=='transcribe' and calls[0]['initial_prompt'] is None
  run();assert len(calls)==1
  run(True);assert len(calls)==2
  run(large=True);assert len(calls)==3
  assert calls[-1]['path_or_hf_repo']=='mlx-community/whisper-large-v3-mlx'
  assert json.loads(output.read_text())['recognition']['model']=='mlx-community/whisper-large-v3-mlx'
  run(large=True);assert len(calls)==3
  run();assert len(calls)==3
  assert json.loads(output.read_text())['recognition']['model']=='mlx-community/whisper-small-mlx'
  probe = json.dumps({'streams':[{'codec_type':'audio'}],'format':{'duration':61}}).encode()
  media_run.reset_mock()
  with patch('subprocess.check_output',return_value=probe):run(fresh=True,large=True)
  assert len(calls)==6
  fresh_output=json.loads(output.read_text())
  assert [w['start'] for w in fresh_output['words']]==[0,30,60]
  assert all(c.args[0][c.args[0].index('-t')+1]=='32' for c in media_run.call_args_list)
  assert fresh_output['recognition']['settingsVersion']=='source-transcription-v3'


print('PASS: real script explicit source transcription, context reset, no source prompt, recognition metadata, old cache invalidation, current cache reuse and fresh bypass')
