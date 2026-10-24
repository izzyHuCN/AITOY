"""Little Star's R1 raw voice; separate provider, no shared toy pitch recipe.

All network synthesis, path checks, PCM/Opus handling remain in the installed
Edge provider. This affects only models whose type is dog_r1_edge.
"""
from core.providers.tts.edge import TTSProvider as EdgeProvider


class TTSProvider(EdgeProvider):
    def __init__(self, config, delete_audio_file):
        super().__init__(config, delete_audio_file)
        # R1 was selected without mechanical/formant effects. The shared
        # (voice, rate) matrix has other toy recipes at precisely these rates.
        self.recipes = []
        self.loudness = -18.0
