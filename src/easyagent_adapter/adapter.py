"""EasyAgent Harbor agent adapter（issue nightgopher/easyagent#198 L2）。

把 easyagent 作为 harness 接入 Harbor 执行层：
setup 阶段把 easyagent 单二进制 + 评测配置送进容器，run 阶段执行
``easyagent --config ... run -p <instruction>`` 一次性任务，verifier 由任务
自带（tests/test.sh → /logs/verifier/reward.txt）。

配置全部来自宿主环境变量（harbor 进程内读取）：

- ``EASYAGENT_EVAL_BIN``      本地 linux easyagent 二进制路径（upload 进容器）
- ``EASYAGENT_EVAL_RELEASE_URL`` 二进制下载 URL（未设 BIN 时的安装方式）
- ``EASYAGENT_EVAL_BASE_URL`` 模型端点（OpenAI 兼容），必填
- ``EASYAGENT_EVAL_API_KEY``  端点鉴权 key（必填）
- ``EASYAGENT_EVAL_MODEL``    模型名；未设时取 harbor ``--model`` 去掉 provider 前缀
- ``EASYAGENT_EVAL_MAX_TURNS``    easyagent max_turns，默认 100
- ``EASYAGENT_EVAL_TIMEOUT_SEC``  单任务 agent 超时秒数，默认 1800
"""

from __future__ import annotations

import os
import shlex
from pathlib import Path

from harbor.agents.base import BaseAgent
from harbor.models.agent.context import AgentContext

CONFIG_PATH = "$HOME/.easyagent/eval.yaml"
BINARY_PATH = "/usr/local/bin/easyagent"

DEFAULT_MAX_TURNS = "100"
DEFAULT_TIMEOUT_SEC = "1800"


class EasyAgent(BaseAgent):
    """Run EasyAgent (single Go binary, one-shot mode) inside a Harbor environment."""

    @classmethod
    def name(cls) -> str:
        return "easyagent"

    def __init__(self, logs_dir: Path, model_name: str | None = None, **kwargs):
        super().__init__(logs_dir, model_name=model_name, **kwargs)
        self._container_version: str | None = None

    def version(self) -> str | None:
        if self._container_version:
            return self._container_version
        return os.environ.get("EASYAGENT_EVAL_VERSION", "local")

    async def setup(self, environment) -> None:
        await self._install_binary(environment)
        await self._write_config(environment)
        result = await environment.exec(f"{BINARY_PATH} --version")
        version = ((result.stdout or "") + (result.stderr or "")).strip().splitlines()
        self._container_version = version[-1] if version else "unknown"
        self.logger.info("easyagent installed: %s", self._container_version)

    async def _install_binary(self, environment) -> None:
        bin_path = os.environ.get("EASYAGENT_EVAL_BIN")
        if bin_path:
            self.logger.info("uploading easyagent binary from %s", bin_path)
            await environment.upload_file(Path(bin_path).expanduser(), BINARY_PATH)
        else:
            release_url = os.environ.get("EASYAGENT_EVAL_RELEASE_URL")
            if not release_url:
                raise ValueError(
                    "Set EASYAGENT_EVAL_BIN (local linux binary) or "
                    "EASYAGENT_EVAL_RELEASE_URL (download URL) for setup"
                )
            self.logger.info("downloading easyagent binary from %s", release_url)
            result = await environment.exec(
                f"curl -fsSL {shlex.quote(release_url)} -o {BINARY_PATH}.tmp"
                f" && mv {BINARY_PATH}.tmp {BINARY_PATH}",
                timeout_sec=300,
            )
            if result.return_code != 0:
                raise RuntimeError(f"binary download failed: {result.stderr}")
        result = await environment.exec(f"chmod +x {BINARY_PATH}")
        if result.return_code != 0:
            raise RuntimeError(f"chmod easyagent failed: {result.stderr}")

    def _resolve_model(self) -> str:
        explicit = os.environ.get("EASYAGENT_EVAL_MODEL")
        if explicit:
            return explicit
        if self.model_name and "/" in self.model_name:
            return self.model_name.split("/", 1)[1]
        if not self.model_name:
            raise ValueError("EASYAGENT_EVAL_MODEL or Harbor --model is required")
        return self.model_name

    async def _write_config(self, environment) -> None:
        api_key = os.environ.get("EASYAGENT_EVAL_API_KEY")
        if not api_key:
            raise ValueError("EASYAGENT_EVAL_API_KEY is required for model access")
        base_url = os.environ.get("EASYAGENT_EVAL_BASE_URL", "").strip()
        if not base_url:
            raise ValueError("EASYAGENT_EVAL_BASE_URL is required for model access")
        max_turns = os.environ.get("EASYAGENT_EVAL_MAX_TURNS", DEFAULT_MAX_TURNS)
        config = (
            f"provider: openai\n"
            f"openai_api_key: {api_key}\n"
            f"openai_model: {self._resolve_model()}\n"
            f"openai_base_url: {base_url}\n"
            f"auto_approve: true\n"
            f"max_turns: {max_turns}\n"
        )
        quoted = shlex.quote(config)
        result = await environment.exec(
            f"mkdir -p \"$HOME/.easyagent\" && printf '%s' {quoted} > {CONFIG_PATH}"
        )
        if result.return_code != 0:
            raise RuntimeError(f"failed to write agent config: {result.stderr}")

    async def run(
        self,
        instruction: str,
        environment,
        context: AgentContext,
    ) -> None:
        timeout_sec = int(os.environ.get("EASYAGENT_EVAL_TIMEOUT_SEC", DEFAULT_TIMEOUT_SEC))
        # 注意：easyagent 的 flag 解析遇位置参数即止，`run` 子命令必须排最前或省略；
        # `-p` 出现时自动选中 run 模式（见 easyagent cmd/main.go modeForSubcommand）。
        command = f"{BINARY_PATH} --config {CONFIG_PATH} -p {shlex.quote(instruction)}"
        try:
            result = await environment.exec(command, timeout_sec=timeout_sec)
        except Exception as exc:  # timeout / transport error：留档后继续走 verifier
            context.metadata = {
                "agent_error": repr(exc),
                "agent_exit_code": None,
            }
            self.logger.error("easyagent run failed: %s", exc)
            return

        stdout = result.stdout or ""
        context.metadata = {
            "agent_exit_code": result.return_code,
            "agent_stdout_tail": stdout[-4000:],
            "agent_stderr_tail": (result.stderr or "")[-2000:],
        }
        if result.return_code != 0:
            self.logger.warning(
                "easyagent exited %s; stderr tail: %s",
                result.return_code,
                (result.stderr or "")[-500:],
            )
