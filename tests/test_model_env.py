import os
import subprocess
import tempfile
import unittest
from pathlib import Path
from unittest.mock import patch

from easyagent_adapter.adapter import EasyAgent


class ModelConfigTest(unittest.IsolatedAsyncioTestCase):
    def test_runner_requires_explicit_config(self):
        values = {"EASYAGENT_EVAL_BASE_URL": "https://example.com/v1",
                  "EASYAGENT_EVAL_MODEL": "ns/model", "EASYAGENT_EVAL_API_KEY": "fixture"}
        with tempfile.TemporaryDirectory() as tmp:
            for missing in [None, *values]:
                env = {k: v for k, v in values.items() if k != missing}
                r = subprocess.run(["bash", "runner/model_env.sh"], cwd=Path(__file__).resolve().parents[1],
                                   env=dict(env, REPO_ROOT=tmp), capture_output=True, text=True)
                self.assertEqual(r.returncode, int(bool(missing)))
                if missing:
                    self.assertIn(missing, r.stderr)

    @patch.dict(os.environ, {"EASYAGENT_EVAL_API_KEY": "fixture"}, clear=True)
    async def test_no_default_gateway(self):
        with tempfile.TemporaryDirectory() as tmp:
            agent = EasyAgent(logs_dir=Path(tmp), model_name="openai/ns/model")
            self.assertEqual(agent._resolve_model(), "ns/model")
            with self.assertRaisesRegex(ValueError, "EASYAGENT_EVAL_BASE_URL"):
                await agent._write_config(None)
