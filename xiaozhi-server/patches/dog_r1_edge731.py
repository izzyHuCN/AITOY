"""Little Star only: isolated Edge 7.3.1, same voice and processing as R1."""
import importlib.util
from pathlib import Path
import sys
from core.providers.tts.dog_r1_edge import TTSProvider as DogProvider

PACKAGE = Path('/opt/xiaozhi-esp32-server/data/dog-edge-731/vendor/edge_tts')
ALIAS = '_dog_edge_tts731'
if ALIAS not in sys.modules:
    spec = importlib.util.spec_from_file_location(
        ALIAS, PACKAGE / '__init__.py', submodule_search_locations=[str(PACKAGE)])
    module = importlib.util.module_from_spec(spec)
    sys.modules[ALIAS] = module
    try:
        spec.loader.exec_module(module)
    except Exception:
        sys.modules.pop(ALIAS, None)
        raise
dog_edge = sys.modules[ALIAS]

class TTSProvider(DogProvider):
    async def text_to_speak(self, text, output_file):
        communicate = dog_edge.Communicate(
            text, voice=self.voice, rate=self.edge_rate,
            volume=self.edge_volume, pitch=self.edge_pitch)
        audio = bytearray()
        async for chunk in communicate.stream():
            if chunk['type'] == 'audio':
                audio.extend(chunk['data'])
        if not audio:
            raise RuntimeError('Little Star TTS returned no audio')
        if output_file:
            target = self._checked_path(output_file)
            target.parent.mkdir(parents=True, exist_ok=True)
            target.write_bytes(audio)
            self._apply_aitoy_filter(target)
        else:
            return self._process_bytes(bytes(audio))
