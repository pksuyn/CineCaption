"""Local audio transcription; no audio is uploaded. Model weights download on first use."""
import os, sys, json, subprocess, hashlib, pathlib, tempfile, math
os.environ['PATH'] = '/opt/homebrew/bin:/usr/local/bin:' + os.environ.get('PATH','')
media, output, language, track = sys.argv[1:5]
model = 'mlx-community/whisper-large-v3-mlx' if '--model-large' in sys.argv[5:] else 'mlx-community/whisper-small-mlx'
settings_version = 'source-transcription-v3'
chunk_seconds = 30 if '--model-large' in sys.argv[5:] else 300
# Cache identity includes decode policy: do not reuse older results after policy changes.
stat = os.stat(media)
fingerprint = hashlib.sha256(f'{media}|{stat.st_size}|{stat.st_mtime_ns}|{language}|{track}|{model}|{settings_version}'.encode()).hexdigest()
fresh = '--fresh' in sys.argv[5:]
cache = pathlib.Path.home()/'Library/Caches/CineCaption/Transcription'/fingerprint
cache.mkdir(parents=True, exist_ok=True)
def status(message):
    pathlib.Path(output+'.status').write_text(message)
try:
    import mlx_whisper
    probe = json.loads(subprocess.check_output(['ffprobe','-v','error','-show_format','-show_streams','-of','json',media]))
    audio = [s for s in probe['streams'] if s['codec_type']=='audio']
    if int(track) >= len(audio): raise ValueError('선택한 오디오 트랙이 없습니다.')
    duration = float(probe['format']['duration'])
    if not math.isfinite(duration) or duration <= 0: raise ValueError('영상 길이를 확인할 수 없습니다.')
    segments, words = [], []
    detected_languages = set()
    for i, offset in enumerate(range(0, math.ceil(duration), chunk_seconds)):
        saved = cache/f'{i}.json'
        if saved.exists() and not fresh: result = json.loads(saved.read_text())
        else:
            status(f'음성 인식 중 · {i+1}/{math.ceil(duration/chunk_seconds)} 구간')
            with tempfile.TemporaryDirectory(prefix='cinecaption-') as tmp:
                wav = tmp+'/audio.wav'
                subprocess.run(['ffmpeg','-nostdin','-v','error','-ss',str(offset),'-i',media,'-map',f'0:a:{track}','-t',str(chunk_seconds + 2),'-vn','-ac','1','-ar','16000',wav],check=True)
                result = mlx_whisper.transcribe(wav, path_or_hf_repo=model, language=None if language=='auto' else language, task='transcribe', condition_on_previous_text=False, initial_prompt=None, word_timestamps=True, verbose=False, hallucination_silence_threshold=2)
            temp = saved.with_suffix('.tmp'); temp.write_text(json.dumps(result,ensure_ascii=False));temp.replace(saved)
        if result.get('language'): detected_languages.add(result['language'])
        for seg in result['segments']:
            ws = [dict(text=w['word'].strip(),start=offset+w['start'],end=offset+w['end']) for w in seg.get('words',[]) if w['end']>w['start'] and w['start']<chunk_seconds]
            ws = [w for w in ws if not words or w['start']>=words[-1]['end']-0.02]
            if not ws or seg.get('no_speech_prob',0)>0.7: continue
            words.extend(ws)
            # Timestamped phrase groups; don't let Whisper's long segments become unreadable cues.
            group=[]
            for w in ws:
                if group and (w['end']-group[0]['start']>6 or sum(len(x['text'])+1 for x in group)>65):
                    segments.append(dict(text=' '.join(x['text'] for x in group),start=group[0]['start'],end=group[-1]['end']));group=[]
                group.append(w)
                if w['text'].endswith(('.', '?', '!', '。', '？', '！')):
                    segments.append(dict(text=' '.join(x['text'] for x in group),start=group[0]['start'],end=group[-1]['end']));group=[]
            if group: segments.append(dict(text=' '.join(x['text'] for x in group),start=group[0]['start'],end=group[-1]['end']))
    if not segments: raise ValueError('인식한 대사가 없습니다. 오디오 트랙과 언어를 확인하세요.')
    pathlib.Path(output).write_text(json.dumps(dict(name=pathlib.Path(media).name,segments=segments,words=words,recognition=dict(model=model,requestedLanguage=language,detectedLanguages=sorted(detected_languages),task='transcribe',settingsVersion=settings_version,audioTrack=int(track))),ensure_ascii=False))
except Exception as e:
    pathlib.Path(output+'.error').write_text(str(e));sys.exit(1)
